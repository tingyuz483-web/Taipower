import SwiftUI

struct TaipowerRootView: View {
    @StateObject private var viewModel = TaipowerViewModel()

    var body: some View {
        TabView {
            NavigationStack {
                OverviewTabView(viewModel: viewModel)
            }
            .tabItem {
                Label("總覽", systemImage: "bolt.fill")
            }

            NavigationStack {
                CategoryTabView(viewModel: viewModel)
            }
            .tabItem {
                Label("分類", systemImage: "square.grid.2x2.fill")
            }

            NavigationStack {
                AlertTabView(viewModel: viewModel)
            }
            .tabItem {
                Label("狀態", systemImage: "exclamationmark.triangle.fill")
            }

            NavigationStack {
                ChartsTabView(viewModel: viewModel)
            }
            .tabItem {
                Label("圖表", systemImage: "chart.bar.fill")
            }

            NavigationStack {
                RawTabView(viewModel: viewModel)
            }
            .tabItem {
                Label("明細", systemImage: "list.bullet.rectangle.fill")
            }
        }
        .tint(TaipowerTheme.accent)
    }
}

struct OverviewTabView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DashboardHeaderView(
                    title: "台電即時發電總覽",
                    subtitle: viewModel.displayDateTime,
                    loadState: viewModel.loadState
                )

                if viewModel.isLoaded {
                    StatsGridView(viewModel: viewModel)
                    TrendHighlightsView(viewModel: viewModel)
                    SummaryAlertView(viewModel: viewModel)
                } else {
                    LoadStateView(loadState: viewModel.loadState) {
                        viewModel.loadSnapshot()
                    }
                }
            }
            .padding(16)
        }
        .background(TaipowerBackground())
        .navigationTitle("總覽")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CategoryTabView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DashboardHeaderView(
                    title: "能源分類",
                    subtitle: "依裝置容量、發電量與利用率檢視",
                    loadState: viewModel.loadState
                )

                if viewModel.isLoaded {
                    Picker("排序", selection: $viewModel.categorySort) {
                        ForEach(TaipowerSortOption.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: viewModel.categorySort) { _, _ in
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) { }
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                        ForEach(viewModel.categorySummaries) { summary in
                            NavigationLink {
                                CategoryDetailView(
                                    viewModel: viewModel,
                                    summary: summary
                                )
                            } label: {
                                CategorySummaryCard(summary: summary)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                        }
                    }
                } else {
                    LoadStateView(loadState: viewModel.loadState) {
                        viewModel.loadSnapshot()
                    }
                }
            }
            .padding(16)
        }
        .background(TaipowerBackground())
        .navigationTitle("分類")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AlertTabView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DashboardHeaderView(
                    title: "運轉狀態",
                    subtitle: "檢修、停機、故障與特殊運轉一覽",
                    loadState: viewModel.loadState
                )

                if viewModel.isLoaded {
                    AlertSummaryGrid(viewModel: viewModel)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(TaipowerAlertGroup.allCases) { group in
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                        viewModel.alertFilter = group
                                    }
                                } label: {
                                    Text(group.rawValue)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(viewModel.alertFilter == group ? .white : TaipowerTheme.textPrimary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .background(
                                            Capsule(style: .continuous)
                                                .fill(viewModel.alertFilter == group ? TaipowerTheme.accent : TaipowerTheme.cardStroke)
                                        )
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    let alerts = viewModel.filteredAlerts()
                    if alerts.isEmpty {
                        EmptyStateView(
                            title: "目前沒有異常項目",
                            message: "此篩選條件下沒有需要注意的機組。",
                            systemImage: "checkmark.seal.fill"
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(alerts) { record in
                                NavigationLink {
                                    UnitDetailView(record: record)
                                } label: {
                                    AlertRowView(record: record)
                                }
                                .buttonStyle(PressScaleButtonStyle())
                            }
                        }
                    }
                } else {
                    LoadStateView(loadState: viewModel.loadState) {
                        viewModel.loadSnapshot()
                    }
                }
            }
            .padding(16)
        }
        .background(TaipowerBackground())
        .navigationTitle("狀態")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RawTabView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        List {
            Section {
                DashboardHeaderView(
                    title: "原始資料明細",
                    subtitle: "依機組類型分組檢視",
                    loadState: viewModel.loadState
                )
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            if viewModel.isLoaded {
                ForEach(viewModel.orderedCategories, id: \.self) { category in
                    Section {
                        let records = viewModel.records(in: category)
                        if let summary = viewModel.categorySummary(for: category) {
                            NavigationLink {
                                CategoryDetailView(viewModel: viewModel, summary: summary)
                            } label: {
                                CategoryCompactHeader(summary: summary)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .listRowBackground(Color.clear)
                        }

                        ForEach(records) { record in
                            NavigationLink {
                                UnitDetailView(record: record)
                            } label: {
                                RawRowView(record: record)
                            }
                            .buttonStyle(PressScaleButtonStyle())
                            .listRowBackground(Color.clear)
                        }
                    } header: {
                        Text(category)
                            .font(.headline)
                            .foregroundStyle(TaipowerTheme.textPrimary)
                    }
                }
            } else {
                Section {
                    LoadStateView(loadState: viewModel.loadState) {
                        viewModel.loadSnapshot()
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(TaipowerBackground())
        .navigationTitle("明細")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CategoryDetailView: View {
    @ObservedObject var viewModel: TaipowerViewModel
    let summary: TaipowerCategorySummary

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DashboardHeaderView(
                    title: summary.category,
                    subtitle: "共 \(summary.recordCount) 筆機組",
                    loadState: .loaded
                )

                StatsGridView(
                    cards: [
                        MetricCardModel(title: "裝置容量", value: summary.totalCapacity, suffix: " MW", icon: "dial.max.fill", accent: .blue, fractionDigits: 1),
                        MetricCardModel(title: "淨發電量", value: summary.totalGeneration, suffix: " MW", icon: "bolt.fill", accent: .orange, fractionDigits: 1),
                        MetricCardModel(title: "利用率", value: summary.utilizationRate ?? 0, suffix: "%", icon: "gauge.with.dots.needle.bottom.50percent", accent: .green, fractionDigits: 1),
                        MetricCardModel(title: "機組數", value: Double(summary.recordCount), suffix: "", icon: "number.circle.fill", accent: .purple, fractionDigits: 0)
                    ]
                )

                Picker("排序", selection: $viewModel.unitSort) {
                    ForEach(TaipowerSortOption.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: viewModel.unitSort) { _, _ in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) { }
                }

                LazyVStack(spacing: 12) {
                    ForEach(viewModel.sortedUnits(in: summary.category)) { record in
                        NavigationLink {
                            UnitDetailView(record: record)
                        } label: {
                            UnitRowView(record: record)
                        }
                        .buttonStyle(PressScaleButtonStyle())
                    }
                }
            }
            .padding(16)
        }
        .background(TaipowerBackground())
        .navigationTitle(summary.category)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct UnitDetailView: View {
    let record: TaipowerRecord

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DashboardHeaderView(
                    title: record.unitName,
                    subtitle: record.category,
                    loadState: .loaded
                )

                StatsGridView(
                    cards: [
                        MetricCardModel(title: "裝置容量", value: record.installedCapacity, suffix: " MW", icon: "dial.max.fill", accent: .blue, fractionDigits: 1),
                        MetricCardModel(title: "淨發電量", value: record.netGeneration, suffix: " MW", icon: "bolt.fill", accent: .orange, fractionDigits: 1),
                        MetricCardModel(title: "利用率", value: record.utilizationRate, suffix: "%", icon: "gauge.with.dots.needle.bottom.50percent", accent: .green, fractionDigits: 1),
                        MetricCardModel(title: "狀態", value: nil, suffix: "", icon: "info.circle.fill", accent: .purple, fractionDigits: 0, textValue: record.note.isEmpty ? "正常" : record.note)
                    ]
                )

                if !record.note.isEmpty {
                    InfoPanelView(
                        title: "備註",
                        message: record.note,
                        systemImage: record.alertGroup == nil ? "note.text" : "exclamationmark.triangle.fill",
                        accent: record.alertGroup == nil ? TaipowerTheme.accent : TaipowerTheme.warning
                    )
                }

                InfoPanelView(
                    title: "資料說明",
                    message: record.isSubtotal ? "這是一筆分類小計，適合做能源別彙總比較。" : "這是一筆單一機組資料，可用於裝置容量、發電量與利用率檢視。",
                    systemImage: record.isSubtotal ? "sum" : "server.rack"
                )
            }
            .padding(16)
        }
        .background(TaipowerBackground())
        .navigationTitle("機組詳情")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct DashboardHeaderView: View {
    let title: String
    let subtitle: String
    let loadState: LoadState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(TaipowerTheme.textPrimary)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }

                Spacer()

                Image(systemName: loadStateIcon)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(TaipowerTheme.accent)
            }

            if case .failed(let message) = loadState {
                Text(message)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(TaipowerTheme.warning)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
                .shadow(color: TaipowerTheme.shadow, radius: 18, x: 0, y: 10)
        )
    }

    private var loadStateIcon: String {
        switch loadState {
        case .loading: return "clock.arrow.2.circlepath"
        case .loaded: return "wave.3.right"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }
}

struct StatsGridView: View {
    let cards: [MetricCardModel]

    init(viewModel: TaipowerViewModel) {
        self.cards = [
            MetricCardModel(title: "總發電量", value: viewModel.totalGeneration, suffix: " MW", icon: "bolt.fill", accent: .orange, fractionDigits: 1),
            MetricCardModel(title: "總裝置容量", value: viewModel.totalCapacity, suffix: " MW", icon: "dial.max.fill", accent: .blue, fractionDigits: 1),
            MetricCardModel(title: "整體利用率", value: viewModel.overallUtilizationRate, suffix: "%", icon: "gauge.with.dots.needle.bottom.50percent", accent: .green, fractionDigits: 1),
            MetricCardModel(title: "運轉機組", value: Double(viewModel.activeUnitCount), suffix: "", icon: "checkmark.seal.fill", accent: .purple, fractionDigits: 0)
        ]
    }

    init(cards: [MetricCardModel]) {
        self.cards = cards
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
            ForEach(cards) { card in
                MetricCardView(model: card)
            }
        }
    }
}

struct TrendHighlightsView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitleView(title: "高表現機組")
            LazyVStack(spacing: 10) {
                ForEach(viewModel.topGenerationRecords.prefix(4)) { record in
                    NavigationLink {
                        UnitDetailView(record: record)
                    } label: {
                        UnitRowView(record: record)
                    }
                    .buttonStyle(PressScaleButtonStyle())
                }
            }
        }
    }
}

struct SummaryAlertView: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitleView(title: "狀態摘要")
            HStack(spacing: 12) {
                SmallStatPill(title: "檢修", value: Double(viewModel.maintenanceRecords.count), color: TaipowerTheme.warning)
                SmallStatPill(title: "故障", value: Double(viewModel.outageRecords.count), color: TaipowerTheme.danger)
                SmallStatPill(title: "特殊", value: Double(viewModel.specialRecords.count), color: TaipowerTheme.success)
            }
        }
    }
}

struct AlertSummaryGrid: View {
    @ObservedObject var viewModel: TaipowerViewModel

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            MetricCardView(model: MetricCardModel(title: "異常總數", value: Double(viewModel.alertRecords.count), suffix: "", icon: "exclamationmark.triangle.fill", accent: .red, fractionDigits: 0))
            MetricCardView(model: MetricCardModel(title: "檢修/歲修", value: Double(viewModel.maintenanceRecords.count), suffix: "", icon: "wrench.and.screwdriver.fill", accent: .orange, fractionDigits: 0))
            MetricCardView(model: MetricCardModel(title: "故障/停機", value: Double(viewModel.outageRecords.count), suffix: "", icon: "bolt.slash.fill", accent: .red, fractionDigits: 0))
            MetricCardView(model: MetricCardModel(title: "特殊運轉", value: Double(viewModel.specialRecords.count), suffix: "", icon: "sparkles", accent: .green, fractionDigits: 0))
        }
    }
}

struct CategorySummaryCard: View {
    let summary: TaipowerCategorySummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.category)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(TaipowerTheme.textPrimary)
                        .lineLimit(2)
                    Text("\(summary.recordCount) 筆機組")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }
                Spacer()
                Image(systemName: "circle.grid.2x2.fill")
                    .foregroundStyle(TaipowerTheme.accent)
            }

            VStack(alignment: .leading, spacing: 10) {
                metricLine(label: "發電量", value: summary.totalGeneration, suffix: " MW", accent: .orange)
                metricLine(label: "容量", value: summary.totalCapacity, suffix: " MW", accent: .blue)
                metricLine(label: "利用率", value: summary.utilizationRate ?? 0, suffix: "%", accent: .green)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
                .shadow(color: TaipowerTheme.shadow, radius: 16, x: 0, y: 10)
        )
    }

    private func metricLine(label: String, value: Double, suffix: String, accent: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(TaipowerTheme.textSecondary)
            Spacer()
            HStack(spacing: 4) {
                AnimatedCounterText(value: value, fractionDigits: suffix == "%" ? 1 : 1)
                Text(suffix)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(TaipowerTheme.textPrimary)
        }
    }
}

struct CategoryCompactHeader: View {
    let summary: TaipowerCategorySummary

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(summary.category)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(TaipowerTheme.textPrimary)
                    .lineLimit(2)
                Text("\(summary.recordCount) 筆機組")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TaipowerTheme.textSecondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                AnimatedCounterText(value: summary.totalGeneration, fractionDigits: 1)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(TaipowerTheme.accent)
                Text("MW")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TaipowerTheme.textSecondary)
            }
        }
        .padding(.vertical, 6)
    }
}

struct UnitRowView: View {
    let record: TaipowerRecord

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(record.alertGroup == nil ? TaipowerTheme.accent.opacity(0.18) : TaipowerTheme.warning.opacity(0.2))
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 4) {
                Text(record.unitName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(TaipowerTheme.textPrimary)
                    .lineLimit(1)
                Text(record.category)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TaipowerTheme.textSecondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    AnimatedCounterText(value: record.netGeneration ?? 0, fractionDigits: 1)
                        .foregroundStyle(TaipowerTheme.textPrimary)
                    Text("MW")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }
                HStack(spacing: 4) {
                    AnimatedCounterText(value: record.utilizationRate ?? 0, fractionDigits: 1)
                        .foregroundStyle(TaipowerTheme.textPrimary)
                    Text("%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
                .shadow(color: TaipowerTheme.shadow, radius: 10, x: 0, y: 6)
        )
    }
}

struct AlertRowView: View {
    let record: TaipowerRecord

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(alertColor.opacity(0.18))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: alertIcon)
                        .foregroundStyle(alertColor)
                )

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(record.unitName)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(TaipowerTheme.textPrimary)
                        Text(record.category)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(TaipowerTheme.textSecondary)
                    }
                    Spacer()
                    Text(record.alertGroup?.rawValue ?? "異常")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(alertColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule(style: .continuous).fill(alertColor.opacity(0.14)))
                }

                if !record.note.isEmpty {
                    Text(record.note)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textPrimary)
                }

                HStack(spacing: 14) {
                    statPill(label: "發電量", value: record.netGeneration, suffix: " MW")
                    statPill(label: "利用率", value: record.utilizationRate, suffix: "%")
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
                .shadow(color: TaipowerTheme.shadow, radius: 10, x: 0, y: 6)
        )
    }

    private var alertColor: Color {
        switch record.alertGroup {
        case .maintenance: return TaipowerTheme.warning
        case .outage: return TaipowerTheme.danger
        case .special: return TaipowerTheme.success
        case .all, .none: return TaipowerTheme.accent
        }
    }

    private var alertIcon: String {
        switch record.alertGroup {
        case .maintenance: return "wrench.and.screwdriver.fill"
        case .outage: return "bolt.slash.fill"
        case .special: return "sparkles"
        case .all, .none: return "info.circle.fill"
        }
    }

    private func statPill(label: String, value: Double?, suffix: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .foregroundStyle(TaipowerTheme.textSecondary)
            AnimatedCounterText(value: value ?? 0, fractionDigits: 1)
                .foregroundStyle(TaipowerTheme.textPrimary)
            Text(suffix)
                .foregroundStyle(TaipowerTheme.textSecondary)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule(style: .continuous).fill(TaipowerTheme.cardStroke))
    }
}

struct RawRowView: View {
    let record: TaipowerRecord

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(record.unitName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(TaipowerTheme.textPrimary)
                    .lineLimit(1)
                Text(record.note.isEmpty ? record.category : "\(record.category) · \(record.note)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TaipowerTheme.textSecondary)
                    .lineLimit(2)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    AnimatedCounterText(value: record.installedCapacity ?? 0, fractionDigits: 1)
                    Text("MW")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }
                HStack(spacing: 4) {
                    AnimatedCounterText(value: record.netGeneration ?? 0, fractionDigits: 1)
                    Text("MW")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(TaipowerTheme.textSecondary)
                }
            }
            .font(.subheadline.weight(.bold))
            .foregroundStyle(TaipowerTheme.textPrimary)
        }
        .padding(.vertical, 6)
    }
}

struct MetricCardModel: Identifiable {
    let id = UUID()
    let title: String
    let value: Double?
    let suffix: String
    let icon: String
    let accent: Color
    let fractionDigits: Int
    let textValue: String?

    init(title: String, value: Double?, suffix: String, icon: String, accent: Color, fractionDigits: Int, textValue: String? = nil) {
        self.title = title
        self.value = value
        self.suffix = suffix
        self.icon = icon
        self.accent = accent
        self.fractionDigits = fractionDigits
        self.textValue = textValue
    }
}

struct MetricCardView: View {
    let model: MetricCardModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(model.accent.opacity(0.16))
                    .frame(width: 38, height: 38)
                    .overlay(
                        Image(systemName: model.icon)
                            .foregroundStyle(model.accent)
                    )
                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(model.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(TaipowerTheme.textSecondary)
                if let textValue = model.textValue {
                    Text(textValue)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(TaipowerTheme.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        AnimatedCounterText(value: model.value ?? 0, fractionDigits: model.fractionDigits)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(TaipowerTheme.textPrimary)
                        Text(model.suffix)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(TaipowerTheme.textSecondary)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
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

struct AnimatedCounterText: View {
    let value: Double
    let fractionDigits: Int

    @State private var animatedValue: Double = 0

    var body: some View {
        Text(formattedValue)
            .contentTransition(.numericText())
            .monospacedDigit()
            .onAppear {
                animatedValue = 0
                withAnimation(.easeOut(duration: 1.15)) {
                    animatedValue = value
                }
            }
            .onChange(of: value) { _, newValue in
                animatedValue = 0
                withAnimation(.easeOut(duration: 1.15)) {
                    animatedValue = newValue
                }
            }
    }

    private var formattedValue: String {
        NumericExtractor.formatNumber(animatedValue, fractionDigits: fractionDigits)
    }
}

struct LoadStateView: View {
    let loadState: LoadState
    let retryAction: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: iconName)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(TaipowerTheme.accent)
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(TaipowerTheme.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(TaipowerTheme.textSecondary)
                .multilineTextAlignment(.center)
            Button("重新載入") {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                    retryAction()
                }
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
        )
    }

    private var iconName: String {
        switch loadState {
        case .loading: return "clock.arrow.2.circlepath"
        case .loaded: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var title: String {
        switch loadState {
        case .loading: return "正在載入資料"
        case .loaded: return "資料載入完成"
        case .failed: return "資料載入失敗"
        }
    }

    private var message: String {
        switch loadState {
        case .loading: return "正在讀取台電 JSON 資料，請稍候。"
        case .loaded: return "資料已準備完成，可切換分頁查看。"
        case .failed(let message): return message
        }
    }
}

struct EmptyStateView: View {
    let title: String
    let message: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(TaipowerTheme.accent)
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(TaipowerTheme.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(TaipowerTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
        )
    }
}

struct InfoPanelView: View {
    let title: String
    let message: String
    let systemImage: String
    var accent: Color = TaipowerTheme.accent

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(accent.opacity(0.16))
                .frame(width: 42, height: 42)
                .overlay(
                    Image(systemName: systemImage)
                        .foregroundStyle(accent)
                )
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(TaipowerTheme.textPrimary)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(TaipowerTheme.textSecondary)
            }
            Spacer()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(TaipowerTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(TaipowerTheme.cardStroke, lineWidth: 1)
                )
        )
    }
}

struct SectionTitleView: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.headline.weight(.bold))
            .foregroundStyle(TaipowerTheme.textPrimary)
    }
}

struct SmallStatPill: View {
    let title: String
    let value: Double
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .foregroundStyle(TaipowerTheme.textSecondary)
            AnimatedCounterText(value: value, fractionDigits: 0)
                .foregroundStyle(color)
            Text("筆")
                .foregroundStyle(TaipowerTheme.textSecondary)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Capsule(style: .continuous).fill(color.opacity(0.14)))
    }
}

struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                Capsule(style: .continuous)
                    .fill(TaipowerTheme.accent)
                    .shadow(color: TaipowerTheme.shadow, radius: 10, x: 0, y: 6)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

struct TaipowerBackground: View {
    var body: some View {
        LinearGradient(
            colors: [TaipowerTheme.backgroundTop, TaipowerTheme.backgroundBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Circle()
                .fill(TaipowerTheme.accent.opacity(0.12))
                .frame(width: 220, height: 220)
                .blur(radius: 30)
                .offset(x: 90, y: -40)
        }
        .overlay(alignment: .bottomLeading) {
            Circle()
                .fill(TaipowerTheme.warning.opacity(0.12))
                .frame(width: 200, height: 200)
                .blur(radius: 32)
                .offset(x: -70, y: 70)
        }
    }
}

enum TaipowerTheme {
    static let accent = Color(red: 0.08, green: 0.39, blue: 0.82)
    static let warning = Color(red: 0.96, green: 0.62, blue: 0.16)
    static let danger = Color(red: 0.86, green: 0.23, blue: 0.22)
    static let success = Color(red: 0.12, green: 0.64, blue: 0.38)

    static let backgroundTop = Color(red: 0.96, green: 0.98, blue: 1.0)
    static let backgroundBottom = Color(red: 0.92, green: 0.95, blue: 0.99)

    static let cardBackground = Color.white.opacity(0.82)
    static let cardStroke = Color.black.opacity(0.08)
    static let textPrimary = Color(red: 0.10, green: 0.13, blue: 0.18)
    static let textSecondary = Color(red: 0.39, green: 0.44, blue: 0.53)
    static let shadow = Color.black.opacity(0.08)
}
