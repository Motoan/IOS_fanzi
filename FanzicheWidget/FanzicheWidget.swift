import WidgetKit
import SwiftUI

/// 4×2 桌面小组件（安卓「桌面小组件 / 4×2 桌面小组件自动跟随当前皮肤」）
///
/// 数据来源：主 App 每次刷新车况后写入共享域（App Group）。
/// 未签名构建下 App Group 不可用，此时退回标准域 —— 小组件会显示占位值，
/// 三个按钮仍可用（通过 fanziche:// URL Scheme 唤起 App 下发指令）。

private let appGroup = "group.com.fanzi.fanzichekey"
private let scheme = "fanziche"

struct CarEntry: TimelineEntry {
    let date: Date
    let soc: Int
    let rangeKm: Int
    let locked: Bool
    let online: Bool
    let carAsset: String
    let skin: String
}

struct CarProvider: TimelineProvider {
    func placeholder(in context: Context) -> CarEntry {
        CarEntry(date: Date(), soc: 70, rangeKm: 280, locked: true, online: true,
                 carAsset: "car_f7_white", skin: "氛围光")
    }

    func getSnapshot(in context: Context, completion: @escaping (CarEntry) -> Void) {
        completion(read())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CarEntry>) -> Void) {
        let entry = read()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func read() -> CarEntry {
        let defaults = UserDefaults(suiteName: appGroup) ?? UserDefaults.standard
        return CarEntry(
            date: Date(),
            soc: defaults.object(forKey: "widget.soc") as? Int ?? 0,
            rangeKm: defaults.object(forKey: "widget.range") as? Int ?? 0,
            locked: defaults.object(forKey: "widget.locked") as? Bool ?? true,
            online: defaults.object(forKey: "widget.online") as? Bool ?? false,
            carAsset: defaults.string(forKey: "widget.carAsset") ?? "car_f7_white",
            skin: defaults.string(forKey: "widget.skin") ?? "氛围光"
        )
    }
}

struct CarWidgetView: View {
    var entry: CarEntry

    private var background: LinearGradient {
        switch entry.skin {
        case "纯净白":
            return LinearGradient(colors: [Color.white, Color(red: 0.93, green: 0.95, blue: 0.97)],
                                  startPoint: .top, endPoint: .bottom)
        case "石墨黑":
            return LinearGradient(colors: [Color(red: 0.08, green: 0.09, blue: 0.10),
                                           Color(red: 0.11, green: 0.12, blue: 0.14)],
                                  startPoint: .top, endPoint: .bottom)
        default:
            return LinearGradient(colors: [Color(red: 0.40, green: 0.46, blue: 0.52),
                                           Color(red: 0.29, green: 0.33, blue: 0.37)],
                                  startPoint: .top, endPoint: .bottom)
        }
    }

    private var isLightSkin: Bool { entry.skin == "纯净白" }

    var body: some View {
        ZStack {
            background
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(entry.rangeKm)")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundColor(isLightSkin ? Color(red: 0.09, green: 0.11, blue: 0.14) : .white)
                        Text("km")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(isLightSkin ? .black.opacity(0.5) : .white.opacity(0.8))
                    }
                    HStack(spacing: 6) {
                        Image(systemName: "battery.100")
                            .font(.system(size: 10, weight: .semibold))
                        Text("\(entry.soc)%")
                            .font(.system(size: 11, weight: .semibold))
                        Text(entry.locked ? "已锁" : "未锁")
                            .font(.system(size: 11))
                        Text(entry.online ? "在线" : "离线")
                            .font(.system(size: 11))
                    }
                    .foregroundColor(isLightSkin ? .black.opacity(0.6) : .white.opacity(0.85))

                    Image(systemName: "car.side.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 44)
                        .foregroundColor(isLightSkin ? .black.opacity(0.35) : .white.opacity(0.55))
                }

                VStack(spacing: 8) {
                    widgetButton(entry.locked ? "lock.fill" : "lock.open.fill", "锁车", "lock")
                    widgetButton("lock.open.fill", "解锁", "unlock")
                    widgetButton("speaker.wave.2.fill", "寻车", "seek")
                }
                .frame(width: 64)
            }
            .padding(14)
        }
    }

    private func widgetButton(_ symbol: String, _ title: String, _ action: String) -> some View {
        Link(destination: URL(string: "\(scheme)://\(action)")!) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                Text(title).font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(isLightSkin ? .black.opacity(0.75) : .white)
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            .background(
                Capsule().fill(isLightSkin ? Color.black.opacity(0.06) : Color.white.opacity(0.18))
            )
        }
    }
}

struct CarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FanzicheCarWidget", provider: CarProvider()) { entry in
            CarWidgetView(entry: entry)
        }
        .configurationDisplayName("凡凡车控")
        .description("常驻显示电量、续航、联网与锁车状态，支持快捷锁车解锁")
        .supportedFamilies([.systemMedium])
    }
}

@main
struct FanzicheWidgetBundle: WidgetBundle {
    var body: some Widget {
        CarWidget()
    }
}
