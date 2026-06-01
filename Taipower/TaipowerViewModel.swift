import Combine
import Foundation
import SwiftUI

@MainActor
final class TaipowerViewModel: ObservableObject {
    @Published private(set) var loadState: LoadState = .loading
    @Published private(set) var snapshot: TaipowerSnapshot?
    @Published var alertFilter: TaipowerAlertGroup = .all
    @Published var categorySort: TaipowerSortOption = .generation
    @Published var unitSort: TaipowerSortOption = .generation

    init() {
        loadSnapshot()
    }

    func loadSnapshot() {
        loadState = .loading

        guard let url = Bundle.main.url(forResource: "data", withExtension: "json") else {
            loadState = .failed("找不到 data.json")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            snapshot = try decoder.decode(TaipowerSnapshot.self, from: data)
            loadState = .loaded
        } catch {
            loadState = .failed("資料解析失敗")
        }
    }

    var isLoaded: Bool {
        loadState == .loaded
    }

    var displayDateTime: String {
        snapshot?.displayDateTime ?? "讀取中"
    }

    var allRecords: [TaipowerRecord] {
        snapshot?.aaData ?? []
    }

    var unitRecords: [TaipowerRecord] {
        allRecords.filter { !$0.isSubtotal }
    }

    var subtotalRecords: [TaipowerRecord] {
        allRecords.filter { $0.isSubtotal }
    }

    var totalCapacity: Double {
        unitRecords.compactMap(\.installedCapacity).reduce(0, +)
    }

    var totalGeneration: Double {
        unitRecords.compactMap(\.netGeneration).reduce(0, +)
    }

    var overallUtilizationRate: Double {
        guard totalCapacity > 0 else { return 0 }
        return (totalGeneration / totalCapacity) * 100
    }

    var totalUnitCount: Int {
        unitRecords.count
    }

    var activeUnitCount: Int {
        unitRecords.filter { ($0.netGeneration ?? 0) > 0 }.count
    }

    var zeroGenerationCount: Int {
        unitRecords.filter { ($0.netGeneration ?? 0) == 0 }.count
    }

    var alertRecords: [TaipowerRecord] {
        unitRecords.filter { $0.alertGroup != nil }
    }

    var maintenanceRecords: [TaipowerRecord] {
        alertRecords.filter { $0.alertGroup == .maintenance }
    }

    var outageRecords: [TaipowerRecord] {
        alertRecords.filter { $0.alertGroup == .outage }
    }

    var specialRecords: [TaipowerRecord] {
        alertRecords.filter { $0.alertGroup == .special }
    }

    var topGenerationRecords: [TaipowerRecord] {
        unitRecords.sorted { ($0.netGeneration ?? 0) > ($1.netGeneration ?? 0) }
    }

    var topUtilizationRecords: [TaipowerRecord] {
        unitRecords.sorted { ($0.utilizationRate ?? 0) > ($1.utilizationRate ?? 0) }
    }

    var categorySummaries: [TaipowerCategorySummary] {
        let categories = orderedCategories
        return categories.compactMap { category in
            makeCategorySummary(for: category)
        }
        .sorted(by: categorySortComparator)
    }

    func records(in category: String) -> [TaipowerRecord] {
        allRecords.filter { $0.category == category && !$0.isSubtotal }
    }

    func categorySummary(for category: String) -> TaipowerCategorySummary? {
        makeCategorySummary(for: category)
    }

    func filteredAlerts() -> [TaipowerRecord] {
        switch alertFilter {
        case .all:
            return alertRecords
        case .maintenance:
            return maintenanceRecords
        case .outage:
            return outageRecords
        case .special:
            return specialRecords
        }
    }

    func sortedUnits(in category: String) -> [TaipowerRecord] {
        let records = self.records(in: category)
        switch unitSort {
        case .generation:
            return records.sorted { ($0.netGeneration ?? 0) > ($1.netGeneration ?? 0) }
        case .capacity:
            return records.sorted { ($0.installedCapacity ?? 0) > ($1.installedCapacity ?? 0) }
        case .utilization:
            return records.sorted { ($0.utilizationRate ?? 0) > ($1.utilizationRate ?? 0) }
        case .count:
            return records
        }
    }

    var orderedCategories: [String] {
        var result: [String] = []
        for record in allRecords where !record.isSubtotal {
            if !result.contains(record.category) {
                result.append(record.category)
            }
        }
        return result
    }

    private func makeCategorySummary(for category: String) -> TaipowerCategorySummary? {
        let records = self.records(in: category)
        guard !records.isEmpty else { return nil }

        let subtotal = subtotalRecords.first { $0.category == category }
        let totalCapacity = records.compactMap(\.installedCapacity).reduce(0, +)
        let totalGeneration = records.compactMap(\.netGeneration).reduce(0, +)
        let utilization = totalCapacity > 0 ? (totalGeneration / totalCapacity) * 100 : nil
        let shareCapacity = subtotal.flatMap { NumericExtractor.doubleValue(from: $0.installedCapacityRaw.components(separatedBy: "(").dropFirst().joined(separator: "(")) }
        let shareGeneration = subtotal.flatMap { NumericExtractor.doubleValue(from: $0.netGenerationRaw.components(separatedBy: "(").dropFirst().joined(separator: "(")) }

        return TaipowerCategorySummary(
            category: category,
            records: records,
            totalCapacity: totalCapacity,
            totalGeneration: totalGeneration,
            utilizationRate: utilization,
            recordCount: records.count,
            subtotalCapacityShare: shareCapacity,
            subtotalGenerationShare: shareGeneration
        )
    }

    private var categorySortComparator: (TaipowerCategorySummary, TaipowerCategorySummary) -> Bool {
        switch categorySort {
        case .generation:
            return { $0.totalGeneration > $1.totalGeneration }
        case .capacity:
            return { $0.totalCapacity > $1.totalCapacity }
        case .utilization:
            return { ($0.utilizationRate ?? 0) > ($1.utilizationRate ?? 0) }
        case .count:
            return { $0.recordCount > $1.recordCount }
        }
    }
}

enum LoadState: Equatable {
    case loading
    case loaded
    case failed(String)
}
