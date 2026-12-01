import Foundation
import WidgetKit

/// 刷新小组件时按 kind 逐个刷，不要用 reloadAllTimelines（一刀切，会浪费系统预算，
/// 苹果也建议只刷变了的那种）。5 种小组件都读同一份快照，快照变了就 5 种一起刷。
enum WidgetKinds {
    static let all = ["TodayWidget", "WeekWidget", "PayWidget", "MonthWidget", "LockWidget"]
    static func reloadTimelines() {
        for kind in all {
            WidgetCenter.shared.reloadTimelines(ofKind: kind)
        }
    }
}

/// 注意：重签（全能签）用的描述文件必须带这个 App Group，否则共享区读不到、小组件只显示占位。
enum WidgetGroup {
    static let suiteID = "group.com.paiban.app"
    static let snapshotFileName = "widget-snapshot.json"
}

struct WidgetSnapshot: Codable, Equatable {
    struct Day: Codable, Equatable {
        var date: String
        var shift: String
        var onLeave: Bool
        var leaveType: String?
        var isToday: Bool
    }
    struct Pay: Codable, Equatable {
        var year: Int
        var month: Int
        var salarySubtotal: Double?
        var salaryNet: Double?
        var bonusAfterTax: Double?
        var grandTotal: Double?
        var bonusTotal: Double?
        var incomeTax: Double?
        var attendance: Double?
        var tripleDays: Double?
        var overtimeDays: Double?
    }

    var savedAt: Date
    var displayName: String?   // 昵称/用户名
    var team: String           // 当前班组
    var teamHistory: [TeamHistoryEntry]
    var today: Day?
    var week: [Day]
    var monthDays: [Day]
    var monthYear: Int
    var month: Int
    var pay: Pay?
    var baseSalary: Double
    var earlyRate: Double
    var midRate: Double
    var mealRate: Double
    // 第 29 条（2026-11-26）：钱跟着工资权限走——只有开了工资权限才显示钱数。
    // payAccess=false 时小组件只显示班次和倒计时，不显示钱（今日/锁屏/本月工资都一样）。
    var payAccess: Bool = true
    // 第 40 条（2026-11-26）：今天的每日净预估输入（分摊 + 加成种类 + 零头班次），
    var todayInputs: PayCalc.DayEstimateInputs = PayCalc.DayEstimateInputs()

    static var preview: WidgetSnapshot {
        let weekShifts = ["休息", "早班", "早班", "休息", "日班", "日班", "中班"]
        var week: [Day] = []
        for i in 0..<7 {
            let d = 22 + i
            week.append(Day(date: String(format: "2026-11-%02d", d), shift: weekShifts[i], onLeave: false, leaveType: nil, isToday: d == 25))
        }
        var monthDays: [Day] = []
        let cycles = ["日班", "日班", "中班", "中班", "休息", "早班", "早班", "休息"]
        for d in 1...30 {
            let shift = cycles[(d + 3) % 8]
            monthDays.append(Day(date: String(format: "2026-11-%02d", d), shift: shift, onLeave: false, leaveType: nil, isToday: d == 25))
        }
        return WidgetSnapshot(
            savedAt: Date(),
            displayName: "张晓文",
            team: "B",
            teamHistory: [TeamHistoryEntry(team: "B", effectiveFrom: "2026-11-02")],
            today: Day(date: "2026-11-25", shift: "休息", onLeave: false, leaveType: nil, isToday: true),
            week: week,
            monthDays: monthDays,
            monthYear: 2026,
            month: 11,
            pay: Pay(year: 2026, month: 11, salarySubtotal: 3370, salaryNet: 2355.39, bonusAfterTax: 4682.05, grandTotal: 7037.44, bonusTotal: 4745.06, incomeTax: 63.01, attendance: 21, tripleDays: 0, overtimeDays: 2),
            baseSalary: 2420,
            earlyRate: 70,
            midRate: 30,
            mealRate: 10,
            payAccess: true,
            todayInputs: PayCalc.DayEstimateInputs(
                baseShare: 2420 / 21, extraShare: 180 / 21, contribShare: 1014.61 / 21,
                taxShare: 46.36 / 21, bonusShare: 4300 / 21, dailyRate: 2420 / 21.75,
                kinds: [], fractionExtra: 0, fractionKind: .normal)
        )
    }
}

enum WidgetSnapshotStore {
    static func containerURL() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetGroup.suiteID)
    }

    static func save(_ snapshot: WidgetSnapshot) {
        guard let url = containerURL()?.appendingPathComponent(WidgetGroup.snapshotFileName) else { return }
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func load() -> WidgetSnapshot? {
        guard let url = containerURL()?.appendingPathComponent(WidgetGroup.snapshotFileName),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func clear() {
        guard let url = containerURL()?.appendingPathComponent(WidgetGroup.snapshotFileName) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
