import SwiftUI

/// 与作者沟通 + 意见反馈（安卓「一对一沟通 / 意见反馈」）
/// 接口：POST /api/v1/chat/list、/api/v1/feedback
struct FeedbackView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var messages: [ChatMessageItem] = []
    @State private var draft = ""
    @State private var loading = false
    @State private var hint: String?

    var body: some View {
        LightScreen(title: "反馈与沟通",
                    trailingSymbol: "arrow.clockwise",
                    subtitle: "作者回复后会弹窗提醒",
                    onTrailingTap: { Task { await load() } },
                    onBack: { dismiss() }) {

            messagesCard
            composeCard
            if let hint {
                CardBox(fill: Light.softFill) {
                    Text(hint).font(.system(size: 12)).foregroundColor(Light.body)
                }
            }
        }
        .task { await load(markRead: true) }
    }

    private var messagesCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "bubble.left.and.bubble.right", title: "与作者沟通")
                if loading && messages.isEmpty {
                    HStack { ProgressView(); Text("拉取消息…").font(.system(size: 13)) }
                } else if messages.isEmpty {
                    Text("还没有消息。遇到 Bug、使用疑问或建议都可以直接发消息。")
                        .font(.system(size: 13))
                        .foregroundColor(Light.caption)
                } else {
                    ForEach(Array(messages.enumerated()), id: \.offset) { entry in
                        bubble(entry.element)
                    }
                }
            }
        }
    }

    private func bubble(_ item: ChatMessageItem) -> some View {
        let mine = item.sender != "author"
        return HStack {
            if mine { Spacer(minLength: 40) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                Text(item.message ?? "")
                    .font(.system(size: 14))
                    .foregroundColor(mine ? .white : Light.title)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(mine ? Light.dark : Light.softFill)
                    )
                Text(Self.time(item.createdAt))
                    .font(.system(size: 10))
                    .foregroundColor(Light.caption)
            }
            if !mine { Spacer(minLength: 40) }
        }
    }

    private var composeCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                TextField("给作者发消息…", text: $draft, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(2...5)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Light.softFill))
                DarkActionButton(title: "发送",
                                 symbol: "paperplane.fill",
                                 enabled: !draft.trimmingCharacters(in: .whitespaces).isEmpty) {
                    Task { await send() }
                }
            }
        }
    }

    private static func time(_ millis: Int64?) -> String {
        guard let millis, millis > 0 else { return "" }
        let date = Date(timeIntervalSince1970: TimeInterval(millis) / 1000)
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return formatter.string(from: date)
    }

    // MARK: 数据

    private func load(markRead: Bool = true) async {
        guard let vin = session.currentVin else { return }
        loading = true
        defer { loading = false }
        do {
            let response = try await KeyGateway.shared.chatList(phone: session.userPhone,
                                                                vin: vin,
                                                                markRead: markRead)
            messages = response.messages
        } catch {
            hint = "拉取消息失败：\(error.localizedDescription)"
        }
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let vin = session.currentVin else { return }
        let body = FeedbackRequest(phone: session.userPhone,
                                   vin: vin,
                                   deviceId: APIClient.shared.credentials.deviceId,
                                   deviceModel: "iPhone",
                                   androidVersion: nil,
                                   appVersion: "1.6.2",
                                   message: text)
        do {
            _ = try await KeyGateway.shared.feedback(body)
            draft = ""
            hint = "感谢反馈，已收到您的留言"
            await load(markRead: false)
        } catch {
            hint = "发送失败：\(error.localizedDescription)"
        }
    }
}
