import SwiftUI
import UIKit

/// 车辆位置与导航（安卓「车辆位置地图 / 步行寻车 / 驾车前往」）
/// 坐标来自车况 period.latitude / longitude；导航交给系统地图 App。
struct VehicleLocationView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var mapApp = MapAppChoice.system

    private var coordinate: (lat: Double, lon: Double)? {
        guard let period = session.rawStatus?.period,
              let lat = period.latitude, let lon = period.longitude,
              lat != 0 || lon != 0 else { return nil }
        return (lat, lon)
    }

    var body: some View {
        LightScreen(title: "车辆位置",
                    trailingSymbol: "arrow.clockwise",
                    subtitle: session.snapshot.locationTitle,
                    onTrailingTap: { Task { await session.refreshStatus() } },
                    onBack: { dismiss() }) {

            mapCard
            navCard
            noteCard
        }
    }

    private var mapCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "map", title: "车辆周边地图")
                if let coordinate {
                    KVRow(key: "纬度", value: String(format: "%.6f", coordinate.lat), showDivider: true)
                    KVRow(key: "经度", value: String(format: "%.6f", coordinate.lon), showDivider: true)
                    KVRow(key: "最后上报", value: session.snapshot.vehicleClock)
                } else {
                    Text("车端暂未上报定位，可下拉刷新或稍后再试。")
                        .font(.system(size: 13))
                        .foregroundColor(Light.caption)
                }
            }
        }
    }

    private var navCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "location.north.line", title: "导航到车")
                HStack(spacing: 8) {
                    ForEach(MapAppChoice.allCases, id: \.self) { choice in
                        SelectChip(label: choice.label, selected: mapApp == choice) {
                            mapApp = choice
                        }
                    }
                }
                HStack(spacing: 10) {
                    DarkActionButton(title: "步行寻车", symbol: "figure.walk") {
                        open(driving: false)
                    }
                    Button {
                        open(driving: true)
                    } label: {
                        Text("驾车前往")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Light.title)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: 15).fill(Color.white))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var noteCard: some View {
        CardBox(fill: Light.softFill) {
            Text("位置来自车端周期上报（周期约 50 秒）。地下车库可能因信号缺失而延迟更新。")
                .font(.system(size: 12))
                .foregroundColor(Light.body)
        }
    }

    private func open(driving: Bool) {
        guard let coordinate else { return }
        let mode = driving ? "d" : "w"
        let name = session.currentVehicle?.displayName.addingPercentEncoding(
            withAllowedCharacters: .urlQueryAllowed) ?? "Vehicle"
        guard let url = URL(string: "http://maps.apple.com/?daddr=\(coordinate.lat),\(coordinate.lon)&dirflg=\(mode)&q=\(name)") else { return }
        UIApplication.shared.open(url)
    }
}

enum MapAppChoice: String, CaseIterable {
    case system, amap, baidu

    var label: String {
        switch self {
        case .system: return "标准地图"
        case .amap: return "高德地图"
        case .baidu: return "百度地图"
        }
    }
}
