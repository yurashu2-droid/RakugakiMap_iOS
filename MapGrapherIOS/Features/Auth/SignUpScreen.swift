import SwiftUI

@MainActor
struct SignUpScreen: View {
    let service: any AuthUIService
    let onSignedIn: @MainActor () -> Void

    @StateObject private var model: AuthFlowModel
    @State private var email = ""
    @State private var displayName = ""
    @State private var password = ""
    @State private var passwordConfirmation = ""

    init(
        service: any AuthUIService = FakeAuthUIService(),
        onSignedIn: @escaping @MainActor () -> Void = {}
    ) {
        self.service = service
        self.onSignedIn = onSignedIn
        _model = StateObject(wrappedValue: AuthFlowModel(service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                Text(AuthStrings.signUpTitle)
                    .font(.title.weight(.bold))
                    .foregroundStyle(AppColors.ink)

                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    TextField(AuthStrings.displayName, text: $displayName, prompt: Text(AuthStrings.displayNameHint))
                        .textContentType(.name)
                        .accessibilityIdentifier("auth.display-name")
                        .accessibilityLabel(Text(AuthStrings.displayName))
                        .rakugakiField()
                        .fieldTitle(AuthStrings.displayName)

                    TextField(AuthStrings.email, text: $email, prompt: Text(verbatim: "name@example.com"))
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("auth.email")
                        .accessibilityLabel(Text(AuthStrings.email))
                        .rakugakiField()
                        .fieldTitle(AuthStrings.email)

                    SecureField(AuthStrings.password, text: $password, prompt: Text(AuthStrings.passwordHint))
                        .textContentType(.newPassword)
                        .accessibilityIdentifier("auth.password")
                        .accessibilityLabel(Text(AuthStrings.password))
                        .rakugakiField()
                        .fieldTitle(AuthStrings.password)

                    SecureField(AuthStrings.passwordConfirmation, text: $passwordConfirmation, prompt: Text(verbatim: ""))
                        .textContentType(.newPassword)
                        .accessibilityIdentifier("auth.password-confirmation")
                        .accessibilityLabel(Text(AuthStrings.passwordConfirmation))
                        .rakugakiField()
                        .fieldTitle(AuthStrings.passwordConfirmation)
                }

                PrimaryButton(isLoading: model.isSubmitting) {
                    Task { @MainActor in
                        if await model.signUp(
                            email: email,
                            displayName: displayName,
                            password: password,
                            confirmation: passwordConfirmation
                        ) {
                            onSignedIn()
                        }
                    }
                } label: {
                    Text(AuthStrings.signUpSubmit)
                }
                .accessibilityIdentifier("auth.submit")

                AuthFeedbackView(state: model.state) {
                    Task { @MainActor in
                        if await model.signUp(
                            email: email,
                            displayName: displayName,
                            password: password,
                            confirmation: passwordConfirmation
                        ) {
                            onSignedIn()
                        }
                    }
                }
            }
            .padding(.horizontal, AppSpacing.xLarge)
            .padding(.vertical, AppSpacing.section)
        }
        .background(DuskFormBackdrop())
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.auth.sign-up")
        .accessibilityLabel(Text(AuthStrings.signUpTitle))
    }
}
