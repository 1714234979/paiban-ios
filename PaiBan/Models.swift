import Foundation
import SwiftUI


enum DateUtil {
    static let calendar = Calendar(identifier: .gregorian)

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    /// 年月标题，如“2027年1月”。年份直接拼纯数字，绝不走带千分位分组符的
    static func yearMonthTitle(year: Int, month: Int) -> String {
        "\(year)年\(month)月"
    }

    static let fullFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f
    }()

    /// 本地日期时间，如“2026-11-27 15:36”（设置页节假日更新时间用）。
    static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = calendar
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    /// 不再每次调用都新建（ISO8601DateFormatter 新建不便宜，设置页每次显示更新时间都调一次）。
    private static let isoParserWithFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoParserPlain = ISO8601DateFormatter()

    /// ISO 时间戳（如服务端 holidaysUpdatedAt "2026-11-27T07:36:10.262Z"）转本地
    /// "yyyy-MM-dd HH:mm"；解析不出就原样截一段显示（FeedbackView.displayTime 同款兜底）。
    static func localDateTime(fromISO iso: String) -> String {
        let date = isoParserWithFraction.date(from: iso) ?? isoParserPlain.date(from: iso)
        guard let date else {
            return String(iso.prefix(16)).replacingOccurrences(of: "T", with: " ")
        }
        return dateTimeFormatter.string(from: date)
    }

    static func string(from date: Date) -> String { dayFormatter.string(from: date) }

    static func date(from string: String) -> Date? { dayFormatter.date(from: string) }

    static func yearMonth(of date: Date) -> (year: Int, month: Int) {
        let c = calendar.dateComponents([.year, .month], from: date)
        return (c.year ?? 2026, c.month ?? 1)
    }

    static func firstDayOfMonth(year: Int, month: Int) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: 1))
    }

    static func daysInMonth(year: Int, month: Int) -> Int {
        guard let first = firstDayOfMonth(year: year, month: month),
              let range = calendar.range(of: .day, in: .month, for: first) else { return 30 }
        return range.count
    }

    static func isLeapYear(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }

    /// 当月 1 号是星期几（0=周日 … 6=周六），日历从周日开始排。
    static func firstWeekday(year: Int, month: Int) -> Int {
        guard let first = firstDayOfMonth(year: year, month: month) else { return 0 }
        return calendar.component(.weekday, from: first) - 1
    }


    static func addingDays(_ date: Date, _ days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }

    static func weekdayCN(_ weekday: Int) -> String {
        ["周日", "周一", "周二", "周三", "周四", "周五", "周六"][weekday % 7]
    }

    static func weekdayCN(of date: Date) -> String {
        weekdayCN(calendar.component(.weekday, from: date) - 1)
    }

    /// 上个月（1.2.6 前工资页默认显示上个月；1.2.6 起冷启动回当天，工资页默认显示当月）。
    static func lastMonth(from date: Date = Date()) -> (year: Int, month: Int) {
        let prev = (calendar.date(byAdding: .month, value: -1, to: date) ?? date)
        return yearMonth(of: prev)
    }
}


enum MoneyUtil {
    static func money(_ value: Double?) -> String {
        guard let value else { return "—" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return "¥" + (f.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value))
    }

    static func money0(_ value: Double?) -> String {
        guard let value else { return "—" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = 2
        return "¥" + (f.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value))
    }

    static func number(_ value: Double?, decimals: Int = 2) -> String {
        guard let value else { return "—" }
        return String(format: "%.\(decimals)f", value)
    }

    static func int(_ value: Int?) -> String {
        guard let value else { return "—" }
        return "\(value)"
    }
}


enum ShiftStyle {
    static func color(for shift: String) -> Color {
        switch shift {
        case "日班": return Color(red: 0.16, green: 0.65, blue: 0.32)
        case "中班": return Color(red: 0.92, green: 0.35, blue: 0.45)
        case "早班": return Color(red: 0.55, green: 0.40, blue: 0.85)
        case "休息": return Color(red: 0.10, green: 0.65, blue: 0.65)
        // 1.2.7.002：12h 白班深蓝、夜班藏青；6h 前夜深青、下午橙、早浅绿、后夜深紫；
        case "白班": return Color(red: 0.20, green: 0.45, blue: 0.85)
        case "夜班": return Color(red: 0.15, green: 0.25, blue: 0.60)
        case "前夜": return Color(red: 0.10, green: 0.50, blue: 0.60)
        case "下午": return Color(red: 0.95, green: 0.55, blue: 0.15)
        case "早": return Color(red: 0.35, green: 0.75, blue: 0.35)
        case "后夜": return Color(red: 0.45, green: 0.30, blue: 0.70)
        case "第一班": return Color(red: 0.20, green: 0.35, blue: 0.70)
        case "第二班": return Color(red: 0.25, green: 0.70, blue: 0.40)
        case "第三班": return Color(red: 0.90, green: 0.55, blue: 0.20)
        case "第四班": return Color(red: 0.85, green: 0.30, blue: 0.40)
        default: return .gray
        }
    }

    static func background(for shift: String) -> Color {
        color(for: shift).opacity(0.14)
    }

    static func timeRange(for shift: String) -> String {
        switch shift {
        case "日班": return "08:00–16:00"
        case "中班": return "16:00–24:00"
        case "早班": return "00:00–08:00"
        case "休息": return "休息"
        case "白班": return "08:00–20:00"
        case "夜班": return "20:00–次日 08:00"
        case "前夜": return "20:00–02:00"
        case "下午": return "14:00–20:00"
        case "早": return "08:00–14:00"
        case "后夜": return "02:00–08:00"
        case "第一班": return "00:00–06:00"
        case "第二班": return "06:00–12:00"
        case "第三班": return "12:00–18:00"
        case "第四班": return "18:00–24:00"
        case "早中班": return "00:00–08:00 + 16:00–24:00"
        case "日中班": return "08:00–16:00 + 16:00–24:00"
        default: return shift
        }
    }

    static func parts(of shift: String) -> [String] {
        switch shift {
        case "早中班": return ["早班", "中班"]
        case "日中班": return ["日班", "中班"]
        case "早日班": return ["早班", "日班"]
        default: return [shift]
        }
    }

    static func combined(_ parts: [String]) -> String {
        let comps = parts.filter { $0 != "休息" }
        if comps.isEmpty { return "休息" }
        if comps.count == 1 { return comps[0] }
        let order = ["早班", "日班", "中班"]
        let sorted = comps.sorted { (order.firstIndex(of: $0) ?? 99) < (order.firstIndex(of: $1) ?? 99) }
        return sorted.map { String($0.prefix(1)) }.joined() + "班"
    }

    static func isDouble(_ shift: String) -> Bool {
        shift == "早中班" || shift == "日中班" || shift == "早日班"
    }

    /// 与服务端 core.subtractShift 同口径。
    static func subtract(combo: String, own: String) -> String {
        let ownParts = Set(parts(of: own).filter { $0 != "休息" })
        let parts = parts(of: combo).filter { $0 != "休息" && !ownParts.contains($0) }
        return combined(parts)
    }

    static let allShifts = ["日班", "中班", "早班", "休息", "早中班", "日中班"]

    /// 请假类型（1.3.2.018：年假与年休假是同一种，合并去重，只留「年休假」，
    static let leaveTypes = ["事假", "病假", "年休假", "婚假", "产假", "调休"]
}

/// 四班 8 天循环（CONTRACT.md）：A/C/D 基准 2026-11-01，B 基准 2026-11-02。
enum TeamInfo {
    static let allTeams = ["A", "B", "C", "D"]

    static let cycles: [String: [String]] = [
        "A": ["早班", "早班", "休息", "日班", "日班", "中班", "中班", "休息"],
        "B": ["日班", "日班", "中班", "中班", "休息", "早班", "早班", "休息"],
        "C": ["日班", "中班", "中班", "休息", "早班", "早班", "休息", "日班"],
        "D": ["中班", "休息", "早班", "早班", "休息", "日班", "日班", "中班"],
    ]

    static let baseDates: [String: String] = [
        "A": "2026-11-01",
        "B": "2026-11-02",
        "C": "2026-11-01",
        "D": "2026-11-01",
    ]

    static func cycleText(team: String) -> String {
        (cycles[team] ?? []).map { shortName($0) }.joined(separator: " → ")
    }

    static func shortName(_ shift: String) -> String {
        switch shift {
        case "日班": return "日"
        case "中班": return "中"
        case "早班": return "早"
        case "休息": return "休"
        case "白班": return "白"
        case "夜班": return "夜"
        case "前夜": return "前"
        case "下午": return "午"
        case "早": return "早"
        case "后夜": return "后"
        case "第一班": return "一"
        case "第二班": return "二"
        case "第三班": return "三"
        case "第四班": return "四"
        default: return shift
        }
    }

    /// 班组显示名：有自定义班组名时用自定义名，否则用班组 ID（A/B/C/D）。
    static func displayName(team: String, teamNames: [String]? = nil) -> String {
        displayName(team: team, teamNames: teamNames, teamIds: allTeams)
    }

    /// 1.2.7.002：班组数跟着方式走，teamNames 按该方式的 teamIds 顺序排
    static func displayName(team: String, teamNames: [String]?, teamIds: [String]) -> String {
        guard let names = teamNames,
              let idx = teamIds.firstIndex(of: team),
              idx < names.count, !names[idx].isEmpty else { return team }
        return names[idx]
    }
}

// MARK: - 倒班方式（1.2.7.001，第 23 条）

/// 单班序列、4 个班各自的循环数组（长度 = 循环天数，基准日统一 2026-11-01）。
struct RotationMode: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var cycleDays: Int
    var shiftHours: Int
    var weeklyHours: Double
    var sequence: String
    var cycles: [String: [String]]
    var isAvailable: Bool
    var note: String?
    /// 1.2.7.002：该方式的班组 id（班组数跟着方式走，如五班三倒是 5 个）；
    var teamIds: [String] = ["A", "B", "C", "D"]
    var banSet: String = "8h"
    var pay: String = "8h"

    var isPayTBD: Bool { pay == "TBD" }

    var restDays: Int {
        (cycles[teamIds.first ?? "A"] ?? []).filter { $0 == "休息" }.count
    }

    /// 该方式下某班某天的班次（基准日 = 2026-11-01）。
    func shift(team: String, date: Date) -> String {
        guard let cycle = cycles[team], !cycle.isEmpty,
              let base = DateUtil.date(from: RotationModes.commonBaseDate) else { return "休息" }
        let startOfDay = DateUtil.calendar.startOfDay(for: date)
        let baseDay = DateUtil.calendar.startOfDay(for: base)
        let diff = DateUtil.calendar.dateComponents([.day], from: baseDay, to: startOfDay).day ?? 0
        let idx = ((diff % cycleDays) + cycleDays) % cycleDays
        return cycle[idx]
    }
}

enum RotationModes {
    /// 与现有 TeamInfo.cycles + 各班基准日逐日一致（已验算 2026-11 全月）。
    static let commonBaseDate = "2026-11-01"

    static let manualId = "manual"

    /// 幂等：已经是班次名时直接返回（本地 cycles 存的是班次名，服务端存的是码）。
    static func shiftName(for code: String) -> String {
        switch code {
        case "D", "日班": return "日班"
        case "M", "中班": return "中班"
        case "N", "早班": return "早班"
        case "W", "白班": return "白班"
        case "Y", "夜班": return "夜班"
        case "P", "前夜": return "前夜"
        case "F", "下午": return "下午"
        case "R", "早": return "早"
        case "L", "后夜": return "后夜"
        case "1", "第一班": return "第一班"
        case "2", "第二班": return "第二班"
        case "3", "第三班": return "第三班"
        case "4", "第四班": return "第四班"
        case "E": return "早班"
        default: return "休息"
        }
    }

    /// 班次名 → 班次码（手动排班存盘用；自定义班次码 X1… 直接透传）。
    static func shiftCode(for name: String) -> String {
        switch name {
        case "日班": return "D"
        case "中班": return "M"
        case "早班": return "N"
        case "白班": return "W"
        case "夜班": return "Y"
        case "前夜": return "P"
        case "下午": return "F"
        case "早": return "R"
        case "后夜": return "L"
        case "第一班": return "1"
        case "第二班": return "2"
        case "第三班": return "3"
        case "第四班": return "4"
        default: return "-"
        }
    }

    /// 四班三倒 5 种方式（A–E）。方式 A 是新用户默认推荐（最标准）。
    static let fourThree: [RotationMode] = [
        RotationMode(
            id: "4-3-a", name: "8天循环·连休式", cycleDays: 8, shiftHours: 8, weeklyHours: 42,
            sequence: "日日中中早早休休",
            cycles: [
                "A": ["日班", "日班", "中班", "中班", "早班", "早班", "休息", "休息"],
                "B": ["中班", "中班", "早班", "早班", "休息", "休息", "日班", "日班"],
                "C": ["早班", "早班", "休息", "休息", "日班", "日班", "中班", "中班"],
                "D": ["休息", "休息", "日班", "日班", "中班", "中班", "早班", "早班"],
            ],
            isAvailable: true, note: "6上2休，连休2天"
        ),
        RotationMode(
            id: "4-3-b", name: "8天循环·分休式", cycleDays: 8, shiftHours: 8, weeklyHours: 42,
            sequence: "早早休日日中中休",
            cycles: [
                "A": ["早班", "早班", "休息", "日班", "日班", "中班", "中班", "休息"],
                "B": ["休息", "日班", "日班", "中班", "中班", "休息", "早班", "早班"],
                "C": ["日班", "中班", "中班", "休息", "早班", "早班", "休息", "日班"],
                "D": ["中班", "休息", "早班", "早班", "休息", "日班", "日班", "中班"],
            ],
            isAvailable: true, note: "6上2休，休息日分开（现有方式）"
        ),
        RotationMode(
            id: "4-3-c", name: "12天循环·三三制", cycleDays: 12, shiftHours: 8, weeklyHours: 42,
            sequence: "日日日休中中中休早早早休",
            cycles: [
                "A": ["日班", "日班", "日班", "休息", "中班", "中班", "中班", "休息", "早班", "早班", "早班", "休息"],
                "B": ["休息", "中班", "中班", "中班", "休息", "早班", "早班", "早班", "休息", "日班", "日班", "日班"],
                "C": ["中班", "休息", "早班", "早班", "早班", "休息", "日班", "日班", "日班", "休息", "中班", "中班"],
                "D": ["早班", "早班", "休息", "日班", "日班", "日班", "休息", "中班", "中班", "中班", "休息", "早班"],
            ],
            isAvailable: true, note: "9上3休，每上3天休1天"
        ),
        RotationMode(
            id: "4-3-d", name: "12天循环·九三制", cycleDays: 12, shiftHours: 8, weeklyHours: 42,
            sequence: "日日日中中中早早早休休休",
            cycles: [
                "A": ["日班", "日班", "日班", "中班", "中班", "中班", "早班", "早班", "早班", "休息", "休息", "休息"],
                "B": ["中班", "中班", "中班", "早班", "早班", "早班", "休息", "休息", "休息", "日班", "日班", "日班"],
                "C": ["早班", "早班", "早班", "休息", "休息", "休息", "日班", "日班", "日班", "中班", "中班", "中班"],
                "D": ["休息", "休息", "休息", "日班", "日班", "日班", "中班", "中班", "中班", "早班", "早班", "早班"],
            ],
            isAvailable: true, note: "9上3休，连休3天"
        ),
        RotationMode(
            id: "4-3-e", name: "4天循环", cycleDays: 4, shiftHours: 8, weeklyHours: 42,
            sequence: "早日中休",
            cycles: [
                "A": ["早班", "日班", "中班", "休息"],
                "B": ["日班", "中班", "休息", "早班"],
                "C": ["中班", "休息", "早班", "日班"],
                "D": ["休息", "早班", "日班", "中班"],
            ],
            isAvailable: true, note: "3上1休，每4天只休1天"
        ),
    ]

    // 1.2.7.002：新增 15 种倒班方式（循环表已逐日验算，见 derive_modes.py）。
    static let moreModes: [RotationMode] = [
        RotationMode(
            id: "5-3-a", name: "五班三倒 · 10天循环", cycleDays: 10, shiftHours: 8, weeklyHours: 33.6,
            sequence: "日日中中休早早休休休",
            cycles: [
                "A": ["日班", "日班", "中班", "中班", "休息", "早班", "早班", "休息", "休息", "休息"],
                "B": ["中班", "中班", "休息", "早班", "早班", "休息", "休息", "休息", "日班", "日班"],
                "C": ["休息", "早班", "早班", "休息", "休息", "休息", "日班", "日班", "中班", "中班"],
                "D": ["早班", "休息", "休息", "休息", "日班", "日班", "中班", "中班", "休息", "早班"],
                "E": ["休息", "休息", "日班", "日班", "中班", "中班", "休息", "早班", "早班", "休息"]
            ],
            isAvailable: true,
            note: "每班 6 上 4 休；每天 1 日 1 中 1 早 2 休；替班最容易",
            teamIds: ["A", "B", "C", "D", "E"],
            banSet: "8h", pay: "8h"
        ),
        RotationMode(
            id: "4-2-a", name: "四班两倒 · 8天做二休二", cycleDays: 8, shiftHours: 12, weeklyHours: 42,
            sequence: "白白休休夜夜休休",
            cycles: [
                "A": ["白班", "白班", "休息", "休息", "夜班", "夜班", "休息", "休息"],
                "B": ["夜班", "夜班", "休息", "休息", "白班", "白班", "休息", "休息"],
                "C": ["休息", "休息", "白班", "白班", "休息", "休息", "夜班", "夜班"],
                "D": ["休息", "休息", "夜班", "夜班", "休息", "休息", "白班", "白班"]
            ],
            isAvailable: true,
            note: "白班 08–20 / 夜班 20–次日 08；夜班后休 48 小时",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "4-2-b", name: "四班两倒 · 4天循环", cycleDays: 4, shiftHours: 12, weeklyHours: 42,
            sequence: "白夜休休",
            cycles: [
                "A": ["白班", "夜班", "休息", "休息"],
                "B": ["夜班", "休息", "休息", "白班"],
                "C": ["休息", "休息", "白班", "夜班"],
                "D": ["休息", "白班", "夜班", "休息"]
            ],
            isAvailable: true,
            note: "白班 08–20 / 夜班 20–次日 08；两天一循环",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "4-2-c", name: "四班两倒 · 12天做三休三", cycleDays: 12, shiftHours: 12, weeklyHours: 42,
            sequence: "白白白休休休夜夜夜休休休",
            cycles: [
                "A": ["白班", "白班", "白班", "休息", "休息", "休息", "夜班", "夜班", "夜班", "休息", "休息", "休息"],
                "B": ["夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "休息", "休息", "休息"],
                "C": ["休息", "休息", "休息", "白班", "白班", "白班", "休息", "休息", "休息", "夜班", "夜班", "夜班"],
                "D": ["休息", "休息", "休息", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班"]
            ],
            isAvailable: true,
            note: "白班 08–20 / 夜班 20–次日 08；连上 3 天",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "4-2-d1", name: "四班两倒 · 8天做四休四（单班种）", cycleDays: 8, shiftHours: 12, weeklyHours: 42,
            sequence: "白白白白休休休休",
            cycles: [
                "A": ["白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息"],
                "B": ["夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "休息"],
                "C": ["休息", "休息", "休息", "休息", "白班", "白班", "白班", "白班"],
                "D": ["休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班"]
            ],
            isAvailable: true,
            note: "单班种：A 班只上白班、B 班只上夜班，长期单一班次",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "4-2-d2", name: "四班两倒 · 16天做四休四（昼夜交替）", cycleDays: 16, shiftHours: 12, weeklyHours: 42,
            sequence: "白白白白休休休休夜夜夜夜休休休休",
            cycles: [
                "A": ["白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "休息"],
                "B": ["夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "休息", "白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息"],
                "C": ["休息", "休息", "休息", "休息", "白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班"],
                "D": ["休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "休息", "白班", "白班", "白班", "白班"]
            ],
            isAvailable: true,
            note: "白班 08–20 / 夜班 20–次日 08；连上 4 天",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "3-2-a", name: "三班二倒 · 6天循环", cycleDays: 6, shiftHours: 12, weeklyHours: 56,
            sequence: "白白夜夜休休",
            cycles: [
                "A": ["白班", "白班", "夜班", "夜班", "休息", "休息"],
                "B": ["夜班", "夜班", "休息", "休息", "白班", "白班"],
                "C": ["休息", "休息", "白班", "白班", "夜班", "夜班"]
            ],
            isAvailable: true,
            note: "周均 56 小时，超 44 小时法定上限，需综合工时 + 加班费",
            teamIds: ["A", "B", "C"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "3-2-b", name: "三班二倒 · 3天台铁式", cycleDays: 3, shiftHours: 12, weeklyHours: 56,
            sequence: "白夜休",
            cycles: [
                "A": ["白班", "夜班", "休息"],
                "B": ["夜班", "休息", "白班"],
                "C": ["休息", "白班", "夜班"]
            ],
            isAvailable: true,
            note: "夜班后只休 24 小时，与 48 小时要求冲突",
            teamIds: ["A", "B", "C"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "2-a", name: "两班倒 · 14天每周对调", cycleDays: 14, shiftHours: 8, weeklyHours: 40,
            sequence: "日日日日日休休中中中中中休休",
            cycles: [
                "A": ["日班", "日班", "日班", "日班", "日班", "休息", "休息", "中班", "中班", "中班", "中班", "中班", "休息", "休息"],
                "B": ["中班", "中班", "中班", "中班", "中班", "休息", "休息", "日班", "日班", "日班", "日班", "日班", "休息", "休息"]
            ],
            isAvailable: true,
            note: "无夜班；周六日休息；基准日请选周一",
            teamIds: ["A", "B"],
            banSet: "8h", pay: "8h"
        ),
        RotationMode(
            id: "panama", name: "巴拿马 2-2-3 · 28天", cycleDays: 28, shiftHours: 12, weeklyHours: 42,
            sequence: "白白休休白白白休休白白休休休夜夜休休夜夜夜休休夜夜休休休",
            cycles: [
                "A": ["白班", "白班", "休息", "休息", "白班", "白班", "白班", "休息", "休息", "白班", "白班", "休息", "休息", "休息", "夜班", "夜班", "休息", "休息", "夜班", "夜班", "夜班", "休息", "休息", "夜班", "夜班", "休息", "休息", "休息"],
                "B": ["休息", "休息", "白班", "白班", "休息", "休息", "休息", "夜班", "夜班", "休息", "休息", "夜班", "夜班", "夜班", "休息", "休息", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "休息", "休息", "白班", "白班", "白班"],
                "C": ["夜班", "夜班", "休息", "休息", "夜班", "夜班", "夜班", "休息", "休息", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "休息", "休息", "白班", "白班", "白班", "休息", "休息", "白班", "白班", "休息", "休息", "休息"],
                "D": ["休息", "休息", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "休息", "休息", "白班", "白班", "白班", "休息", "休息", "白班", "白班", "休息", "休息", "休息", "夜班", "夜班", "休息", "休息", "夜班", "夜班", "夜班"]
            ],
            isAvailable: true,
            note: "最长连上 3 天；隔周周末休息",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "dupont", name: "杜邦 · 28天", cycleDays: 28, shiftHours: 12, weeklyHours: 42,
            sequence: "夜夜夜夜休休休白白白休夜夜夜休休休白白白白休休休休休休休",
            cycles: [
                "A": ["夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "休息", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息", "休息", "休息", "休息"],
                "B": ["白班", "白班", "白班", "休息", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息"],
                "C": ["休息", "休息", "休息", "白班", "白班", "白班", "白班", "休息", "休息", "休息", "休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "休息", "夜班", "夜班", "夜班"],
                "D": ["休息", "休息", "休息", "休息", "休息", "休息", "休息", "夜班", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "休息", "夜班", "夜班", "夜班", "休息", "休息", "休息", "白班", "白班", "白班", "白班"]
            ],
            isAvailable: true,
            note: "含 7 天连休；4 个夜班连上是最累的一段",
            teamIds: ["A", "B", "C", "D"],
            banSet: "12h", pay: "TBD"
        ),
        RotationMode(
            id: "3-3-a", name: "三班三倒 · 21天每周轮换", cycleDays: 21, shiftHours: 8, weeklyHours: 40,
            sequence: "日×5休×2中×5休×2早×5休×2",
            cycles: [
                "A": ["日班", "日班", "日班", "日班", "日班", "休息", "休息", "中班", "中班", "中班", "中班", "中班", "休息", "休息", "早班", "早班", "早班", "早班", "早班", "休息", "休息"],
                "B": ["中班", "中班", "中班", "中班", "中班", "休息", "休息", "早班", "早班", "早班", "早班", "早班", "休息", "休息", "日班", "日班", "日班", "日班", "日班", "休息", "休息"],
                "C": ["早班", "早班", "早班", "早班", "早班", "休息", "休息", "日班", "日班", "日班", "日班", "日班", "休息", "休息", "中班", "中班", "中班", "中班", "中班", "休息", "休息"]
            ],
            isAvailable: true,
            note: "周六日停产全休；基准日请选周一",
            teamIds: ["A", "B", "C"],
            banSet: "8h", pay: "8h"
        ),
        RotationMode(
            id: "3-3-b", name: "三班三倒 · 21天连续轮休（带替休）", cycleDays: 21, shiftHours: 8, weeklyHours: 40,
            sequence: "日×6休中×6休早×6休（替休补位）",
            cycles: [
                "A": ["日班", "日班", "日班", "日班", "日班", "日班", "休息", "中班", "中班", "中班", "中班", "中班", "中班", "休息", "早班", "早班", "早班", "早班", "早班", "早班", "休息"],
                "B": ["中班", "中班", "中班", "中班", "中班", "休息", "中班", "早班", "早班", "早班", "早班", "早班", "休息", "早班", "日班", "日班", "日班", "日班", "日班", "休息", "日班"],
                "C": ["早班", "早班", "早班", "早班", "休息", "早班", "早班", "日班", "日班", "日班", "日班", "休息", "日班", "日班", "中班", "中班", "中班", "中班", "休息", "中班", "中班"],
                "T": ["休息", "休息", "休息", "休息", "早班", "中班", "日班", "休息", "休息", "休息", "休息", "日班", "早班", "中班", "休息", "休息", "休息", "休息", "中班", "日班", "早班"]
            ],
            isAvailable: true,
            note: "替休人员：每天替休息的那个班，21 天上 9 天",
            teamIds: ["A", "B", "C", "T"],
            banSet: "8h", pay: "8h"
        ),
        RotationMode(
            id: "5-4-a", name: "五班四倒 · 5天循环", cycleDays: 5, shiftHours: 6, weeklyHours: 33.6,
            sequence: "前夜下午早后夜休",
            cycles: [
                "A": ["前夜", "下午", "早", "后夜", "休息"],
                "B": ["下午", "早", "后夜", "休息", "前夜"],
                "C": ["早", "后夜", "休息", "前夜", "下午"],
                "D": ["后夜", "休息", "前夜", "下午", "早"],
                "E": ["休息", "前夜", "下午", "早", "后夜"]
            ],
            isAvailable: true,
            note: "6 小时班：前夜 20–02、下午 14–20、早 08–14、后夜 02–08",
            teamIds: ["A", "B", "C", "D", "E"],
            banSet: "6h", pay: "TBD"
        ),
        RotationMode(
            id: "4-6-a", name: "四班 6 小时 · 28天每周倒换", cycleDays: 28, shiftHours: 6, weeklyHours: 42,
            sequence: "第一班×7第二班×7第三班×7第四班×7",
            cycles: [
                "A": ["第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班"],
                "B": ["第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班"],
                "C": ["第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班"],
                "D": ["第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第四班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第一班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第二班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班", "第三班"]
            ],
            isAvailable: true,
            note: "每天 4 个班全上、无休息；基准日请选周一",
            teamIds: ["A", "B", "C", "D"],
            banSet: "6h", pay: "TBD"
        ),
    ]

    static var allModes: [RotationMode] { fourThree + moreModes }

    static let categories: [(title: String, ids: [String])] = [
        ("四班三倒（4 个班 × 3 个班次，8 小时）", ["4-3-a", "4-3-b", "4-3-c", "4-3-d", "4-3-e"]),
        ("五班三倒（5 个班 × 3 个班次，8 小时）", ["5-3-a"]),
        ("四班两倒（4 个班 × 2 个班次，12 小时）", ["4-2-a", "4-2-b", "4-2-c", "4-2-d1", "4-2-d2"]),
        ("三班二倒（3 个班 × 2 个班次，12 小时）", ["3-2-a", "3-2-b"]),
        ("两班倒（2 个班，8 小时）", ["2-a"]),
        ("巴拿马 2-2-3（4 个班，12 小时，28 天）", ["panama"]),
        ("杜邦（4 个班，12 小时，28 天）", ["dupont"]),
        ("三班三倒（3 个班 × 3 个班次，8 小时）", ["3-3-a", "3-3-b"]),
        ("五班四倒（5 个班 × 4 个班次，6 小时）", ["5-4-a"]),
        ("四班 6 小时工作制（4 个班 × 4 个班次，6 小时）", ["4-6-a"]),
    ]

    static let comingSoon: [(category: String, note: String)] = [
        ("六班三倒", "序列未核实，暂不推出"),
    ]

    static func mode(id: String) -> RotationMode? {
        allModes.first { $0.id == id }
    }

    static let defaultModeId = "4-3-a"
    /// 现有用户的方式：B（分休式）。
    static let legacyModeId = "4-3-b"
}

/// 码与名字都由用户定；存 profile 的 rotation.customShifts，换机同步。
struct CustomShift: Codable, Equatable {
    var name: String
    var color: String

    init(name: String, color: String = "#8E8E93") {
        self.name = name
        self.color = color
    }
}

/// 用户的倒班设置（per-user，存 profile 的 rotation 字段；服务端与 App 同结构）。
/// baseDate = 基准日（该日 = 循环第 0 天）；teamNames = 班组名（按该方式 teamIds 顺序）；
/// manualShifts = 手动模式逐日班次（key 日期、value 班次码，未填的当天算休）；
struct RotationSetting: Codable, Equatable {
    var modeId: String
    var team: String
    var baseDate: String
    var teamNames: [String]
    var manualShifts: [String: String]
    var customShifts: [String: CustomShift]

    init(modeId: String = RotationModes.legacyModeId, team: String = "B",
         baseDate: String = RotationModes.commonBaseDate,
         teamNames: [String] = ["A", "B", "C", "D"],
         manualShifts: [String: String] = [:],
         customShifts: [String: CustomShift] = [:]) {
        self.modeId = modeId
        self.team = team
        self.baseDate = baseDate
        self.teamNames = teamNames
        self.manualShifts = manualShifts
        self.customShifts = customShifts
    }

    static let `default` = RotationSetting()

    var isManual: Bool { modeId == RotationModes.manualId }
    var mode: RotationMode? { RotationModes.mode(id: modeId) }

    func teamName(for teamId: String) -> String {
        TeamInfo.displayName(team: teamId, teamNames: teamNames,
                             teamIds: mode?.teamIds ?? TeamInfo.allTeams)
    }

    func asDict() -> [String: Any] {
        var d: [String: Any] = ["modeId": modeId, "team": team, "baseDate": baseDate,
                                "teamNames": teamNames, "manualShifts": manualShifts]
        if !customShifts.isEmpty {
            d["customShifts"] = customShifts.mapValues { ["name": $0.name, "color": $0.color] }
        }
        return d
    }

    /// 周期模式按方式循环表 + 基准日算；方式未知时回落到现有分休式。
    func baseShift(team teamId: String, date: Date) -> String {
        if isManual {
            let key = DateUtil.string(from: date)
            guard let code = manualShifts[key] else { return "休息" }
            if let custom = customShifts[code] { return custom.name }
            return RotationModes.shiftName(for: code)
        }
        guard let mode = mode else {
            // 方式未知：回落到现有分休式（TeamInfo 各班基准日）。
            return ScheduleCalculator.baseShift(team: teamId, date: date)
        }
        guard let base = DateUtil.date(from: baseDate) else { return "休息" }
        guard let cycle = mode.cycles[teamId], !cycle.isEmpty else { return "休息" }
        let startOfDay = DateUtil.calendar.startOfDay(for: date)
        let baseDay = DateUtil.calendar.startOfDay(for: base)
        let diff = DateUtil.calendar.dateComponents([.day], from: baseDay, to: startOfDay).day ?? 0
        let idx = ((diff % mode.cycleDays) + mode.cycleDays) % mode.cycleDays
        return cycle[idx]
    }
}

// MARK: - 日历显示设置（1.2.7.001，第 23 条，图三）

/// 显示农历（默认开）、当月显示上下月（默认开）。存本地（UserDefaults），
/// 也写进 profile 的 displaySettings（换机同步；GET /me 回传）。
struct CalendarDisplaySettings: Codable, Equatable {
    var mondayFirst: Bool
    var showHolidays: Bool
    var showLunar: Bool
    var showAdjacentMonths: Bool

    init(mondayFirst: Bool = false, showHolidays: Bool = true,
         showLunar: Bool = true, showAdjacentMonths: Bool = true) {
        self.mondayFirst = mondayFirst
        self.showHolidays = showHolidays
        self.showLunar = showLunar
        self.showAdjacentMonths = showAdjacentMonths
    }

    static let `default` = CalendarDisplaySettings()

    private static let localKey = "paiban.calendarDisplay"

    static func loadLocal() -> CalendarDisplaySettings {
        guard let data = UserDefaults.standard.data(forKey: localKey),
              let settings = try? JSONDecoder().decode(CalendarDisplaySettings.self, from: data) else {
            return .default
        }
        return settings
    }

    func saveLocal() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.localKey)
        }
    }

    func asDict() -> [String: Any] {
        ["mondayFirst": mondayFirst, "showHolidays": showHolidays,
         "showLunar": showLunar, "showAdjacentMonths": showAdjacentMonths]
    }
}

// MARK: - 外观 / 深色模式（1.2.8.001）

/// 外观：跟随系统（默认）/ 浅色 / 深色。存本地（UserDefaults），只本机生效、
/// 不进 profile（换机不同步，各人手机自己选）。
/// 设置页改完立刻生效（PaiBanApp 里 preferredColorScheme 跟着 store.appearance 走），不用重启 App。
enum AppearanceMode: String, Codable, CaseIterable {
    case system
    case light
    case dark

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// 这档在当前系统下是不是深色（跟随系统才看系统）。
    func isDark(systemDark: Bool) -> Bool {
        switch self {
        case .light: return false
        case .dark: return true
        case .system: return systemDark
        }
    }

    private static let localKey = "paiban.appearanceMode"

    static func loadLocal() -> AppearanceMode {
        guard let raw = UserDefaults.standard.string(forKey: localKey),
              let mode = AppearanceMode(rawValue: raw) else {
            return .system
        }
        return mode
    }

    func saveLocal() {
        UserDefaults.standard.set(rawValue, forKey: Self.localKey)
    }
}

// MARK: - 节假日（1.2.7.001，第 23 条）

/// 节假日一天：kind = legal（法定节假日/三薪）/ rest（普通放假）/ workday（调休上班日）。
/// 数据来自服务端 GET /api/v1/holidays（timor.tech 拉取、归一化）；API 挂了用内置表兜底。
struct HolidayDay: Codable, Equatable, Identifiable {
    var date: String
    var name: String
    var kind: String

    var id: String { date }
    var isLegal: Bool { kind == "legal" }
    var isRest: Bool { kind == "rest" }
    var isWorkday: Bool { kind == "workday" }
}

/// 服务端 GET /api/v1/holidays 回包。
struct HolidaysResponse: Decodable {
    var year: Int?
    var updatedAt: String?
    var days: [HolidayDay]?
}

/// 内置兜底表（2026 年，按官方通知 + timor 实测修正后的 3 处）：
/// 三薪集合（2026 年 13 天）是工资计算关键，单独放 PayCalc，不依赖 API。
enum BuiltinHolidays {
    static let days2026: [HolidayDay] = [
        HolidayDay(date: "2026-01-01", name: "元旦", kind: "legal"),
        HolidayDay(date: "2026-01-02", name: "元旦", kind: "rest"),
        HolidayDay(date: "2026-01-03", name: "元旦", kind: "rest"),
        HolidayDay(date: "2026-01-04", name: "元旦", kind: "workday"),
        HolidayDay(date: "2026-02-14", name: "春节", kind: "workday"),
        HolidayDay(date: "2026-02-15", name: "春节", kind: "rest"),
        HolidayDay(date: "2026-02-16", name: "春节", kind: "legal"),
        HolidayDay(date: "2026-02-17", name: "春节", kind: "legal"),
        HolidayDay(date: "2026-02-18", name: "春节", kind: "legal"),
        HolidayDay(date: "2026-02-19", name: "春节", kind: "legal"),
        HolidayDay(date: "2026-02-20", name: "春节", kind: "rest"),
        HolidayDay(date: "2026-02-21", name: "春节", kind: "rest"),
        HolidayDay(date: "2026-02-22", name: "春节", kind: "rest"),
        HolidayDay(date: "2026-02-23", name: "春节", kind: "rest"),
        HolidayDay(date: "2026-02-28", name: "春节", kind: "workday"),
        HolidayDay(date: "2026-04-04", name: "清明", kind: "rest"),
        HolidayDay(date: "2026-04-05", name: "清明", kind: "legal"),
        HolidayDay(date: "2026-04-06", name: "清明", kind: "rest"),
        HolidayDay(date: "2026-05-01", name: "劳动节", kind: "legal"),
        HolidayDay(date: "2026-05-02", name: "劳动节", kind: "legal"),
        HolidayDay(date: "2026-05-03", name: "劳动节", kind: "rest"),
        HolidayDay(date: "2026-05-04", name: "劳动节", kind: "rest"),
        HolidayDay(date: "2026-05-05", name: "劳动节", kind: "rest"),
        HolidayDay(date: "2026-05-09", name: "劳动节", kind: "workday"),
        HolidayDay(date: "2026-06-19", name: "端午", kind: "legal"),
        HolidayDay(date: "2026-06-20", name: "端午", kind: "rest"),
        HolidayDay(date: "2026-06-21", name: "端午", kind: "rest"),
        HolidayDay(date: "2026-09-25", name: "中秋", kind: "legal"),
        HolidayDay(date: "2026-09-26", name: "中秋", kind: "rest"),
        HolidayDay(date: "2026-09-27", name: "中秋", kind: "rest"),
        HolidayDay(date: "2026-09-20", name: "国庆", kind: "workday"),
        HolidayDay(date: "2026-10-01", name: "国庆", kind: "legal"),
        HolidayDay(date: "2026-10-02", name: "国庆", kind: "legal"),
        HolidayDay(date: "2026-10-03", name: "国庆", kind: "legal"),
        HolidayDay(date: "2026-10-04", name: "国庆", kind: "rest"),
        HolidayDay(date: "2026-10-05", name: "国庆", kind: "rest"),
        HolidayDay(date: "2026-10-06", name: "国庆", kind: "rest"),
        HolidayDay(date: "2026-10-07", name: "国庆", kind: "rest"),
        HolidayDay(date: "2026-10-10", name: "国庆", kind: "workday"),
    ]

    static func days(for year: Int) -> [HolidayDay] {
        year == 2026 ? days2026 : []
    }
}

// MARK: - 共享班表（1.2.7.001，第 24 条）

/// 不含调班/请假/加班，不含工资。对方改了基础轮次才需要更新快照。
struct ScheduleShare: Codable, Equatable, Identifiable {
    var id: String
    var fromUserId: String?
    var fromUsername: String?
    var fromDisplayName: String?
    var toUserId: String?
    var toUsername: String?
    var modeId: String?
    var team: String?
    var baseDate: String?
    var teamNames: [String]?
    var note: String?
    var createdAt: String?
    var updatedAt: String?

    var fromName: String { fromDisplayName ?? fromUsername ?? "" }
}

struct SharesResponse: Decodable {
    var ok: Bool
    var sent: [ScheduleShare]?
    var received: [ScheduleShare]?
    var error: String?
}

struct ShareCreateResponse: Decodable {
    var ok: Bool
    var share: ScheduleShare?
    var error: String?
}

struct ShareMonthDay: Codable, Equatable, Identifiable {
    var date: String
    var shift: String

    var id: String { date }
    /// 日号（从日期取，如 2026-11-24 → 24）。
    var day: Int { Int(date.suffix(2)) ?? 0 }
}

/// 旧版分享链接里的一份班表（paiban-share://v1/<base64url JSON>）：只含基础日历
/// （方式 + 班组 + 基准日），不含调班/请假/加班/工资。字段名和安卓 SharedSchedule 一致。
struct SharedSchedule: Codable, Equatable {
    var id: String
    var ownerUsername: String
    var ownerName: String
    var patternId: String
    var teamName: String
    var teamIndex: Int
    var baseDate: String
    var sharedAt: String
    var incoming: Bool
}

/// 旧版分享链接（1.3.4.002）：paiban-share://v1/<base64url JSON>，安卓同款格式，照抄。
/// 解码 + 某月班次计算都在这；新版公开链接（/app/share/<token>）走服务端接口，不用它。
enum SharedScheduleLink {
    static let prefix = "paiban-share://v1/"

    static func decode(_ text: String) -> SharedSchedule? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw: String
        if t.hasPrefix(prefix) {
            raw = String(t.dropFirst(prefix.count))
        } else if let range = t.range(of: prefix) {
            let rest = String(t[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            raw = rest.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
            if raw.isEmpty { return nil }
        } else {
            return nil
        }
        var base64 = raw.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 { base64 += String(repeating: "=", count: 4 - remainder) }
        guard let data = Data(base64Encoded: base64) else { return nil }
        return try? JSONDecoder().decode(SharedSchedule.self, from: data)
    }

    
    /// 安卓 patternId → 服务端 modeId（和安卓 ServerModeMapping.androidToServer 一致）。
    static let androidToServer: [String: String] = [
        "4-3-8a": "4-3-a", "4-3-8b": "4-3-b", "4-3-12a": "4-3-c", "4-3-12b": "4-3-d",
        "4-3-4": "4-3-e", "5-3-10": "5-3-a", "4-2-8": "4-2-a", "4-2-4": "4-2-b",
        "4-2-12": "4-2-c", "4-2-16": "4-2-d2", "3-3-21": "3-3-a", "3-2-6": "3-2-a",
        "3-2-3": "3-2-b", "2-8": "2-a", "panama": "panama", "dupont": "dupont",
        "5-4-a": "5-4-a", "4-6-a": "4-6-a",
    ]

    /// 没有服务端对应方式的 5 种（安卓有、iOS 方式表里没有）：本地留一份循环表，
    /// 旧链接也能照着算。基准日都是 2026-11-01，和安卓 pattern 表一致。
    struct LocalPattern {
        var name: String
        var cycleDays: Int
        var baseCycle: [String]
        var teamOffsets: [Int]
    }
    static let localPatterns: [String: LocalPattern] = [
        "4-2-8s": LocalPattern(name: "四班两倒 · 8天做四休四（单班种）", cycleDays: 8,
            baseCycle: ["日班", "日班", "日班", "日班", "休息", "休息", "休息", "休息"],
            teamOffsets: [0, 2, 4, 6]),
        "3-3-7a": LocalPattern(name: "连续性·三班轮休制", cycleDays: 7,
            baseCycle: ["日班", "中班", "早班", "休息", "日班", "中班", "早班"],
            teamOffsets: [0, 2, 4]),
        "3-3-7b": LocalPattern(name: "连续性·三班半轮休制", cycleDays: 7,
            baseCycle: ["日班", "中班", "早班", "休息", "日班", "中班", "早班"],
            teamOffsets: [0, 2, 4]),
        "2-12-3": LocalPattern(name: "做二休一 3 天", cycleDays: 3,
            baseCycle: ["日班", "日班", "休息"], teamOffsets: [0, 1]),
        "2-12-2": LocalPattern(name: "做一休一 2 天", cycleDays: 2,
            baseCycle: ["日班", "休息"], teamOffsets: [0, 1]),
    ]

    /// 旧版链接的某月班次（方式名 + 每天的班次）。方式未知时返回 nil，
    static func monthDays(for item: SharedSchedule, year: Int, month: Int) -> (modeName: String, days: [ShareMonthDay])? {
        let dim = DateUtil.daysInMonth(year: year, month: month)
        if let modeId = androidToServer[item.patternId], let mode = RotationModes.mode(id: modeId) {
            // 有服务端方式：按方式循环表算（基准日用方式统一起点 2026-11-01，
            // 循环表里各班组已经按偏移排好，和安卓 pattern.shiftFor 的算法一致）。
            // 班组按下标取 teamIds 里的 id（teamName 可能是自定义名，不能直接当 key）。
            let teamId = (item.teamIndex >= 0 && item.teamIndex < mode.teamIds.count)
                ? mode.teamIds[item.teamIndex] : item.teamName
            let setting = RotationSetting(modeId: modeId, team: teamId, baseDate: RotationModes.commonBaseDate)
            let days = (1...dim).compactMap { d -> ShareMonthDay? in
                guard let date = DateUtil.calendar.date(from: DateComponents(year: year, month: month, day: d)) else { return nil }
                return ShareMonthDay(date: DateUtil.string(from: date), shift: setting.baseShift(team: teamId, date: date))
            }
            return (mode.name, days)
        }
        if let local = localPatterns[item.patternId] {
            // 没服务端方式的 5 种：按安卓 pattern 的 baseCycle + 班组偏移算。
            guard let base = DateUtil.date(from: RotationModes.commonBaseDate) else { return nil }
            let offset = (item.teamIndex >= 0 && item.teamIndex < local.teamOffsets.count)
                ? local.teamOffsets[item.teamIndex] : 0
            let days = (1...dim).compactMap { d -> ShareMonthDay? in
                guard let date = DateUtil.calendar.date(from: DateComponents(year: year, month: month, day: d)) else { return nil }
                let startOfDay = DateUtil.calendar.startOfDay(for: date)
                let baseDay = DateUtil.calendar.startOfDay(for: base)
                let diff = DateUtil.calendar.dateComponents([.day], from: baseDay, to: startOfDay).day ?? 0
                let idx = ((diff + offset) % local.cycleDays + local.cycleDays) % local.cycleDays
                return ShareMonthDay(date: DateUtil.string(from: date), shift: local.baseCycle[idx])
            }
            return ("\(local.name)·\(item.teamName)班", days)
        }
        return nil
    }
}

/// 用于即时显示与查看其他班组；最终以服务端 /me/month 为准。
/// 1.2.7.001：支持倒班设置（rotation）——5 种四班三倒方式 + 手动模式；
enum ScheduleCalculator {
    static func baseShift(team: String, date: Date, rotation: RotationSetting? = nil) -> String {
        guard let rotation else {
            guard let cycle = TeamInfo.cycles[team],
                  let baseString = TeamInfo.baseDates[team],
                  let base = DateUtil.date(from: baseString) else { return "休息" }
            let startOfDay = DateUtil.calendar.startOfDay(for: date)
            let baseDay = DateUtil.calendar.startOfDay(for: base)
            let diff = DateUtil.calendar.dateComponents([.day], from: baseDay, to: startOfDay).day ?? 0
            let idx = ((diff % 8) + 8) % 8
            return cycle[idx]
        }
        return rotation.baseShift(team: team, date: date)
    }

    /// 按 teamHistory 取某天实际班组；没有 history 时用当前班组。
    static func teamForDate(_ dateString: String, history: [TeamHistoryEntry], fallbackTeam: String) -> String {
        let sorted = history.sorted { $0.effectiveFrom < $1.effectiveFrom }
        var result: String? = nil
        for entry in sorted where entry.effectiveFrom <= dateString {
            result = entry.team
        }
        return result ?? sorted.first?.team ?? fallbackTeam
    }

    static func localMonth(team: String, year: Int, month: Int, rotation: RotationSetting? = nil) -> MonthSchedule {
        var days: [DaySchedule] = []
        let dim = DateUtil.daysInMonth(year: year, month: month)
        for d in 1...dim {
            guard let date = DateUtil.calendar.date(from: DateComponents(year: year, month: month, day: d)) else { continue }
            let shift = baseShift(team: team, date: date, rotation: rotation)
            let parts = shift == "休息" ? [] : ShiftStyle.parts(of: shift)
            days.append(DaySchedule(
                date: DateUtil.string(from: date),
                team: team,
                baseShift: shift,
                shift: shift,
                start: parts.isEmpty ? nil : ["日班": "08:00", "中班": "16:00", "早班": "00:00"][parts.first!] ?? "",
                end: parts.isEmpty ? nil : ["日班": "16:00", "中班": "24:00", "早班": "08:00"][parts.last!] ?? "",
                timeLabel: parts.isEmpty ? nil : parts.map { ShiftStyle.timeRange(for: $0) }.joined(separator: " + "),
                totalHours: parts.count * 8,
                isDouble: parts.count == 2,
                isWork: !parts.isEmpty,
                onLeave: false,
                leaveType: nil,
                leaveNote: nil,
                overridden: false,
                note: nil,
                partner: nil,
                partnerShift: nil,
                coverDate: nil,
                paybackDate: nil,
                holiday: nil,
                weekday: DateUtil.calendar.component(.weekday, from: date) - 1
            ))
        }
        var restDays = 0, actualWork = 0, actualShifts = 0, doubleDays = 0
        var dayCount = 0, earlyCount = 0, midCount = 0
        for d in days {
            if d.isWork != true { restDays += 1; continue }
            actualWork += 1
            if d.isDouble == true { doubleDays += 1 }
            for p in ShiftStyle.parts(of: d.shift) {
                actualShifts += 1
                if p == "日班" { dayCount += 1 }
                else if p == "早班" { earlyCount += 1 }
                else if p == "中班" { midCount += 1 }
            }
        }
        // 基本天数（法定口径）与服务端口径一致：取当月基础班次非休息天数作近似时
        // 会偏大；这里 basicDays 先用休息日之外的天数，工资仍以服务端 /me/pay 为准。
        let stats = MonthStats(
            totalDays: days.count, weekendDays: nil, basicDays: actualWork,
            restDays: restDays, actualWork: actualWork, actualShifts: actualShifts,
            doubleDays: doubleDays, leaveDays: 0, overtime: nil,
            counts: ShiftCounts(day: dayCount, early: earlyCount, mid: midCount)
        )
        return MonthSchedule(team: team, year: year, month: month, days: days, stats: stats)
    }

    
    }

// MARK: - 用户 / Profile

/// GET /api/v1/auth/login 与注册返回的公开用户信息（user 字段）。
enum PhoneUtil {
    static func isValid(_ s: String) -> Bool {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard t.count == 11, t.hasPrefix("1") else { return false }
        let second = t[t.index(t.startIndex, offsetBy: 1)]
        guard ("3"..."9").contains(second) else { return false }
        return t.allSatisfy { $0.isNumber }
    }
    static func masked(_ phone: String?) -> String? {
        guard let phone, phone.count == 11 else { return nil }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }
}

/// 密码规则（1.3.2.017，老爷令改强，微信式老规则）：8–16 位，须同时包含字母和数字。
/// 服务端同一条规则（isValidPassword，2026-11-28 已部署）：注册/重置/改密码/
/// 管理员代建代改六处全按这条校验。冒号、符号都允许，不再提冒号限制。
/// 已设密码不强制改——登录只比对哈希不校验规则，只在下次改密码时按新规来。
/// 客户端先校验（注册/忘记密码/修改密码三处），不合规就地提示，别等服务端报错。
enum PasswordUtil {
    /// 规则提醒（密码框下方小字）：「密码为 8-16 位，须同时包含字母和数字」。
    static let ruleHint = "密码为 8-16 位，须同时包含字母和数字"
    static let placeholder = "8-16 位，字母+数字"
    static func isValid(_ s: String) -> Bool {
        guard s.count >= 8, s.count <= 16 else { return false }
        let hasLetter = s.contains { $0.isLetter && $0.isASCII }
        let hasDigit = s.contains { $0.isNumber && $0.isASCII }
        return hasLetter && hasDigit
    }
}

struct PublicUser: Codable, Equatable {
    var id: String?
    var username: String?
    var role: String?
    var enabled: Bool?
    var canWrite: Bool?
    var phone: String?
    var displayName: String?
    var lastPhoneChangeAt: String?
    var apiKeyHint: String?
    var passwordViewable: Bool?
    var createdAt: String?
    var updatedAt: String?
}

/// GET /api/v1/me 返回的当前用户（含 profile 字段）。
struct UserProfile: Codable, Equatable {
    var id: String?
    var username: String?
    var role: String?
    var enabled: Bool?
    var canWrite: Bool?
    var phone: String?
    var displayName: String?
    var lastPhoneChangeAt: String?
    var passwordViewable: Bool?
    var team: String?
    var teamHistory: [TeamHistoryEntry]?
    var paySettings: PaySettings?
    /// 1.2.7：自己账号的单月录入（各改各的；GET /me 回传，服务端存 user.payMonths）。
    var payMonths: [String: PayMonthRecord]?
    var onboardingDone: Bool?
    /// 1.2.8 内测渠道：服务端回的当前用户是不是内测人员（老爷默认 true）。
    /// App 靠这个决定设置页显不显示渠道切换（true 显示，false 不显示）。
    var isBetaTester: Bool?
    /// 1.2.7.001 工资页权限：服务端回的当前用户有没有工资页（默认关；现有账号开）。
    /// App 靠这个决定显不显示工资 Tab（false 藏掉）；没权限也不显示年休假、不设年休假。
    var payAccess: Bool?
    /// 1.2.7.001 倒班设置（方式 + 班组 + 基准日 + 班组名 + 手动逐日班次）。
    var rotation: RotationSetting?
    /// 1.2.7.001 日历显示设置（周一首日/法定节假日/农历/上下月）。
    var displaySettings: CalendarDisplaySettings?

    var displayTeam: String { team ?? "B" }
    var isAdmin: Bool { role == "admin" }
}

/// POST /api/v1/me/device 返回：{deviceId, platform}（1.2.7.004，设备直连登记）。
struct DeviceRegisterResponse: Decodable {
    var deviceId: String?
    var platform: String?
}

/// 用户工资设置（缺失字段回落到服务端全局设置）。
struct PaySettings: Codable, Equatable {
    var baseSalary: Double?
    var bonusCoef: Double?
    var contributionBase: Double?
    /// 公积金（1.3.0.001，第 47 条）：用户直接填的月扣金额；没填就是 nil，算工资时按 0 算。
    /// 不用公式反推（每个人的基数不同，基数×6.8% 对不上工资条）。
    var housingFund: Double?
    var position: String?
    var utilities: Double?
    var hireYear: Int?
    var hireMonth: Int?
    var deptPerfDefault: Double?
    /// 设置里的默认科室绩效奖金（用户默认，0–10000；随 PUT /me/profile 保存）。
    var deptPerf: Double?
    var perfCoefDefault: Double?
    var annualLeaveTotal: Int?
    /// 剩余年休假天数（1.2.6）：引导里填的余额（含上年结转）；工资页显示用它扣掉本年已用的年假。
    var annualLeaveRemaining: Int?
    var education: String?
    /// 缺员补贴（1.1.5）：用户级设置，金额 + 期限；期限内每月计入奖金。
    var shortageSubsidy: ShortageSubsidy?
    /// 专项附加扣除（第 52 条，2026-11-27）：存 paySettings.specialDeductions 里，每人自己填。
    var specialDeductions: SpecialDeductions?
    /// 今年是不是第一次拿工资（2026-11-27 修订版，第 4.4 条）：true/没填 = 首次取得工资收入，
    /// 累计减除费用按 5000 × 当年截至本月月份数；false = 今年之前已在别处拿过工资（年中入职），
    /// 累计减除费用按在本单位任职月数算（入职年月 → 当月，含当月）。
    var firstEmploymentInYear: Bool?
}

/// 专项附加扣除（第 52 条，2026-11-27；2026-11-27 修订版：DeepSeek 修订）：
/// continuingEdu: "" | "degree"（学历教育 400/月）| "vocational"（职业资格：取证当年一次性 3600）；
/// certYearMonth: 取证年月（"YYYY-MM"，vocational 时用，取证当月一次性扣 3600，其余月 0）；
/// elderly: 赡养老人每月金额（元，0–3000 自填；独生 3000，和兄弟姐妹分摊填自己那份，每人每月不超过 1500）。
struct SpecialDeductions: Codable, Equatable {
    var infantCare: [Int]? = nil
    var childEdu: Int? = nil
    var continuingEdu: String? = nil
    var certYearMonth: String? = nil
    var medicalSelfPayAnnual: Double? = nil
    var mortgage: Bool? = nil
    var rent: Double? = nil
    var elderly: Double? = nil

    enum CodingKeys: String, CodingKey {
        case infantCare, childEdu, continuingEdu, certYearMonth, medicalSelfPayAnnual, mortgage, rent, elderly
    }

    init(infantCare: [Int]? = nil, childEdu: Int? = nil, continuingEdu: String? = nil,
         certYearMonth: String? = nil, medicalSelfPayAnnual: Double? = nil,
         mortgage: Bool? = nil, rent: Double? = nil, elderly: Double? = nil) {
        self.infantCare = infantCare
        self.childEdu = childEdu
        self.continuingEdu = continuingEdu
        self.certYearMonth = certYearMonth
        self.medicalSelfPayAnnual = medicalSelfPayAnnual
        self.mortgage = mortgage
        self.rent = rent
        self.elderly = elderly
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let arr = try? c.decode([Int].self, forKey: .infantCare) {
            infantCare = arr
        } else if let n = try? c.decode(Int.self, forKey: .infantCare) {
            infantCare = n > 0 ? Array(repeating: 2000, count: n) : []
        } else {
            infantCare = nil
        }
        childEdu = try? c.decode(Int.self, forKey: .childEdu)
        continuingEdu = try? c.decode(String.self, forKey: .continuingEdu)
        certYearMonth = try? c.decode(String.self, forKey: .certYearMonth)
        medicalSelfPayAnnual = try? c.decode(Double.self, forKey: .medicalSelfPayAnnual)
        mortgage = try? c.decode(Bool.self, forKey: .mortgage)
        rent = try? c.decode(Double.self, forKey: .rent)
        elderly = try? c.decode(Double.self, forKey: .elderly)
    }
}

/// 缺员补贴（用户级设置）：金额 + 期限（开始/结束日期，YYYY-MM-DD；空表示不限）。
struct ShortageSubsidy: Codable, Equatable {
    var amount: Double? = nil
    var startDate: String? = nil
    var endDate: String? = nil
}

struct TeamHistoryEntry: Codable, Equatable, Identifiable {
    var team: String
    var effectiveFrom: String
    var id: String { effectiveFrom }
}


struct DaySchedule: Codable, Equatable, Identifiable {
    var date: String
    var team: String?
    var baseShift: String?
    var shift: String
    var start: String?
    var end: String?
    var timeLabel: String?
    var totalHours: Int?
    var isDouble: Bool?
    var isWork: Bool?
    var onLeave: Bool?
    var leaveType: String?
    var leaveNote: String?
    var overridden: Bool?
    var note: String?
    var partner: String?
    var partnerShift: String?
    var coverDate: String?
    var paybackDate: String?
    var holiday: String?
    var weekday: Int?

    var id: String { date }

    var displayShift: String { shift }
    var displayTime: String {
        if let timeLabel, !timeLabel.isEmpty { return timeLabel }
        return ShiftStyle.timeRange(for: shift)
    }
    var isRest: Bool { shift == "休息" }
    var dayNumber: Int { Int(date.suffix(2)) ?? 0 }
    var weekdayText: String {
        if let weekday { return DateUtil.weekdayCN(weekday) }
        if let d = DateUtil.date(from: date) { return DateUtil.weekdayCN(of: d) }
        return ""
    }
}

struct ShiftCounts: Codable, Equatable {
    var day: Int?
    var early: Int?
    var mid: Int?
}

struct MonthStats: Codable, Equatable {
    var totalDays: Int?
    var weekendDays: Int?
    var basicDays: Int?
    var restDays: Int?
    var actualWork: Int?
    var actualShifts: Int?
    var doubleDays: Int?
    var leaveDays: Int?
    var overtime: Int?
    var counts: ShiftCounts?
}

struct MonthSchedule: Codable, Equatable {
    var team: String?
    var year: Int?
    var month: Int?
    var days: [DaySchedule]?
    var stats: MonthStats?

    func day(for dateString: String) -> DaySchedule? {
        days?.first { $0.date == dateString }
    }
}

/// （服务端返回的是对象不是数组，旧版按数组解会一直失败、走兜底。）
struct RangeResponse: Decodable {
    var team: String?
    var start: String?
    var days: [DaySchedule]?
}


struct SwapRecord: Codable, Equatable, Identifiable {
    var date: String
    var shift: String?
    var note: String?
    var partner: String?
    var partnerShift: String?
    var coverDate: String?
    var paybackDate: String?
    var id: String { date }
}

struct LeaveRecord: Codable, Equatable, Identifiable {
    var date: String
    var type: String?
    var note: String?
    var id: String { date }
}

struct SwapSaveResult: Decodable {
    var coverDate: String?
    var paybackDate: String?
}

// MARK: - 反馈双向回复（1.2.2）

/// file 是服务端文件名（回复接口的 :file 就用它），at 是提交时间（ISO 时间戳），
/// replies 是这条反馈下的来回回复（管理员 + 自己），按时间排。
struct FeedbackItem: Codable, Equatable, Identifiable {
    var file: String
    var at: String
    var type: String?
    var location: String?
    var hasImage: Bool?
    var size: Int?
    var replies: [FeedbackReply]?
    var id: String { file }
}

/// 一条反馈下的一次回复：from 是 "admin"（管理员）或 "user"（自己），by 是说话人名字。
struct FeedbackReply: Codable, Equatable, Identifiable {
    var id: String
    var from: String?
    var by: String?
    var at: String
    var text: String
}

/// GET /api/v1/me/feedback 返回：{ok, items}（注意：这里是 items，不是 data，
struct FeedbackListResponse: Decodable {
    var ok: Bool
    var items: [FeedbackItem]?
    var error: String?
}

struct FeedbackReplyResponse: Decodable {
    var ok: Bool
    var reply: FeedbackReply?
    var error: String?
}

struct TeamsRangeResponse: Decodable {
    var start: String?
    var teams: [String: [DaySchedule]]?
}

struct CoverEval {
    var eligible: Bool
    var reason: String?
    var ownShift: String
    var result: String?
}

/// 单日加班记录：{date, start, end, minutes, note}。start/end 是 HH:MM；
/// minutes 是服务端算好的时长（分钟，结束 <= 开始算跨夜）。一天一条，改了就覆盖。
struct OvertimeRecord: Codable, Equatable, Identifiable {
    var date: String
    var start: String
    var end: String
    var minutes: Int?
    var note: String?
    var id: String { date }

    var durationText: String {
        let m = minutes ?? OvertimeCalc.minutes(start: start, end: end)
        return OvertimeCalc.text(minutes: m)
    }
}

/// 加班时长本地算：跟服务端同一规则（结束 <= 开始算跨夜，加 24 小时）。
enum OvertimeCalc {
    static func minutes(start: String, end: String) -> Int {
        func toMin(_ s: String) -> Int {
            let p = s.split(separator: ":").compactMap { Int($0) }
            guard p.count == 2 else { return 0 }
            return p[0] * 60 + p[1]
        }
        var s = toMin(start), e = toMin(end)
        if e <= s { e += 1440 }
        return e - s
    }

    static func text(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if m == 0 { return "\(h)小时" }
        return "\(h)小时\(m)分"
    }
}

/// 三薪明细里的单天：{date, name, shift}。
struct TripleDate: Codable, Equatable {
    var date: String?
    var name: String?
    var shift: String?
}


/// 全部可选，缺失时用与服务端一致的默认值。
struct PayGlobalSettings: Codable, Equatable {
    var annualLeaveTotal: Int? = nil
    var annualLeaveUsedOffset: [String: Int]?
    var baseSalary: Double? = nil
    var contributionBase: Double? = nil
    var deptPerfDefault: Double? = nil
    var earlyRate: Double? = nil
    var heatMonthly: Double? = nil
    var hireMonth: Int? = nil
    var hireYear: Int? = nil
    var mealRate: Double? = nil
    var midRate: Double? = nil
    var otherRewardFull: Double? = nil
    var perfCoefDefault: Double? = nil
    var seniorityPerYear: Double? = nil
    var utilities: Double? = nil
}

/// bonusCoef 与 utilities 是单月覆盖值：填了只影响当月，没填用原来的来源。
struct PayMonthRecord: Codable, Equatable {
    var attendance: Double? = nil
    var allowance: Double? = nil
    var deptPerf: Double? = nil
    var perfCoef: Double? = nil
    var bonusCoef: Double? = nil
    var tripleDays: Double? = nil
    var overtimeDays: Double? = nil
    var utilities: Double? = nil
}

/// 当月录入数里可单月覆盖的字段（工资页 inline 编辑用；服务端 /me/pay/month 同名）。
enum PayRecordField: String, CaseIterable {
    case deptPerf, perfCoef, bonusCoef, overtimeDays, utilities
}

/// 按月生效的设置（config.pay.effective[monthKey]）：baseSalary / position / bonusCoef。
struct PayEffective: Codable, Equatable {
    var baseSalary: Double? = nil
    var position: String? = nil
    var bonusCoef: Double? = nil
}

struct PayConfigData: Codable, Equatable {
    var settings: PayGlobalSettings? = nil
    var months: [String: PayMonthRecord]?
    var effective: [String: PayEffective]?
}

struct ServerConfigData: Decodable {
    var pay: PayConfigData?
}

/// 单月工资奖金（服务端 /me/pay 返回与本地 PayCalc 算出同形）。
/// 字段名与服务端 monthPay / computePay 返回一致；全部可选以兼容字段缺失。
/// 注意 attendance 是 Double：录入的实际出勤可能是小数（如 23.4、24.31）。
struct PayMonth: Codable, Equatable {
    var year: Int? = nil
    var month: Int? = nil
    var monthKey: String? = nil
    var baseSalary: Double? = nil
    var position: String? = nil
    var bonusCoef: Double? = nil
    var basicDays: Int? = nil
    var rosterTotalWork: Int? = nil
    var rosterWork: Int? = nil
    var attendance: Double? = nil
    var attendanceRecorded: Bool? = nil
    var counts: ShiftCounts? = nil
    var allowance: Double? = nil
    var allowanceAuto: Double? = nil
    var allowanceRecorded: Bool? = nil
    var deptPerf: Double? = nil
    var deptPerfRecorded: Bool? = nil
    var perfCoef: Double? = nil
    var bonusCoefRecorded: Bool? = nil
    var otherReward: Double? = nil
    var otherRewardFull: Bool? = nil
    var heat: Double? = nil
    var heatNote: String? = nil
    var educationSubsidy: Double? = nil
    var seniority: Double? = nil
    var salarySubtotal: Double? = nil
    var contributionBase: Double? = nil
    var pension: Double? = nil
    var medical: Double? = nil
    var unemployment: Double? = nil
    var socialInsurance: Double? = nil
    var housingFund: Double? = nil
    var contributionTotal: Double? = nil
    var salaryPayable: Double? = nil
    var utilities: Double? = nil
    var utilitiesRecorded: Bool? = nil
    var salaryNet: Double? = nil
    var tripleDates: [TripleDate]? = nil
    var tripleDays: Double? = nil
    var triplePay: Double? = nil
    var tripleRecorded: Bool? = nil
    var convertedTripleDays: Double? = nil
    var overtimeDays: Double? = nil
    var overtimePay: Double? = nil
    var overtimePayPart: Double? = nil
    var overtimeRecorded: Bool? = nil
    var shortageSubsidy: Double? = nil
    var bonusTotal: Double? = nil
    var leaveDays: Int? = nil
    var excessDays: Int? = nil
    var mealAllowance: Double? = nil
    var dailyRate: Double? = nil
    var annualLeaveTotal: Int? = nil
    var annualLeaveYearUsed: Int? = nil
    var annualLeaveRemaining: Int? = nil
    var annualLeaveMonth: Int? = nil
    var annualLeaveApplied: Bool? = nil
    var annualLeaveOffsetUsed: Int? = nil
    var cumulativeGross: Double? = nil
    var cumulativeContributions: Double? = nil
    var cumulativeMonths: Int? = nil
    var cumulativeTaxableIncome: Double? = nil
    var cumulativeTaxTotal: Double? = nil
    var previousCumulativeTaxTotal: Double? = nil
    var incomeTax: Double? = nil
    var bonusAfterTax: Double? = nil
    var grandTotal: Double? = nil
    var taxableIncome: Double? = nil
    /// 专项附加扣除（第 52 条）：当月扣除额；累计到当月的专项扣除总额。
    var specialDeductionMonthly: Double? = nil
    var cumulativeSpecialDeductions: Double? = nil
}



/// 24 节气 Foundation 不直接给，用按年份查表补齐；
/// 注意：三薪和法定节假日是两回事——日历上只标法定节假日（假/班），
/// 三薪是工资计算里的概念（PayCalc 按 STATUTORY 算），不在日历上另标。
enum ChineseCalendar {

    struct DayInfo {
        var lunarText: String
        var isRedText: Bool
        var mark: Mark?
        enum Mark { case holiday, workday }
    }

    private static let chinese = Calendar(identifier: .chinese)
    private static let gregorian = Calendar(identifier: .gregorian)

    private static let lunarMonths = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"]
    private static let lunarDays = ["初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
                                    "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
                                    "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"]

    private static let solarTerms: [Int: [String: String]] = [
        2026: ["01-05": "小寒", "01-20": "大寒", "02-04": "立春", "02-18": "雨水",
               "03-05": "惊蛰", "03-20": "春分", "04-04": "清明", "04-20": "谷雨",
               "05-05": "立夏", "05-21": "小满", "06-05": "芒种", "06-21": "夏至",
               "07-07": "小暑", "07-22": "大暑", "08-07": "立秋", "08-23": "处暑",
               "09-07": "白露", "09-23": "秋分", "10-08": "寒露", "10-23": "霜降",
               "11-07": "立冬", "11-22": "小雪", "12-07": "大雪", "12-22": "冬至"],
        2027: ["01-05": "小寒", "01-20": "大寒", "02-04": "立春", "02-18": "雨水",
               "03-05": "惊蛰", "03-20": "春分", "04-04": "清明", "04-20": "谷雨",
               "05-05": "立夏", "05-21": "小满", "06-05": "芒种", "06-21": "夏至",
               "07-07": "小暑", "07-23": "大暑", "08-07": "立秋", "08-23": "处暑",
               "09-07": "白露", "09-23": "秋分", "10-08": "寒露", "10-23": "霜降",
               "11-07": "立冬", "11-22": "小雪", "12-07": "大雪", "12-22": "冬至"],
    ]

    private static let gregorianFestivals: [String: String] = [
        "01-01": "元旦", "02-14": "情人节", "03-08": "妇女节", "04-01": "愚人节",
        "06-01": "儿童节", "09-10": "教师节",
        "10-31": "万圣节", "12-24": "平安", "12-25": "圣诞节",
    ]

    private static let lunarFestivals: [String: String] = [
        "1-1": "春节", "1-15": "元宵节", "2-2": "龙头",
        "5-5": "端午", "7-7": "七夕", "7-15": "中元节",
        "8-15": "中秋", "9-9": "重阳", "12-8": "腊八", "12-23": "小年",
    ]

    /// 2027 已按 Timor 官方节假日数据核对（2026-11-28，端午 06-09、中秋 09-15）。名字是日历上显示的短名（国庆、春节、元旦）。
    private static let holidayPeriods: [Int: [(start: String, end: String, name: String)]] = [
        2026: [("2026-01-01", "2026-01-01", "元旦"),
               ("2026-02-15", "2026-02-21", "春节"),
               ("2026-04-04", "2026-04-06", "清明"),
               ("2026-05-01", "2026-05-05", "劳动节"),
               ("2026-06-19", "2026-06-21", "端午"),
               ("2026-09-25", "2026-09-27", "中秋"),
               ("2026-10-01", "2026-10-07", "国庆")],
        2027: [("2027-01-01", "2027-01-03", "元旦"),
               ("2027-02-05", "2027-02-13", "春节"),
               ("2027-04-03", "2027-04-05", "清明"),
               ("2027-05-01", "2027-05-05", "劳动节"),
               ("2027-06-09", "2027-06-09", "端午"),
               ("2027-09-15", "2027-09-15", "中秋"),
               ("2027-10-01", "2027-10-07", "国庆")],
    ]

    /// （如 2026-09-27 是中秋假期最后一天，参考图里标“假”不标“班”，故不列入）。
    private static let adjustedWorkdays: [Int: Set<String>] = [
        2026: ["2026-02-14", "2026-02-22", "2026-04-26", "2026-05-09", "2026-10-10"],
        2027: ["2027-01-31", "2027-02-14", "2027-05-08", "2027-09-26", "2027-10-09"],
    ]

    private static var cache: [String: DayInfo] = [:]

    /// 必须在主线程调用（DateUtil 用共享 DateFormatter，非线程安全）。
    /// 调用方按月分批、每批之间让出主线程，避免一次算 12 个月堵住界面。
    static func warmMonth(year: Int, month: Int) {
        guard let first = DateUtil.firstDayOfMonth(year: year, month: month) else { return }
        let days = DateUtil.daysInMonth(year: year, month: month)
        for offset in 0..<days {
            guard let date = DateUtil.calendar.date(byAdding: .day, value: offset, to: first) else { continue }
            _ = info(for: DateUtil.string(from: date))
        }
    }

    static func info(for dateString: String) -> DayInfo {
        if let cached = cache[dateString] { return cached }
        let result: DayInfo = {
            guard let date = DateUtil.date(from: dateString) else {
                return DayInfo(lunarText: "", isRedText: false, mark: nil)
            }
            let comps = gregorian.dateComponents([.year, .month, .day], from: date)
            let year = comps.year ?? 2026
            let md = String(format: "%02d-%02d", comps.month ?? 1, comps.day ?? 1)
            let lunar = chinese.dateComponents([.month, .day], from: date)
            let lunarMonth = lunar.month ?? 1
            let lunarDay = lunar.day ?? 1
            let isLeap: Bool = {
                guard let interval = chinese.dateInterval(of: .month, for: date) else { return false }
                let dayBefore = interval.start.addingTimeInterval(-86400)
                return chinese.component(.month, from: dayBefore) == lunarMonth
            }()
            let monthName = (isLeap ? "闰" : "") + lunarMonths[(lunarMonth - 1 + 12) % 12]
            let lunarText: String
            if lunarDay == 1 {
                lunarText = monthName
            } else {
                lunarText = lunarDays[(lunarDay - 1 + 30) % 30]
            }
            if let term = solarTerms[year]?[md] {
                return DayInfo(lunarText: term, isRedText: true, mark: mark(for: dateString, year: year))
            }
            if let fest = gregorianFestivals[md] {
                return DayInfo(lunarText: fest, isRedText: true, mark: mark(for: dateString, year: year))
            }
            let lunarKey = "\(lunarMonth)-\(lunarDay)"
            if let fest = lunarFestivals[lunarKey] {
                return DayInfo(lunarText: fest, isRedText: true, mark: mark(for: dateString, year: year))
            }
            // 除夕：腊月最后一天（即春节前一天）。
            let isEve: Bool = {
                guard let tomorrow = gregorian.date(byAdding: .day, value: 1, to: date) else { return false }
                let next = chinese.dateComponents([.month, .day], from: tomorrow)
                return next.month == 1 && next.day == 1
            }()
            if isEve {
                return DayInfo(lunarText: "除夕", isRedText: true, mark: mark(for: dateString, year: year))
            }
            // 假期首日显示假期名（如国庆只在 10-01 显示，10-02 起显示阴历）。
            let holidayName: String? = {
                for period in holidayPeriods[year] ?? [] where period.start == dateString {
                    return period.name
                }
                return nil
            }()
            if let holidayName {
                return DayInfo(lunarText: holidayName, isRedText: true, mark: mark(for: dateString, year: year))
            }
            return DayInfo(lunarText: lunarText, isRedText: false, mark: mark(for: dateString, year: year))
        }()
        cache[dateString] = result
        return result
    }

    static func info(for date: Date) -> DayInfo {
        info(for: DateUtil.string(from: date))
    }

    
    
    /// 假期首日的名字（如 2026-10-01 → 国庆），不是首日返回 nil。
    
    private static func mark(for dateString: String, year: Int) -> DayInfo.Mark? {
        for period in holidayPeriods[year] ?? [] {
            if dateString >= period.start && dateString <= period.end {
                return .holiday
            }
        }
        if adjustedWorkdays[year]?.contains(dateString) == true {
            return .workday
        }
        return nil
    }
}
