import SwiftUI
import BoostUpCore

public struct AuthScreen: View {
    @Bindable var viewModel: BoostUpViewModel

    @State private var authMode: Int = 0 // 0 = Login, 1 = Sign Up
    @State private var identifier: String = "" // Email or 10-digit WhatsApp phone on Login
    @State private var fullName: String = ""
    @State private var phone: String = ""
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var showServerSheet: Bool = false
    @State private var serverUrlInput: String = ""

    public var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Spacer()
                    Button {
                        serverUrlInput = viewModel.session.baseUrl
                        showServerSheet = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 16))
                            .foregroundStyle(Web.gray500)
                            .padding(8)
                    }
                }

                // Centered Logo + Tagline (mirrors AuthPage.jsx)
                VStack(spacing: 6) {
                    BoostUpLogo(height: 38)
                    Text("Grow your social media presence")
                        .font(WebFont.sm)
                        .foregroundStyle(Web.gray600)

                    HStack(spacing: 4) {
                        HStack(spacing: 1) {
                            ForEach(0..<5, id: \.self) { _ in
                                Image(systemName: "star.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Web.green600)
                            }
                        }
                        Text("Trusted by ")
                            .font(WebFont.xs)
                            .foregroundStyle(Web.gray600)
                        + Text("174K+")
                            .font(WebFont.xsMedium)
                            .foregroundStyle(Web.gray800)
                        + Text(" users")
                            .font(WebFont.xs)
                            .foregroundStyle(Web.gray600)
                    }
                    .padding(.top, 2)
                }

                if let err = viewModel.bootstrapError {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Connection Issue", systemImage: "exclamationmark.triangle.fill")
                            .font(WebFont.smSemibold)
                            .foregroundStyle(Web.red700)
                        Text(err)
                            .font(WebFont.xs)
                            .foregroundStyle(Web.red600)
                        Button("Retry Connection") {
                            Task { await viewModel.bootstrap() }
                        }
                        .font(WebFont.xsMedium)
                        .foregroundStyle(Web.indigo600)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.red50))
                    .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.red200, lineWidth: 1))
                }

                // White Auth Card
                VStack(alignment: .leading, spacing: 18) {
                    WebSegmentToggle(options: ["Login", "Sign Up"], selection: $authMode)

                    if authMode == 0 {
                        VStack(alignment: .leading, spacing: 6) {
                            WebLabel("Email or Phone Number")
                            WebTextField("you@example.com or 0501234567", text: $identifier, keyboard: .emailAddress)
                            Text("Log in with your email or 10-digit WhatsApp number.")
                                .font(WebFont.xs)
                                .foregroundStyle(Web.gray500)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            WebLabel("Full Name")
                            WebTextField("Your full name", text: $fullName)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            WebLabel("WhatsApp Phone Number")
                            WebTextField("0501234567", text: $phone, keyboard: .phonePad)
                            Text("Compulsory. Must be exactly 10 digits.")
                                .font(WebFont.xs)
                                .foregroundStyle(Web.gray500)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            WebLabel("Email")
                            WebTextField("you@example.com", text: $email, keyboard: .emailAddress)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        WebLabel("Password")
                        WebTextField("Enter your password", text: $password, isSecure: true)
                    }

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
                        if viewModel.isAuthBusy {
                            ProgressView().tint(.white)
                        } else {
                            Text(authMode == 0 ? "Sign In" : "Create Account")
                        }
                    }
                    .buttonStyle(WebPrimaryButtonStyle())
                    .disabled(viewModel.isAuthBusy)
                }
                .padding(24)
                .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.white))
                .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(Web.gray50.ignoresSafeArea())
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
