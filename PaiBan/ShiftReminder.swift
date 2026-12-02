import Foundation
import UserNotifications

/// 班次推送提醒（1.2.7.001，第 23 条）：本地通知，不走推送服务、不常驻后台。
/// 开：请求权限后，把未来 7 天每个班次前 30 分钟排一条通知；
/// 权限被拒：开关自动关掉并提示去系统设置里开。
enum ShiftReminder {
    static let enabledKey = "shiftReminderEnabled"
    static let removeAdsKey = "vipRemoveAds"

    /// 开关当前值（默认开）。
    static var isEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: enabledKey) == nil { return true }
            return UserDefaults.standard.bool(forKey: enabledKey)
        }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }

    static var removeAds: Bool {
        get { UserDefaults.standard.bool(forKey: removeAdsKey) }
        set { UserDefaults.standard.set(newValue, forKey: removeAdsKey) }
    }

    /// 请求通知权限（返回是否拿到）。
    static func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    /// 当前通知权限状态（.authorized / .denied / .notDetermined）。
    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// 正在等用户点系统权限弹窗时，不重复弹（启动 Task 与后台同步可能同时调进来）。
    private static var permissionRequestInFlight = false

    /// 提醒开着但权限还没定：直接弹系统原生权限弹窗（第 35 条，2026-11-26）；
    /// 开关不再显示开着。只弹一次：系统行为——用户点了允许/不允许后不会再弹；
    @MainActor
    static func ensurePermissionAndSchedule(store: AppStore) async -> Bool {
        // 画廊截图模式（--widget-preview 启动）不弹权限请求：
        // 弹窗本身能弹出来已由画廊第一轮截图证实（日历/详情两张上都有）。
        if CommandLine.arguments.contains("--widget-preview") { return false }
        guard isEnabled else { return false }
        let status = await authorizationStatus()
        if status == .authorized {
            await reschedule(store: store)
            return true
        }
        if status == .notDetermined {
            // 已有弹窗在等用户点了：这次不重复弹，等那边的结果（那边拿到就排）。
            guard !permissionRequestInFlight else { return false }
            permissionRequestInFlight = true
            let granted = await requestPermission()
            permissionRequestInFlight = false
            if granted {
                await reschedule(store: store)
                return true
            }
        }
        isEnabled = false
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        return false
    }

    /// 打开提醒：请求权限 → 排未来 7 天的班前 30 分钟通知。
    /// 权限被拒返回 false（调用方把开关关掉并提示去系统设置）。
    @MainActor
    static func enable(store: AppStore) async -> Bool {
        let granted = await requestPermission()
        guard granted else { return false }
        await reschedule(store: store)
        return true
    }

    /// 重新排未来 7 天的班前提醒（排班变了调用）。
    @MainActor
    static func reschedule(store: AppStore) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard isEnabled else { return }
        let status = await authorizationStatus()
        guard status == .authorized else { return }

        let team = store.myTeam
        let rotation = store.rotation
        let now = Date()
        for offset in 0..<7 {
            let date = DateUtil.addingDays(now, offset)
            let dateString = DateUtil.string(from: date)
            // 当天的班次（基础轮次 + 调班/请假后的实际班次，取自本地月缓存）。
            // 双班那天拆成两个班各排一条（早班 23:30 前一天提醒，中班当天 15:30 提醒）；
            // 单班排一条；休息/请假不排。
            let shift = store.shiftForDate(dateString, team: team, rotation: rotation)
            for part in ShiftStyle.parts(of: shift) {
                guard part == "日班" || part == "中班" || part == "早班" else { continue }
                let start = shiftStart(date: date, shift: part)
                let fire = start.addingTimeInterval(-30 * 60)
                guard fire > now else { continue }
                let content = UNMutableNotificationContent()
                content.title = "上班提醒"
                // 文案带上是几号的班：早班通知在前一天 23:30 触发，不写日期会误以为是今天的班
                //（2026-12-02 用户反馈：23:30 收到早班提醒，以为今天早班还要上，其实是次日 00:00 的班）。
                let dc = DateUtil.calendar.dateComponents([.month, .day], from: date)
                let monthDay = "\(dc.month ?? 1)月\(dc.day ?? 1)日"
                content.body = "还有 30 分钟上\(part)（\(monthDay) \(ShiftStyle.timeRange(for: part))）"
                content.sound = .default
                var comps = DateUtil.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                comps.second = 0
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(identifier: "shift-\(dateString)-\(part)",
                                                    content: content, trigger: trigger)
                try? await center.add(request)
            }
        }
    }

    /// 班次开始时间（当天）：早班 00:00、日班 08:00、中班 16:00。
    private static func shiftStart(date: Date, shift: String) -> Date {
        let hour: Int
        switch shift {
        case "日班": hour = 8
        case "中班": hour = 16
        default: hour = 0
        }
        var comps = DateUtil.calendar.dateComponents([.year, .month, .day], from: date)
        comps.hour = hour
        comps.minute = 0
        comps.second = 0
        return DateUtil.calendar.date(from: comps) ?? date
    }
}
