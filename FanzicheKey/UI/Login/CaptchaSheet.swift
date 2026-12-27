import SwiftUI
import WebKit

/// 网易易盾滑块（v2）。
///
/// 与 Android 端同一方案：WebView 里加载 `load.min.js` + `initNECaptcha`，
/// 验证通过后把 `validate` 回调给 Swift，用于 `graphicVerificationV2` 发码。
/// Android 侧的 JS 桥叫 `AndroidCaptcha`，这里换成 `window.webkit.messageHandlers`。
struct CaptchaSheet: View {
    let captchaId: String
    var onVerified: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var errorText: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("安全验证")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.7))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.10)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 10)

            ZStack {
                Color(hex: 0x141B29)
                CaptchaWebView(captchaId: captchaId) { validate in
                    onVerified(validate)
                    dismiss()
                } onMessage: { text in
                    errorText = text
                }
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: 0xFCA5A5))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(hex: 0x141B29).ignoresSafeArea())
    }
}

/// WKWebView 包装：内联易盾验证页 + JS 桥
///
/// `trigger` 每变一次就重新加载一次页面（易盾实例是一次性的），
/// 供登录页那个“隐身”实例反复发起静默校验。
struct CaptchaWebView: UIViewRepresentable {
    let captchaId: String
    var trigger: Int = 0
    var onVerified: (String) -> Void
    var onMessage: (String) -> Void
    var onChallenge: (() -> Void)? = nil

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "AndroidCaptcha")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.loadHTMLString(Self.html(captchaId: captchaId),
                               baseURL: URL(string: "https://capi.risingauto.com/"))
        context.coordinator.lastTrigger = trigger
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        guard context.coordinator.lastTrigger != trigger else { return }
        context.coordinator.lastTrigger = trigger
        uiView.loadHTMLString(Self.html(captchaId: captchaId),
                              baseURL: URL(string: "https://capi.risingauto.com/"))
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController
            .removeScriptMessageHandler(forName: "AndroidCaptcha")
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        private let parent: CaptchaWebView
        var lastTrigger = -1

        init(_ parent: CaptchaWebView) {
            self.parent = parent
        }

        func userContentController(_ controller: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String else { return }
            let value = body["value"] as? String ?? ""
            switch type {
            case "verified":
                RLog("易盾滑块通过 validate=\(value.prefix(24))…")
                parent.onVerified(value)
            case "error":
                RLog("易盾滑块错误: \(value)")
                parent.onMessage(value)
            case "ready":
                RLog("易盾滑块已就绪")
            case "challenge":
                RLog("易盾需要人工拖动")
                parent.onChallenge?()
            default:
                break
            }
        }
    }

    /// 与 Android 端 AbstractC1346rn 里的 HTML 模板保持一致（captchaId 用同一常量）
    private static func html(captchaId: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8" />
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
          <style>
            html, body {
              margin: 0; padding: 0; width: 100%; height: 100%;
              background: #141B29; color: #E2E8F0; font-family: sans-serif;
              display: flex; flex-direction: column; align-items: center; justify-content: center;
            }
            #verifyBtn {
              background: #38BDF8; color: #0B1120; border: none; border-radius: 12px;
              padding: 12px 28px; font-size: 15px; font-weight: 600;
            }
            #captcha { width: 100%; }
          </style>
          <script src="https://cstaticdun.126.net/load.min.js"></script>
        </head>
        <body>
          <div id="captcha"></div>
          <button id="verifyBtn" style="display:none;">点击开始验证</button>
          <script>
            function post(type, value) {
              try {
                window.webkit.messageHandlers.AndroidCaptcha.postMessage({ type: type, value: value || '' });
              } catch (e) {}
            }
            var captchaIns = null;
            var challengeNotified = false;
            function checkChallengeVisible() {
              if (challengeNotified) return;
              var el = document.querySelector('.yidun_modal, .yidun_popup--show, .yidun_panel');
              if (el) {
                var style = window.getComputedStyle(el);
                if (style.display !== 'none' && style.visibility !== 'hidden' && el.offsetHeight > 40) {
                  challengeNotified = true;
                  post('challenge');
                }
              }
            }
            function startCaptcha() {
              if (typeof initNECaptcha !== 'function') {
                post('error', '验证脚本未加载，请检查网络');
                return;
              }
              setInterval(checkChallengeVisible, 180);
              initNECaptcha({
                captchaId: '\(captchaId)',
                element: '#captcha',
                mode: 'bind',
                width: '300px',
                protocol: 'https',
                onReady: function(instance) { post('ready'); },
                onVerify: function(err, data) {
                  if (err) { challengeNotified = true; post('challenge'); return; }
                  if (data && data.validate) { post('verified', data.validate); }
                }
              }, function(instance) {
                captchaIns = instance;
                var btn = document.getElementById('verifyBtn');
                btn.style.display = 'inline-block';
                btn.onclick = function() { if (captchaIns) captchaIns.verify(); };
                instance.verify();
              }, function(err) {
                var detail = err ? (err.code ? ('code=' + err.code + ' ' + (err.message || '')) : JSON.stringify(err)) : '未知错误';
                post('error', '初始化失败: ' + detail);
              });
            }
            window.onload = startCaptcha;
          </script>
        </body>
        </html>
        """
    }
}
