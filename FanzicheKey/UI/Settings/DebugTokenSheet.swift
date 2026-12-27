import SwiftUI

/// 调试期免登录：查看当前 Token / 手工导入 Token
///
/// 复用的完整 Token 会出现在 PC 端 `D:\apkwork\iphone_log.txt` 的
/// 【TOKEN-SAVE】/【TOKEN-RESTORE】 行里，直接复制到下面即可跳过短信验证。
struct DebugTokenSheet: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var phone = ""
    @State private var tspToken = ""
    @State private var vin = ""
    @State private var capiToken = ""
    @State private var copied: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    currentCard
                    importCard
                    tipCard
                }
                .padding(16)
            }
            .background(
                LinearGradient(colors: [Light.bgTop, Light.bgBottom],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationTitle("调试 Token")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear(perform: fillCurrent)
        }
    }

    // MARK: 当前会话

    private var currentCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "key.horizontal", title: "当前会话")
                tokenRow("手机号", session.userPhone)
                tokenRow("车架号", session.currentVin ?? "-")
                tokenRow("TSP Token", session.debugTspToken)
                tokenRow("CAPI Token", session.debugCapiToken)
                if let copied {
                    Text(copied)
                        .font(.system(size: 11))
                        .foregroundColor(Light.green)
                }
            }
        }
    }

    private func tokenRow(_ key: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(key)
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
                Spacer()
                Button("复制") {
                    UIPasteboard.general.string = value
                    copied = "已复制 \(key)"
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Light.blue)
            }
            Text(value.isEmpty ? "-" : value)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(Light.title)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Light.softFill))
        }
    }

    // MARK: 导入

    private var importCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "square.and.arrow.down", title: "导入已有 Token")
                field("手机号", text: $phone, keyboard: .numberPad)
                field("车架号 VIN（17 位）", text: $vin, keyboard: .asciiCapable)
                field("TSP Token", text: $tspToken, keyboard: .asciiCapable)
                field("CAPI Token（可留空）", text: $capiToken, keyboard: .asciiCapable)

                Button {
                    session.importDebugToken(phone: phone,
                                             tspToken: tspToken,
                                             vin: vin.uppercased())
                    dismiss()
                } label: {
                    Text("导入并验证")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Light.dark))
                }
                .buttonStyle(.plain)
                .disabled(phone.isEmpty || tspToken.isEmpty || vin.count < 10)
                .opacity(phone.isEmpty || tspToken.isEmpty || vin.count < 10 ? 0.5 : 1)
            }
        }
    }

    private func field(_ title: String, text: Binding<String>,
                       keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(Light.caption)
            TextField("", text: text)
                .font(.system(size: 13, design: .monospaced))
                .keyboardType(keyboard)
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Light.softFill))
        }
    }

    private var tipCard: some View {
        CardBox(fill: Light.softFill) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Token 从哪来")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Light.title)
                Text("1. 手机与电脑连同一 WiFi，电脑运行 D:\\apkwork\\log_server.ps1\n2. App 内短信登录一次，日志里会出现【TOKEN-SAVE】三行\n3. 复制 tsp 那行到上面，之后重装 App 也不用再登录\n4. Token 过期后日志会出现 token 校验失败，重复一次步骤 2")
                    .font(.system(size: 11))
                    .foregroundColor(Light.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func fillCurrent() {
        phone = session.userPhone
        vin = session.currentVin ?? ""
        if let saved = session.rawSession {
            tspToken = saved.tspToken
            capiToken = saved.capiToken
        }
    }
}
