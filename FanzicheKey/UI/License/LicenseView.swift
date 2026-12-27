import SwiftUI
import UIKit

/// 授权与付费（安卓「钥匙与服务 / 使用授权提醒 / 领取过渡期 / 付款核对」）
/// 接口：POST /api/v1/report（状态）、/api/v1/claim-bonus（领取 5 天 / 3 天）
struct LicenseView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var status: LicenseStatus?
    @State private var loading = false
    @State private var hint: String?
    @State private var showQr = false

    var body: some View {
        LightScreen(title: "授权与付费",
                    trailingSymbol: "arrow.clockwise",
                    subtitle: "绑定车架号，每车权益独立",
                    onTrailingTap: { Task { await refresh() } },
                    onBack: { dismiss() }) {

            statusCard
            bonusCard
            payCard
            if let hint {
                CardBox(fill: Light.softFill) {
                    Text(hint).font(.system(size: 12)).foregroundColor(Light.body)
                }
            }
            if showQr { qrCard }
        }
        .task { await refresh() }
    }

    private var statusCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "checkmark.seal", title: "授权状态")
                if loading && status == nil {
                    HStack { ProgressView(); Text("检查授权中…").font(.system(size: 13)) }
                } else if let status {
                    KVRow(key: "付费状态", value: paidText(status), showDivider: true)
                    KVRow(key: "有效期", value: expiryText(status), showDivider: true)
                    KVRow(key: "剩余天数", value: status.daysRemaining.map { "\($0) 天" } ?? "-", showDivider: true)
                    KVRow(key: "远程控车", value: (status.fuseRemote == true) ? "已熔断" : "可用", showDivider: true)
                    KVRow(key: "蓝牙钥匙", value: (status.fuseBle == true) ? "已熔断" : "可用")
                    if let notice = status.noticeContent, !notice.isEmpty {
                        Text(notice)
                            .font(.system(size: 12))
                            .foregroundColor(Light.warn)
                            .padding(.top, 6)
                    }
                } else {
                    Text("尚未取到授权状态（需联网）")
                        .font(.system(size: 13))
                        .foregroundColor(Light.caption)
                }
            }
        }
    }

    private var bonusCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "gift", title: "过渡期领取")
                Text("作者核对付款备注后开通正式授权。核对期间可先领取 5 天免打扰使用期限（绑定车架号，每车仅限 1 次）。")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
                HStack(spacing: 10) {
                    Button {
                        Task { await claim("5d") }
                    } label: {
                        Text(status?.bonus5dClaimed == true ? "已领取 5 天" : "领取 5 天")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Light.title)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Light.softFill))
                    }
                    .buttonStyle(.plain)
                    .disabled(status?.bonus5dClaimed == true)

                    Button {
                        Task { await claim("3d") }
                    } label: {
                        Text(status?.bonus3dClaimed == true ? "已延长 3 天" : "再延长 3 天")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Light.title)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Light.softFill))
                    }
                    .buttonStyle(.plain)
                    .disabled(status?.bonus3dClaimed == true)
                }
            }
        }
    }

    private var payCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "qrcode", title: "付款与核对")
                if let amount = status?.paywallAmount {
                    KVRow(key: "金额", value: amount, showDivider: true)
                }
                if let contact = status?.authorWechat ?? status?.paywallContact {
                    KVRow(key: "作者微信", value: contact, showDivider: true)
                }
                Text("付款备注务必填写登录手机号：\(session.userPhone.isEmpty ? "（未登录）" : session.userPhone)")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
                DarkActionButton(title: "我已付款完成", symbol: "checkmark.circle") {
                    showQr = true
                    hint = "已提交付款 · 等待核对"
                }
                SoftActionButton(title: "查看进群二维码") { showQr = true }
            }
        }
    }

    private var qrCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "person.3", title: "凡凡车控车友群")
                if UIImage(named: "qr_group_chat") != nil {
                    Image("qr_group_chat")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    Text("二维码资源缺失").font(.system(size: 12)).foregroundColor(Light.caption)
                }
            }
        }
    }

    // MARK: 数据

    private func refresh() async {
        guard let vin = session.currentVin else {
            hint = "尚未选择车辆 VIN，请先返回首页加载车辆"
            return
        }
        loading = true
        defer { loading = false }
        let body = LicenseReportRequest(phone: session.userPhone,
                                        vin: vin,
                                        vehicleName: session.currentVehicle?.displayName,
                                        deviceId: APIClient.shared.credentials.deviceId,
                                        deviceModel: "iPhone",
                                        androidVersion: nil,
                                        appVersion: "1.6.2",
                                        bleKeySynced: nil,
                                        bleBonded: nil,
                                        bleAuthenticated: nil,
                                        companionAssociated: nil,
                                        batteryOptIgnored: nil,
                                        bleLastStatus: session.bleState,
                                        modelId: session.currentVehicle?.modelId,
                                        paintColor: nil,
                                        paintColorCode: nil,
                                        customNickname: nil,
                                        bleCalibrated: nil,
                                        bleDriverRssi: nil,
                                        bleRearRssi: nil,
                                        bleWalkAwayRssi: nil,
                                        bleUnlockLevel: nil,
                                        bleLockLevel: nil,
                                        bleCloseThresholdDbm: nil,
                                        bleLockThresholdDbm: nil,
                                        bleLastRssi: nil,
                                        blePersonalizedBits: nil,
                                        event: "app_open")
        do {
            status = try await KeyGateway.shared.report(body)
            hint = nil
        } catch {
            hint = "检查授权失败：\(error.localizedDescription)"
        }
    }

    private func claim(_ tier: String) async {
        guard let vin = session.currentVin else { return }
        do {
            _ = try await KeyGateway.shared.claimBonus(phone: session.userPhone, vin: vin, tier: tier)
            hint = tier == "5d" ? "已成功领取 5 天使用期限" : "已成功延长 3 天使用期限"
            await refresh()
        } catch {
            hint = "领取失败：\(error.localizedDescription)"
        }
    }

    private func paidText(_ status: LicenseStatus) -> String {
        if status.isPaid == true { return status.status ?? "已付费 VIP" }
        if status.allowed == true { return "体验试用中" }
        return "未付费（试用版）"
    }

    private func expiryText(_ status: LicenseStatus) -> String {
        guard let expires = status.expiresAt, expires > 0 else { return "永久有效" }
        let date = Date(timeIntervalSince1970: TimeInterval(expires) / 1000)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return formatter.string(from: date)
    }
}
