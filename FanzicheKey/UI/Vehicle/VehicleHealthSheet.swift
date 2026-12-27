import SwiftUI

// MARK: - 整车车况底部工作表
//
// 基准：ANDROID_1.6.2_UI_HIERARCHY.md §5.6.3 —— 安卓是 bottom sheet（非独立页），
// 内容 = 3 条体检结论 + 四轮胎压俯视图 + 车门/车窗/防盗三列。
// 这里给首页提供带 detents 的包装层，真实数据来自 getEntireCarInfo。

struct VehicleHealthSheet: View {
    /// 已映射好的体检快照；无车况数据时退回占位值
    var snapshot: VehicleHealthSnapshot = .mock

    var body: some View {
        HealthSheetView(snapshot: snapshot)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.hidden)
    }
}

#Preview {
    Color.gray
        .sheet(isPresented: .constant(true)) {
            VehicleHealthSheet()
        }
}
