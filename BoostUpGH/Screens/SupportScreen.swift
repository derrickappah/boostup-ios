import SwiftUI
import BoostUpCore

public struct SupportScreen: View {
    @Bindable var viewModel: BoostUpViewModel

    @State private var tab: Int = 0 // 0 = Live Chat, 1 = FAQs
    @State private var chatInput: String = ""

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Support Tab", selection: $tab) {
                    Text("Live Chat").tag(0)
                    Text("FAQs").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if tab == 0 {
                    chatSection
                } else {
                    faqSection
                }
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Support")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if let waUrl = URL(string: "https://wa.me/233\(viewModel.paymentConfig.whatsappNumber.dropFirst())") {
                    ToolbarItem(placement: .topBarTrailing) {
                        Link(destination: waUrl) {
                            Label("WhatsApp", systemImage: "message.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Web.green700)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Web.green100))
                        }
                    }
                }
            }
        }
    }

    private var chatSection: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 10) {
                    if viewModel.messages.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(Web.indigo600.opacity(0.6))
                            Text("BoostUp Support")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Send a message and our team will reply right here.")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    } else {
                        ForEach(viewModel.messages) { msg in
                            let isMe = msg.senderRole.lowercased() == "user"
                            HStack {
                                if isMe { Spacer(minLength: 48) }
                                Text(msg.content)
                                    .font(.system(size: 15))
                                    .foregroundStyle(isMe ? .white : .primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                                            .fill(isMe ? Web.indigo600 : Color(.secondarySystemGroupedBackground))
                                    )
                                if !isMe { Spacer(minLength: 48) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 110)
            }

            // iMessage-style Pill Composer
            HStack(spacing: 8) {
                TextField("Message support...", text: $chatInput)
                    .font(.system(size: 15))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        Capsule().fill(Color(.secondarySystemGroupedBackground))
                    )

                Button {
                    let text = chatInput
                    chatInput = ""
                    Task { _ = await viewModel.sendChatMessage(text) }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Web.indigo600))
                }
                .disabled(chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSendingMessage)
                .opacity(chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.4 : 1.0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 90)
            .background(.ultraThinMaterial)
        }
    }

    private var faqSection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if viewModel.faqs.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "questionmark.circle")
                            .font(.system(size: 28))
                            .foregroundStyle(.secondary)
                        Text("No FAQs Available")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.faqs.enumerated()), id: \.element.id) { idx, faq in
                            DisclosureGroup {
                                Text(faq.answer)
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } label: {
                                Text(faq.question)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                            }
                            .tint(Web.indigo600)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)

                            if idx < viewModel.faqs.count - 1 {
                                Divider().padding(.leading, 16)
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 110)
        }
        .refreshable {
            await viewModel.refreshSupport()
        }
    }
}
