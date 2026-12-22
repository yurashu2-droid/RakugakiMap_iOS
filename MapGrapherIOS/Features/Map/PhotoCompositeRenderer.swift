import UIKit

@MainActor
enum PhotoCompositeRenderer {
    /// - thicken: 落書きを上下左右に何画素ずつ重ねて太らせるか。ピンなど、小さく見せるときに使う
    static func render(photo: UIImage, overlays: [UIImage], thicken: CGFloat = 0) -> UIImage {
        guard !overlays.isEmpty else { return photo }
        let size = CGSize(width: CGFloat(photo.cgImage?.width ?? Int(photo.size.width)),
                          height: CGFloat(photo.cgImage?.height ?? Int(photo.size.height)))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let bounds = CGRect(origin: .zero, size: size)
            photo.draw(in: bounds)
            for overlay in overlays {
                overlay.draw(in: bounds)
                guard thicken > 0 else { continue }
                let offsets: [(CGFloat, CGFloat)] = [(thicken, 0), (-thicken, 0), (0, thicken), (0, -thicken)]
                for offset in offsets {
                    overlay.draw(in: bounds.offsetBy(dx: offset.0, dy: offset.1))
                }
            }
        }
    }
}
