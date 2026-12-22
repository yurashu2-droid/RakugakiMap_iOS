@preconcurrency import MapKit
import SwiftUI
import UIKit
import MapGrapherCore

@MainActor
struct MapCanvasView: UIViewRepresentable {
    let photos: [Photo]
    let center: GeoPoint?
    let thumbnails: PhotoThumbnails
    /// 上と下に重ねる部品の高さ。Appleのロゴと規約のリンク、方位磁針をその内側へ寄せる
    let overlayInsets: EdgeInsets
    let showsUserLocation: Bool
    let usesAerialImagery: Bool
    let trackingRequest: Int
    let onSelect: (Photo) -> Void
    let onRegionSettled: (GeoPoint) -> Void
    let onTrackingChanged: (Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            photos: photos,
            thumbnails: thumbnails,
            onSelect: onSelect,
            onRegionSettled: onRegionSettled,
            onTrackingChanged: onTrackingChanged
        )
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.showsUserLocation = showsUserLocation
        mapView.isPitchEnabled = true
        mapView.isRotateEnabled = true
        mapView.preferredConfiguration = Self.configuration(usesAerialImagery: usesAerialImagery)
        applyInsets(to: mapView)
        let camera = mapView.camera
        camera.pitch = 45
        mapView.setCamera(camera, animated: false)
        mapView.register(
            PhotoPinAnnotationView.self,
            forAnnotationViewWithReuseIdentifier: Coordinator.annotationReuseIdentifier
        )
        mapView.register(
            PhotoClusterAnnotationView.self,
            forAnnotationViewWithReuseIdentifier: Coordinator.clusterReuseIdentifier
        )
        context.coordinator.update(photos: photos, center: center,
                                   trackingRequest: trackingRequest, mapView: mapView)
        return mapView
    }

    /// 写真のピンが主役になるよう、標準の地図は色を落とし、店の印を減らす
    private static func configuration(usesAerialImagery: Bool) -> MKMapConfiguration {
        if usesAerialImagery { return MKImageryMapConfiguration(elevationStyle: .realistic) }
        let configuration = MKStandardMapConfiguration(elevationStyle: .realistic, emphasisStyle: .muted)
        configuration.pointOfInterestFilter = MKPointOfInterestFilter(including: [.publicTransport, .park])
        return configuration
    }

    private func applyInsets(to mapView: MKMapView) {
        let margins = UIEdgeInsets(top: overlayInsets.top, left: 14, bottom: overlayInsets.bottom, right: 14)
        if mapView.layoutMargins != margins { mapView.layoutMargins = margins }
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        mapView.showsUserLocation = showsUserLocation
        if context.coordinator.usesAerialImagery != usesAerialImagery {
            context.coordinator.usesAerialImagery = usesAerialImagery
            mapView.preferredConfiguration = Self.configuration(usesAerialImagery: usesAerialImagery)
        }
        applyInsets(to: mapView)
        context.coordinator.photos = photos
        context.coordinator.onSelect = onSelect
        context.coordinator.onRegionSettled = onRegionSettled
        context.coordinator.onTrackingChanged = onTrackingChanged
        context.coordinator.update(photos: photos, center: center,
                                   trackingRequest: trackingRequest, mapView: mapView)
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate {
        static let annotationReuseIdentifier = "map.photo-pin"
        static let clusterReuseIdentifier = "map.photo-cluster"

        var photos: [Photo]
        let thumbnails: PhotoThumbnails
        var onSelect: (Photo) -> Void
        var onRegionSettled: (GeoPoint) -> Void
        var onTrackingChanged: (Bool) -> Void
        var usesAerialImagery = false

        private var hasConfiguredInitialRegion = false
        private var hasStartedTracking = false
        private var handledTrackingRequest = 0
        private var lastReportedCenter: CLLocationCoordinate2D?
        private var settleTask: Task<Void, Never>?

        init(
            photos: [Photo],
            thumbnails: PhotoThumbnails,
            onSelect: @escaping (Photo) -> Void,
            onRegionSettled: @escaping (GeoPoint) -> Void,
            onTrackingChanged: @escaping (Bool) -> Void
        ) {
            self.photos = photos
            self.thumbnails = thumbnails
            self.onSelect = onSelect
            self.onRegionSettled = onRegionSettled
            self.onTrackingChanged = onTrackingChanged
        }

        func update(photos: [Photo], center: GeoPoint?,
                    trackingRequest: Int, mapView: MKMapView) {
            let existing = mapView.annotations.compactMap { $0 as? PhotoAnnotation }
            let existingIDs = Set(existing.map(\.photoID))
            let incomingIDs = Set(photos.map(\.id))

            let removed = existing.filter { !incomingIDs.contains($0.photoID) }
            if !removed.isEmpty {
                mapView.removeAnnotations(removed)
            }

            let additions = photos
                .filter { !existingIDs.contains($0.id) }
                .map(PhotoAnnotation.init(photo:))
            if !additions.isEmpty {
                mapView.addAnnotations(additions)
            }

            if !hasConfiguredInitialRegion,
               let initialCenter = center ?? photos.first?.location {
                let coordinate = CLLocationCoordinate2D(
                    latitude: initialCenter.latitude,
                    longitude: initialCenter.longitude
                )
                let camera = MKMapCamera(lookingAtCenter: coordinate,
                                         fromDistance: 1_000, pitch: 45, heading: 0)
                mapView.setCamera(camera, animated: false)
                hasConfiguredInitialRegion = true
            }

            if !hasStartedTracking, mapView.showsUserLocation, center != nil {
                hasStartedTracking = true
                mapView.setUserTrackingMode(.followWithHeading, animated: false)
            }
            if trackingRequest != handledTrackingRequest {
                handledTrackingRequest = trackingRequest
                if mapView.showsUserLocation {
                    mapView.setUserTrackingMode(.followWithHeading, animated: true)
                }
            }
        }

        func mapView(_ mapView: MKMapView, didChange mode: MKUserTrackingMode,
                     animated: Bool) {
            let followsHeading = mode == .followWithHeading
            Task { @MainActor [weak self] in
                self?.onTrackingChanged(followsHeading)
            }
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                let reuseID = "map.player"
                return mapView.dequeueReusableAnnotationView(withIdentifier: reuseID)
                    ?? PlayerAnnotationView(annotation: annotation, reuseIdentifier: reuseID)
            }
            if let cluster = annotation as? MKClusterAnnotation {
                guard let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: Self.clusterReuseIdentifier, for: cluster
                ) as? PhotoClusterAnnotationView,
                      let first = cluster.memberAnnotations.compactMap({ $0 as? PhotoAnnotation }).first,
                      let photo = photos.first(where: { $0.id == first.photoID }) else { return nil }
                view.configure(photo: photo, count: cluster.memberAnnotations.count, thumbnails: thumbnails)
                return view
            }
            guard let annotation = annotation as? PhotoAnnotation,
                  let view = mapView.dequeueReusableAnnotationView(
                      withIdentifier: Self.annotationReuseIdentifier,
                      for: annotation
                  ) as? PhotoPinAnnotationView,
                  let photo = photos.first(where: { $0.id == annotation.photoID }) else {
                return nil
            }
            view.configure(photo: photo, thumbnails: thumbnails)
            view.clusteringIdentifier = Self.annotationReuseIdentifier
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            (view as? PhotoPinAnnotationView)?.bounce()
            if let annotation = view.annotation {
                // 選んだままにすると、詳細を閉じたあとに同じピンを押せない
                mapView.deselectAnnotation(annotation, animated: false)
            }
            if let cluster = view.annotation as? MKClusterAnnotation {
                mapView.showAnnotations(cluster.memberAnnotations, animated: true)
                return
            }
            guard let annotation = view.annotation as? PhotoAnnotation,
                  let photo = photos.first(where: { $0.id == annotation.photoID }) else {
                return
            }
            onSelect(photo)
        }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            settleTask?.cancel()
            let region = mapView.region
            settleTask = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(nanoseconds: 350_000_000)
                } catch {
                    return
                }
                guard let self,
                      !Task.isCancelled,
                      let point = GeoPoint(
                          latitude: region.center.latitude,
                          longitude: region.center.longitude
                      ) else { return }
                if let previous = self.lastReportedCenter,
                   MKMapPoint(previous).distance(to: MKMapPoint(region.center)) < 75 {
                    return
                }
                self.lastReportedCenter = region.center
                self.onRegionSettled(point)
            }
        }
    }
}

private final class PhotoAnnotation: NSObject, MKAnnotation {
    let photoID: UUID
    let coordinate: CLLocationCoordinate2D
    let title: String?
    let subtitle: String?

    init(photo: Photo) {
        photoID = photo.id
        coordinate = CLLocationCoordinate2D(
            latitude: photo.location.latitude,
            longitude: photo.location.longitude
        )
        title = photo.title
        subtitle = nil
        super.init()
    }
}
