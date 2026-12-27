// 车况总包 → 各页面 ViewModel 的映射层
//
// 数据源：GET car/vehicle/getEntireCarInfo → VehicleStatus（见 VehicleStatus.swift）
// 单位约定（Observed：Android 端 UI 显示值与原始字段的比例）
//   · 胎压原始值为 kPa（216 → 2.16 bar）
//   · 车窗位置 0 表示全闭；车门状态 0 表示关闭
//   · vehLockingState 1=已锁，0=未锁（Inferred，需实车抓包复核）
import Foundation

enum VehicleUnit {
    static func bar(fromKPa raw: Int64?) -> Double {
        guard let raw else { return 0 }
        return Double(raw) / 100.0
    }
}

// MARK: - 首页

extension HomeSnapshot {

    /// 用服务端车况覆盖首页快照；缺字段时保留原值
    mutating func apply(_ status: VehicleStatus, displayName: String? = nil) {
        let period = status.period

        if let name = displayName, !name.isEmpty {
            brandLine = name
        }

        if let soc = period?.bmsPackSocDsp ?? period?.bmsPackSoc {
            batteryPercent = Int(soc.rounded())
        }
        if let range = period?.imcuVehElecRng ?? period?.imcuDschrgngEstdElecRng {
            rangeKm = Int(range.rounded())
        }
        if let odo = period?.vehOdo {
            totalMileageKm = Int(odo.rounded())
        }
        if let cabin = period?.acInCarTemperature {
            cabinTempC = cabin
        }
        if let setTemp = status.ac?.acLTemDspCmd {
            acSetTempC = Int(setTemp.rounded())
        }
        if let lockState = status.lock?.vehLockingState {
            lockStateText = lockState == 1 ? "已锁" : "未锁"
        }
        onlineText = (status.isOnLine ?? 0) == 1 ? "在线" : "离线"

        if let fl = period?.frontLeftTirePressure {
            tirePressureBar = VehicleUnit.bar(fromKPa: fl)
        }

        doorsClosed = doorsAreClosed(status)
        passiveEntryHint = (status.simulation?.silenceLock ?? 0) == 1 ? "无感运行中" : "无感未开启"
        vehicleClock = Self.clockString(fromMilli: period?.eventTime ?? status.updateTime)
    }

    private func doorsAreClosed(_ status: VehicleStatus) -> Bool {
        guard let d = status.door else { return true }
        let flags = [
            d.frontLeftDoorStatus, d.frontRightDoorStatus,
            d.rearLeftDoorOpenStatus, d.rearRightDoorOpenStatus,
            d.trunkOpenStatus, d.bonnetOpenStatus
        ]
        return flags.allSatisfy { ($0 ?? 0) == 0 }
    }

    static func clockString(fromMilli millis: Int64?) -> String {
        guard let millis, millis > 0 else { return "--:--" }
        let date = Date(timeIntervalSince1970: Double(millis) / 1000.0)
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

// MARK: - 电池与能耗

extension BatterySnapshot {

    static func from(_ status: VehicleStatus) -> BatterySnapshot {
        var snap = BatterySnapshot()
        let p = status.period

        if let soc = p?.bmsPackSocDsp ?? p?.bmsPackSoc {
            snap.soc = Int(soc.rounded())
        }
        if let range = p?.imcuVehElecRng ?? p?.imcuDschrgngEstdElecRng {
            snap.rangeKm = Int(range.rounded())
        }
        if let soh = p?.bmsPackSoh {
            snap.sohPercent = soh
        }
        if let consume = p?.elecConsumePer100Km {
            snap.avgConsumption = String(format: "%.1f kWh/100km", consume)
        }
        if let vol = p?.bmsPackVol ?? p?.bmsPackVoltage {
            snap.hvVoltage = vol
        }
        if let crnt = p?.bmsPackCrnt {
            snap.hvCurrent = abs(crnt)
        }
        // 实时功率 kW = V × A / 1000
        snap.instantPowerKW = snap.hvVoltage * snap.hvCurrent / 1000.0

        if let target = status.imcuCharge?.imcuChrgTrgtSocDspCmd
            ?? status.hvBattery?.bmsOnboardChargeTargetSoc {
            snap.chargeLimit = target
        }

        let fast = (status.hvBattery?.bmsFastPlugOn ?? 0) == 1
        let slow = (status.hvBattery?.bmsSlowPlugOn ?? 0) == 1
        if fast {
            snap.chargingState = "快充中"
        } else if slow {
            snap.chargingState = "慢充中"
        } else {
            snap.chargingState = "未插枪"
        }

        snap.portCover = (status.door?.chargeCapOpenStatus ?? 0) == 0 ? "已关" : "已开"

        if let aux = p?.battVoltage {
            snap.auxVoltage = aux
        }
        if let auxSoc = p?.battSoc {
            snap.auxSoc = Int(auxSoc.rounded())
        }
        return snap
    }
}

// MARK: - 车况体检

extension VehicleHealthSnapshot {

    static func from(_ status: VehicleStatus) -> VehicleHealthSnapshot {
        var snap = VehicleHealthSnapshot()
        let p = status.period

        snap.tires = [
            TireReading(corner: "左前",
                        bar: VehicleUnit.bar(fromKPa: p?.frontLeftTirePressure),
                        tempC: Int((p?.flTireTem ?? 0).rounded())),
            TireReading(corner: "右前",
                        bar: VehicleUnit.bar(fromKPa: p?.frontRightTirePressure),
                        tempC: Int((p?.frTireTem ?? 0).rounded())),
            TireReading(corner: "左后",
                        bar: VehicleUnit.bar(fromKPa: p?.rearLeftTirePressure),
                        tempC: Int((p?.rlTireTem ?? 0).rounded())),
            TireReading(corner: "右后",
                        bar: VehicleUnit.bar(fromKPa: p?.rearRightTirePressure),
                        tempC: Int((p?.rrTireTem ?? 0).rounded()))
        ]

        let doorsClosed = [
            status.door?.frontLeftDoorStatus, status.door?.frontRightDoorStatus,
            status.door?.rearLeftDoorOpenStatus, status.door?.rearRightDoorOpenStatus,
            status.door?.trunkOpenStatus
        ].allSatisfy { ($0 ?? 0) == 0 }

        let locked = (status.lock?.vehLockingState ?? 1) == 1
        snap.doorText = doorsClosed ? "全闭" : "未关闭"
        snap.doorSub = locked ? "已落锁" : "未落锁"

        let windows = [
            p?.frontLeftWindowPosition, p?.frontRightWindowPosition,
            p?.rearLeftWindowPosition, p?.rearRightWindowPosition
        ]
        let windowsClosed = windows.allSatisfy { ($0 ?? 0) <= 0.5 }
        snap.windowText = windowsClosed ? "已关闭" : "未关闭"
        snap.windowSub = windowsClosed ? "全窗密闭" : "存在开启车窗"

        let alarm = (status.warning?.securityAlarmTriggeredStatus ?? 0) == 1
        snap.alarmText = alarm ? "告警" : "正常"
        snap.alarmSub = alarm ? "防盗已触发" : "布防正常"
        return snap
    }
}

// MARK: - 里程与电耗

extension MileageScreenSnapshot {

    static func from(_ status: VehicleStatus, trips: [TripRecord] = []) -> MileageScreenSnapshot {
        var snap = MileageScreenSnapshot()
        let p = status.period

        if let odo = p?.vehOdo {
            snap.totalOdometerKm = Int(odo.rounded())
        }
        if let consume = p?.elecConsumeRunning ?? p?.elecConsumeRunningAlt ?? p?.elecConsumePer100Km {
            snap.estimatedConsumption = String(format: "%.1f kWh/100km", consume)
        }
        snap.trips = trips
        return snap
    }
}
