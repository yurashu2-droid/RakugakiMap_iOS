import SwiftUI

@MainActor
struct PasswordResetScreen: View {
    let service: any AuthUIService

    @StateObject private var model: AuthFlowModel
    @State private var email = ""

    init(service: any AuthUIService = FakeAuthUIService()) {
        self.service = service
        _model = StateObject(wrappedValue: AuthFlowModel(service: service))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                Text(AuthStrings.passwordResetTitle)
                    .font(.title.weight(.bold))
                    .foregroundStyle(AppColors.ink)

                Text(AuthStrings.resetDetail)
                    .font(.body)
                    .foregroundStyle(AppColors.ink.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)

                TextField(AuthStrings.email, text: $email, prompt: Text(verbatim: "name@example.com"))
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("auth.email")
                    .accessibilityLabel(Text(AuthStrings.email))
                    .rakugakiField()
                    .fieldTitle(AuthStrings.email)

                PrimaryButton(isLoading: model.isSubmitting) {
                    Task { @MainActor in
                        await model.sendPasswordReset(email: email)
                    }
                } label: {
                    Text(AuthStrings.resetSubmit)
                }
                .accessibilityIdentifier("auth.submit")

                AuthFeedbackView(state: model.state) {
                    Task { @MainActor in
                        await model.sendPasswordReset(email: email)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.xLarge)
            .padding(.vertical, AppSpacing.section)
        }
        .background(DuskFormBackdrop())
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("screen.auth.password-reset")
        .accessibilityLabel(Text(AuthStrings.passwordResetTitle))
    }
}
