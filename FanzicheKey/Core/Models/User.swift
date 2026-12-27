// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\AuthCodeReq.java
//       ...\PasswordLoginRequest.java  ...\SecurityVerifyReq.java  ...\RefreshTokenRequest.java
//       ...\LoginInfo.java  ...\OcrInfoBean.java  ...\CapiGetVCodePayload.java
//       ...\CapiLoginUserData.java  ...\CapiQuickLoginDataPayload.java
//       ...\CapiQuickLoginResult.java  ...\CapiTokenSwapResult.java
//       ...\VehicleInfo.java  ...\VehiclePrivilegeItem.java  ...\VehiclePrivilegeResponse.java
//       ...\VehicleSelection.java  ...\VehicleSelectionSource.java
//       ...\CapiVehicleStatusItem.java  ...\CapiVehicleStatusRequest.java
import Foundation

// MARK: - 登录 / 验证码

/// 短信验证码请求
struct AuthCodeReq: Codable {
    var phone: String
    /// Java 字段名即 bussiness（源端拼写如此），int
    var bussiness: Int?

    enum CodingKeys: String, CodingKey {
        case phone
        case bussiness
    }
}

/// 密码登录
struct PasswordLoginRequest: Codable {
    var phone: String
    var password: String
}

/// 短信登录 / 安全校验
struct SecurityVerifyReq: Codable {
    var phone: String
    var smsCode: String
    var loginPath: Int?
    var policyCodeList: [String]?
    var checked: Bool?
    var tenantUid: String?
    var vin: String?
}

struct RefreshTokenRequest: Codable {
    var refreshToken: String
}

/// 登录返回（同时承载 encryptKey 等密钥协商字段）
struct LoginInfo: Codable {
    var encryptKey: String?
    var keyId: String?
    var keyTime: String?
    var accessToken: String?
    var refreshToken: String?
    var userId: String?
    var tenantPhone: String?
    var tenantCode: String?
}

/// 行驶证 OCR 结果
struct OcrInfoBean: Codable {
    var engine: String?
    var owner: String?
    var plate: String?
    var registerDate: String?
    var usage: String?
    var vin: String?
}

// MARK: - CAPI 登录链路

struct CapiGetVCodePayload: Codable {
    var captchaId: String?
    var mobilePhone: String
    /// JSON 名保留源端全大写
    var neCaptchaValidate: String

    enum CodingKeys: String, CodingKey {
        case captchaId
        case mobilePhone
        case neCaptchaValidate = "NECaptchaValidate"
    }
}

struct CapiLoginUserData: Codable {
    var token: String?
    var userId: String?
    var mobile: String?
    var hasVehicle: Bool?

    enum CodingKeys: String, CodingKey {
        case token
        case userId = "user_id"
        case mobile
        case hasVehicle = "has_vehicle"
    }
}

struct CapiQuickLoginDataPayload: Codable {
    var appPlatform: String?
    var appType: String?
    var appVersion: String?
    var deviceId: String
    var mobileBrand: String
    var mobileType: String
    var osVersion: String
    var phone: String
    var phoneName: String
    var platformType: String?
    var sid: String?
    var userInfo: String?
    var uuid: String
    var vcode: String

    enum CodingKeys: String, CodingKey {
        case appPlatform
        case appType
        case appVersion = "app_version"
        case deviceId
        case mobileBrand = "mobile_brand"
        case mobileType = "mobile_type"
        case osVersion = "os_version"
        case phone
        case phoneName
        case platformType
        case sid
        case userInfo
        case uuid
        case vcode
    }
}

struct CapiQuickLoginResult: Codable {
    var pass: Bool?
    var isDulp: Bool
    var loginData: CapiLoginUserData
    var mvCode: String

    enum CodingKeys: String, CodingKey {
        case pass
        case isDulp
        case loginData
        case mvCode = "mv_code"
    }
}

struct CapiTokenSwapResult: Codable {
    var zoneToken: String?
    var zoneUserId: String
    var swapToken: String
    var saicUserId: String
    var zebraToken: String
    var zebraOpenId: String
}

// MARK: - 车辆摘要（列表/选中）

/// 车辆列表项（26 个字段全部可选）
struct VehicleInfo: Codable {
    var vin: String?
    var licensePlate: String?
    var saleModelName: String?
    var modelId: String?
    var modelProject: String?
    var paintColor: String?
    var paintColorCode: String?
    var currentVehicleFlag: Bool?
    var roleId: Int?
    var roleName: String?
    var authStatus: Int?
    var type: Int?
    var shareBluetooth: Bool?
    var sharedNum: Int?
    var limitNum: Int?
    var grantId: String?
    var authUserId: Int64?
    var authUrl: String?
    var startTime: String?
    var endTime: String?
    var ownerPhone: String?
    var ownerIdCard: String?
    var license: OcrInfoBean?
    var icmId: String?
    var mesProduct: String?
    var otaUpgrade: Bool?
}

/// 本地保存的当前车辆选择
struct VehicleSelection: Codable {
    var vin: String
    var saleModelName: String?
    var licensePlate: String?
    var paintColor: String?
    var modelId: String?
    var paintColorCode: String?
    var roleName: String?
    var source: VehicleSelectionSource?

    enum CodingKeys: String, CodingKey {
        case vin
        case saleModelName
        case licensePlate
        case paintColor
        case modelId
        case paintColorCode
        case roleName
        case source
    }
}

enum VehicleSelectionSource: String, Codable, Sendable {
    case serverList = "SERVER_LIST"
    case manualFallback = "MANUAL_FALLBACK"
}

struct VehiclePrivilegeItem: Codable {
    var code: String?
    var mobileAvailable: Bool?
}

struct VehiclePrivilegeResponse: Codable {
    var privileges: [VehiclePrivilegeItem]?
}

// MARK: - CAPI 车况

struct CapiVehicleStatusItem: Codable {
    var vin: String?
    var licensePlate: String
    var soc: String
    var remainingMileage: String
    var totalMileage: String
}

struct CapiVehicleStatusRequest: Codable {
    var vin: [String]
}
