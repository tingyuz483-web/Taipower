import Foundation

struct TaipowerSnapshot: Decodable {
    let dateTime: String
    let aaData: [TaipowerRecord]

    enum CodingKeys: String, CodingKey {
        case dateTime = "DateTime"
        case aaData
    }

    var displayDateTime: String {
        dateTime.replacingOccurrences(of: "T", with: " ")
    }
}

struct TaipowerRecord: Decodable, Identifiable {
    let id: UUID
    let categoryRaw: String
    let unitNameRaw: String
    let installedCapacityRaw: String
    let netGenerationRaw: String
    let utilizationRaw: String
    let noteRaw: String

    enum CodingKeys: String, CodingKey {
        case categoryRaw = "機組類型"
        case unitNameRaw = "機組名稱"
        case installedCapacityRaw = "裝置容量(MW)"
        case netGenerationRaw = "淨發電量(MW)"
        case utilizationRaw = "淨發電量/裝置容量比(%)"
        case noteRaw = "備註"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = UUID()
        categoryRaw = try container.decode(String.self, forKey: .categoryRaw)
        unitNameRaw = try container.decode(String.self, forKey: .unitNameRaw)
        installedCapacityRaw = try container.decode(String.self, forKey: .installedCapacityRaw)
        netGenerationRaw = try container.decode(String.self, forKey: .netGenerationRaw)
        utilizationRaw = try container.decode(String.self, forKey: .utilizationRaw)
        noteRaw = try container.decode(String.self, forKey: .noteRaw)
    }

    var category: String {
        categoryRaw.cleanedText
    }

    var unitName: String {
        unitNameRaw.cleanedText
    }

    var installedCapacity: Double? {
        NumericExtractor.doubleValue(from: installedCapacityRaw)
    }

    var netGeneration: Double? {
        NumericExtractor.doubleValue(from: netGenerationRaw)
    }

    var utilizationRate: Double? {
        NumericExtractor.doubleValue(from: utilizationRaw)
    }

    var note: String {
        noteRaw.cleanedText
    }

    var isSubtotal: Bool {
        unitName.contains("小計")
    }

    var alertGroup: TaipowerAlertGroup? {
        TaipowerAlertGroup(note: note, netGeneration: netGeneration, isSubtotal: isSubtotal)
    }

    var displayCapacity: String {
        NumericExtractor.formattedValue(from: installedCapacityRaw, fractionDigits: 1)
    }

    var displayGeneration: String {
        NumericExtractor.formattedValue(from: netGenerationRaw, fractionDigits: 1)
    }

    var displayUtilization: String {
        NumericExtractor.formattedPercentage(from: utilizationRaw)
    }
}

struct TaipowerCategorySummary: Identifiable {
    let id = UUID()
    let category: String
    let records: [TaipowerRecord]
    let totalCapacity: Double
    let totalGeneration: Double
    let utilizationRate: Double?
    let recordCount: Int
    let subtotalCapacityShare: Double?
    let subtotalGenerationShare: Double?

    var displayUtilization: String {
        NumericExtractor.formattedPercentage(utilizationRate)
    }
}

enum TaipowerAlertGroup: String, CaseIterable, Identifiable {
    case all = "全部"
    case maintenance = "檢修/歲修"
    case outage = "故障/停機"
    case special = "特殊運轉"

    var id: String { rawValue }

    init?(note: String, netGeneration: Double?, isSubtotal: Bool) {
        guard !isSubtotal else { return nil }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            if netGeneration == 0 {
                self = .special
                return
            }
            return nil
        }

        if trimmed.contains("歲修") || trimmed.contains("檢修") {
            self = .maintenance
        } else if trimmed.contains("故障") || trimmed.contains("停機") {
            self = .outage
        } else {
            self = .special
        }
    }

    var colorName: String {
        switch self {
        case .all: return "blue"
        case .maintenance: return "orange"
        case .outage: return "red"
        case .special: return "green"
        }
    }
}

enum TaipowerSortOption: String, CaseIterable, Identifiable {
    case generation = "發電量"
    case capacity = "裝置容量"
    case utilization = "利用率"
    case count = "筆數"

    var id: String { rawValue }
}

enum NumericExtractor {
    static func doubleValue(from text: String) -> Double? {
        let cleaned = text.cleanedText.replacingOccurrences(of: ",", with: "")
        guard !cleaned.isEmpty else { return nil }
        guard cleaned != "-", cleaned.uppercased() != "N/A" else { return nil }

        let pattern = #"[-+]?(?:\d+\.\d+|\d+|\.\d+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)),
              let range = Range(match.range, in: cleaned) else {
            return nil
        }

        return Double(cleaned[range])
    }

    static func formattedValue(from text: String, fractionDigits: Int) -> String {
        guard let value = doubleValue(from: text) else { return text.cleanedText.isEmpty ? "-" : text.cleanedText }
        return formatNumber(value, fractionDigits: fractionDigits)
    }

    static func formattedMW(_ value: Double?, fractionDigits: Int = 1) -> String {
        guard let value else { return "-" }
        return formatNumber(value, fractionDigits: fractionDigits)
    }

    static func formattedPercentage(from text: String) -> String {
        guard let value = doubleValue(from: text) else { return text.cleanedText.isEmpty ? "-" : text.cleanedText }
        return formatNumber(value, fractionDigits: 1) + "%"
    }

    static func formattedPercentage(_ value: Double?) -> String {
        guard let value else { return "-" }
        return formatNumber(value, fractionDigits: 1) + "%"
    }

    static func formatNumber(_ value: Double, fractionDigits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        formatter.groupingSeparator = ","
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}

extension String {
    var cleanedText: String {
        let strippedHTML = replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        let replacedEntities = strippedHTML
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
        return replacedEntities.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
