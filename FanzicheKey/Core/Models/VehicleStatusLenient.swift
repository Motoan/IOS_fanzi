// TSP 车况的宽松解析：服务端同一字段可能给 number 也可能给 string（"1" / "21.5"），
// 用 Encodable 严格解码会直接 typeMismatch。这里按 JSONValue 逐字段取值，
// 需要哪个字段就取哪个，其余留 nil。
import Foundation

extension JSONValue {
    subscript(key: String) -> JSONValue? {
        if case .object(let dict) = self { return dict[key] }
        return nil
    }

    /// number / "123" / bool 都能转成 Double
    var lenientDouble: Double? {
        switch self {
        case .double(let v): return v
        case .int(let v): return Double(v)
        case .bool(let v): return v ? 1 : 0
        case .string(let s):
            return Double(s.trimmingCharacters(in: .whitespaces))
        default: return nil
        }
    }

    var lenientInt: Int? {
        lenientDouble.map { Int($0.rounded()) }
    }

    var lenientString: String? {
        switch self {
        case .string(let s): return s
        case .int(let v): return String(v)
        case .double(let v): return String(v)
        default: return nil
        }
    }

    var objectKeys: [String] {
        if case .object(let dict) = self { return Array(dict.keys).sorted() }
        return []
    }
}

extension VehicleStatus {
    /// 宽松解析 TSP `data` 节点；键名大小写不敏感，值与数字/字符串互通
    static func lenient(from data: JSONValue) -> VehicleStatus {
        var status = VehicleStatus()

        func node(_ key: String, in value: JSONValue?) -> JSONValue? {
            guard case .object(let dict)? = value else { return nil }
            if let direct = dict[key] { return direct }
            let lower = key.lowercased()
            for (k, v) in dict where k.lowercased() == lower { return v }
            return nil
        }

        status.isOnLine = node("IsOnLine", in: data)?.lenientInt
        status.isConnected = node("IsConnected", in: data)?.lenientInt
        status.updateTime = node("UpdateTime", in: data)?.lenientInt.map(Int64.init)

        if let basic = node("Basic", in: data) {
            var value = VehicleInfoBasic()
            value.shifterPosition = node("ShifterPosition", in: basic)?.lenientInt
            value.sysPwrMd = node("SysPwrMd", in: basic)?.lenientInt
            status.basic = value
        }

        if let lock = node("Lock", in: data) {
            var value = VehicleInfoLock()
            value.vehLockingState = node("VehLockingState", in: lock)?.lenientInt
            value.eventTime = node("EventTime", in: lock)?.lenientInt.map(Int64.init)
            status.lock = value
        }

        if let ac = node("AC", in: data) {
            var value = VehicleInfoAC()
            value.acStatus = node("ACStatus", in: ac)?.lenientInt
            value.acOnOffDspCmd = node("ACOnOffDspCmd", in: ac)?.lenientInt
            value.acLTemDspCmd = node("ACLTemDspCmd", in: ac)?.lenientDouble
            value.acRTemDspCmd = node("ACRTemDspCmd", in: ac)?.lenientDouble
            value.acFrontBlowerSpeed = node("ACFrontBlowerSpeed", in: ac)?.lenientInt
            value.acAutoStatus = node("ACAutoStatus", in: ac)?.lenientInt
            value.acFilterLife = node("ACFilterLife", in: ac)?.lenientInt
            value.dfstState = node("DfstState", in: ac)?.lenientInt
            value.htdRrWndState = node("HtdRrWndState", in: ac)?.lenientInt
            value.eventTime = node("EventTime", in: ac)?.lenientInt.map(Int64.init)
            status.ac = value
        }

        if let door = node("Door", in: data) {
            var value = VehicleInfoDoor()
            value.frontLeftDoorStatus = node("FrontLeftDoorStatus", in: door)?.lenientInt
            value.frontRightDoorStatus = node("FrontRightDoorStatus", in: door)?.lenientInt
            value.rearLeftDoorOpenStatus = node("RearLeftDoorOpenStatus", in: door)?.lenientInt
            value.rearRightDoorOpenStatus = node("RearRightDoorOpenStatus", in: door)?.lenientInt
            value.trunkOpenStatus = node("TrunkOpenStatus", in: door)?.lenientInt
            value.bonnetOpenStatus = node("BonnetOpenStatus", in: door)?.lenientInt
            value.chargeCapOpenStatus = node("ChargeCapOpenStatus", in: door)?.lenientInt
            status.door = value
        }

        if let hv = node("HVBattery", in: data) {
            var value = VehicleInfoHVBattery()
            value.bmsChargeStatus = node("BMSChargeStatus", in: hv)?.lenientInt
            value.bmsChrgSpRsn = node("BMSChrgSpRsn", in: hv)?.lenientInt
            value.bmsFastPlugOn = node("BMSFastPlugOn", in: hv)?.lenientInt
            value.bmsSlowPlugOn = node("BMSSlowPlugOn", in: hv)?.lenientInt
            value.bmsOnboardChargeTargetSoc = node("BMSOnboardChargeTargetSOC", in: hv)?.lenientInt
            status.hvBattery = value
        }

        if let charge = node("IMCUCharge", in: data) {
            var value = VehicleInfoCharge()
            value.imcuChrgTrgtSocDspCmd = node("IMCUChrgTrgtSOCDspCmd", in: charge)?.lenientInt
            status.imcuCharge = value
        }

        if let window = node("Window", in: data) {
            var value = VehicleInfoWindow()
            value.ssdOpenPosSts = node("SsdOpenPosSts", in: window)?.lenientInt
            status.window = value
        }

        if let period = node("Period", in: data) {
            var value = VehicleInfoPeriod()
            value.bmsPackSoc = node("BMSPackSOC", in: period)?.lenientDouble
            value.bmsPackSocDsp = node("BMSPackSOCDsp", in: period)?.lenientDouble
            value.bmsPackSoh = node("BMSPackSOH", in: period)?.lenientDouble
            value.imcuVehElecRng = node("IMCUVehElecRng", in: period)?.lenientDouble
            value.imcuChrgngEstdElecRng = node("IMCUChrgngEstdElecRng", in: period)?.lenientDouble
            value.imcuDschrgngEstdElecRng = node("IMCUDschrgngEstdElecRng", in: period)?.lenientDouble
            value.vehOdo = node("VehOdo", in: period)?.lenientDouble
            value.vehSpeed = node("VehSpeed", in: period)?.lenientDouble
            value.acInCarTemperature = node("ACInCarTemperature", in: period)?.lenientDouble
            value.outsideCarTemperature = node("OutsideCarTemperature", in: period)?.lenientDouble
            value.frontLeftWindowPosition = node("FrontLeftWindowPosition", in: period)?.lenientDouble
            value.frontRightWindowPosition = node("FrontRightWindowPosition", in: period)?.lenientDouble
            value.rearLeftWindowPosition = node("RearLeftWindowPosition", in: period)?.lenientDouble
            value.rearRightWindowPosition = node("RearRightWindowPosition", in: period)?.lenientDouble
            value.frontLeftTirePressure = node("FrontLeftTirePressure", in: period)?.lenientInt.map(Int64.init)
            value.frontRightTirePressure = node("FrontRightTirePressure", in: period)?.lenientInt.map(Int64.init)
            value.rearLeftTirePressure = node("RearLeftTirePressure", in: period)?.lenientInt.map(Int64.init)
            value.rearRightTirePressure = node("RearRightTirePressure", in: period)?.lenientInt.map(Int64.init)
            value.chargingRemainTime = node("ChargingRemainTime", in: period)?.lenientDouble
            value.disChargingRemainTime = node("DisChargingRemainTime", in: period)?.lenientDouble
            value.chrgngAddedElecRng = node("ChrgngAddedElecRng", in: period)?.lenientDouble
            value.elecConsumePer100Km = node("ElecConsumePer100Km", in: period)?.lenientDouble
            value.elecConsumeRunning = node("ElecConsumeRunninig", in: period)?.lenientDouble
            value.elecConsumeRunningAlt = node("ElecConsumeRunning", in: period)?.lenientDouble
            value.battSoc = node("BattSOC", in: period)?.lenientDouble
            value.battVoltage = node("BattVoltage", in: period)?.lenientDouble
            value.latitude = node("latitude", in: period)?.lenientDouble ?? node("Latitude", in: period)?.lenientDouble
            value.longitude = node("longitude", in: period)?.lenientDouble ?? node("Longitude", in: period)?.lenientDouble
            value.eventTime = node("EventTime", in: period)?.lenientInt.map(Int64.init)
            status.period = value
        }

        return status
    }
}
