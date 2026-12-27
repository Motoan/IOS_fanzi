// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\BleThresholdConfig.java
//       ...\LicenseStatus.java  ...\LicenseReportRequest.java  ...\DiagLogRequest.java
//       ...\ClaimBonusRequest.java  ...\FeedbackRequest.java
import Foundation

/// BLE 距离阈值配置
struct BleThresholdConfig: Codable {
    var consecutiveSamples: Int?
    var defaultCloseDbm: Int?
    var defaultWalkAwayBaseDbm: Int?
    var levelOffsets: [Int]?
    var overrideCloseThresholdDbm: Int?
    var overrideDriverRssi: Int?
    var overrideLockThresholdDbm: Int?
    var overrideRearRssi: Int?
    var overrideWalkAwayRssi: Int?
}

/// 授权/付费墙状态（服务端下发）
struct LicenseStatus: Codable {
    var ok: Bool?
    var serverTime: Int64?
    var vin: String?
    var allowed: Bool?
    var status: String?
    var expiresAt: Int64?
    var daysRemaining: Int?
    var showPaywall: Bool?
    var paywallBlocking: Bool?
    var paywallStage: String?
    var graceDeadlineAt: Int64?
    var graceRemainingMs: Int64?
    var bonus5dClaimed: Bool?
    var bonus3dClaimed: Bool?
    var canClaimBonus5d: Bool?
    var canClaimBonus3d: Bool?
    var isPaid: Bool?
    var fuseBle: Bool?
    var fuseRemote: Bool?
    var bleOfflineMaxDays: Int?
    var authorWechat: String?
    var noticeId: String?
    var noticeTitle: String?
    var noticeContent: String?
    var paywallTitle: String?
    var paywallMessage: String?
    var paywallAmount: String?
    var paywallContact: String?
    var paywallQrUrl: String?
    var groupQrUrl: String?
    var groupInviteId: String?
    var unreadAuthorReplyCount: Int?
    var latestAuthorReplyId: Int64?
    var latestAuthorReplyText: String?
    var latestAuthorReplyAt: Int64?
    var vehicleNickname: String?
    var bleThresholdConfig: BleThresholdConfig?
}

/// 授权上报
struct LicenseReportRequest: Codable {
    var phone: String
    var vin: String?
    var vehicleName: String?
    var deviceId: String?
    var deviceModel: String?
    var androidVersion: String?
    var appVersion: String?
    var bleKeySynced: Bool?
    var bleBonded: Bool?
    var bleAuthenticated: Bool?
    var companionAssociated: Bool?
    var batteryOptIgnored: Bool?
    var bleLastStatus: String?
    var modelId: String?
    var paintColor: String?
    var paintColorCode: String?
    var customNickname: String?
    var bleCalibrated: Bool?
    var bleDriverRssi: Int?
    var bleRearRssi: Int?
    var bleWalkAwayRssi: Int?
    var bleUnlockLevel: Int?
    var bleLockLevel: Int?
    var bleCloseThresholdDbm: Int?
    var bleLockThresholdDbm: Int?
    var bleLastRssi: Int?
    var blePersonalizedBits: String?
    /// 源端 @Transient，不参与 JSON
    var event: String?

    enum CodingKeys: String, CodingKey {
        case phone
        case vin
        case vehicleName
        case deviceId
        case deviceModel
        case androidVersion
        case appVersion
        case bleKeySynced
        case bleBonded
        case bleAuthenticated
        case companionAssociated
        case batteryOptIgnored
        case bleLastStatus
        case modelId
        case paintColor
        case paintColorCode
        case customNickname
        case bleCalibrated
        case bleDriverRssi
        case bleRearRssi
        case bleWalkAwayRssi
        case bleUnlockLevel
        case bleLockLevel
        case bleCloseThresholdDbm
        case bleLockThresholdDbm
        case bleLastRssi
        case blePersonalizedBits
    }
}

/// 诊断日志上报
struct DiagLogRequest: Codable {
    var phone: String
    var vin: String?
    var deviceId: String?
    var deviceModel: String?
    var androidVersion: String?
    var appVersion: String?
    var trigger: String?
    var bleKeySynced: Bool?
    var bleBonded: Bool?
    var bleAuthenticated: Bool?
    var companionAssociated: Bool?
    var batteryOptIgnored: Bool?
    var statusSummary: String?
    var logText: String?
    var privilegeCodes: [String]?
    var modelId: String?
    var paintColor: String?
    var paintColorCode: String?
    var customNickname: String?
}

struct ClaimBonusRequest: Codable {
    var phone: String
    var vin: String
    var tier: String?
}

struct FeedbackRequest: Codable {
    var phone: String?
    var vin: String?
    var deviceId: String?
    var deviceModel: String?
    var androidVersion: String?
    var appVersion: String?
    var message: String
}
