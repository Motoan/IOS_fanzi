// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\SceneActionRequest.java
//       ...\SceneListItem.java  ...\SceneListResponse.java  ...\SceneNew.java
//       ...\SceneFunctionNew.java  ...\SceneParamNew.java  ...\SceneFunctionUpdateRequest.java
//       ...\SceneParamUpdateRequest.java  ...\SceneUpdateRequest.java  ...\PeriodVO.java
//       ...\SmartTravelSceneUi.java
import Foundation

/// 关闭/执行场景的请求体
struct SceneActionRequest: Codable {
    var sceneId: Int64
}

struct SceneListItem: Codable {
    var sceneId: Int64?
    var sceneCode: String?
    var sceneName: String?
    /// 源端类型为 kotlinx JsonPrimitive（可能是数字或布尔）
    var appointmentSwitch: JSONValue?
    var periodCount: Int?
    var executeDuration: Int?
    var startTime: Int64?
    /// 源端 @Transient，不参与 JSON
    var status: Int?

    enum CodingKeys: String, CodingKey {
        case sceneId
        case sceneCode
        case sceneName
        case appointmentSwitch
        case periodCount
        case executeDuration
        case startTime
    }
}

struct SceneListResponse: Codable {
    var list: [SceneListItem]?
}

struct SceneNew: Codable {
    var sceneId: Int64?
    var sceneName: String?
    var executeDuration: Int?
    var functionArray: [SceneFunctionNew]?
    var periodList: [PeriodVO]?
}

struct SceneFunctionNew: Codable {
    var userSceneFunctionId: Int64?
    var functionId: Int64?
    var functionCode: String?
    var functionName: String?
    var openStatus: Int?
    var paramArray: [SceneParamNew]?
}

struct SceneParamNew: Codable {
    var paramId: Int64?
    var paramCode: String?
    var name: String?
    var paramType: String?
    var paramVal: String?
    var paramValRange: String?
    var unit: String?
    var remark: String?
}

struct SceneFunctionUpdateRequest: Codable {
    var functionId: Int64
    var functionCode: String
    var functionName: String
    var openStatus: Int
    var paramArray: [SceneParamUpdateRequest]?
}

struct SceneParamUpdateRequest: Codable {
    var paramId: Int64
    var paramCode: String
    var name: String
    var paramType: String
    var paramVal: String
}

struct SceneUpdateRequest: Codable {
    var sceneId: Int64
    var sceneName: String
    var functionArray: [SceneFunctionUpdateRequest]?
    var periodList: [PeriodVO]?
}

struct PeriodVO: Codable {
    var appointmentSwitch: Int?
    var travelHour: Int?
    var travelMinutes: Int?
    var travelPeriod: [Int]?
}

/// 列表项 + 详情的组合视图（本地）
struct SmartTravelSceneUi: Codable {
    var summary: SceneListItem
    var detail: SceneNew
}
