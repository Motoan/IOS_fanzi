// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\CommandRequest.java
//       ...\CommandSubmitResponse.java  ...\CommandResultResponse.java  ...\CommandState.java
//       ...\CState.java  ...\ChargeCommandRequest.java  ...\ChargeResultRequest.java
//       ...\ClimatePreset.java  ...\CommandExecutionState.java  ...\VehicleCommand.java
//       ...\SeatPosition.java
import Foundation

// MARK: - 远控指令请求 / 结果

/// 远控指令请求体（POST cvcc/controlDetail/{command_type}）
struct CommandRequest: Codable {
    var clientId: String
    var timestamp: Int64
    /// 指令参数，源端类型为 kotlinx JsonObject
    var application: JSONValue
    var needSendMsg: Int?
}

/// 指令下发回执（eventId 用于轮询结果）
struct CommandSubmitResponse: Codable {
    var eventId: String?
}

struct CommandResultResponse: Codable {
    var application: String?
    var channelId: String
    var clientId: String
    var eventId: String
    var status: CommandState
    var unionStates: [Int]
}

struct CommandState: Codable {
    var identify: String?
    var identifyCode: String?
    var constraint: CState?
    var controlResult: CState?
    var isOnline: CState?
    var sim: CState?
}

struct CState: Codable {
    var state: Int?
    var message: String?
    var extendMessage: String?
}

// MARK: - 充电指令

/// 充电指令请求体（car/charge/chrgng、car/charge/onChargeEndElectric）
struct ChargeCommandRequest: Codable {
    var clientId: String
    var timestamp: Int64
    var application: JSONValue
}

/// 充电指令结果查询（car/charge/vcResult）
struct ChargeResultRequest: Codable {
    var clientId: String
    var eventId: String
}

// MARK: - 空调预设（本地）

struct ClimatePreset: Codable {
    var acOn: Bool?
    var targetTemp: Int
    var driverHeat: Int
    var driverVent: Int
    var passengerHeat: Int
    var passengerVent: Int
    var rearDefrost: Bool
    var steeringWheelHeat: Bool
}

// MARK: - 指令执行状态机（本地）

enum CommandExecutionState: Equatable, Sendable {
    case idle
    case polling(commandName: String, attempt: Int)
    case submitting(commandName: String)
    case success(commandName: String, message: String)
    case failure(commandName: String, reason: String, isVehicleOffline: Bool)
}

// MARK: - 指令模型

enum SeatPosition: Int, CaseIterable, Sendable {
    case driver = 1
    case passenger = 2
    case rearLeft = 4
    case rearRight = 8

    var label: String {
        switch self {
        case .driver: return "主驾"
        case .passenger: return "副驾"
        case .rearLeft: return "二排左"
        case .rearRight: return "二排右"
        }
    }
}

/// 车窗动作（VehicleCommand.WindowAction）
enum WindowAction: Int, CaseIterable, Sendable {
    case close = 1
    case open = 2
    case vent = 3

    var label: String {
        switch self {
        case .close: return "关闭车窗"
        case .open: return "打开车窗"
        case .vent: return "车窗通风"
        }
    }
}

/// 源端为 sealed class VehicleCommand，每个子类带 commandType / displayName 与 buildApplication()。
/// buildApplication() 中 LinkedHashMap 的 put 调用在反编译结果里被内联丢失，payload 键名无法静态确定：
/// TODO: 源端混淆，待确认（application 的键名需抓包或逐指令 smali 还原）
enum VehicleCommand: Sendable {
    case acSwitch(turnOn: Bool)
    case acTargetTemp(temperature: Int)
    case chargeStartStop(start: Bool)
    case chargeTargetSoc(level: Int)
    case lock
    case unlock
    case rearWindowHeat(turnOn: Bool)
    case seatHeating(level: Int, seats: [SeatPosition])
    case seatVent(level: Int, seats: [SeatPosition])
    case seek(start: Bool, durationSeconds: Int)
    case silentUnlockTrunk(value: Int)
    case steeringWheelHeat(turnOn: Bool)
    case sunShade(open: Bool)
    case window(action: WindowAction)

    /// cvcc/controlDetail/{command_type} 的 command_type
    var commandType: String {
        switch self {
        case .acSwitch: return "acSwitch"
        case .acTargetTemp: return "acTarget"
        case .chargeStartStop: return "chrgng"
        case .chargeTargetSoc: return "onChargeEndElectric"
        case .lock, .unlock: return "lock"
        case .rearWindowHeat: return "acHtdRrWnd"
        case .seatHeating: return "seatHeating"
        case .seatVent: return "seatVent"
        case .seek: return "seek"
        case .silentUnlockTrunk: return "silentUnlck"
        case .steeringWheelHeat: return "steeringWheel"
        case .sunShade: return "sunShade"
        case .window: return "window"
        }
    }

    var displayName: String {
        switch self {
        case .acSwitch(let on):
            return on ? "开启空调" : "关闭空调"
        case .acTargetTemp(let temperature):
            // 源端 coerceIn(18, 32)
            return "设定空调 \(min(max(temperature, 18), 32))℃"
        case .chargeStartStop(let start):
            return start ? "开始充电" : "停止充电"
        case .chargeTargetSoc(let level):
            // 源端 coerceIn(5, 7) * 10 + 30
            return "充电上限设至 \(min(max(level, 5), 7) * 10 + 30)%"
        case .lock:
            return "锁车"
        case .unlock:
            return "解锁"
        case .rearWindowHeat(let on):
            return on ? "开启后窗加热" : "关闭后窗加热"
        case .seatHeating(let level, _):
            return level == 4 ? "关闭座椅加热" : "座椅加热 \(level) 档"
        case .seatVent(let level, _):
            return level == 4 ? "关闭座椅通风" : "座椅通风 \(level) 档"
        case .seek(let start, _):
            return start ? "闪灯鸣笛寻车" : "停止寻车"
        case .silentUnlockTrunk:
            return "开启后备箱"
        case .steeringWheelHeat(let on):
            return on ? "开启方向盘加热" : "关闭方向盘加热"
        case .sunShade(let open):
            return open ? "打开遮阳帘" : "关闭遮阳帘"
        case .window(let action):
            return action.label
        }
    }
}
