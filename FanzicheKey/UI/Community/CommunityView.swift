import SwiftUI

/// 升级计划与需求投票（安卓「升级计划与需求投票 / 提需求」）
/// 接口：POST /api/v1/roadmap/list、/roadmap/create、/roadmap/vote（key.yurui.net.cn）
struct CommunityView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var items: [RoadmapItem] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var showCompose = false
    @State private var draftDescription = ""

    var body: some View {
        LightScreen(title: "升级计划",
                    trailingText: "\(items.count) 条",
                    trailingSymbol: "plus",
                    subtitle: "提交后所有车友可见并可投票助力",
                    onTrailingTap: { showCompose = true },
                    onBack: { dismiss() }) {

            if loading && items.isEmpty {
                CardBox { HStack { ProgressView(); Text("拉取中…") } }
            } else if items.isEmpty {
                emptyCard
            } else {
                CardBox {
                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.offset) { entry in
                            row(entry.element)
                            if entry.offset != items.count - 1 { HairLine() }
                        }
                    }
                }
            }

            if let errorText {
                CardBox(fill: Light.softFill) {
                    Text(errorText).font(.system(size: 12)).foregroundColor(Light.warn)
                }
            }

            if showCompose { composeCard }
        }
        .task { await load() }
    }

    private var emptyCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 8) {
                Text("暂无升级计划")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Light.title)
                Text("点击右上角「+」提出你的第一个想法")
                    .font(.system(size: 12))
                    .foregroundColor(Light.caption)
            }
        }
    }

    private func row(_ item: RoadmapItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if item.isOfficial == true {
                    Text("官方计划")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Light.blue))
                }
                Spacer(minLength: 0)
            }
            Text(item.title ?? "（无标题）")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Light.title)
            if let description = item.description, !description.isEmpty {
                Text(description)
                    .font(.system(size: 13))
                    .foregroundColor(Light.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 10) {
                voteButton(symbol: "hand.thumbsup", title: "赞成 \(item.upVotes ?? 0)",
                           active: (item.myVote ?? 0) == 1, item: item, vote: 1)
                voteButton(symbol: "hand.thumbsdown", title: "反对 \(item.downVotes ?? 0)",
                           active: (item.myVote ?? 0) == -1, item: item, vote: -1)
                Spacer()
            }
        }
        .padding(.vertical, 12)
    }

    private func voteButton(symbol: String, title: String, active: Bool, item: RoadmapItem, vote: Int) -> some View {
        Button {
            cast(item, vote: active ? 0 : vote)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 11, weight: .medium))
                Text(title).font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(active ? .white : Light.body)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Capsule().fill(active ? Light.dark : Light.softFill))
        }
        .buttonStyle(.plain)
    }

    private var composeCard: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                CardHead(symbol: "square.and.pencil", title: "提出新需求")
                TextField("例如：增加锁车自动关窗提醒", text: $draftDescription, axis: .vertical)
                    .font(.system(size: 14))
                    .lineLimit(3...6)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Light.softFill))
                Text("每台车 (VIN) 对每项需求限投 1 票，可取消重投")
                    .font(.system(size: 11))
                    .foregroundColor(Light.caption)
                DarkActionButton(title: "提交", symbol: "paperplane.fill",
                                 enabled: !draftDescription.trimmingCharacters(in: .whitespaces).isEmpty) {
                    Task { await create() }
                }
            }
        }
    }

    // MARK: 数据

    private func load() async {
        guard let vin = session.currentVin else {
            errorText = "尚未选择车辆，请先返回首页加载车辆"
            return
        }
        loading = true
        defer { loading = false }
        do {
            let response = try await KeyGateway.shared.roadmapList(phone: session.userPhone, vin: vin)
            items = response.items ?? []
            errorText = nil
        } catch {
            errorText = "获取升级计划失败：\(error.localizedDescription)"
        }
    }

    private func create() async {
        guard let vin = session.currentVin else { return }
        let text = draftDescription.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        do {
            _ = try await KeyGateway.shared.roadmapCreate(phone: session.userPhone,
                                                          vin: vin,
                                                          title: String(text.prefix(24)),
                                                          description: text)
            draftDescription = ""
            showCompose = false
            await load()
        } catch {
            errorText = "提交失败：\(error.localizedDescription)"
        }
    }

    private func cast(_ item: RoadmapItem, vote: Int) {
        guard let vin = session.currentVin, let id = item.id else { return }
        Task {
            do {
                _ = try await KeyGateway.shared.roadmapVote(phone: session.userPhone,
                                                            vin: vin,
                                                            featureId: id,
                                                            vote: vote)
                await load()
            } catch {
                errorText = "投票失败：\(error.localizedDescription)"
            }
        }
    }
}
