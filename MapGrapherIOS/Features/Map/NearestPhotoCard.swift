import SwiftUI
import MapGrapherCore

/// 地図の下に出す、いちばん近い写真の札。写真を横いっぱいに見せ、名前とここからの距離をのせる
struct NearestPhotoCard: View {
    static let height: CGFloat = 132

    let photo: Photo
    let distanceM: Double?
    let thumbnails: PhotoThumbnails
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PhotoThumbnailView(photo: photo, thumbnails: thumbnails, maxPixel: 1_400, prefersOriginal: true)
                .frame(height: Self.height)
                .overlay {
                    LinearGradient(stops: [.init(color: .clear, location: 0.2),
                                           .init(color: .black.opacity(0.62), location: 0.68),
                                           .init(color: .black.opacity(0.78), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment: .bottomLeading) { caption }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .background {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(AppColors.surface)
                        .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
                }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("map.nearest"))
        .accessibilityValue(Text("\(photo.title) \(distanceText ?? "")"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("map.nearest-photo")
    }

    private var caption: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 3) {
                Text(photo.title)
                    .font(.headline)
                    .lineLimit(1)
                if let distanceText {
                    Text(distanceText)
                        .font(.caption.weight(.medium))
                }
            }
            Spacer(minLength: AppSpacing.medium)
            Image(systemName: "chevron.forward")
                .font(.headline)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
    }

    private var distanceText: String? {
        guard let distanceM, distanceM.isFinite else { return nil }
        if distanceM < 1_000 {
            return "ここから約\(max(10, Int((distanceM / 10).rounded()) * 10))m"
        }
        return "ここから約\((distanceM / 1_000).formatted(.number.precision(.fractionLength(1))))km"
    }
}
