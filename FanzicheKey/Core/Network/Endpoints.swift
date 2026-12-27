// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\core\network\TspApiService.java
//       D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\core\network\CapiApiService.java
import Foundation

enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
}

/// 参数编码方式，对应 Retrofit 注解：
/// - query  = @Query
/// - json   = @Body（OkHttp 以 application/json 序列化）
/// - form   = @FormUrlEncoded + @Field
/// - none   = 无参数
enum ParameterEncoding: String, Sendable {
    case none
    case query
    case json
    case form
}

/// 一个接口的静态描述（路径 / 方法 / 编码方式 / 参数名）
struct APIEndpoint: Sendable {
    let service: APIService
    /// 相对路径，不含前导 "/"（baseURL 已带尾斜杠）
    let path: String
    let method: HTTPMethod
    let encoding: ParameterEncoding
    /// @Query 参数名（按 Java 声明顺序）
    let queryKeys: [String]
    /// @Header 参数名（按 Java 声明顺序）
    let headerKeys: [String]
    /// 路径占位符名（{name}）
    let pathKeys: [String]

    init(service: APIService,
         path: String,
         method: HTTPMethod,
         encoding: ParameterEncoding,
         queryKeys: [String] = [],
         headerKeys: [String] = [],
         pathKeys: [String] = []) {
        self.service = service
        self.path = path
        self.method = method
        self.encoding = encoding
        self.queryKeys = queryKeys
        self.headerKeys = headerKeys
        self.pathKeys = pathKeys
    }
}

enum Endpoints {

    /// com.risingkey.app.core.network.TspApiService（35 个）
    enum TSP {
        // 智能出行场景
        static let closeSmartTravelScene = APIEndpoint(
            service: .tsp, path: "cti/api/travel/scene/close",
            method: .post, encoding: .json, headerKeys: ["vin"])
        static let executeSmartTravelScene = APIEndpoint(
            service: .tsp, path: "cti/api/travel/scene/execute",
            method: .post, encoding: .json, headerKeys: ["vin"])
        static let getSmartTravelSceneDetail = APIEndpoint(
            service: .tsp, path: "cti/api/travel/scene/detail/v2",
            method: .get, encoding: .query, queryKeys: ["sceneId"])
        static let getSmartTravelSceneList = APIEndpoint(
            service: .tsp, path: "cti/api/travel/scene/list/v2",
            method: .get, encoding: .query, queryKeys: ["vin"])
        static let updateSmartTravelScene = APIEndpoint(
            service: .tsp, path: "cti/api/travel/scene/update/v2",
            method: .post, encoding: .json)

        // 车辆信息 / 账号
        static let configCurrentVehicle = APIEndpoint(
            service: .tsp, path: "car/account/configCurrentVehicle",
            method: .post, encoding: .json)
        static let getCarStatus = APIEndpoint(
            service: .tsp, path: "biz/cvl/shadow/getCarStatus",
            method: .get, encoding: .query, queryKeys: ["vin"])
        static let getCurrentVehicles = APIEndpoint(
            service: .tsp, path: "car/api/app/currentVehicle",
            method: .post, encoding: .none)
        static let getEncryptKey = APIEndpoint(
            service: .tsp, path: "car/api/encryptKey",
            method: .get, encoding: .none)
        static let getEntireCarInfo = APIEndpoint(
            service: .tsp, path: "car/vehicle/getEntireCarInfo",
            method: .get, encoding: .query, queryKeys: ["vin"])
        static let getSimpleVehicleInfo = APIEndpoint(
            service: .tsp, path: "car/api/app/getSimpleVehicleInfo",
            method: .post, encoding: .json)
        static let getVehicleDetail = APIEndpoint(
            service: .tsp, path: "car/api/app/getVehicleDetail",
            method: .post, encoding: .json)
        static let getVehicleFullPrivilege = APIEndpoint(
            service: .tsp, path: "cca/api/getFullPrivilege",
            method: .post, encoding: .json)
        static let getVehiclePictureCollection = APIEndpoint(
            service: .tsp, path: "open/cmda/picture/getCollectionByModel",
            method: .get, encoding: .query, queryKeys: ["modelId", "colorCode", "version"])
        static let getVehiclePictureDownUrl = APIEndpoint(
            service: .tsp, path: "open/cmda/picture/downUrl",
            method: .post, encoding: .json)
        static let loginByPassword = APIEndpoint(
            service: .tsp, path: "car/api/login",
            method: .post, encoding: .json)
        static let loginBySms = APIEndpoint(
            service: .tsp, path: "car/account/smsLogin",
            method: .post, encoding: .json)
        static let refreshToken = APIEndpoint(
            service: .tsp, path: "car/account/refreshToken",
            method: .post, encoding: .json)
        static let requestSmsCode = APIEndpoint(
            service: .tsp, path: "car/account/smsCode",
            method: .post, encoding: .json)

        // 远控指令
        static let getVehicleCommandResult = APIEndpoint(
            service: .tsp, path: "cvcc/controlDetail/vcResult",
            method: .get, encoding: .query, queryKeys: ["clientId", "eventId"])
        /// 唤醒车机（T-BOX 浅睡时远控会报 700618，源端先唤醒再重试）
        static let wakeupVehicle = APIEndpoint(
            service: .tsp, path: "car/mno/wakeup", method: .post, encoding: .json)
        static let postVehicleCommand = APIEndpoint(
            service: .tsp, path: "cvcc/controlDetail/{command_type}",
            method: .post, encoding: .json, pathKeys: ["command_type"])

        // 充电
        static let postChargeCommandResult = APIEndpoint(
            service: .tsp, path: "car/charge/vcResult",
            method: .post, encoding: .json)
        static let postChargeCutoffPowerSetting = APIEndpoint(
            service: .tsp, path: "car/charge/onChargeEndElectric",
            method: .post, encoding: .json)
        static let postChargeStartStopControl = APIEndpoint(
            service: .tsp, path: "car/charge/chrgng",
            method: .post, encoding: .json)

        // 数字钥匙 / BLE 校准
        static let downloadDigitalKey = APIEndpoint(
            service: .tsp, path: "car/btk/downloadKey",
            method: .post, encoding: .json)
        static let generateBleCalibration = APIEndpoint(
            service: .tsp, path: "car/btk/generate",
            method: .post, encoding: .json, headerKeys: ["vin"])
        static let generateTsk = APIEndpoint(
            service: .tsp, path: "car/btk/generateTSK",
            method: .post, encoding: .json)
        static let getCarActivationStatus = APIEndpoint(
            service: .tsp, path: "car/btk/getCarActivationStatus",
            method: .post, encoding: .json)
        static let initWhiteBox = APIEndpoint(
            service: .tsp, path: "car/btk/whiteBoxInitalize",
            method: .post, encoding: .json)
        static let publicKeyExchange = APIEndpoint(
            service: .tsp, path: "car/btk/publicKeyExchange",
            method: .post, encoding: .json, headerKeys: ["vin"])
        static let queryDigitalKey = APIEndpoint(
            service: .tsp, path: "car/btk/queryKey",
            method: .post, encoding: .json)
        static let syncDigitalKeyRtc = APIEndpoint(
            service: .tsp, path: "car/btk/timeSync",
            method: .post, encoding: .json)
        static let uploadActivationCondition = APIEndpoint(
            service: .tsp, path: "car/btk/uploadActivationCondition",
            method: .post, encoding: .json)
        static let uploadK1WriteResult = APIEndpoint(
            service: .tsp, path: "car/btk/uploadK1WriteResult",
            method: .post, encoding: .json)

        // 其它
        static let wakeupVehicle = APIEndpoint(
            service: .tsp, path: "car/mno/wakeup",
            method: .post, encoding: .json)
    }

    /// com.risingkey.app.core.network.CapiApiService（5 个）
    enum CAPI {
        static let getUserVehiclesV2 = APIEndpoint(
            service: .capi, path: "app-mp/vowner/1.0/getUserVehiclesV2",
            method: .get, encoding: .query, queryKeys: ["data", "brandCode"])
        static let getVehicleStatus = APIEndpoint(
            service: .capi, path: "api/tsp-ba/v1/Vehicle/getVehicleStatus",
            method: .post, encoding: .json)
        static let graphicVerificationV2 = APIEndpoint(
            service: .capi, path: "app-mp/uais/1.1/graphicVerificationV2",
            method: .post, encoding: .form,
            queryKeys: ["brandCode"], headerKeys: ["watch-man-mobile", "watch-man-id"])
        static let quickLoginByVcodeV3 = APIEndpoint(
            service: .capi, path: "app-mp/uais/1.0/quickLoginByVcodeV3",
            method: .post, encoding: .form,
            queryKeys: ["brandCode"], headerKeys: ["watch-man-mobile", "watch-man-id"])
        /// 官方 iOS 3.4.1 用的 V2 版本（appType=mp4Rapp、platformType=IOS）
        static let quickLoginByVcodeV2 = APIEndpoint(
            service: .capi, path: "app-mp/uais/1.0/quickLoginByVcodeV2",
            method: .post, encoding: .form,
            queryKeys: ["brandCode"], headerKeys: ["watch-man-mobile", "watch-man-id"])
        static let swapToken = APIEndpoint(
            service: .capi, path: "api/validation/toc/token/swap",
            method: .get, encoding: .query, queryKeys: ["types", "deviceId"])
    }
}
