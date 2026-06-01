import Charts
import SwiftUI

struct ChartsTabView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DashboardHeaderView(
                    title: "圖表分析",
                    subtitle: "用 Swift Charts 看出能源結構與機組差異",
                    loadState: viewModel.loadState
                )

                if viewModel.isLoaded {
                    EnergyMixChartCard(summaries: viewModel.categorySummaries)
                    CategoryComparisonChartCard(summaries: viewModel.categorySummaries)
                    TopUtilizationChartCard(records: Array(viewModel.topUtilizationRecords.prefix(8)))
                } else {
                    LoadStateView(loadState: viewModel.loadState) {
                        viewModel.loadSnapshot()
                    }
                }
            }
            .padding(16)
        }
        .background(TaipowerBackground())
        .navigationTitle("圖表")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EnergyMixChartCard: View {
    let summaries: [TaipowerCategorySummary]
    @State private var progress: Double = 0

    private var chartData: [EnergyMixSlice] {
        let ranked = summaries
            .sorted { $0.totalGeneration > $1.totalGeneration }
            .filter { $0.totalGeneration > 0 }

        let leading = Array(ranked.prefix(5))
        let remaining = ranked.dropFirst(5)

        var slices: [EnergyMixSlice] = leading.enumerated().map { index, summary in
            EnergyMixSlice(
                category: summary.category,
                value: summary.totalGeneration,
                color: TaipowerTheme.palette(colorIndex: index)
            )
        }

        let othersTotal = remaining.reduce(0) { $0 + $1.totalGeneration }
        if othersTotal > 0 {
            slices.append(
                EnergyMixSlice(
                    category: "其他",
                    value: othersTotal,
                    color: TaipowerTheme.textSecondary.opacity(0.5)
                )
            )
        }

        return slices
    }

    var body: some View {
        ChartPanelCard(
            title: "能源別發電量占比",
            subtitle: "以分類小計的淨發電量觀察供電結構"
        ) {
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    ForEach(chartData.prefix(4)) { item in
                        LegendPill(color: item.color, title: item.category)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Chart(chartData) { item in
                    SectorMark(
                        angle: .value("發電量", item.value * progress),
                        innerRadius: .ratio(0.62),
                        angularInset: 1
                    )
                    .cornerRadius(4)
                    .foregroundStyle(item.color)
                }
                .chartLegend(.hidden)
                .frame(height: 260)

                HStack {
                    AnimatedCounterText(
                        value: chartData.map(\.value).reduce(0, +) * progress,
                        fractionDigits: 1
                    )
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(TaipowerTheme.textPrimary)
                    Text("MW")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                    Spacer()
                    Text("從 0 動畫到實際值")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }
            }
        }
        .onAppear(perform: animateIn)
        .onChange(of: summaries.count) { _, _ in
            animateIn()
        }
    }

    private func animateIn() {
        progress = 0
        withAnimation(.easeOut(duration: 1.15)) {
            progress = 1
        }
    }
}

struct CategoryComparisonChartCard: View {
    let summaries: [TaipowerCategorySummary]
    @State private var progress: Double = 0

    private var chartData: [CategoryComparisonItem] {
        summaries
            .sorted { $0.totalGeneration > $1.totalGeneration }
            .prefix(6)
            .flatMap { summary in
                [
                    CategoryComparisonItem(category: summary.category, series: "裝置容量", value: summary.totalCapacity),
                    CategoryComparisonItem(category: summary.category, series: "淨發電量", value: summary.totalGeneration)
                ]
            }
    }

    var body: some View {
        ChartPanelCard(
            title: "能源別容量 vs 發電量",
            subtitle: "長條越高，代表該分類的規模或輸出越大"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    LegendPill(color: TaipowerTheme.accent, title: "裝置容量")
                    LegendPill(color: TaipowerTheme.warning, title: "淨發電量")
                }

                Chart(chartData) { item in
                    BarMark(
                        x: .value("能源別", item.category),
                        y: .value(item.series, item.value * progress)
                    )
                    .position(by: .value("指標", item.series))
                    .foregroundStyle(item.series == "裝置容量" ? TaipowerTheme.accent : TaipowerTheme.warning)
                    .annotation(position: .top, alignment: .center) {
                        if progress > 0.65 {
                            Text(item.shortValue)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(TaipowerTheme.textSecondary)
                        }
                    }
                }
                .chartYScale(domain: 0...chartMaxY)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 6))
                }
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .frame(height: 280)
            }
        }
        .onAppear(perform: animateIn)
        .onChange(of: summaries.count) { _, _ in
            animateIn()
        }
    }

    private var chartMaxY: Double {
        let maxValue = chartData.map(\.value).max() ?? 0
        return max(100, maxValue * 1.15)
    }

    private func animateIn() {
        progress = 0
        withAnimation(.easeOut(duration: 1.15)) {
            progress = 1
        }
    }
}

struct TopUtilizationChartCard: View {
    let records: [TaipowerRecord]
    @State private var progress: Double = 0

    private var chartData: [UtilizationItem] {
        records.map {
            UtilizationItem(
                unitName: $0.unitName,
                value: $0.utilizationRate ?? 0,
                alertGroup: $0.alertGroup
            )
        }
    }

    var body: some View {
        ChartPanelCard(
            title: "機組利用率排行",
            subtitle: "從高到低看出今日最強與需注意的機組"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    LegendPill(color: TaipowerTheme.success, title: "正常")
                    LegendPill(color: TaipowerTheme.warning, title: "檢修")
                    LegendPill(color: TaipowerTheme.danger, title: "異常")
                }

                Chart(chartData) { item in
                    BarMark(
                        x: .value("利用率", item.value * progress),
                        y: .value("機組", item.unitName)
                    )
                    .foregroundStyle(item.barColor)
                    .annotation(position: .trailing, alignment: .leading) {
                        if progress > 0.55 {
                            Text(item.shortValue)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(TaipowerTheme.textSecondary)
                        }
                    }
                }
                .chartXScale(domain: 0...chartMaxX)
                .chartYAxis {
                    AxisMarks(position: .leading)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 5))
                }
                .frame(height: 300)
            }
        }
        .onAppear(perform: animateIn)
        .onChange(of: records.count) { _, _ in
            animateIn()
        }
    }

    private var chartMaxX: Double {
        let maxValue = chartData.map(\.value).max() ?? 0
        return max(100, maxValue * 1.15)
    }

    private func animateIn() {
        progress = 0
        withAnimation(.easeOut(duration: 1.15)) {
            progress = 1
        }
    }
}

struct ChartPanelCard<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(TaipowerTheme.textPrimary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(TaipowerTheme.textSecondary)
            }

            content
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
                .shadow(color: TaipowerTheme.shadow, radius: 14, x: 0, y: 8)
        )
    }
}

struct LegendPill: View {
    let color: Color
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(TaipowerTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Capsule(style: .continuous).fill(TaipowerTheme.cardStroke))
    }
}

private struct EnergyMixSlice: Identifiable {
    let id = UUID()
    let category: String
    let value: Double
    let color: Color
}

private struct CategoryComparisonItem: Identifiable {
    let id = UUID()
    let category: String
    let series: String
    let value: Double

    var shortValue: String {
        NumericExtractor.formatNumber(value, fractionDigits: 0)
    }
}

private struct UtilizationItem: Identifiable {
    let id = UUID()
    let unitName: String
    let value: Double
    let alertGroup: TaipowerAlertGroup?

    var shortValue: String {
        NumericExtractor.formatNumber(value, fractionDigits: 1) + "%"
    }

    var barColor: Color {
        switch alertGroup {
        case .maintenance:
            return TaipowerTheme.warning
        case .outage:
            return TaipowerTheme.danger
        case .special:
            return TaipowerTheme.success
        case .all, .none:
            return TaipowerTheme.accent
        }
    }
}

private extension TaipowerTheme {
    static var palette: [Color] {
        [
            accent,
            warning,
            success,
            danger,
            Color(red: 0.39, green: 0.36, blue: 0.90),
            Color(red: 0.12, green: 0.53, blue: 0.67)
        ]
    }

    static func palette(colorIndex index: Int) -> Color {
        palette[index % palette.count]
    }
}
