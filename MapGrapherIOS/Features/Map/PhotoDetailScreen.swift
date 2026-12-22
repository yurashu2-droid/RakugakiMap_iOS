import Foundation
import SwiftUI
import UIKit
import MapGrapherCore

enum PhotoPermissionState: Equatable {
    case loading
    case loaded(PhotoPermissions)
    case forbidden
    case notFound
    case offline
    case error
}

private enum RakugakiLoadState: Equatable {
    case loading
    case loaded
    case failed
}

@MainActor
struct PhotoDetailScreen: View {
    let photo: Photo
    let photoReader: any PhotoReading
    let rakugakiReader: any PhotoRakugakiReading
    let assetLoader: PrivateAssetLoader?
    let sessionContext: SessionContext?
    let onOpenAR: () -> Void
    let photoService: any PhotoDetailUIService
    let existingPhotoRakugakiService: (any ExistingPhotoRakugakiServing)?

    @Environment(\.dismiss) private var dismiss
    @State private var permissionState: PhotoPermissionState = .loading
    @State private var photoImage: UIImage?
    @State private var compositeImage: UIImage?
    @State private var rakugakis: [PhotoRakugaki] = []
    @State private var rakugakiLoadState: RakugakiLoadState = .loading
    @State private var rakugakiLoadGeneration = 0
    @State private var likeState: PhotoLikeState
    @State private var isPhotoOperationBusy = false
    @State private var photoOperationError: Error?
    @State private var didCompletePhotoAction = false
    @State private var showsDeleteDialog = false
    @State private var showsRakugakiFlow = false
    @State private var showsSettings = false

    init(
        photo: Photo,
        photoReader: any PhotoReading,
        rakugakiReader: any PhotoRakugakiReading = FakePhotoRakugakiReader(),
        assetLoader: PrivateAssetLoader? = nil,
        sessionContext: SessionContext? = nil,
        existingPhotoRakugakiService: (any ExistingPhotoRakugakiServing)? = nil,
        onOpenAR: @escaping () -> Void = {},
        photoService: any PhotoDetailUIService = FakePhotoDetailUIService()
    ) {
        self.photo = photo
        self.photoReader = photoReader
        self.rakugakiReader = rakugakiReader
        self.assetLoader = assetLoader
        self.sessionContext = sessionContext
        self.existingPhotoRakugakiService = existingPhotoRakugakiService
        self.onOpenAR = onOpenAR
        self.photoService = photoService
        _likeState = State(
            initialValue: PhotoLikeState(isLiked: photo.likedByMe, likeCount: photo.likeCount)
        )
    }

    /// 写真を画面いっぱいに見せ、名前と操作は下に重ねる。
    /// `NavigationStack`は呼び出し側が用意する（一覧から開いたときに、帯が二重にならないように）。
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    Spacer(minLength: proxy.size.height * 0.5)
                    if canView {
                        caption
                        actions
                    }
                    messages
                    if canView { rakugakiSection }
                }
                .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .bottomLeading)
                .padding(.horizontal, AppSpacing.xLarge)
            }
            .refreshable { await loadPermissions() }
        }
        .background {
            PhotoBackdrop(title: photo.title, image: canView ? displayedImage : nil)
        }
        .overlay(alignment: .topTrailing) {
            if SamplePhoto.image(for: photo.asset) != nil {
                // 実際の投稿ではないことが分かるようにする
                Text(AppStrings.prototypeBadge)
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(AppColors.onAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(AppColors.yellow, in: Capsule())
                    .padding(.trailing, AppSpacing.large)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Label("route.close", systemImage: "chevron.backward")
                }
                .buttonStyle(RakugakiCircleButtonStyle(kind: .glass, size: 44))
            }
            ToolbarItem(placement: .topBarTrailing) {
                if isOwner { ownerMenu }
            }
        }
        .navigationDestination(isPresented: $showsSettings) {
            PhotoSettingsScreen(
                photoID: photo.id,
                initial: PhotoSettingsSnapshot(
                    visibility: photo.visibility,
                    drawPermission: photo.drawPermission,
                    requiresApproval: photo.requiresApproval
                ),
                service: photoService
            )
        }
        .confirmationDialog(
            "photo.delete.confirm",
            isPresented: $showsDeleteDialog,
            titleVisibility: .visible
        ) {
            Button("photo.delete", role: .destructive) {
                Task { await deletePhoto() }
            }
            Button("posting.close.cancel", role: .cancel) {}
        }
        .sheet(isPresented: $showsRakugakiFlow) {
            if let existingPhotoRakugakiService {
                AddRakugakiFlow(photo: photo, service: existingPhotoRakugakiService)
                    .tint(AppColors.link)
            }
        }
        .onChange(of: showsRakugakiFlow) { _, isPresented in
            if !isPresented { Task { await reloadRakugakis() } }
        }
        // 写真の上なので、時計の文字も部品も暗い配色にそろえる
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.photo-detail")
        .accessibilityLabel(Text("map.photo-detail.title"))
        .task(id: photo.id) {
            await loadPermissions()
        }
    }

    private var displayedImage: UIImage? {
        compositeImage ?? photoImage ?? SamplePhoto.image(for: photo.asset)
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(photo.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: AppSpacing.large) {
                Text(photo.createdAt, format: .relative(presentation: .named))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
                likeButton
            }
        }
    }

    private var likeButton: some View {
        HStack(spacing: 6) {
            Button {
                Task { await toggleLike() }
            } label: {
                Label(
                    likeState.isLiked ? "photo.like.remove" : "photo.like",
                    systemImage: likeState.isLiked ? "heart.fill" : "heart"
                )
                .labelStyle(.iconOnly)
                .font(.title3)
                .foregroundStyle(likeState.isLiked ? AppColors.shu : .white)
                .symbolEffect(.bounce, value: likeState.isLiked)
                .frame(minWidth: 32, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isPhotoOperationBusy)
            .accessibilityIdentifier("photo.like.button")

            Text("\(likeState.likeCount)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.white.opacity(0.85))
                .accessibilityLabel(Text("photo.like.count"))
                .accessibilityValue(Text("\(likeState.likeCount)"))
                .accessibilityIdentifier("photo.like.count")
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                onOpenAR()
            } label: {
                Text("photo.ar")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RakugakiSecondaryButtonStyle(kind: .glass))
            .accessibilityIdentifier("photo.ar.button")

            Button {
                showsRakugakiFlow = true
            } label: {
                Label {
                    Text("photo.draw")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } icon: {
                    Image(systemName: "pencil")
                        .foregroundStyle(AppColors.shu)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(RakugakiPaperButtonStyle())
            .disabled(!canDraw || existingPhotoRakugakiService == nil)
            .accessibilityIdentifier("photo.draw.button")
        }
    }

    private var ownerMenu: some View {
        Menu {
            Button {
                showsSettings = true
            } label: {
                Label("photo.settings", systemImage: "slider.horizontal.3")
            }
            .accessibilityIdentifier("photo.settings.button")
            Button(role: .destructive) {
                showsDeleteDialog = true
            } label: {
                Label("photo.delete", systemImage: "trash")
            }
            .disabled(isPhotoOperationBusy)
            .accessibilityIdentifier("photo.delete.button")
        } label: {
            Label("photo.settings", systemImage: "ellipsis")
        }
        .menuStyle(.button)
        .buttonStyle(RakugakiCircleButtonStyle(kind: .glass, size: 44))
        .accessibilityIdentifier("photo.owner-menu")
    }

    /// 操作の結果と、見られない理由
    @ViewBuilder
    private var messages: some View {
        if didCompletePhotoAction {
            SocialActionNotice(dataMode: photoService.dataMode)
                .foregroundStyle(.white)
        }
        if let photoOperationError {
            message(PhotoDetailUIMessage.errorKey(for: photoOperationError), identifier: "photo.action.error")
        }
        switch permissionState {
        case .loading:
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, minHeight: 44)
                .accessibilityLabel(Text("state.loading"))
                .accessibilityIdentifier("photo.permissions.loading")
        case .loaded(let permissions) where !permissions.canView:
            message("map.photo-detail.permission-denied", identifier: "photo.permissions.denied")
        case .loaded:
            EmptyView()
        case .forbidden:
            message("map.photo-detail.permission-denied", identifier: "photo.permissions.denied")
        case .notFound:
            message("map.photo-detail.not-found", identifier: "photo.permissions.not-found")
        case .offline:
            message("map.photo-detail.offline", identifier: "photo.permissions.offline")
        case .error:
            message("state.error.default", identifier: "photo.permissions.error")
        }
    }

    private func message(_ key: LocalizedStringKey, identifier: String) -> some View {
        Text(key)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
            .padding(AppSpacing.large)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { GlassSurface(shape: RoundedRectangle(cornerRadius: 18, style: .continuous)) }
            .accessibilityIdentifier(identifier)
    }

    /// だれが描いたか。まだ描かれていなければ、静かに一言だけ出す
    @ViewBuilder
    private var rakugakiSection: some View {
        switch rakugakiLoadState {
        case .loading:
            EmptyView()
        case .failed:
            HStack {
                Text("state.error.default")
                    .font(.footnote)
                Spacer()
                Button("map.refresh") { Task { await reloadRakugakis() } }
                    .font(.footnote.weight(.bold))
                    .frame(minHeight: 44)
            }
            .foregroundStyle(.white)
        case .loaded where rakugakis.isEmpty:
            Text("map.rakugaki-list.empty")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
                .padding(.bottom, AppSpacing.medium)
                .accessibilityIdentifier("map.rakugaki-list.empty")
        case .loaded:
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("map.rakugaki-list.title")
                    .font(.footnote.weight(.bold))
                ForEach(rakugakis) { rakugaki in
                    HStack {
                        Text(rakugaki.authorName)
                            .font(.subheadline.weight(.medium))
                        Spacer()
                        Text(rakugaki.createdAt, format: .relative(presentation: .named))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.75))
                    }
                    .padding(.vertical, AppSpacing.xSmall)
                }
            }
            .foregroundStyle(.white)
            .padding(.bottom, AppSpacing.medium)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("map.rakugaki-list")
        }
    }

    private var canView: Bool {
        if case .loaded(let permissions) = permissionState {
            return permissions.canView
        }
        return false
    }

    private var canDraw: Bool {
        if case .loaded(let permissions) = permissionState {
            return permissions.canDraw
        }
        return false
    }

    private var isOwner: Bool {
        if case .loaded(let permissions) = permissionState {
            return permissions.isOwner
        }
        return false
    }

    private func toggleLike() async {
        guard canView, !isPhotoOperationBusy else { return }
        isPhotoOperationBusy = true
        photoOperationError = nil
        didCompletePhotoAction = false
        defer { isPhotoOperationBusy = false }
        do {
            likeState = try await photoService.toggleLike(
                photoID: photo.id,
                liked: !likeState.isLiked
            )
            didCompletePhotoAction = true
        } catch {
            photoOperationError = error
        }
    }

    private func deletePhoto() async {
        guard isOwner, !isPhotoOperationBusy else { return }
        isPhotoOperationBusy = true
        photoOperationError = nil
        didCompletePhotoAction = false
        defer { isPhotoOperationBusy = false }
        do {
            try await photoService.deletePhoto(photoID: photo.id)
            if photoService.dataMode == .live {
                dismiss()
            } else {
                didCompletePhotoAction = true
            }
        } catch {
            photoOperationError = error
        }
    }

    private func loadPermissions() async {
        permissionState = .loading
        photoImage = nil
        compositeImage = nil
        rakugakis = []
        rakugakiLoadState = .loading
        rakugakiLoadGeneration &+= 1
        do {
            let permissions = try await photoReader.permissions(photoID: photo.id)
            guard !Task.isCancelled else { return }
            permissionState = .loaded(permissions)
            guard permissions.canView else { return }
            if let assetLoader, let sessionContext {
                let image = try await assetLoader.load(
                    asset: photo.asset,
                    targetPixelSize: CGSize(width: 1200, height: 1200),
                    context: sessionContext
                )
                guard !Task.isCancelled else { return }
                photoImage = image
            }
            await reloadRakugakis()
        } catch let error as PhotoReadingError {
            guard !Task.isCancelled else { return }
            switch error {
            case .permissionDenied, .forbidden:
                permissionState = .forbidden
            case .notFound:
                permissionState = .notFound
            case .offline:
                permissionState = .offline
            case .serviceUnavailable, .unknown:
                permissionState = .error
            }
        } catch let error as AppFailure {
            guard !Task.isCancelled else { return }
            photoImage = nil
            switch error {
            case .forbidden, .needsLogin, .cancelled:
                permissionState = .forbidden
            case .notFound:
                permissionState = .notFound
            case .offline:
                permissionState = .offline
            default:
                permissionState = .error
            }
        } catch {
            guard !Task.isCancelled else { return }
            photoImage = nil
            permissionState = .error
        }
    }

    private func reloadRakugakis() async {
        guard canView else { return }
        rakugakiLoadGeneration &+= 1
        let generation = rakugakiLoadGeneration
        rakugakiLoadState = .loading
        do {
            let fetched = try await rakugakiReader.approved(photoID: photo.id)
            let rows = fetched.sorted { $0.createdAt < $1.createdAt }
            guard !Task.isCancelled, generation == rakugakiLoadGeneration else { return }
            var overlays: [UIImage] = []
            if let assetLoader, let sessionContext, let photoImage {
                for row in rows {
                    let image = try await assetLoader.load(
                        asset: row.asset,
                        targetPixelSize: CGSize(width: 1200, height: 1200),
                        context: sessionContext
                    )
                    guard !Task.isCancelled, generation == rakugakiLoadGeneration else { return }
                    overlays.append(image)
                }
                compositeImage = PhotoCompositeRenderer.render(photo: photoImage,
                                                                overlays: overlays)
            }
            rakugakis = rows
            rakugakiLoadState = .loaded
        } catch {
            guard !Task.isCancelled, generation == rakugakiLoadGeneration else { return }
            rakugakiLoadState = .failed
        }
    }
}

/// 写真の見せ方。切り抜かずに横幅いっぱいに置き、足りない所は同じ写真をぼかして埋める。
/// 端に描かれた落書きが切れないように、画面いっぱいへ拡大はしない。
private struct PhotoBackdrop: View {
    let title: String
    let image: UIImage?

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                AppColors.onAccent
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .blur(radius: 36, opaque: true)
                        .overlay(Color.black.opacity(0.3))
                        .clipped()
                        .accessibilityHidden(true)
                    sharpPhoto(image, in: proxy.size)
                }
                // 下の文字と操作を読みやすくする
                LinearGradient(stops: [.init(color: .clear, location: 0.42),
                                       .init(color: .black.opacity(0.55), location: 0.72),
                                       .init(color: .black.opacity(0.78), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .accessibilityHidden(true)
            }
        }
        .ignoresSafeArea()
    }

    private func sharpPhoto(_ image: UIImage, in size: CGSize) -> some View {
        let ratio = image.size.width > 0 ? image.size.height / image.size.width : 1
        let height = size.width * ratio
        // 縦長は上端から、横長や正方形は少し上寄りに置く
        let top = ratio >= 1.2 ? 0 : max(0, size.height * 0.36 - height / 2)
        let fades = height + top < size.height * 0.98 && ratio >= 1.2
        return Image(uiImage: image)
            .resizable()
            .frame(width: size.width, height: height)
            .mask {
                // 縦長の下端は、ぼかした写真へなじませる
                LinearGradient(stops: [.init(color: .black, location: fades ? 0.86 : 1),
                                       .init(color: fades ? .clear : .black, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .padding(.top, top)
            .accessibilityElement()
            .accessibilityLabel(Text(title))
            .accessibilityAddTraits(.isImage)
            .accessibilityIdentifier("photo.asset")
    }
}
