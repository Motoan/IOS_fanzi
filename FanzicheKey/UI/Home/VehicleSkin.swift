import Foundation

/// 车模图映射（资源来自 APK res/drawable-nodpi，已转 PNG 入 Assets.xcassets）
/// 安卓文案里的车色：琥珀灰 / 龙舌蓝 / 生椰拿铁 / 曜石黑 / 银翼紫 / 云舒白 / 流光银 / 纯净白…
enum VehicleSkin {

    /// 车色中文 → 资源后缀
    private static let colorKeys: [(keyword: String, f7: String, r7: String)] = [
        ("曜石", "black", "black"),
        ("石墨", "black", "black"),
        ("黑", "black", "black"),
        ("龙舌", "blue", "blue"),
        ("蓝", "blue", "blue"),
        ("拿铁", "latte", "latte"),
        ("生椰", "latte", "latte"),
        ("银翼", "purple", "violet"),
        ("紫", "purple", "violet"),
        ("粉", "white", "pink"),
        ("流光", "gray", "silver"),
        ("银", "gray", "silver"),
        ("琥珀", "gray", "gray"),
        ("灰", "gray", "gray"),
        ("云舒", "white", "white"),
        ("纯净", "white", "white"),
        ("白", "white", "white")
    ]

    /// 返回 Asset Catalog 名称；无匹配时按车型给默认色
    static func assetName(modelName: String?, paintColor: String?) -> String {
        let model = modelName ?? ""
        let isR7 = model.uppercased().contains("R7")
        let paint = paintColor ?? ""
        for entry in colorKeys where !paint.isEmpty && paint.contains(entry.keyword) {
            return isR7 ? "car_r7_\(entry.r7)" : "car_f7_\(entry.f7)"
        }
        return isR7 ? "car_r7_white" : "car_f7_white"
    }

    /// 车色选择器用：安卓 F7 六色 / R7 八色
    static func colorOptions(modelName: String?) -> [(label: String, asset: String)] {
        if (modelName ?? "").uppercased().contains("R7") {
            return [
                ("曜石黑", "car_r7_black"), ("龙舌蓝", "car_r7_blue"),
                ("琥珀灰", "car_r7_gray"), ("流光银", "car_r7_silver"),
                ("银翼紫", "car_r7_violet"), ("云舒白", "car_r7_white"),
                ("云舒白(熏黑轮毂)", "car_r7_white_darkrim"), ("生椰拿铁", "car_r7_pink")
            ]
        }
        return [
            ("曜石黑", "car_f7_black"), ("龙舌蓝", "car_f7_blue"),
            ("琥珀灰", "car_f7_gray"), ("银翼紫", "car_f7_purple"),
            ("云舒白", "car_f7_white"), ("生椰拿铁", "car_f7_latte")
        ]
    }
}
