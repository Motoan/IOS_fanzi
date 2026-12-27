import SwiftUI
import MapKit
import UIKit

/// 车辆位置与导航（对齐安卓 1.6.2 §10.4）
/// 地图 + 缩放 + 卫星图 + 步行寻车 / 驾车前往 / 其他地图应用（真实唤起高德、百度）
struct VehicleLocationView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @AppStorage("mapAppChoice") private var mapAppRaw = MapAppChoice.system.rawValue
    @State private var satellite = false
    @State private var spanMeters: Double = 1200
    @State private var showMapPicker = false

    private var coordinate: CLLocationCoordinate2D? {
        guard let period = session.rawStatus?.period,
              let lat = period.latitude, let lon = period.longitude,
              lat != 0 || lon != 0 else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private var currentApp: MapAppChoice {
        MapAppChoice(rawValue: mapAppRaw) ?? .system
    }

    var body: some View {
        LightScreen(title: "车辆位置与导航",
                    trailingSymbol: "arrow.clockwise",
                    subtitle: session.snapshot.locationTitle,
                    onTrailingTap: { Task { await session.refreshStatus() } },
                    onBack: { dismiss() }) {
            mapCard
            navCard
            noteCard
        }
    }

    // MARK: 地图

    private var mapCard: some View {
        CardBox(padding: 8) {
            ZStack(alignment: .topTrailing) {
                if let coordinate {
                    VehicleMapView(coordinate: coordinate,
                                   satellite: satellite,
                                   spanMeters: spanMeters)
                        .frame(height: 288)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Light.softFill)
                        .frame(height: 288)
                        .overlay(
                            Text("车端暂未上报定位，可下拉刷新或稍后再试。")
                                .font(.system(size: 13))
                                .foregroundColor(Light.caption)
                        )
                }

                mapControls
                    .padding(10)
            }
        }
    }

    private var mapControls: some View {
        VStack(spacing: 0) {
            mapButton("plus") {
                spanMeters = max(200, spanMeters / 2)
            }
            Rectangle().fill(Light.divider).frame(width: 40, height: 1)
            mapButton("minus") {
                spanMeters = min(20000, spanMeters * 2)
            }
            Rectangle().fill(Light.divider).frame(width: 54, height: 1)
            Button {
                satellite.toggle()
            } label: {
                Text("卫星图")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(satellite ? .white : Light.title)
                    .frame(width: 54, height: 38)
                    .background(satellite ? Light.blue : Color.white)
            }
            .buttonStyle(.plain)
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .shadow(color: Color.black.opacity(0.12), radius: 6, y: 2)
    }

    private func mapButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Light.title)
                .frame(width: 54, height: 38)
                .background(Color.white)
        }
        .buttonStyle(.plain)
    }

    // MARK: 导航

    private var navCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                CardHead(symbol: "location.north.line", title: "导航到车")

                HStack(spacing: 10) {
                    DarkActionButton(title: "步行寻车", symbol: "figure.walk") {
                        navigate(currentApp, driving: false)
                    }
                    Button {
                        navigate(currentApp, driving: true)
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

                Button {
                    showMapPicker = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "map")
                            .font(.system(size: 13))
                        Text("其他地图应用")
                            .font(.system(size: 14, weight: .medium))
                        Spacer(minLength: 6)
                        Text(currentApp.label)
                            .font(.system(size: 13))
                            .foregroundColor(Light.caption)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Light.caption)
                    }
                    .foregroundColor(Light.blue)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Light.softFill)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .confirmationDialog("选择地图应用", isPresented: $showMapPicker, titleVisibility: .visible) {
            ForEach(MapAppChoice.allCases, id: \.self) { app in
                Button(app.label) {
                    mapAppRaw = app.rawValue
                    navigate(app, driving: true)
                }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private var noteCard: some View {
        CardBox(fill: Light.softFill) {
            Text("位置来自车端周期上报（周期约 50 秒）。地下车库可能因信号缺失而延迟更新。地图坐标沿用服务端 GCJ-02，与系统地图存在少量偏移属正常现象。")
                .font(.system(size: 12))
                .foregroundColor(Light.body)
        }
    }

    // MARK: 唤起地图

    private func navigate(_ app: MapAppChoice, driving: Bool) {
        guard let c = coordinate else { return }
        let name = session.currentVehicle?.displayName ?? "车辆位置"
        let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "car"
        let lat = c.latitude, lon = c.longitude

        let native: String
        let web: String

        switch app {
        case .system:
            native = "http://maps.apple.com/?daddr=\(lat),\(lon)&dirflg=\(driving ? "d" : "w")&q=\(encoded)"
            web = native
        case .amap:
            native = "iosamap://path?sourceApplication=fanziche&dlat=\(lat)&dlon=\(lon)&dname=\(encoded)&dev=0&t=\(driving ? 0 : 2)"
            web = "https://uri.amap.com/navigation?to=\(lon),\(lat),\(encoded)&mode=\(driving ? "car" : "walk")&coordinate=gaode&callnative=1"
        case .baidu:
            native = "baidumap://map/direction?destination=latlng:\(lat),\(lon)|name:\(encoded)&coord_type=gcj02&mode=\(driving ? "driving" : "walking")"
            web = "https://api.map.baidu.com/direction?destination=latlng:\(lat),\(lon)|name:\(encoded)&mode=\(driving ? "driving" : "walking")&coord_type=gcj02&output=html&src=fanziche"
        }

        if let url = URL(string: native), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let url = URL(string: web) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - MKMapView 包装（支持卫星图与缩放）

struct VehicleMapView: UIViewRepresentable {
    var coordinate: CLLocationCoordinate2D
    var satellite: Bool
    var spanMeters: Double

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        map.pointOfInterestFilter = .excludingAll
        map.showsCompass = false
        map.showsScale = false
        let pin = MKPointAnnotation()
        pin.title = "车辆位置"
        pin.coordinate = coordinate
        map.addAnnotation(pin)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.mapType = satellite ? .hybrid : .standard
        let region = MKCoordinateRegion(center: coordinate,
                                        latitudinalMeters: spanMeters,
                                        longitudinalMeters: spanMeters)
        map.setRegion(region, animated: true)
        if let pin = map.annotations.compactMap({ $0 as? MKPointAnnotation }).first {
            if pin.coordinate.latitude != coordinate.latitude
                || pin.coordinate.longitude != coordinate.longitude {
                pin.coordinate = coordinate
            }
        }
    }
}

enum MapAppChoice: String, CaseIterable {
    case system, amap, baidu

    var label: String {
        switch self {
        case .system: return "Apple 地图"
        case .amap: return "高德地图"
        case .baidu: return "百度地图"
        }
    }
}
