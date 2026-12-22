import AuthenticationServices
import UIKit

/// Appleのログイン画面を出す。丸いアイコンだけのボタンから使うため、標準のボタンの代わりに自分で呼び出す。
/// 受け取った認証情報の扱い（nonceの確認とサーバーへの送信）は、呼び出し側で行う。
@MainActor
final class AppleSignInRequester: NSObject {
    private var controller: ASAuthorizationController?
    private var completion: ((Result<ASAuthorization, any Error>) -> Void)?

    func start(nonceHash: String, completion: @escaping (Result<ASAuthorization, any Error>) -> Void) {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.email, .fullName]
        request.nonce = nonceHash
        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        self.completion = completion
        self.controller = controller
        controller.performRequests()
    }

    private func finish(_ result: Result<ASAuthorization, any Error>) {
        let completion = completion
        self.completion = nil
        controller = nil
        completion?(result)
    }
}

extension AppleSignInRequester: @preconcurrency ASAuthorizationControllerDelegate {
    func authorizationController(controller: ASAuthorizationController,
                                 didCompleteWithAuthorization authorization: ASAuthorization) {
        finish(.success(authorization))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: any Error) {
        finish(.failure(error))
    }
}

extension AppleSignInRequester: @preconcurrency ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        return windows.first { $0.isKeyWindow } ?? ASPresentationAnchor()
    }
}
