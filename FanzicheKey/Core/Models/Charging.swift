// 来源: D:\apkwork\fanziche_v160\jadx\sources\com\risingkey\app\data\model\ChargeSession.java
//       ...\TripSegment.java  ...\MileageSnapshot.java  ...\MileageStoreData.java
//       ...\MileageBucket.java  ...\MileagePeriod.java  ...\MileageSummary.java
// 说明：MileageStoreData 本地以 mileage_history.json 落盘（文件模型），其余为统计视图模型。
import Foundation

struct ChargeSession: Codable {
    var id: String
    var vin: String
    var startTimeMs: Int64
    var endTimeMs: Int64
    var startSoc: Double
    var endSoc: Double
    var addedKwh: Double
    var chargeType: String?
}

struct TripSegment: Codable {
    var id: String
    var vin: String
    var startTimeMs: Int64
    var endTimeMs: Int64
    var startOdometerKm: Double
    var endOdometerKm: Double
    var distanceKm: Double
    var startSoc: Double?
    var endSoc: Double?
}

struct MileageSnapshot: Codable {
    var timestampMs: Int64
    var vin: String
    var odometerKm: Double
    var socPercent: Double?
    var rangeKm: Double?
}

struct MileageStoreData: Codable {
    var snapshots: [MileageSnapshot]?
    var trips: [TripSegment]?
    var chargeSessions: [ChargeSession]?
    var batteryCapacityByVin: [String: Double]?
}

struct MileageBucket: Codable {
    var key: String
    var label: String
    var distanceKm: Double
    var tripCount: Int
    var avgKwhPer100Km: Double?
}

enum MileagePeriod: String, CaseIterable, Sendable {
    case day = "DAY"
    case week = "WEEK"
    case month = "MONTH"

    var label: String {
        switch self {
        case .day: return "按天"
        case .week: return "按周"
        case .month: return "按月"
        }
    }
}

struct MileageSummary: Codable {
    var batteryCapacityKwh: Double
    var dailyBuckets: [MileageBucket]
    var estimatedKwhPer100Km: Double?
    var latestOdometerKm: Double?
    var monthAvgKwhPer100Km: Double?
    var monthChargeKwh: Double
    var monthKm: Double
    var monthlyBuckets: [MileageBucket]
    var recentChargeSessions: [ChargeSession]
    var recentTrips: [TripSegment]
    var todayAvgKwhPer100Km: Double?
    var todayChargeKwh: Double
    var todayKm: Double
    var totalChargeCount: Int
    var totalChargeKwh: Double
    var weekAvgKwhPer100Km: Double?
    var weekChargeKwh: Double
    var weekKm: Double
    var weeklyBuckets: [MileageBucket]
}
