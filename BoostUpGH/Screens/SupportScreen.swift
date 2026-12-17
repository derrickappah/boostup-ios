import SwiftUI
import BoostUpCore

public struct SupportScreen: View {
    @Bindable var viewModel: BoostUpViewModel

    @State private var tab: Int = 0 // 0 = Live Chat, 1 = Tickets, 2 = FAQs
    @State private var chatInput: String = ""
    @State private var ticketCategory: String = "order"
    @State private var ticketOrderId: String = ""
    @State private var ticketMessage: String = ""

    public var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Support")
                    .font(WebFont.xlBold)
                    .foregroundStyle(Web.gray900)
                Spacer()
                if let waUrl = URL(string: "https://wa.me/233\(viewModel.paymentConfig.whatsappNumber.dropFirst())") {
                    Link("WhatsApp", destination: waUrl)
                        .font(WebFont.smMedium)
                        .foregroundStyle(Web.green600)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            WebSegmentToggle(options: ["Live Chat", "Tickets", "FAQs"], selection: $tab)
                .padding(.horizontal, 16)

            if tab == 0 {
                chatSection
            } else if tab == 1 {
                ticketsSection
            } else {
                faqSection
            }
        }
        .background(Web.gray50)
    }

    private var chatSection: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 10) {
                    if viewModel.messages.isEmpty {
                        WebEmptyState(icon: "bubble.left.and.bubble.right", title: "Start a conversation", subtitle: "Message BoostUp GH support directly.")
                    } else {
                        ForEach(viewModel.messages) { msg in
                            let isMe = msg.senderRole.lowercased() == "user"
                            HStack {
                                if isMe { Spacer(minLength: 40) }
                                Text(msg.content)
                                    .font(WebFont.sm)
                                    .foregroundStyle(isMe ? .white : Web.gray900)
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: Web.radius).fill(isMe ? Web.indigo600 : Web.gray100))
                                if !isMe { Spacer(minLength: 40) }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Web.white)
            .overlay(alignment: .top) { Rectangle().fill(Web.gray200).frame(height: 1) }

            HStack(spacing: 8) {
                WebTextField("Type a message...", text: $chatInput)
                Button {
                    let text = chatInput
                    chatInput = ""
                    Task { _ = await viewModel.sendChatMessage(text) }
                } label: {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo600))
                }
                .disabled(chatInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSendingMessage)
            }
            .padding(12)
            .background(Web.white)
            .overlay(alignment: .top) { Rectangle().fill(Web.gray200).frame(height: 1) }
        }
    }

    private var ticketsSection: some View {
        ScrollView {
            VStack(spacing: 16) {
                WebCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Create Support Ticket")
                            .font(WebFont.lgSemibold)
                            .foregroundStyle(Web.gray900)

                        Picker("Category", selection: $ticketCategory) {
                            Text("Order Issue").tag("order")
                            Text("Payment / Deposit").tag("payment")
                            Text("Refill").tag("refill")
                            Text("General").tag("general")
                        }
                        .pickerStyle(.menu)

                        WebTextField("Order ID (optional)", text: $ticketOrderId)
                        WebTextArea(text: $ticketMessage, placeholder: "Describe your issue...", minHeight: 90)

                        Button("Submit Ticket") {
                            Task {
                                let ok = await viewModel.createTicket(
                                    category: ticketCategory,
                                    subcategory: ticketCategory,
                                    orderId: ticketOrderId.isEmpty ? nil : ticketOrderId,
                                    message: ticketMessage
                                )
                                if ok {
                                    ticketOrderId = ""
                                    ticketMessage = ""
                                }
                            }
                        }
                        .buttonStyle(WebPrimaryButtonStyle())
                    }
                }

                WebCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("My Tickets")
                            .font(WebFont.lgSemibold)
                            .foregroundStyle(Web.gray900)

                        if viewModel.tickets.isEmpty {
                            WebEmptyState(icon: "ticket", title: "No tickets yet")
                        } else {
                            ForEach(viewModel.tickets) { ticket in
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(ticket.category.capitalized)
                                            .font(WebFont.smMedium)
                                            .foregroundStyle(Web.gray900)
                                        if let orderId = ticket.orderId, !orderId.isEmpty {
                                            WebIdChip(orderId)
                                        }
                                    }
                                    Spacer()
                                    WebStatusChip(ticket.status)
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
                                .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private var faqSection: some View {
        ScrollView {
            VStack(spacing: 10) {
                if viewModel.faqs.isEmpty {
                    WebCard(padding: 18) {
                        WebEmptyState(icon: "questionmark.circle", title: "No FAQs loaded")
                    }
                } else {
                    ForEach(viewModel.faqs) { faq in
                        WebCard(padding: 14) {
                            DisclosureGroup(faq.question) {
                                Text(faq.answer)
                                    .font(WebFont.sm)
                                    .foregroundStyle(Web.gray600)
                                    .padding(.top, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .font(WebFont.smSemibold)
                            .foregroundStyle(Web.gray900)
                            .tint(Web.indigo600)
                        }
                    }
                }
            }
            .padding(16)
        }
    }
}
