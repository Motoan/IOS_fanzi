import SwiftUI

/// 登录页：短信验证码登录（TSP 发码 → CAPI 短信登录 → 车辆列表 → 换 TSP token）
struct LoginView: View {
    @EnvironmentObject private var session: AppSession

    private enum Field { case phone, code }
    @FocusState private var focus: Field?
    @State private var agreed = true

    private var canLogin: Bool {
        session.phone.count == 11
            && session.code.count >= 4
            && agreed
            && !session.isLoggingIn
            && !session.isSendingCode
    }

    var body: some View {
        ZStack {
            Light.background

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    inputCard
                    agreementRow
                    loginButton
                    if let error = session.errorText {
                        Text(error)
                            .font(.system(size: 13))
                            .foregroundColor(Color(hex: 0xC0392B))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }
                    Text("登录即代表该手机号已开通飞凡汽车账号")
                        .font(.system(size: 12))
                        .foregroundColor(Light.caption)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 22)
                .padding(.top, 72)
                .padding(.bottom, 40)
            }
        }
        .onTapGesture { focus = nil }
        .background(hiddenCaptcha)
        .sheet(isPresented: $session.showCaptcha) {
            CaptchaSheet(captchaId: LoginService.neteaseCaptchaId) { validate in
                Task { await session.sendCode(validate: validate) }
            }
        }
    }

    /// 隐身易盾实例：正常风控直接静默通过，只有挑战才弹滑块
    private var hiddenCaptcha: some View {
        CaptchaWebView(captchaId: LoginService.neteaseCaptchaId,
                       trigger: session.captchaTrigger,
                       onVerified: { validate in
                           Task { await session.sendCode(validate: validate) }
                       },
                       onMessage: { message in
                           session.captchaFailed(message)
                       },
                       onChallenge: {
                           session.captchaNeedsInteraction()
                       })
            .frame(width: 300, height: 160)
            .opacity(0.01)
            .allowsHitTesting(false)
    }

    // MARK: 头部

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Light.dark)
                    .frame(width: 64, height: 64)
                Image(systemName: "car.side.fill")
                    .font(.system(size: 27))
                    .foregroundColor(.white)
            }
            Text("凡子车控")
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(Light.title)
            Text("飞凡汽车 · 数字钥匙")
                .font(.system(size: 14))
                .foregroundColor(Light.body)
        }
    }

    // MARK: 输入区

    private var inputCard: some View {
        CardBox(padding: 18) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "iphone")
                        .font(.system(size: 16))
                        .foregroundColor(Light.caption)
                        .frame(width: 22)
                    TextField("请输入手机号", text: $session.phone)
                        .font(.system(size: 16))
                        .keyboardType(.numberPad)
                        .textContentType(.telephoneNumber)
                        .focused($focus, equals: .phone)
                        .foregroundColor(Light.title)
                }
                .frame(height: 50)

                HairLine()

                HStack(spacing: 10) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 16))
                        .foregroundColor(Light.caption)
                        .frame(width: 22)
                    TextField("短信验证码", text: $session.code)
                        .font(.system(size: 16))
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .focused($focus, equals: .code)
                        .foregroundColor(Light.title)

                    Button {
                        session.requestCode()
                    } label: {
                        Text(sendTitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(sendEnabled ? Light.blue : Light.caption)
                            .frame(minWidth: 76)
                            .frame(height: 32)
                            .background(
                                Capsule().fill(sendEnabled ? Light.blue.opacity(0.10) : Light.softFill)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!sendEnabled)
                }
                .frame(height: 50)
            }
        }
    }

    private var sendEnabled: Bool {
        session.phone.count == 11 && session.cooldown == 0 && !session.isSendingCode && !session.isLoggingIn
    }

    private var sendTitle: String {
        if session.isSendingCode { return "发送中" }
        if session.cooldown > 0 { return "\(session.cooldown)s 后重发" }
        return "获取验证码"
    }

    // MARK: 协议

    private var agreementRow: some View {
        Button {
            agreed.toggle()
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: agreed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundColor(agreed ? Light.blue : Light.caption)
                Text("我已阅读并同意《用户协议》和《隐私政策》，未注册手机号将自动创建账号")
                    .font(.system(size: 12))
                    .foregroundColor(Light.body)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: 登录按钮

    private var loginButton: some View {
        Button {
            focus = nil
            Task { await session.loginWithCode() }
        } label: {
            HStack(spacing: 8) {
                if session.isLoggingIn {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                }
                Text(session.isLoggingIn ? "登录中…" : "登录")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(canLogin ? Light.dark : Light.dark.opacity(0.35))
            )
        }
        .buttonStyle(.plain)
        .disabled(!canLogin)
    }
}

#Preview {
    LoginView()
        .environmentObject(AppSession())
}
