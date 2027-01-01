import Foundation

enum Fmt {
    static func int(_ v: Double?) -> String {
        v.map { "\(Int($0.rounded()))" } ?? "--"
    }
    static func grouped(_ v: Double) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: v)) ?? "\(Int(v))"
    }
    static func oneDecimal(_ v: Double?) -> String {
        v.map { String(format: "%.1f", $0) } ?? "--"
    }
    static func hoursMinutes(_ hours: Double) -> String {
        let total = Int((hours * 60).rounded())
        return "\(total / 60)小时\(total % 60)分钟"
    }
    static func relative(_ date: Date?) -> String {
        guard let date else { return "" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.unitsStyle = .short
        return f.localizedString(for: date, relativeTo: Date())
    }
}
