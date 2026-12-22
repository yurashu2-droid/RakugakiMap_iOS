import SwiftUI
import MapGrapherCore

@MainActor
struct PhotoListScreen<Detail: View>: View {
    let photos: [Photo]
    let filter: PhotoFilter
    let thumbnails: PhotoThumbnails
    let detail: (Photo) -> Detail

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if photos.isEmpty {
                    LoadStateView(
                        state: .empty,
                        emptyMessage: "map.photo-list.empty"
                    ) {
                        EmptyView()
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2),
                                  spacing: 10) {
                            ForEach(photos, id: \.id) { photo in
                                NavigationLink {
                                    detail(photo)
                                } label: {
                                    PhotoListCell(photo: photo, thumbnails: thumbnails)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("map.photo-row.\(photo.id.uuidString)")
                            }
                        }
                        .padding(14)
                    }
                    .accessibilityIdentifier("map.photo-list")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColors.paper.ignoresSafeArea())
            .navigationTitle(Text("map.photo-list.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("route.close") {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
        .accessibilityIdentifier("screen.photo-list")
        .accessibilityLabel(Text("map.photo-list.title"))
        .accessibilityHint(Text(filter.titleKey))
    }
}

/// 一覧の1枚。写真を大きく見せ、名前と日時を下にのせる
@MainActor
private struct PhotoListCell: View {
    let photo: Photo
    let thumbnails: PhotoThumbnails

    var body: some View {
        PhotoThumbnailView(photo: photo, thumbnails: thumbnails, maxPixel: 700, prefersOriginal: true)
            .aspectRatio(0.8, contentMode: .fit)
            .overlay {
                LinearGradient(stops: [.init(color: .clear, location: 0.55),
                                       .init(color: .black.opacity(0.62), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(photo.title)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(2)
                    Text(photo.createdAt, format: .relative(presentation: .named))
                        .font(.caption)
                }
                .foregroundStyle(.white)
                .padding(AppSpacing.medium)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .accessibilityElement(children: .combine)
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
}
