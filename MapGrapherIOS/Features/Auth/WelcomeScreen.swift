import SwiftUI
import AuthenticationServices
import CryptoKit
import Security

@MainActor
struct WelcomeScreen: View {
    let service: any AuthUIService
    let onSignedIn: @MainActor () -> Void
    @State private var providerError: String?
    @State private var appleNonce = ""
    @State private var appleRequester = AppleSignInRequester()
    @State private var providerBusy = false

    init(
        service: any AuthUIService = FakeAuthUIService(),
        onSignedIn: @escaping @MainActor () -> Void = {}
    ) {
        self.service = service
        self.onSignedIn = onSignedIn
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DuskWireScene()
                // 下のボタンのまわりだけ暗くして、夕焼けの色はなるべく残す
                LinearGradient(stops: [.init(color: .clear, location: 0.76),
                                       .init(color: Color(red: 0.09, green: 0.03, blue: 0.09).opacity(0.66), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)

                GeometryReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            brand
                            Spacer(minLength: 220)
                            actions
                        }
                        .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .leading)
                        .padding(.horizontal, 28)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
            // 最初の画面は題名の帯を出さない（手描きの題字と二重になるため）
            .toolbar(.hidden, for: .navigationBar)
        }
        // 夕焼けの写真の上なので、時計の文字も入力欄も暗い配色にそろえる
        .preferredColorScheme(.dark)
        .tint(.white)
        .accessibilityIdentifier("screen.auth.welcome")
        .accessibilityLabel(Text(AuthStrings.welcomeTitle))
    }

    /// 手描きの題字と、ひとこと
    private var brand: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            DoodleView(art: DoodleArts.title)
                .frame(width: 240)
                .accessibilityRepresentation { Text(AuthStrings.welcomeBrand) }
            Text(AuthStrings.welcomeDetail)
                .font(.subheadline.weight(.medium))
                .kerning(0.8)
                .lineSpacing(7)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, AppSpacing.section)
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            NavigationLink {
                SignUpScreen(service: service, onSignedIn: onSignedIn)
            } label: {
                Text(AuthStrings.start)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RakugakiPaperButtonStyle())
            .accessibilityIdentifier("auth.sign-up")

            HStack(spacing: AppSpacing.medium) {
                NavigationLink {
                    SignInScreen(service: service, onSignedIn: onSignedIn)
                } label: {
                    Text(AuthStrings.signIn)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(minWidth: 72, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("auth.sign-in")
                Spacer(minLength: 0)
                googleButton
                appleButton
            }

            if let providerError {
                Text(providerError)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("auth.provider-error")
            }
        }
        .padding(.bottom, AppSpacing.small)
    }

    private var googleButton: some View {
        Button {
            guard !providerBusy else { return }
            providerBusy = true
            providerError = nil
            Task {
                defer { providerBusy = false }
                do {
                    _ = try await service.signInWithGoogle()
                    onSignedIn()
                } catch let error as ASWebAuthenticationSessionError
                    where error.code == .canceledLogin {
                    // 利用者がブラウザを閉じた場合は元の選択画面に戻る。
                } catch {
                    providerError = "Googleログインを完了できませんでした。設定と通信状態を確認してください。"
                }
            }
        } label: {
            GoogleMark()
                .frame(width: 20, height: 20)
                .frame(width: 48, height: 48)
                .background(AppColors.photoPaper, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(providerBusy)
        .accessibilityLabel("Googleで続ける")
        .accessibilityIdentifier("auth.google")
    }

    private var appleButton: some View {
        Button {
            startAppleSignIn()
        } label: {
            Image(systemName: "applelogo")
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(.black)
                .frame(width: 48, height: 48)
                .background(AppColors.photoPaper, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(providerBusy)
        .accessibilityLabel("Appleで続ける")
        .accessibilityIdentifier("auth.apple")
    }

    private func startAppleSignIn() {
        guard !providerBusy else { return }
        providerError = nil
        appleNonce = Self.makeNonce()
        appleRequester.start(nonceHash: Self.sha256(appleNonce)) { result in
            switch result {
            case .success(let authorization):
                guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                      let data = credential.identityToken,
                      let token = String(data: data, encoding: .utf8),
                      !appleNonce.isEmpty else {
                    providerError = "Appleログインの認証情報を取得できませんでした。"
                    return
                }
                let nonce = appleNonce
                appleNonce = ""
                providerBusy = true
                Task {
                    defer { providerBusy = false }
                    do {
                        _ = try await service.signInWithApple(idToken: token, nonce: nonce)
                        onSignedIn()
                    } catch {
                        providerError = "Appleログインを完了できませんでした。設定と通信状態を確認してください。"
                    }
                }
            case .failure(let error):
                appleNonce = ""
                if (error as? ASAuthorizationError)?.code != .canceled {
                    providerError = "Appleログインを完了できませんでした。"
                }
            }
        }
    }

    private static func makeNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            return ""
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// Googleの4色のマーク。円の4つの弧と、横棒で描く
private struct GoogleMark: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let width = side * 0.2
            let radius = side / 2 - width / 2
            let arcs: [(Double, Double, Color)] = [
                (-160, -42, Color(red: 0.918, green: 0.263, blue: 0.208)),
                (160, 200, Color(red: 0.984, green: 0.737, blue: 0.020)),
                (42, 160, Color(red: 0.204, green: 0.659, blue: 0.325)),
                (0, 42, Color(red: 0.259, green: 0.522, blue: 0.957))
            ]
            for (start, end, color) in arcs {
                var arc = Path()
                arc.addArc(center: center, radius: radius, startAngle: .degrees(start),
                           endAngle: .degrees(end), clockwise: false)
                context.stroke(arc, with: .color(color), lineWidth: width)
            }
            let bar = CGRect(x: center.x, y: center.y - width / 2, width: side / 2, height: width)
            context.fill(Path(bar), with: .color(Color(red: 0.259, green: 0.522, blue: 0.957)))
        }
        .accessibilityHidden(true)
    }
}
