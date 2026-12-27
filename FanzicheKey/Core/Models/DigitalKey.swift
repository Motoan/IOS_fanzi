// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\VinRequest.java
//       ...\QueryKeyRequest.java  ...\QueryKeyResponse.java  ...\DownloadKeyRequest.java
//       ...\GenerateTskRequest.java  ...\PublicKeyExchangeResponse.java
//       ...\TimeSyncRequest.java  ...\TimeSyncResponse.java
//       ...\UploadActivationConditionRequest.java  ...\UploadActivationConditionResponse.java
//       ...\WhiteBoxInitRequest.java  ...\QueryCalibrationBody.java
//       ...\CalibrationGenerateResponse.java  ...\CalibrationAuxiliaryItem.java
import Foundation

/// 通用 VIN 请求体
struct VinRequest: Codable {
    var vin: String
}

struct QueryKeyRequest: Codable {
    var vin: String
    var deviceId: String
    var phoneBrand: String
    var phoneModel: String
}

struct QueryKeyResponse: Codable {
    var deviceId: String?
    var endTime: String?
    var keyId: String?
    var kpre: String?
    var startTime: String?
    var status: Int?
    var style: Int?
    var userId: String?
    var vin: String?
}

struct DownloadKeyRequest: Codable {
    var keyId: String
}

struct GenerateTskRequest: Codable {
    var pk2: String
    var sp12: String
    var checkNum: String
    var requestId: String
}

struct PublicKeyExchangeResponse: Codable {
    var pk1: String?
    var sp01: String?
    var requestId: String?
}

struct TimeSyncRequest: Codable {
    var keyId: String
    var rnd: String
}

struct TimeSyncResponse: Codable {
    var signature: String?
}

struct UploadActivationConditionRequest: Codable {
    var vin: String
    var ka: String
    var checkNum: String
    var requestId: String
}

struct UploadActivationConditionResponse: Codable {
    /// 单个字母 s 即源端字段名
    var s: String?
}

/// 白盒初始化
struct WhiteBoxInitRequest: Codable {
    var deviceId: String
    var phoneBrand: String
    var phoneModel: String
    var udid: String
    var osType: String?
    var osVersion: String
    var sdkVersion: String
    var dkFrameworkVersion: String?
    var userId: String?
}

/// BLE 校准查询体
struct QueryCalibrationBody: Codable {
    var personalizedData: String?
    var phoneBrand: String?
    var phoneModel: String?
    var vin: String
    var commonSensitivityData: Bool?
}

/// BLE 校准结果
struct CalibrationGenerateResponse: Codable {
    var bleMac: String?
    var cardAtc: String
    var signature: String
    var auxiliaryInfoHex: String
    var calibrationData: String
    var calibrationLen: String
    var personalizedData: String
    var phoneModel: String
    var phoneBrand: String
    var calibrationDataSupp: String
    var signatureSupp: String
    var commonCalibrationData: [CalibrationAuxiliaryItem]
}

struct CalibrationAuxiliaryItem: Codable {
    var bleMac: String?
    var cardAtc: String?
    var signature: String?
    var auxiliaryInfoHex: String?
    var calibrationData: String?
    var calibrationLen: String?
    var personalizedData: String?
    var phoneModel: String?
    var phoneBrand: String?
    var calibrationDataSupp: String?
    var signatureSupp: String?
    var sensitivityLevel: String?
}
