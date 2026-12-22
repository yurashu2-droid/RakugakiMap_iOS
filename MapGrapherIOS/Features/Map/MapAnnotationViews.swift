@preconcurrency import MapKit
import UIKit
import MapGrapherCore

@MainActor
final class PlayerAnnotationView: MKAnnotationView {
    private static let size = CGSize(width: 72, height: 98)
    private static let frames: [UIImage] = {
        guard let sheet = UIImage(named: "AndroidPlayer")?.cgImage else { return [] }
        let frameWidth = sheet.width / 2
        let cropX = frameWidth / 4
        let cropWidth = frameWidth / 2
        let cropHeight = Int(Double(sheet.height) * 0.55)
        return (0..<2).compactMap { index in
            let rect = CGRect(x: CGFloat(index * frameWidth + cropX), y: 0,
                              width: CGFloat(cropWidth), height: CGFloat(cropHeight))
            return sheet.cropping(to: rect).map { UIImage(cgImage: $0) }
        }
    }()

    private let sprite = UIImageView()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        bounds = CGRect(origin: .zero, size: Self.size)
        centerOffset = CGPoint(x: 0, y: -Self.size.height / 2)
        sprite.frame = bounds
        sprite.contentMode = .scaleAspectFit
        sprite.animationImages = Self.frames
        sprite.animationDuration = 1
        sprite.image = Self.frames.first ?? UIImage(systemName: "figure.walk")
        addSubview(sprite)
        sprite.startAnimating()
        isAccessibilityElement = true
        accessibilityLabel = "現在地"
        accessibilityIdentifier = "map.player"
        displayPriority = .required
    }

    required init?(coder: NSCoder) { fatalError("Storyboardには対応していません") }
}

/// 地図のピン。落書きを重ねた写真を、白いふちの小さな写真として置く。下のとがった先が場所を指す
@MainActor
class PhotoPinAnnotationView: MKAnnotationView {
    private static let cardSize = CGSize(width: 64, height: 80)
    private static let tailHeight: CGFloat = 8

    private let card = UIView()
    private let preview = UIImageView()
    private var representedPhotoID: UUID?
    private var loadTask: Task<Void, Never>?

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        let size = Self.cardSize
        bounds = CGRect(x: 0, y: 0, width: size.width, height: size.height + Self.tailHeight)
        centerOffset = CGPoint(x: 0, y: -bounds.height / 2)

        let outline = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 16)
        // 角丸の面と同じ右回りにする。逆に回すと、重なった所が抜けて先が離れて見える
        outline.move(to: CGPoint(x: size.width / 2 + 8, y: size.height - 1))
        outline.addLine(to: CGPoint(x: size.width / 2, y: size.height + Self.tailHeight))
        outline.addLine(to: CGPoint(x: size.width / 2 - 8, y: size.height - 1))
        outline.close()
        let frameLayer = CAShapeLayer()
        frameLayer.path = outline.cgPath
        frameLayer.fillColor = UIColor.white.cgColor
        frameLayer.shadowPath = outline.cgPath
        frameLayer.shadowColor = UIColor.black.cgColor
        frameLayer.shadowOpacity = 0.24
        frameLayer.shadowRadius = 6
        frameLayer.shadowOffset = CGSize(width: 0, height: 4)

        // 押したときに、とがった先を軸にして大きくする
        card.layer.anchorPoint = CGPoint(x: 0.5, y: 1)
        card.frame = bounds
        card.layer.addSublayer(frameLayer)
        addSubview(card)

        preview.frame = CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3)
        preview.contentMode = .scaleAspectFill
        preview.clipsToBounds = true
        preview.layer.cornerRadius = 13
        preview.layer.cornerCurve = .continuous
        preview.backgroundColor = UIColor(red: 0.925, green: 0.902, blue: 0.984, alpha: 1)
        card.addSubview(preview)
        canShowCallout = false
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("Storyboardには対応していません") }

    override func prepareForReuse() {
        super.prepareForReuse()
        loadTask?.cancel()
        loadTask = nil
        representedPhotoID = nil
        preview.image = nil
    }

    func configure(photo: Photo, thumbnails: PhotoThumbnails) {
        loadTask?.cancel()
        representedPhotoID = photo.id
        preview.image = nil
        accessibilityLabel = "投稿: \(photo.title)"
        accessibilityIdentifier = "map.photo-pin.\(photo.id.uuidString)"
        let photoID = photo.id
        loadTask = Task { @MainActor [weak self] in
            guard let image = await thumbnails.image(for: photo, maxPixel: 300),
                  !Task.isCancelled, let self, self.representedPhotoID == photoID else { return }
            UIView.transition(with: self.preview, duration: 0.25, options: .transitionCrossDissolve) {
                self.preview.image = image
            }
        }
    }

    /// 押されたことが分かるよう、一度つぶれてから伸びて戻る
    func bounce() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        UIView.animate(withDuration: 0.09, delay: 0, options: .curveEaseOut) {
            self.card.transform = CGAffineTransform(scaleX: 1.08, y: 0.9)
        } completion: { _ in
            UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.42, initialSpringVelocity: 6) {
                self.card.transform = .identity
            }
        }
    }
}

/// 近い写真がまとまったときのピン。いちばん手前の写真に、枚数の札を付ける
@MainActor
final class PhotoClusterAnnotationView: PhotoPinAnnotationView {
    private let badge = UILabel()

    override init(annotation: (any MKAnnotation)?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        badge.font = .systemFont(ofSize: 13, weight: .bold)
        badge.textAlignment = .center
        badge.textColor = UIColor(AppColors.onAccent)
        badge.backgroundColor = UIColor(AppColors.shu)
        badge.layer.cornerRadius = 13
        badge.layer.borderWidth = 2
        badge.layer.borderColor = UIColor.white.cgColor
        badge.clipsToBounds = true
        addSubview(badge)
    }

    required init?(coder: NSCoder) { fatalError("Storyboardには対応していません") }

    func configure(photo: Photo, count: Int, thumbnails: PhotoThumbnails) {
        configure(photo: photo, thumbnails: thumbnails)
        badge.text = "\(count)"
        let width = max(26, badge.intrinsicContentSize.width + 14)
        badge.frame = CGRect(x: bounds.width - width + 9, y: -9, width: width, height: 26)
        accessibilityLabel = "投稿が\(count)件"
        accessibilityIdentifier = "map.photo-cluster"
    }
}
