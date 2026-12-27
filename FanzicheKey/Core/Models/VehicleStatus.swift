// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\VehicleStatus.java
//       ...\VehicleInfoBasic.java  ...\VehicleInfoAC.java  ...\VehicleInfoDoor.java
//       ...\VehicleInfoHVBattery.java  ...\VehicleInfoCharge.java  ...\VehicleInfoLock.java
//       ...\VehicleInfoPeriod.java  ...\VehicleInfoPowertrain.java  ...\VehicleInfoSeat.java
//       ...\VehicleInfoSimulation.java  ...\VehicleInfoSteeringWheel.java
//       ...\VehicleInfoWarning.java  ...\VehicleInfoWindow.java
//       ...\VehicleDriverState.java  ...\VehicleCapabilities.java
// 注意：本组 JSON 键名全部为 PascalCase（源端 kotlinx @SerialName），必须用 CodingKeys 原样映射。
import Foundation

/// 车况总包（GET car/vehicle/getEntireCarInfo → BaseResponse<VehicleStatus>）
struct VehicleStatus: Codable {
    var isOnLine: Int?
    var isConnected: Int?
    var onLineTime: Int64?
    var offLineTime: Int64?
    var updateTime: Int64?
    var isConnectedUpdateTime: String?
    var basic: VehicleInfoBasic?
    var period: VehicleInfoPeriod?
    var ac: VehicleInfoAC?
    var door: VehicleInfoDoor?
    var lock: VehicleInfoLock?
    var simulation: VehicleInfoSimulation?
    var hvBattery: VehicleInfoHVBattery?
    var warning: VehicleInfoWarning?
    var window: VehicleInfoWindow?
    var seat: VehicleInfoSeat?
    var steeringWheel: VehicleInfoSteeringWheel?
    var powertrain: VehicleInfoPowertrain?
    var imcuCharge: VehicleInfoCharge?

    enum CodingKeys: String, CodingKey {
        case isOnLine = "IsOnLine"
        case isConnected = "IsConnected"
        case onLineTime = "OnLineTime"
        case offLineTime = "OffLineTime"
        case updateTime = "UpdateTime"
        case isConnectedUpdateTime = "IsConnectedUpdateTime"
        case basic = "Basic"
        case period = "Period"
        case ac = "AC"
        case door = "Door"
        case lock = "Lock"
        case simulation = "Simulation"
        case hvBattery = "HVBattery"
        case warning = "Warning"
        case window = "Window"
        case seat = "Seat"
        case steeringWheel = "SteeringWheel"
        case powertrain = "Powertrain"
        case imcuCharge = "IMCUCharge"
    }
}

struct VehicleInfoBasic: Codable {
    var eventTimeRaw: Double?
    var fotaStatusRaw: Double?
    var shifterPosition: Int?
    var sysPwrMd: Int?

    enum CodingKeys: String, CodingKey {
        case eventTimeRaw = "EventTime"
        case fotaStatusRaw = "FOTAStatus"
        case shifterPosition = "ShifterPosition"
        case sysPwrMd = "SysPwrMd"
    }
}

struct VehicleInfoAC: Codable {
    var acStatus: Int?
    var acOnOffDspCmd: Int?
    var acLTemDspCmd: Double?
    var acRTemDspCmd: Double?
    var acFrontBlowerSpeed: Int?
    var acAutoStatus: Int?
    var acFilterLife: Int?
    var dfstState: Int?
    var htdRrWndState: Int?
    var eventTime: Int64?

    enum CodingKeys: String, CodingKey {
        case acStatus = "ACStatus"
        case acOnOffDspCmd = "ACOnOffDspCmd"
        case acLTemDspCmd = "ACLTemDspCmd"
        case acRTemDspCmd = "ACRTemDspCmd"
        case acFrontBlowerSpeed = "ACFrontBlowerSpeed"
        case acAutoStatus = "ACAutoStatus"
        case acFilterLife = "ACFilterLife"
        case dfstState = "DfstState"
        case htdRrWndState = "HtdRrWndState"
        case eventTime = "EventTime"
    }
}

struct VehicleInfoDoor: Codable {
    var frontLeftDoorStatus: Int?
    var frontRightDoorStatus: Int?
    var rearLeftDoorOpenStatus: Int?
    var rearRightDoorOpenStatus: Int?
    var trunkOpenStatus: Int?
    var bonnetOpenStatus: Int?
    var chargeCapOpenStatus: Int?
    var eventTime: Int64?

    enum CodingKeys: String, CodingKey {
        case frontLeftDoorStatus = "FrontLeftDoorStatus"
        case frontRightDoorStatus = "FrontRightDoorStatus"
        case rearLeftDoorOpenStatus = "RearLeftDoorOpenStatus"
        case rearRightDoorOpenStatus = "RearRightDoorOpenStatus"
        case trunkOpenStatus = "TrunkOpenStatus"
        case bonnetOpenStatus = "BonnetOpenStatus"
        case chargeCapOpenStatus = "ChargeCapOpenStatus"
        case eventTime = "EventTime"
    }
}

struct VehicleInfoHVBattery: Codable {
    var bmsChargeStatus: Int?
    var bmsChrgSpRsn: Int?
    var bmsFastPlugOn: Int?
    var bmsSlowPlugOn: Int?
    var bmsOnboardChargeTargetSoc: Int?
    var eventTime: Int64?

    enum CodingKeys: String, CodingKey {
        case bmsChargeStatus = "BMSChargeStatus"
        case bmsChrgSpRsn = "BMSChrgSpRsn"
        case bmsFastPlugOn = "BMSFastPlugOn"
        case bmsSlowPlugOn = "BMSSlowPlugOn"
        case bmsOnboardChargeTargetSoc = "BMSOnboardChargeTargetSOC"
        case eventTime = "EventTime"
    }
}

struct VehicleInfoCharge: Codable {
    var imcuChrgTrgtSocDspCmd: Int?

    enum CodingKeys: String, CodingKey {
        case imcuChrgTrgtSocDspCmd = "IMCUChrgTrgtSOCDspCmd"
    }
}

struct VehicleInfoLock: Codable {
    var vehLockingState: Int?
    var eventTime: Int64?

    enum CodingKeys: String, CodingKey {
        case vehLockingState = "VehLockingState"
        case eventTime = "EventTime"
    }
}

/// 周期上报（41 个字段）
struct VehicleInfoPeriod: Codable {
    var bmsPackSoc: Double?
    var bmsPackSocDsp: Double?
    var bmsPackSoh: Double?
    var bmsPackCrnt: Double?
    var bmsPackVol: Double?
    var bmsPackVoltage: Double?
    var imcuVehElecRng: Double?
    var imcuChrgngEstdElecRng: Double?
    var imcuDschrgngEstdElecRng: Double?
    var vehOdo: Double?
    var vehSpeed: Double?
    var acInCarTemperature: Double?
    var outsideCarTemperature: Double?
    var frontLeftWindowPosition: Double?
    var frontRightWindowPosition: Double?
    var rearLeftWindowPosition: Double?
    var rearRightWindowPosition: Double?
    var frontLeftTirePressure: Int64?
    var frontRightTirePressure: Int64?
    var rearLeftTirePressure: Int64?
    var rearRightTirePressure: Int64?
    var flTireTem: Double?
    var frTireTem: Double?
    var rlTireTem: Double?
    var rrTireTem: Double?
    var chargingRemainTime: Double?
    var disChargingRemainTime: Double?
    var chrgngAddedElecRng: Double?
    var elecConsumePer100Km: Double?
    /// 源端 JSON 名拼写为 ElecConsumeRunninig（三个 n）
    var elecConsumeRunning: Double?
    /// 源端 JSON 名 ElecConsumeRunning，Kotlin 字段 elecConsumeRunningAlt
    var elecConsumeRunningAlt: Double?
    var battSoc: Double?
    var battVoltage: Double?
    var latitude: Double?
    var longitude: Double?
    var coOdntSysFmt: Int?
    var bmsChrgOtptCrntReq: Double?
    var onBdChrgrAltrCrntInptVol: Double?
    var onBdChrgrAltrCrntInptCrnt: Double?
    var chrgngSpdngTime: Double?
    var eventTime: Int64?

    enum CodingKeys: String, CodingKey {
        case bmsPackSoc = "BMSPackSOC"
        case bmsPackSocDsp = "BMSPackSOCDsp"
        case bmsPackSoh = "BMSPackSOH"
        case bmsPackCrnt = "BMSPackCrnt"
        case bmsPackVol = "BMSPackVol"
        case bmsPackVoltage = "BMSPackVoltage"
        case imcuVehElecRng = "IMCUVehElecRng"
        case imcuChrgngEstdElecRng = "IMCUChrgngEstdElecRng"
        case imcuDschrgngEstdElecRng = "IMCUDschrgngEstdElecRng"
        case vehOdo = "VehOdo"
        case vehSpeed = "VehSpeed"
        case acInCarTemperature = "ACInCarTemperature"
        case outsideCarTemperature = "OutsideCarTemperature"
        case frontLeftWindowPosition = "FrontLeftWindowPosition"
        case frontRightWindowPosition = "FrontRightWindowPosition"
        case rearLeftWindowPosition = "RearLeftWindowPosition"
        case rearRightWindowPosition = "RearRightWindowPosition"
        case frontLeftTirePressure = "FrontLeftTirePressure"
        case frontRightTirePressure = "FrontRightTirePressure"
        case rearLeftTirePressure = "RearLeftTirePressure"
        case rearRightTirePressure = "RearRightTirePressure"
        case flTireTem = "FLTireTem"
        case frTireTem = "FRTireTem"
        case rlTireTem = "RLTireTem"
        case rrTireTem = "RRTireTem"
        case chargingRemainTime = "ChargingRemainTime"
        case disChargingRemainTime = "DisChargingRemainTime"
        case chrgngAddedElecRng = "ChrgngAddedElecRng"
        case elecConsumePer100Km = "ElecConsumePer100Km"
        case elecConsumeRunning = "ElecConsumeRunninig"
        case elecConsumeRunningAlt = "ElecConsumeRunning"
        case battSoc = "BattSOC"
        case battVoltage = "BattVoltage"
        case latitude = "latitude"
        case longitude = "longitude"
        case coOdntSysFmt = "CoOdntSysFmt"
        case bmsChrgOtptCrntReq = "BMSChrgOtptCrntReq"
        case onBdChrgrAltrCrntInptVol = "OnBdChrgrAltrCrntInptVol"
        case onBdChrgrAltrCrntInptCrnt = "OnBdChrgrAltrCrntInptCrnt"
        case chrgngSpdngTime = "ChrgngSpdngTime"
        case eventTime = "EventTime"
    }
}

struct VehicleInfoPowertrain: Codable {
    var eptReadyStatus: Int?
    var remoteVehStartStatus: Int?

    enum CodingKeys: String, CodingKey {
        case eptReadyStatus = "EPTReadyStatus"
        case remoteVehStartStatus = "RemoteVehStartStatus"
    }
}

struct VehicleInfoSeat: Codable {
    var flSeatHeatLvl: Int?
    var frSeatHeatLvl: Int?
    var flSeatVentLvl: Int?
    var frSeatVentLvl: Int?
    var slSeatHeatLvl: Int?
    var srSeatHeatLvl: Int?
    var slSeatVentLvl: Int?
    var srSeatVentLvl: Int?

    enum CodingKeys: String, CodingKey {
        case flSeatHeatLvl = "FLSeatHeatLvl"
        case frSeatHeatLvl = "FRSeatHeatLvl"
        case flSeatVentLvl = "FLSeatVentLvl"
        case frSeatVentLvl = "FRSeatVentLvl"
        case slSeatHeatLvl = "SLSeatHeatLvl"
        case srSeatHeatLvl = "SRSeatHeatLvl"
        case slSeatVentLvl = "SLSeatVentLvl"
        case srSeatVentLvl = "SRSeatVentLvl"
    }
}

struct VehicleInfoSimulation: Codable {
    var silenceLock: Int?
    var silenceLockUpdateTime: Int64?

    enum CodingKeys: String, CodingKey {
        case silenceLock = "SilenceLock"
        case silenceLockUpdateTime = "SilenceLock_updateTime"
    }
}

struct VehicleInfoSteeringWheel: Codable {
    var steeringWheelHeatingStatus: Int?

    enum CodingKeys: String, CodingKey {
        case steeringWheelHeatingStatus = "SteeringWheelHeatingStatus"
    }
}

struct VehicleInfoWarning: Codable {
    var frontLeftTireStatus: Int?
    var frontRightTireStatus: Int?
    var rearLeftTireStatus: Int?
    var rearRightTireStatus: Int?
    var securityAlarmTriggeredStatus: Int?

    enum CodingKeys: String, CodingKey {
        case frontLeftTireStatus = "FrontLeftTireStatus"
        case frontRightTireStatus = "FrontRightTireStatus"
        case rearLeftTireStatus = "RearLeftTireStatus"
        case rearRightTireStatus = "RearRightTireStatus"
        case securityAlarmTriggeredStatus = "SecurityAlarmTriggeredStatus"
    }
}

struct VehicleInfoWindow: Codable {
    var ssdOpenPosSts: Int?

    enum CodingKeys: String, CodingKey {
        case ssdOpenPosSts = "SsdOpenPosSts"
    }
}

/// 行车状态（GET biz/cvl/shadow/getCarStatus）
struct VehicleDriverState: Codable {
    var status: String?

    var isInMotion: Bool { status == "motion" }
}

/// 车辆能力位（本地由权限码推导，非 JSON 字段）
struct VehicleCapabilities: Codable {
    var hasDriverSeatHeat: Bool
    var hasDriverSeatVent: Bool
    var hasPassengerSeatHeat: Bool
    var hasPassengerSeatVent: Bool
    var hasRearLeftSeatHeat: Bool
    var hasRearLeftSeatVent: Bool
    var hasRearRightSeatHeat: Bool
    var hasRearRightSeatVent: Bool
    var hasSteeringWheelHeat: Bool
}
