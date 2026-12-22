import SwiftUI
import MapGrapherCore

@MainActor
struct MapScreen: View {
    let isUITesting: Bool
    let onPresentRoute: (AppRoute) -> Void
    private let photoReader: any PhotoReading
    private let photoRakugakiReader: any PhotoRakugakiReading
    private let assetLoader: PrivateAssetLoader?
    private let sessionContext: SessionContext?
    private let photoService: any PhotoDetailUIService
    private let existingPhotoRakugakiService: (any ExistingPhotoRakugakiServing)?
    /// 下に浮かせたタブの高さ。地図はその裏まで広げ、押すものはその上に置く
    private let bottomInset: CGFloat

    @StateObject private var model: MapScreenModel
    @StateObject private var sensor: NearbyARSensorModel
    @State private var thumbnails: PhotoThumbnails
    @State private var showsPhotoList = false
    @State private var showsPhotoDetail = false
    @State private var selectedPhoto: Photo?
    @State private var pendingARPhotoID: UUID?
    @State private var trackingRequest = 0
    @State private var isFollowingHeading = false
    @State private var usesAerialImagery = false

    init(
        isUITesting: Bool = false,
        photoReader: any PhotoReading = FakePhotoReading(),
        photoRakugakiReader: any PhotoRakugakiReading = FakePhotoRakugakiReader(),
        locationProvider: any MapLocationProviding = FakeMapLocationProvider(),
        assetLoader: PrivateAssetLoader? = nil,
        sessionContext: SessionContext? = nil,
        existingPhotoRakugakiService: (any ExistingPhotoRakugakiServing)? = nil,
        photoService: any PhotoDetailUIService = FakePhotoDetailUIService(),
        arRepository: (any ARExperienceServing)? = nil,
        arSession: (any SessionProviding)? = nil,
        bottomInset: CGFloat = 0,
        onPresentRoute: @escaping (AppRoute) -> Void = { _ in }
    ) {
        self.isUITesting = isUITesting
        self.onPresentRoute = onPresentRoute
        self.photoReader = photoReader
        self.photoRakugakiReader = photoRakugakiReader
        self.assetLoader = assetLoader
        self.sessionContext = sessionContext
        self.existingPhotoRakugakiService = existingPhotoRakugakiService
        self.photoService = photoService
        self.bottomInset = bottomInset
        _thumbnails = State(initialValue: PhotoThumbnails(assetLoader: assetLoader,
                                                          sessionContext: sessionContext,
                                                          rakugakiReader: photoRakugakiReader))
        _model = StateObject(
            wrappedValue: MapScreenModel(
                photoReader: photoReader,
                locationProvider: locationProvider
            )
        )
        _sensor = StateObject(
            wrappedValue: Self.makeSensor(
                isUITesting: isUITesting,
                repository: arRepository,
                session: arSession,
                context: sessionContext
            )
        )
    }

    /// 近くのARの気配メーター。ログイン済みでARの読み出しが使えるときだけ動かす。
    private static func makeSensor(
        isUITesting: Bool,
        repository: (any ARExperienceServing)?,
        session: (any SessionProviding)?,
        context: SessionContext?
    ) -> NearbyARSensorModel {
        if isUITesting {
            // UIテストでは位置もサーバーも使わない。見た目を確かめる引数があるときだけ、決まった表示を出す。
            guard ProcessInfo.processInfo.arguments.contains("--ar-sensor-ui-testing"),
                  let point = GeoPoint(latitude: 35.6595, longitude: 139.7005),
                  let trace = ARTrace(id: UUID(), photoID: UUID(), location: point,
                                      unlockRadiusM: 50, discoveryRadiusM: 150, distanceM: 30,
                                      createdAt: Date(), anchorType: .localPlane) else {
                return NearbyARSensorModel(services: nil)
            }
            return .fixed(strength: 3, arrowDegrees: 40, openableTrace: trace)
        }
        guard let repository, let session, let context else {
            return NearbyARSensorModel(services: nil)
        }
        return NearbyARSensorModel(
            services: NearbyARSensorModel.Services(
                context: context,
                repository: repository,
                location: ForegroundLocationProvider(),
                heading: HeadingProvider(),
                session: session
            )
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                MapCanvasView(
                    photos: model.visiblePhotos,
                    center: model.currentLocation,
                    thumbnails: thumbnails,
                    overlayInsets: EdgeInsets(top: 72, leading: 0, bottom: legalInset, trailing: 0),
                    showsUserLocation: !isUITesting,
                    usesAerialImagery: usesAerialImagery,
                    trackingRequest: trackingRequest,
                    onSelect: presentDetail(for:),
                    onRegionSettled: search(center:),
                    onTrackingChanged: { isFollowingHeading = $0 }
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    topControls
                    Spacer(minLength: 0)
                    bottomControls
                }
                .padding(.horizontal, 14)
                .padding(.top, AppSpacing.xSmall)
                .padding(.bottom, bottomInset + AppSpacing.medium)
            }
            // 地図を時計の裏まで広げるため、題名の帯は出さない。今どの画面かは下のタブで分かる
            .toolbar(.hidden, for: .navigationBar)
            .task {
                await model.start()
            }
            .onAppear {
                startSensorIfReady()
            }
            .onChange(of: model.currentLocation != nil) {
                startSensorIfReady()
            }
            .onDisappear {
                model.cancelPendingSearch()
                sensor.stop()
            }
            .sheet(isPresented: $showsPhotoList, onDismiss: openPendingAR) {
                PhotoListScreen(
                    photos: model.visiblePhotos,
                    filter: model.selectedFilter,
                    thumbnails: thumbnails,
                    detail: { photo in detail(for: photo) }
                )
                .tint(AppColors.link)
            }
            .fullScreenCover(isPresented: $showsPhotoDetail, onDismiss: {
                if let selectedPhoto { thumbnails.forget(photoID: selectedPhoto.id) }
                openPendingAR()
            }) {
                NavigationStack {
                    if let selectedPhoto {
                        detail(for: selectedPhoto)
                    } else {
                        ContentUnavailableView("map.photo-detail.not-found", systemImage: "photo")
                    }
                }
                .tint(AppColors.link)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.map")
        .accessibilityLabel(Text(AppStrings.map))
    }

    // MARK: - 上に重ねる部品

    private var topControls: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: 10) {
                filterBar
                Button {
                    showsPhotoList = true
                } label: {
                    Label("map.photo-list.open", systemImage: "square.grid.2x2")
                }
                .buttonStyle(RakugakiCircleButtonStyle())
                .accessibilityIdentifier("map.photo-list.button")
            }

            // 近くに公開中のARがあるときだけ、気配メーターを出す
            if sensor.strength > 0 {
                NearbyARSensorCard(
                    strength: sensor.strength,
                    arrowDegrees: sensor.arrowDegrees,
                    onOpen: openSensorTrace
                )
                .transition(.scale(scale: 0.8, anchor: .topLeading).combined(with: .opacity))
            }

            stateOverlay
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: sensor.strength)
        // 近づいて強くなったときだけ、軽く振動で知らせる
        .sensoryFeedback(.increase, trigger: sensor.strength) { old, new in new > old }
    }

    /// 見られる距離に入ったARがあるときだけ、今あるAR画面をそのARで開く
    private var openSensorTrace: (() -> Void)? {
        guard let trace = sensor.openableTrace else { return nil }
        return { onPresentRoute(.arPhoto(trace.photoID)) }
    }

    // MARK: - 下に重ねる部品

    private var bottomControls: some View {
        VStack(alignment: .trailing, spacing: 10) {
            Button {
                onPresentRoute(.arPreview)
            } label: {
                Label(AppStrings.arPreviewButton, systemImage: "arkit")
            }
            .buttonStyle(RakugakiCircleButtonStyle())
            .accessibilityIdentifier("map.ar-preview.button")
            .accessibilityLabel(Text(AppStrings.arPreviewButton))

            Button {
                usesAerialImagery.toggle()
            } label: {
                Image(systemName: "square.3.layers.3d")
            }
            .buttonStyle(RakugakiCircleButtonStyle(isOn: usesAerialImagery))
            .accessibilityLabel(usesAerialImagery ? "標準地図に切り替え" : "航空写真に切り替え")
            .accessibilityIdentifier("map.imagery.toggle")

            Button {
                trackingRequest &+= 1
            } label: {
                Image(systemName: "location.north")
            }
            .buttonStyle(RakugakiCircleButtonStyle(isOn: isFollowingHeading))
            .disabled(model.currentLocation == nil || isUITesting)
            .accessibilityLabel(Text("map.current-location.button"))
            .accessibilityIdentifier("map.current-location.button")

            HStack(spacing: 10) {
                Button {
                    onPresentRoute(.spatialARDrawing)
                } label: {
                    Image(systemName: "scribble.variable")
                }
                .buttonStyle(RakugakiCircleButtonStyle())
                .accessibilityIdentifier("map.spatial-ar-drawing.button")
                .accessibilityLabel("空間に描く")

                Button {
                    onPresentRoute(.postComposer)
                } label: {
                    Label("map.post", systemImage: "camera")
                }
                .buttonStyle(RakugakiPrimaryButtonStyle())
                .accessibilityIdentifier("map.post.button")
            }

            if let nearest = nearestPhoto {
                NearestPhotoCard(photo: nearest.photo, distanceM: nearest.distanceM, thumbnails: thumbnails) {
                    presentDetail(for: nearest.photo)
                }
                .padding(.top, AppSpacing.xSmall)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: nearestPhoto?.photo.id)
    }

    /// 絞り込みで見えている写真のうち、現在地にいちばん近いもの
    private var nearestPhoto: (photo: Photo, distanceM: Double?)? {
        guard model.state == .content else { return nil }
        guard let here = model.currentLocation else {
            return model.visiblePhotos.first.map { ($0, nil) }
        }
        return model.visiblePhotos
            .map { (photo: $0, distanceM: Optional(ARScreenModel.distanceM(here, $0.location))) }
            .min { ($0.distanceM ?? .infinity) < ($1.distanceM ?? .infinity) }
    }

    /// Appleのロゴと規約のリンクが、下の部品に隠れない高さ
    private var legalInset: CGFloat {
        let card = nearestPhoto == nil ? 0 : NearestPhotoCard.height + 14
        return bottomInset + AppSpacing.medium + card
    }

    // 選んでいる札は色の角丸。押すと伸び縮みしながら転がり、色が移り変わる（JellyFilterBar）
    private var filterBar: some View {
        JellyFilterBar(
            segments: PhotoFilter.allCases.map { filter in
                JellyFilterBar<PhotoFilter>.Segment(item: filter, title: filter.titleKey, color: filter.pillColor,
                      identifier: "map.filter.\(filter.rawValue == "recent24Hours" ? "recent" : filter.rawValue)")
            },
            selection: model.selectedFilter
        ) { filter in
            model.selectFilter(filter)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("map.filters")
    }

    @ViewBuilder
    private var stateOverlay: some View {
        switch model.state {
        case .idle, .locating:
            MapStatusCard(
                title: "map.location.loading",
                detail: "map.location.loading.detail",
                showsProgress: true
            )
        case .loading:
            MapStatusCard(
                title: "map.loading",
                detail: "map.loading.detail",
                showsProgress: true
            )
        case .content:
            // 写真があるときは、下の「いちばん近い写真」が案内を兼ねる
            if model.visiblePhotos.isEmpty {
                MapStatusCard(
                    title: "map.filter.empty.title",
                    detail: "map.filter.empty.detail"
                )
            }
        case .empty:
            MapStatusCard(
                title: "map.empty.title",
                detail: "map.empty.detail",
                actionTitle: "map.refresh",
                action: refresh
            )
        case .locationUnavailable:
            MapStatusCard(
                title: "map.location.unavailable.title",
                detail: "map.location.unavailable.detail",
                actionTitle: "map.location.retry",
                action: refresh
            )
        case .permissionDenied:
            MapStatusCard(
                title: "map.location.permission.title",
                detail: "map.location.permission.detail",
                actionTitle: "map.location.retry",
                action: refresh
            )
        case .offline:
            MapStatusCard(
                title: "map.offline.title",
                detail: "map.offline.detail",
                actionTitle: "map.refresh",
                action: refresh
            )
        case .error:
            MapStatusCard(
                title: "map.error.title",
                detail: "map.error.detail",
                actionTitle: "map.refresh",
                action: refresh
            )
        }
    }

    private func detail(for photo: Photo) -> some View {
        PhotoDetailScreen(
            photo: photo,
            photoReader: photoReader,
            rakugakiReader: photoRakugakiReader,
            assetLoader: assetLoader,
            sessionContext: sessionContext,
            existingPhotoRakugakiService: existingPhotoRakugakiService,
            onOpenAR: {
                pendingARPhotoID = photo.id
                showsPhotoList = false
                showsPhotoDetail = false
            },
            photoService: photoService
        )
    }

    private func presentDetail(for photo: Photo) {
        selectedPhoto = photo
        showsPhotoDetail = true
    }

    /// 詳細で「ARで見る」を押していたら、詳細を閉じ終えてからAR画面を開く
    private func openPendingAR() {
        guard let photoID = pendingARPhotoID else { return }
        pendingARPhotoID = nil
        onPresentRoute(.arPhoto(photoID))
    }

    private func search(center: GeoPoint) {
        Task { @MainActor in
            await model.search(center: center)
        }
    }

    private func refresh() {
        Task { @MainActor in
            await model.refresh()
        }
    }

    /// 気配メーターは、地図が現在地を取れたあとにだけ動かす（位置の許可を求める画面を、ここからは出さない）。
    private func startSensorIfReady() {
        guard model.currentLocation != nil else { return }
        sensor.start()
    }
}

@MainActor
private struct MapStatusCard: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let actionTitle: LocalizedStringKey?
    let action: (() -> Void)?
    let showsProgress: Bool

    init(
        title: LocalizedStringKey,
        detail: LocalizedStringKey,
        actionTitle: LocalizedStringKey? = nil,
        action: (() -> Void)? = nil,
        showsProgress: Bool = false
    ) {
        self.title = title
        self.detail = detail
        self.actionTitle = actionTitle
        self.action = action
        self.showsProgress = showsProgress
    }

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            if showsProgress {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(Text("state.loading"))
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.ink)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(AppColors.ink.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: AppSpacing.small)

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.caption.weight(.semibold))
                    .frame(minWidth: 44, minHeight: 44)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.small)
        .rakugakiCard(cornerRadius: 20)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("map.status")
    }
}

private extension PhotoFilter {
    var titleKey: LocalizedStringKey {
        switch self {
        case .all:
            "map.filter.all"
        case .friends:
            "map.filter.friends"
        case .recent24Hours:
            "map.filter.recent"
        }
    }

    /// 選んでいる札の色。すべては朱、フレンドは藤、24時間は黄（Androidと同じ）
    var pillColor: Color {
        switch self {
        case .all:
            AppColors.shu
        case .friends:
            AppColors.fuji
        case .recent24Hours:
            AppColors.yellow
        }
    }
}
