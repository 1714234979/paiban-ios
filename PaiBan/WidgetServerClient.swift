import Foundation

/// 小组件服务端直拉（1.2.7.006 重写）：只走设备直连，密钥那条路整个删掉。
/// App Group 还通的机器上，优先用快照（快、离线也能看），这条路只是兜底；
/// App Group 代码与权限原样保留，后期上架商店（正规签名）时再用它。
/// 这次云和隧道并行抢答、先到先得，总共 8 秒封顶；班次是核心必须拿到，
enum WidgetServerClient {
    private static let cachedSnapshotKey = "paiban.widgetServerSnapshot"
    private static let cachedAtKey = "paiban.widgetServerSnapshotAt"

    static func loadCached() -> WidgetSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: cachedSnapshotKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func loadFreshCached(maxAge: TimeInterval = 900) -> WidgetSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: cachedSnapshotKey),
              let at = UserDefaults.standard.object(forKey: cachedAtKey) as? Date,
              Date().timeIntervalSince(at) < maxAge,
              let snap = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else { return nil }
        return snap
    }

    static func fetchSnapshot(deviceId: String, now: Date = Date()) async -> WidgetSnapshot? {
        await withTaskGroup(of: WidgetSnapshot?.self) { group in
            group.addTask {
                await withTaskGroup(of: WidgetSnapshot?.self) { group in
                    group.addTask { await fetchFrom(base: ServerConfig.cloudBaseURL, deviceId: deviceId, now: now) }
                    if let tunnel = ServerConfig.nasTunnelBaseURL, !tunnel.isEmpty {
                        group.addTask { await fetchFrom(base: tunnel, deviceId: deviceId, now: now) }
                    }
                    for await snap in group {
                        if let snap {
                            group.cancelAll()
                            return snap
                        }
                    }
                    return nil
                }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(8 * 1_000_000_000))
                return nil
            }
            for await result in group {
                group.cancelAll()
                return result
            }
            return nil
        }
    }

    /// 单个地址拉一次：班次（range + month）是核心，必须拿到一个才有今天；
    private static func fetchFrom(base: String, deviceId: String, now: Date) async -> WidgetSnapshot? {
        let cal = DateUtil.calendar
        let ym = DateUtil.yearMonth(of: now)
        let weekday = cal.component(.weekday, from: now)
        let weekStart = DateUtil.addingDays(cal.startOfDay(for: now), -(weekday - 1))
        let weekStartStr = DateUtil.string(from: weekStart)
        let header = ("X-Device-Id", deviceId)
        async let rangeTask = get(path: "/api/v1/me/range", base: base, authHeader: header, query: ["start": weekStartStr, "days": "7"], as: RangeResponse.self)
        async let monthTask = get(path: "/api/v1/me/month", base: base, authHeader: header, query: ["year": "\(ym.year)", "month": "\(ym.month)"], as: MonthSchedule.self)
        async let meTask = get(path: "/api/v1/me", base: base, authHeader: header, as: UserProfile.self)
        async let payTask = get(path: "/api/v1/me/pay", base: base, authHeader: header, query: ["year": "\(ym.year)", "month": "\(ym.month)"], as: PayMonth.self)
        async let configTask: PayGlobalSettings = (try? await get(path: "/api/v1/config", base: base, authHeader: header, as: ServerConfigData.self))?.pay?.settings ?? PayGlobalSettings()
        let range = try? await rangeTask
        let month = try? await monthTask
        let profile = try? await meTask
        let pay = try? await payTask
        let rates = await configTask
        let todayStr = DateUtil.string(from: now)
        func toDay(_ d: DaySchedule) -> WidgetSnapshot.Day {
            WidgetSnapshot.Day(date: d.date, shift: d.shift, onLeave: d.onLeave ?? false, leaveType: d.leaveType, isToday: d.date == todayStr)
        }
        let week = (range?.days ?? []).map(toDay)
        let monthDays = (month?.days ?? []).map(toDay)
        guard let today = monthDays.first(where: { $0.date == todayStr }) ?? week.first(where: { $0.date == todayStr }) else { return nil }
        let ym = DateUtil.yearMonth(of: now)
        let cachedData = UserDefaults.standard.data(forKey: cachedSnapshotKey)
        let cached = cachedData.flatMap { try? JSONDecoder().decode(WidgetSnapshot.self, from: $0) }
        let team = profile?.displayTeam ?? cached?.team ?? ""
        let teamHistory = profile?.teamHistory ?? cached?.teamHistory ?? [TeamHistoryEntry(team: team, effectiveFrom: "\(ym.year)-\(String(format: "%02d", ym.month))-01")]
        let hasPayAccess = profile?.payAccess ?? cached?.payAccess ?? true
        let paySnap: WidgetSnapshot.Pay? = hasPayAccess ? pay.map { p in
            WidgetSnapshot.Pay(
                year: ym.year, month: ym.month,
                salarySubtotal: p.salarySubtotal, salaryNet: p.salaryNet,
                bonusAfterTax: p.bonusAfterTax, grandTotal: p.grandTotal,
                bonusTotal: p.bonusTotal, incomeTax: p.incomeTax,
                attendance: p.attendance, tripleDays: p.tripleDays, overtimeDays: p.overtimeDays)
        } : nil
        let base = pay?.baseSalary ?? profile?.paySettings?.baseSalary ?? cached?.baseSalary ?? 2420
        var todayInputs = PayCalc.DayEstimateInputs()
        if hasPayAccess, let p = pay {
            todayInputs = PayCalc.dayEstimateInputs(dateString: todayStr, monthDays: monthDays.map { (date: $0.date, shift: $0.shift, onLeave: $0.onLeave) }, pay: p, baseSalary: base, dailyRate: base / 21.75, basicDays: PayCalc.basicDays(year: ym.year, month: ym.month))
        }
        let snap = WidgetSnapshot(
            savedAt: Date(),
            displayName: profile?.displayName ?? cached?.displayName,
            team: team,
            teamHistory: teamHistory,
            today: today,
            week: week,
            monthDays: monthDays,
            monthYear: ym.year,
            month: ym.month,
            pay: paySnap,
            baseSalary: base,
            earlyRate: rates.earlyRate ?? 70,
            midRate: rates.midRate ?? 30,
            mealRate: rates.mealRate ?? 10,
            payAccess: hasPayAccess,
            todayInputs: todayInputs)
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: cachedSnapshotKey)
            UserDefaults.standard.set(Date(), forKey: cachedAtKey)
        }
        return snap
    }

    
    /// range/month 至少要有一个拿到今天，否则拼不出今天、回 nil；
    /// 「打开 App 同步一下」，班次组件不受影响）。
    
    

    private struct Envelope<T: Decodable>: Decodable {
        var ok: Bool
        var data: T?
        var error: String?
    }

    private static func get<T: Decodable>(path: String, base: String, authHeader: (name: String, value: String), query: [String: String] = [:], as type: T.Type) async throws -> T {
        var comps = URLComponents(string: base + path)
        if !query.isEmpty {
            comps?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps?.url else { throw URLError(.badURL) }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 8
        req.setValue(authHeader.value, forHTTPHeaderField: authHeader.name)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let env = try JSONDecoder().decode(Envelope<T>.self, from: data)
        guard env.ok, let value = env.data else { throw URLError(.cannotDecodeContentData) }
        return value
    }
}
