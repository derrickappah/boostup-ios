import SwiftUI
import AuthenticationServices
import BoostUpCore

public struct AuthScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    @Environment(\.webAuthenticationSession) private var webAuthSession

    @State private var authMode: Int = 0 // 0 = Sign In, 1 = Sign Up
    @State private var identifier: String = ""
    @State private var fullName: String = ""
    @State private var phone: String = ""
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var showPassword: Bool = false
    @State private var showServerSheet: Bool = false
    @State private var serverUrlInput: String = ""

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 26) {
                    // 1. Apple-Style Centered Brand Header
                    VStack(spacing: 10) {
                        BoostUpLogo(height: 40)
                            .padding(.top, 12)

                        Text(authMode == 0 ? "Welcome Back" : "Create Account")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.primary)

                        Text("Grow your social media presence in Ghana")
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    if let err = viewModel.bootstrapError {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Web.red600)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(err)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.primary)
                                Button("Retry Connection") {
                                    Task { await viewModel.bootstrap() }
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Web.indigo600)
                            }
                            Spacer()
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                    }

                    // 2. Native iOS Segmented Picker
                    Picker("Auth Mode", selection: $authMode) {
                        Text("Sign In").tag(0)
                        Text("Sign Up").tag(1)
                    }
                    .pickerStyle(.segmented)

                    // 3. Inset-Grouped Apple Form
                    VStack(spacing: 0) {
                        if authMode == 0 {
                            formRow(icon: "person.fill") {
                                TextField("Email or 10-digit Phone", text: $identifier)
                                    .keyboardType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }
                            Divider().padding(.leading, 48)
                        } else {
                            formRow(icon: "person.fill") {
                                TextField("Full Name", text: $fullName)
                                    .textInputAutocapitalization(.words)
                            }
                            Divider().padding(.leading, 48)

                            formRow(icon: "phone.fill") {
                                TextField("WhatsApp Phone (0501234567)", text: $phone)
                                    .keyboardType(.phonePad)
                            }
                            Divider().padding(.leading, 48)

                            formRow(icon: "envelope.fill") {
                                TextField("Email Address", text: $email)
                                    .keyboardType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }
                            Divider().padding(.leading, 48)
                        }

                        formRow(icon: "lock.fill") {
                            Group {
                                if showPassword {
                                    TextField("Password", text: $password)
                                } else {
                                    SecureField("Password", text: $password)
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                            Button {
                                showPassword.toggle()
                            } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .font(.system(size: 15))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )

                    // 4. Primary Capsule Action + Continue with Google
                    VStack(spacing: 14) {
                        Button {
                            Task {
                                if authMode == 0 {
                                    let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines)
                                    if trimmed.contains("@") {
                                        await viewModel.signInWithEmail(email: trimmed, password: password)
                                    } else {
                                        await viewModel.signInWithPhone(phone: trimmed, password: password)
                                    }
                                } else {
                                    await viewModel.register(fullName: fullName, email: email, phone: phone, password: password)
                                }
                            }
                        } label: {
                            HStack {
                                if viewModel.isAuthBusy {
                                    ProgressView().tint(.white)
                                } else {
                                    Text(authMode == 0 ? "Sign In" : "Create Account")
                                        .font(.system(size: 17, weight: .semibold))
                                }
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(Capsule().fill(Color(hex: 0x161618)))
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .disabled(viewModel.isAuthBusy)

                        // Divider
                        HStack(spacing: 12) {
                            Rectangle().fill(Color(.separator)).frame(height: 0.5)
                            Text("or")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                            Rectangle().fill(Color(.separator)).frame(height: 0.5)
                        }
                        .padding(.vertical, 2)

                        // Continue with Google Capsule Button
                        Button {
                            Task { await startGoogleSignIn() }
                        } label: {
                            HStack(spacing: 10) {
                                GoogleGMark()
                                    .frame(width: 18, height: 18)
                                Text("Continue with Google")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(
                                Capsule().fill(Color(.secondarySystemGroupedBackground))
                            )
                            .overlay(
                                Capsule().stroke(Color(.separator).opacity(0.6), lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .disabled(viewModel.isAuthBusy)
                    }

                    // Subtle Trust Footer
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Web.green600)
                        Text("Trusted by 174K+ creators across Ghana")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        serverUrlInput = viewModel.session.baseUrl
                        showServerSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .sheet(isPresented: $showServerSheet) {
                NavigationStack {
                    Form {
                        Section("Backend Server URL") {
                            TextField("https://boostupgh.com", text: $serverUrlInput)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    }
                    .navigationTitle("Server Settings")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showServerSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                Task {
                                    await viewModel.updateServerUrl(serverUrlInput)
                                    showServerSheet = false
                                }
                            }
                        }
                    }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func formRow<Content: View>(icon: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .frame(width: 22)
            content()
                .font(.system(size: 16))
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
    }

    private func startGoogleSignIn() async {
        guard let authUrl = await viewModel.prepareGoogleOAuthUrl() else { return }
        do {
            let callbackUrl = try await webAuthSession.authenticate(
                using: authUrl,
                callbackURLScheme: "boostupgh",
                preferredBrowserSession: .shared
            )
            await viewModel.handleOAuthCallback(url: callbackUrl)
        } catch {
            let nsErr = error as NSError
            if nsErr.code != ASWebAuthenticationSessionError.canceledLogin.rawValue {
                viewModel.showToast("Google sign-in failed: \(error.localizedDescription)")
            }
        }
    }
}

private struct GoogleGMark: View {
    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height) / 24.0
            let tx = (size.width - 24 * s) / 2
            let ty = (size.height - 24 * s) / 2

            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: tx + x * s, y: ty + y * s)
            }

            // Blue (right bar + lower right arc)
            var blue = Path()
            blue.move(to: p(23.745, 12.27))
            blue.addCurve(to: p(23.545, 9.818), control1: p(23.745, 11.40), control2: p(23.667, 10.56))
            blue.addLine(to: p(12.24, 9.818))
            blue.addLine(to: p(12.24, 14.455))
            blue.addLine(to: p(18.70, 14.455))
            blue.addCurve(to: p(16.17, 17.56), control1: p(18.42, 15.95), control2: p(17.57, 17.22))
            blue.addLine(to: p(16.17, 20.57))
            blue.addLine(to: p(20.05, 20.57))
            blue.addCurve(to: p(23.745, 12.27), control1: p(22.32, 18.48), control2: p(23.745, 15.65))
            blue.closeSubpath()
            context.fill(blue, with: .color(Color(hex: 0x4285F4)))

            // Green (bottom arc)
            var green = Path()
            green.move(to: p(12.24, 24.0))
            green.addCurve(to: p(20.05, 20.57), control1: p(15.48, 24.0), control2: p(18.20, 22.92))
            green.addLine(to: p(16.17, 17.56))
            green.addCurve(to: p(12.24, 18.93), control1: p(15.10, 18.28), control2: p(13.78, 18.93))
            green.addCurve(to: p(5.65, 14.29), control1: p(9.21, 18.93), control2: p(6.64, 16.89))
            green.addLine(to: p(1.66, 14.29))
            green.addLine(to: p(1.66, 17.39))
            green.addCurve(to: p(12.24, 24.0), control1: p(3.64, 21.32), control2: p(7.63, 24.0))
            green.closeSubpath()
            context.fill(green, with: .color(Color(hex: 0x34A853)))

            // Yellow (left arc)
            var yellow = Path()
            yellow.move(to: p(5.65, 14.29))
            yellow.addCurve(to: p(5.30, 12.0), control1: p(5.41, 13.57), control2: p(5.30, 12.80))
            yellow.addCurve(to: p(5.65, 9.71), control1: p(5.30, 11.20), control2: p(5.41, 10.43))
            yellow.addLine(to: p(5.65, 6.61))
            yellow.addLine(to: p(1.66, 6.61))
            yellow.addCurve(to: p(0.24, 12.0), control1: p(0.75, 8.23), control2: p(0.24, 10.06))
            yellow.addCurve(to: p(1.66, 17.39), control1: p(0.24, 13.94), control2: p(0.75, 15.77))
            yellow.addLine(to: p(5.65, 14.29))
            yellow.closeSubpath()
            context.fill(yellow, with: .color(Color(hex: 0xFBBC05)))

            // Red (top arc)
            var red = Path()
            red.move(to: p(12.24, 5.07))
            red.addCurve(to: p(16.82, 6.86), control1: p(14.00, 5.07), control2: p(15.58, 5.68))
            red.addLine(to: p(20.14, 3.54))
            red.addCurve(to: p(12.24, 0.0), control1: p(18.19, 1.35), control2: p(15.48, 0.0))
            red.addCurve(to: p(1.66, 6.61), control1: p(7.63, 0.0), control2: p(3.64, 2.68))
            red.addLine(to: p(5.65, 9.71))
            red.addCurve(to: p(12.24, 5.07), control1: p(6.64, 7.11), control2: p(9.21, 5.07))
            red.closeSubpath()
            context.fill(red, with: .color(Color(hex: 0xEA4335)))
        }
    }
}
