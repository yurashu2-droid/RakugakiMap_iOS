import SwiftUI
import UIKit
import MapGrapherCore

/// 地図のピンや一覧に出す、落書きを重ねた写真を用意する。
/// 画像そのものは`PrivateAssetLoader`がアカウントごとに持つので、ここでは落書きの一覧だけを覚える。
@MainActor
final class PhotoThumbnails {
    private let assetLoader: PrivateAssetLoader?
    private let sessionContext: SessionContext?
    private let rakugakiReader: any PhotoRakugakiReading
    private var approvedAssets: [UUID: [AssetReference]] = [:]

    init(assetLoader: PrivateAssetLoader?, sessionContext: SessionContext?,
         rakugakiReader: any PhotoRakugakiReading) {
        self.assetLoader = assetLoader
        self.sessionContext = sessionContext
        self.rakugakiReader = rakugakiReader
    }

    /// - maxPixel: 長い方の辺の画素数
    /// - prefersOriginal: 大きく見せるときはtrue。サムネイルがあっても元の写真を使う
    func image(for photo: Photo, maxPixel: CGFloat, prefersOriginal: Bool = false) async -> UIImage? {
        let isSmall = maxPixel <= 400
        if let sample = SamplePhoto.image(for: photo.asset, isSmall: isSmall) { return sample }
        guard let assetLoader, let sessionContext else { return nil }
        let size = CGSize(width: maxPixel, height: maxPixel)
        let asset = prefersOriginal ? photo.asset : photo.thumbnail ?? photo.asset
        guard let base = try? await assetLoader.load(asset: asset, targetPixelSize: size, context: sessionContext),
              !Task.isCancelled else { return nil }
        var layers: [UIImage] = []
        for overlay in await overlays(photoID: photo.id) {
            guard let layer = try? await assetLoader.load(asset: overlay, targetPixelSize: size,
                                                          context: sessionContext),
                  !Task.isCancelled else { continue }
            // 落書きは元の写真と同じ縦横比で描かれている。切り抜いたサムネイルには重ねない
            if Self.hasSameAspect(base, layer) { layers.append(layer) }
        }
        return PhotoCompositeRenderer.render(photo: base, overlays: layers, thicken: isSmall ? 0.8 : 0)
    }

    /// 描きたしたあとなど、落書きが変わったかもしれないときに読み直させる
    func forget(photoID: UUID) {
        approvedAssets[photoID] = nil
    }

    private func overlays(photoID: UUID) async -> [AssetReference] {
        if let known = approvedAssets[photoID] { return known }
        // 落書きの一覧が取れなくても、写真だけは見せる
        guard let rows = try? await rakugakiReader.approved(photoID: photoID) else { return [] }
        let assets = rows.sorted { $0.createdAt < $1.createdAt }.map(\.asset)
        approvedAssets[photoID] = assets
        return assets
    }

    private static func hasSameAspect(_ a: UIImage, _ b: UIImage) -> Bool {
        guard a.size.height > 0, b.size.height > 0 else { return false }
        let first = a.size.width / a.size.height
        let second = b.size.width / b.size.height
        return abs(first - second) <= 0.03 * max(first, second)
    }
}

/// 画面試作とUIテストだけで使う見本の写真（最初の画面と同じ写真に、電車の落書きを重ねたもの）。
/// 実際の投稿では使わない。
@MainActor
enum SamplePhoto {
    static let isEnabled = ProcessInfo.processInfo.arguments.contains("--ui-testing")

    static func image(for asset: AssetReference, isSmall: Bool = false) -> UIImage? {
        guard isEnabled, asset.path.hasPrefix("fixture/") else { return nil }
        return isSmall ? small : large
    }

    private static let large = compose(lineScale: 1)
    private static let small = compose(lineScale: 2.6)

    private static func compose(lineScale: CGFloat) -> UIImage? {
        guard let photo = UIImage(named: "WelcomePhoto") else { return nil }
        let size = CGSize(width: 900, height: 1350)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let bounds = CGRect(origin: .zero, size: size)
            photo.draw(in: bounds)
            for line in DuskWire.train.lines.map({
                DoodleLine(segments: $0.segments, width: $0.width * lineScale, opacity: $0.opacity)
            }) {
                let path = DuskTrainShape(line: line, travel: 0).path(in: bounds)
                renderer.cgContext.addPath(path.cgPath)
                renderer.cgContext.setFillColor(UIColor(white: 1, alpha: line.opacity).cgColor)
                renderer.cgContext.fillPath()
            }
        }
    }
}

/// 一覧に並べる写真。読み込むまでは藤の淡い面を出す
struct PhotoThumbnailView: View {
    let photo: Photo
    let thumbnails: PhotoThumbnails
    let maxPixel: CGFloat
    var prefersOriginal = false

    @State private var image: UIImage?

    var body: some View {
        // 写真の縦横比に引っぱられず、置かれた枠いっぱいに切り抜く
        Rectangle()
            .fill(AppColors.fujiTint)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .task(id: photo.id) {
                let loaded = await thumbnails.image(for: photo, maxPixel: maxPixel, prefersOriginal: prefersOriginal)
                withAnimation(.easeOut(duration: 0.25)) { image = loaded }
            }
            .accessibilityHidden(true)
    }
}
