import SwiftUI
import UIKit

/// 固定 6 行（1.3.2.006，老爷 2026-11-28 12:53 亲口令「行距不一样，你改改我看看吧」）：
/// 慢拖时两页的行严丝合缝，不再错位。
private let calendarCellHeight: CGFloat = 54
private let calendarGridHeight: CGFloat = 6 * 54 + 5 * 4


struct CalendarView: View {
    @Environment(AppStore.self) private var store: AppStore

    @State private var selectedDay: DaySchedule?
    @State private var showDayDetail = false
    @State private var refreshTask: Task<Void, Never>?
    /// 调班/请假卡骨架延迟 150ms 的在途任务（1.3.2.006）：加载开始后 150ms 再现骨架，
    @State private var recordsSkeletonTask: Task<Void, Never>?
    @State private var showRecordsSkeleton = false
    /// 今天格轻高亮（1.3.2.007，iOS.docx §3.2）：点“今天”后目标格一次微闪（边框/底色，不放大）。
    @State private var todayFlashDate: String? = nil
    @State private var todayFlashTask: Task<Void, Never>? = nil
    /// 年月快选弹窗（1.3.2.013）：点月份标题弹出，选年月直接跳过去。
    @State private var showMonthJump = false
    /// 减弱动态效果（重做，1.3.2.008）：月份切换只做 0.15s 淡入，不做位移、不做数字滚动。
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // 月份切换重做（老爷 2026-11-28 14:30 亲口令「直接重做」）：分页走 SmoothMonthPager
    // 覆盖 10 年窗口 2016-11～2036-10），数组本身永远不变；基准月只在视图第一次创建时
    // 定一次（当月），之后不再动。pageIndex 是已落定的月份（汇总 + 记录都跟它走），
    // 拖拽中不动，只在分页落定时才变。
    @State private var pageIndex: Int = CalendarView.monthIndex(year: DateUtil.yearMonth(of: Date()).year, month: DateUtil.yearMonth(of: Date()).month)
    /// 标题跟的月份（2026-11-28 改，取代落定才变）：拖过一半就换（分页器的过半回调写这里），
    /// 落定时跟 pageIndex 同步；拖一半松手弹回时跟着回来。汇总/记录仍只跟 pageIndex（落定页）。
    /// 1.3.2.011（Gemini）：改成 MonthTitleState——过半变月只重绘标题，不带动整页重算与
    /// Metal 重栅格化；滑动中/0.28s 内连变禁动画，慢速单次点按保留数字滚动。
    @State private var titleState: MonthTitleState = {
        let now = DateUtil.yearMonth(of: Date())
        return MonthTitleState(monthIndex: CalendarView.monthIndex(year: now.year, month: now.month))
    }()
    @State private var didStartBackgroundWarmup = false
    /// 冷启动回当天只做一次（切 Tab 闪跳的根因，见下面 .task）：
    /// .task 在切 Tab 回来时也会重跑（视图重进层级），不加标志每次回来都强制回当月，
    /// 先闪一帧离开时的月份再跳回当月；有了标志，只有第一次创建时才回当天。
    @State private var didInitialMonthAlign = false
    /// 基准月（视图第一次创建时的当月，之后不再动）：月份偏移数组相对它算。
    @State private var baseIndex: Int = {
        let now = DateUtil.yearMonth(of: Date())
        return CalendarView.monthIndex(year: now.year, month: now.month)
    }()
    private var pageRange: Range<Int> { (baseIndex - 120)..<(baseIndex + 120) }
    private var monthOffsets: [Int] { Array(-120..<120) }
    private var selectedOffsetBinding: Binding<Int> {
        Binding(get: { pageIndex - baseIndex }, set: { pageIndex = baseIndex + $0 })
    }
    private var currentMonthIndex: Int {
        let now = DateUtil.yearMonth(of: Date())
        return Self.monthIndex(year: now.year, month: now.month)
    }

    /// 预加载窗口（1.3.2.004，老爷 2026-11-28 11:32 亲口定）：
    /// 当前页前后各 10 个月，共 21 页——“我每翻一页就加载 21 页”。
    /// 每页的格子在父视图提前算好存在这里，页滑过来时直接用，
    private static let preloadRadius = 10
    @State private var preloadedGrids: [Int: [MonthPageView.GridDay]] = [:]
    /// 预加载格子的在途任务（1.3.2.010）：新任务来了旧任务直接取消，只留最新的；
    @State private var preloadTask: Task<Void, Never>?

    /// 共享班表页（1.2.7.001，第 24 条）。
    @State private var showShareSchedule = false
    /// 手动排班页（1.2.7.002）：手动模式时从排班页进。
    @State private var showManualSchedule = false

    static func monthIndex(year: Int, month: Int) -> Int { year * 12 + (month - 1) }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 1.3.2.012（老爷 2026-11-28 亲口令）：标题放最上、黑卡放标题下、
                // 两页标题与黑卡同高，切 Tab 不再有割裂感。
                monthNavigator
                    .padding(.top, 8)
                    .sheet(isPresented: $showMonthJump) {
                        MonthJumpSheet(currentIndex: pageIndex, range: pageRange) { goToMonth($0) }
                    }
                // 顶卡（1.3.2.016，Gemini 升级版规格）：两区紧凑结构，高度固定。
                todayOverviewCard
                // 1.2.7.002：日历只留月视图（周视图已删）。
                monthPager
                // 班次切换栏（1.3.2.016，Gemini 升级版规格）：弹性滑块（纯实心、无玻璃），
                ElasticTeamSegmentedBar(
                    items: TeamInfo.allTeams.map { "\($0)班" },
                    myTeamIndex: TeamInfo.allTeams.firstIndex(of: store.myTeam),
                    selectedIndex: teamIndexBinding
                )
                summaryLine
                recordsSection
                syncTimeFooter
            }
            .padding(.horizontal, 16)
            // 底部留白（1.3.2.012，Gemini 2026-11-28 逐帧复核）：滑到底时统计卡和同步时间
            .padding(.bottom, 24)
            // 底部留白（重做，老爷 2026-11-28 14:36 亲口令）：1.3.2.006 加的 88pt 删掉——
            // 那是给自定义底栏留的，底栏已改回原生 TabView（iOS 26+ 液态玻璃），
            // 安全区由原生底栏自动处理，不再手动垫大额留白。
            // 照样落在 iOS 26/27 悬浮胶囊底栏盖住的那截里——垫数字修不了静止位置。
            // 2026-11-28 底栏改成永不收起（.never）：底栏一直在、统计栏上面还有调班/请假卡
            // + 同步时间，统计栏本身在底栏上方，完整露出，不再被收起的小圆球盖住。
        }
        // 1.3.2.014：右下角悬浮「今天」删了（老爷令）——回到今天改成顶卡里的
        // 「今天」按钮（见 todayOverviewCard，1.3.2.016 起在顶卡上行右端），
        // 排班/工资两页一样；悬浮钮压底栏、又多一个浮层，不要了。
        // 1.3.0.013：滚动指示条常显（老爷 19:24 说「没有滑动框」）——.visible 没用，
        .modifier(AlwaysVisibleScrollIndicator())
        .background(AppStyle.pageBackground)
        // 会透过导航栏、和「排班」标题重叠。2026-11-28 改回系统原生 .automatic：
        .toolbarBackground(.automatic, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showShareSchedule = true
                } label: {
                    // 1.3.2.017（老爷 2026-11-28 20:45 亲口令）：分享图标在玻璃圆框里偏了——
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 36, height: 36)
                        .offset(y: -1)
                }
                .accessibilityLabel("共享班表")
            }
            if store.rotation.isManual {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("手动排班") { showManualSchedule = true }
                }
            }
        }
        .navigationDestination(isPresented: $showShareSchedule) {
            ShareScheduleView().toolbar(.hidden, for: .tabBar)
        }
        .navigationDestination(isPresented: $showManualSchedule) {
            ManualScheduleView()
        }
        .task {
            // 1.2.6 冷启动回当天：进页对齐到今天所在的月（不再跟 Store 恢复的月份走）。
            // 切 Tab 闪跳的根因（2026-11-28 录屏 00:50）：.task 不只在视图第一次创建时跑——
            // 切 Tab 回来视图重进层级，.task 也重跑；原来每次都强制回当月，所以从设置切回
            // 排班时先闪一帧离开时的月份（2027年7月）再跳回当月（2026年11月）。
            // 修法：只第一次跑时回当天（didInitialMonthAlign 标志），切 Tab 回来只做预取/刷新，
            if !didInitialMonthAlign {
                didInitialMonthAlign = true
                let now = DateUtil.yearMonth(of: Date())
                pageIndex = min(max(Self.monthIndex(year: now.year, month: now.month), pageRange.lowerBound), pageRange.upperBound - 1)
                titleState.update(to: pageIndex)
                store.setCurrentMonth(year: now.year, month: now.month)
            }
            if store.month == nil {
                await store.refreshMonth()
            }
            let next = yearMonth(from: pageIndex + 1)
            let prev = yearMonth(from: pageIndex - 1)
            store.prefetchMonth(year: next.year, month: next.month)
            store.prefetchMonth(year: prev.year, month: prev.month)
            // 1.3.2.004：进页就把前后 10 个月共 21 页的格子算好，第一次滑就不用现算。
            preloadAround(pageIndex)
            // 1.1.3：阴历缓存预热 + 工资输入补齐（日历的三薪标与底部统计要用）。
            // 避免一次算 240 个月堵住界面；滑到新月时阴历已是缓存，不再现算。
            if !didStartBackgroundWarmup {
                didStartBackgroundWarmup = true
                Task {
                    for idx in pageRange {
                        let ym = yearMonth(from: idx)
                        ChineseCalendar.warmMonth(year: ym.year, month: ym.month)
                        await Task.yield()
                    }
                }
                Task {
                    let years = Set(pageRange.map { yearMonth(from: $0).year })
                    await store.ensureYearDays(years: Array(years).sorted())
                }
            }
        }
        // 再换月 + 预取前后月 + 刷新。标题和底部统计直接跟 pageIndex 走（见 pagerTitle /
        .onChange(of: pageIndex) { newIndex in
            // 落定就跟标题同步（标题平时跟过半回调走，落定时一定等于 pageIndex）。
            titleState.update(to: newIndex)
            // 1.3.2.004：落到哪页就以那页为中心重算 21 页——下一页还没滑到就已经算好了。
            preloadAround(newIndex)
            refreshTask?.cancel()
            refreshTask = Task {
                try? await Task.sleep(nanoseconds: 400_000_000)
                guard !Task.isCancelled else { return }
                let ym = yearMonth(from: newIndex)
                store.setCurrentMonth(year: ym.year, month: ym.month)
                let next = yearMonth(from: newIndex + 1)
                let prev = yearMonth(from: newIndex - 1)
                store.prefetchMonth(year: next.year, month: next.month)
                store.prefetchMonth(year: prev.year, month: prev.month)
                await store.refreshMonth()
            }
        }
        .onChange(of: store.viewTeam) { _ in
            // 1.3.2.014：切班闪屏修——.012 的 teamFade（先淡出 0.15s、150ms 后再淡入）
            // 删掉淡出淡入，换班组直接换数据——当前页 21 页预加载是同步算好的（buildGridDays
            // 1.3.2.004：换班组立刻按新班组重算 21 页（monthFor 按新班组算），再后台刷新。
            preloadAround(pageIndex, forceRebuild: true)
            Task { await store.refreshMonth() }
        }
        // 切 Tab 回来自动归位（1.3.2.016，老爷令）：切到别的 Tab（工资/设置）再回来，
        // 推入弹出回来不触发（selectedTab 没变），不误重置；同页内左右滑、
        .onChange(of: store.selectedTab) { newTab in
            if newTab == 0 {
                goToMonth(currentMonthIndex)
            }
        }
        // 1.3.2.004：日历真数据到了 / 显示设置（周一首日、显示上下月）改了，
        // 预加载的 21 页整窗重算，已缓存的页直接复用。
        .onChange(of: store.calendarVersion) { _ in preloadAround(pageIndex, forceRebuild: true) }
        .onChange(of: store.calendarDisplay) { _ in preloadAround(pageIndex, forceRebuild: true) }
        .onChange(of: store.holidaysUpdatedAt) { _ in preloadAround(pageIndex, forceRebuild: true) }
        .sheet(isPresented: $showDayDetail) {
            if let selectedDay {
                DayDetailView(day: selectedDay)
            }
        }
    }


    /// 顶卡（1.3.2.016，Gemini 升级版规格 + 老爷令重构）：TodayOverviewCard，
    /// 徽标点回本班、「今天」按钮回当月（走 goToToday）。
    private var todayOverviewCard: some View {
        let inputs = store.todayEstimateInputs
        return TodayOverviewCard(
            dateText: todayDateLine,
            myTeam: store.myTeam,
            isViewingOtherTeam: store.viewTeam != store.myTeam,
            shiftName: todayShiftName,
            shiftTime: todayShiftTime,
            day: store.todaySchedule,
            nextWorkDay: nextWorkDay,
            earlyRate: inputs.earlyRate,
            midRate: inputs.midRate,
            inputs: inputs.inputs,
            payAccess: store.payAccess,
            hideAmounts: Bindable(store).hideAmounts,
            showBackToToday: pageIndex != currentMonthIndex,
            onTapMyTeamBadge: { store.viewTeam = store.myTeam },
            onBackToToday: goToToday
        )
    }

    /// 班组下标桥接（1.3.2.016）：弹性切换栏绑的是 selectedIndex（Int），
    /// 选中变化写回 store.viewTeam；viewTeam 一定在四班里，fallback 只是兜底。
    private var teamIndexBinding: Binding<Int> {
        Binding(
            get: { TeamInfo.allTeams.firstIndex(of: store.viewTeam) ?? TeamInfo.allTeams.firstIndex(of: store.myTeam) ?? 1 },
            set: { index in
                guard TeamInfo.allTeams.indices.contains(index) else { return }
                let team = TeamInfo.allTeams[index]
                if team != store.viewTeam {
                    store.viewTeam = team
                }
            }
        )
    }

    private var todayDateLine: String {
        let today = Date()
        let ym = DateUtil.yearMonth(of: today)
        let day = DateUtil.calendar.component(.day, from: today)
        return "\(DateUtil.yearMonthTitle(year: ym.year, month: ym.month))\(day)日 \(DateUtil.weekdayCN(of: today))"
    }

    /// 今天什么班：名与时间分开给顶卡（1.3.3.004 上下排）。名如“中班”、
    private var todayShiftName: String {
        guard let day = store.todaySchedule else { return "—" }
        if day.onLeave == true {
            let t = day.leaveType ?? ""
            return t.isEmpty ? "请假" : "请假（\(t)）"
        }
        if day.isRest { return "休息" }
        let parts = ShiftStyle.parts(of: day.shift)
        if parts.count > 1 {
            return parts.joined(separator: " + ")
        }
        return day.shift
    }

    private var todayShiftTime: String? {
        guard let day = store.todaySchedule else { return nil }
        if day.onLeave == true || day.isRest { return nil }
        return day.displayTime
    }

    /// 下次上班（1.3.4.003，老爷 2026-11-30 07:00 亲口令）：今天休息/请假时，
    private var nextWorkDay: TodayOverviewCard.NextWorkDay? {
        guard let today = store.todaySchedule, today.onLeave == true || today.isRest else { return nil }
        let cal = DateUtil.calendar
        let startOfToday = cal.startOfDay(for: Date())
        for offset in 1...30 {
            guard let date = cal.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            guard let day = store.dayFor(dateString: DateUtil.string(from: date)) else { continue }
            if day.onLeave == true || day.isRest { continue }
            let segments = PayCalc.todaySegments(shift: day.shift, day: date)
            guard let first = segments.first else { continue }
            let parts = ShiftStyle.parts(of: day.shift)
            let shiftName = parts.count > 1 ? parts.joined(separator: " + ") : day.shift
            let comps = cal.dateComponents([.month, .day], from: date)
            let dateText = "\(comps.month ?? 0)月\(comps.day ?? 0)日"
            return TodayOverviewCard.NextWorkDay(date: date, dateText: dateText, shiftName: shiftName, start: first.start)
        }
        return nil
    }

    /// 月份标题栏（重做，老爷 2026-11-28 14:30 亲口令）：共用的 MonthHeaderView——
    /// 标题绝对居中（等宽数字，1.3.2.011：标题走 MonthTitleState，滑动中只重绘标题），
    ///（左右箭头 + Spacer + 标题 + 今天 + Spacer + 箭头）整段删掉。
    /// “今天”按钮不在标题栏里（1.3.2.014：顶卡右下角的「回到今天」按钮；
    private var monthNavigator: some View {
        ObservedMonthHeaderView(
            state: titleState,
            onPrevious: { goToMonth(pageIndex - 1) },
            onNext: { goToMonth(pageIndex + 1) },
            onTitleTap: { showMonthJump = true }
        )
    }


    /// 周一为每周首日时，顺序从周一开始（1.2.7.001）。
    /// 2026-11-28 改：原来固定在分页器外面，星期栏和网格是两套宽度，列对不齐
    ///（实测网格比星期栏右移 16pt）；现在放进每页里，和网格同一宽度，列永远对齐。
    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(Array(weekdayTitles.enumerated()), id: \.offset) { i, title in
                Text(title)
                    .appFont(size: AppFont.caption, weight: 400)
                    .foregroundColor(weekdayTitles[i] == "日" || weekdayTitles[i] == "六" ? .green : .primary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
    private var weekdayTitles: [String] {
        store.calendarDisplay.mondayFirst
            ? ["一", "二", "三", "四", "五", "六", "日"]
            : ["日", "一", "二", "三", "四", "五", "六"]
    }

    private var monthPager: some View {
        VStack(spacing: 8) {
            // 月份分页重做（老爷 2026-11-28 14:30 亲口令）：共用的 SmoothMonthPager——
            // TabView 分页 + 每页 GeometryReader 报位置（标题视差）整段删掉。
            // 每页固定高（外框总高不变），行距恒定 6pt；滑页时不再重新布局、不再因周数
            // 月份数据走 store.monthFor：有缓存直接取，没缓存本地 8 天一轮算好缓存起来，
            // 滑页时不再现算、不再发网络请求。
            // 白卡进页（2026-11-28 改）：整张白卡（含星期栏）放进每一页里，跟着月份一起滑——
            // 星期栏和网格同一页、同一宽度，列永远对齐；滑走时星期栏也跟着走。
            //（2026-11-28 实测：网格比星期栏右移 16pt，周六 pill 被切约 12pt）。
            // 不再在分页器上写死 344pt（那是旧结构、卡片在外面的高度）。
            SmoothMonthPager(monthOffsets: monthOffsets, selectedOffset: selectedOffsetBinding, pagePadding: 0, onMidpointPageChange: { offset in
                titleState.update(to: baseIndex + offset)
            }, onScrollingChange: { scrolling in
                titleState.setScrolling(scrolling)
            }) { offset in
                let ym = yearMonth(from: baseIndex + offset)
                VStack(spacing: 2) {
                    weekdayHeader
                    MonthPageView(
                        year: ym.year, month: ym.month,
                        preloadedDays: preloadedGrids[baseIndex + offset],
                        isSelected: { selectedDay?.date == $0 },
                        onSelectDay: { day in
                            selectedDay = day
                            showDayDetail = true
                        },
                        onSelectAdjacentMonth: { y, m in
                            goToMonth(Self.monthIndex(year: y, month: m))
                        },
                        flashDate: todayFlashDate
                    )
                    // 切班组时网格层不做隐式动画（1.3.2.016）：切换栏的 withAnimation(spring)
                    // 这里把动画清掉，色块直接换。分页滑动（ScrollView 层）与今天格微闪
                    .transaction { $0.animation = nil }
                }
                .padding(12)
                .background(AppStyle.surface1, in: RoundedRectangle(cornerRadius: 16))
            }
            if store.isLoadingMonth {
                ProgressView("正在加载…")
                    .padding(.top, 8)
            }
            // 1.3.2.016（老爷令：直接删掉）：「看的是 D班的排班……」两行长文案整段删掉，
            // 不留开关；切班组时页面骨架不再上下跳动。归属提示改由切换栏上本人班组的
        }
    }

    /// 汇总与记录看的月份：直接取当前页那份（缓存或本地算，秒出，不等网络）。
    private var displayedMonth: MonthSchedule? {
        let ym = yearMonth(from: pageIndex)
        return store.monthFor(year: ym.year, month: ym.month)
    }


    /// 1.1.3：删掉「双班 X 天」，改成「三薪 X 天」「加班 X 天」，
    /// 取当月工资算法里的 tripleDays / overtimeDays（12 月是三薪 0 天、加班 1 天）；
    /// 只在看自己班且算得出时显示数字，算不出（输入没到齐）先显示“—”，输入到了重画。
    /// 第 41 条（2026-11-26）：应出勤后面加「基本天数 N 天」（取当月 BASIC_DAYS，11 月 21 天），随月份变。
    /// 底部统计卡（1.3.2.014，Gemini 排版）：四列大数字（实际出勤/休息/三薪/加班），
    /// 下面一行小字放应出勤、基本天数、请假——信息一个不少，只是从一行小字改成
    private var summaryLine: some View {
        // payInputsVersion 订阅从 MonthPageView.body 挪到这里（Gemini 1.3.2.011）：
        // 工资输入到齐时底部统计（三薪 X 天 / 加班 X 天）要重算，这里订阅就够了；
        let _ = store.payInputsVersion
        let ym = yearMonth(from: pageIndex)
        var triple = "—"
        var overtime = "—"
        if let info = store.triplePayInfo(year: ym.year, month: ym.month) {
            triple = formatDays(info.tripleDays)
            overtime = formatDays(info.overtimeDays)
        }
        // 第 44 条（2026-11-26）：应出勤是排班算的出勤（基础轮班天数，
        let baseWorkDays = PayCalc.countBaseWork(yearDays: displayedMonth?.days ?? [], year: ym.year, month: ym.month)
        let statutoryBasicDays = PayCalc.basicDays(year: ym.year, month: ym.month)
        return Group {
            if let stats = displayedMonth?.stats {
                VStack(spacing: 8) {
                        HStack(spacing: 0) {
                            statCell(value: "\(MoneyUtil.int(stats.actualShifts))班", label: "实际出勤")
                            Rectangle().fill(AppStyle.outline).frame(width: 1, height: 30)
                            statCell(value: "\(MoneyUtil.int(stats.restDays))天", label: "休息")
                            Rectangle().fill(AppStyle.outline).frame(width: 1, height: 30)
                            statCell(value: triple == "—" ? "—" : "\(triple)天", label: "三薪")
                            Rectangle().fill(AppStyle.outline).frame(width: 1, height: 30)
                            statCell(value: overtime == "—" ? "—" : "\(overtime)天", label: "加班")
                        }
                        Text("当月应出勤 \(baseWorkDays) 天 · 基本天数 \(statutoryBasicDays) 天 · 请假 \(MoneyUtil.int(stats.leaveDays)) 天")
                            .appFont(size: AppFont.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(AppStyle.cardPadding)
                    .frame(maxWidth: .infinity)
                    .background(AppStyle.surface1, in: RoundedRectangle(cornerRadius: AppStyle.cardRadius))
            }
        }
    }

    
    private func statCell(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .appFont(size: AppFont.headline, weight: 700).monospacedDigit()
                .foregroundColor(AppStyle.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .appFont(size: AppFont.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    /// 天数显示：整数不带小数（如 0、1），小数保留 1 位。
    private func formatDays(_ value: Double) -> String {
        if value == value.rounded() { return "\(Int(value))" }
        return String(format: "%.1f", value)
    }


    /// 当前页那年那月（跟滑页走，不等网络）。
    private var displayedYearMonth: (year: Int, month: Int) { yearMonth(from: pageIndex) }

    /// 当前页那月的调班记录（月缓存里读）：到了就是数组，没到是 nil（显示“正在加载…”）；
    /// 看别的班时没有自己的记录，直接给 []（对方的调班不动，见 overlayPartnerRecords）。
    private var displayedSwaps: [SwapRecord]? {
        let _ = store.recordsVersion
        guard store.viewTeam == store.myTeam else { return [] }
        let ym = displayedYearMonth
        return store.swapsFor(year: ym.year, month: ym.month)
    }
    /// 当前页那月的请假记录（同上）。
    private var displayedLeaves: [LeaveRecord]? {
        let _ = store.recordsVersion
        guard store.viewTeam == store.myTeam else { return [] }
        let ym = displayedYearMonth
        return store.leavesFor(year: ym.year, month: ym.month)
    }
    /// 当前页那月的调班记录并成“替班日 + 还班日”一条（跟原来 mergedSwapRows 同算法，
    /// 只改数据源：原来读 store.swaps（落定刷新才换月），现在读当前页的月缓存）。
    private var displayedSwapRows: [SwapRow] {
        let swaps = displayedSwaps ?? []
        return {
            let sorted = swaps.sorted { $0.date < $1.date }
            var byDate: [String: SwapRecord] = [:]
            for s in sorted { byDate[s.date] = s }
            var visited = Set<String>()
            var rows: [SwapRow] = []
            for s in sorted {
                if visited.contains(s.date) { continue }
                visited.insert(s.date)
                var group = [s]
                for linkedDate in [s.coverDate, s.paybackDate].compactMap({ $0 }) {
                    if let other = byDate[linkedDate], !visited.contains(linkedDate) {
                        visited.insert(linkedDate)
                        group.append(other)
                    }
                }
                for other in sorted where !visited.contains(other.date) {
                    if other.coverDate == s.date || other.paybackDate == s.date {
                        visited.insert(other.date)
                        group.append(other)
                    }
                }
                group.sort { $0.date < $1.date }
                rows.append(SwapRow(key: group.map(\.date).joined(separator: "+"), records: group))
            }
            return rows
        }()
    }

    private var isRecordsLoading: Bool { displayedSwaps == nil || displayedLeaves == nil }

    /// 骨架延迟 150ms（1.3.2.006）：加载开始后 150ms 再现骨架，数据快回来就不闪；
    private func scheduleRecordsSkeleton() {
        recordsSkeletonTask?.cancel()
        recordsSkeletonTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            showRecordsSkeleton = true
        }
    }
    private func hideRecordsSkeleton() {
        recordsSkeletonTask?.cancel()
        recordsSkeletonTask = nil
        showRecordsSkeleton = false
    }

    private var recordsSection: some View {
        // 1.3.2.004（老爷 2026-11-28 11:33 亲口定）：这张卡一直存在，不再没记录就藏掉——
        // 卡的高度不再忽有忽无，滑页时页面不再往上跳。数据跟当前页走（月缓存，预加载 21 页）。
        VStack(alignment: .leading, spacing: 8) {
            Text("本月调班 / 请假")
                .appFont(size: AppFont.headline, weight: 600)
            if isRecordsLoading {
                // 骨架屏（1.3.2.005，方案 §4.4/§5.4）：两行灰条，按记录行的样子排
                //（日期 + 内容），不转圈、不闪烁；数据到了直接换真内容。
                // 1.3.2.006：加载开始 150ms 后才出现，数据快回来时不闪骨架；
                if showRecordsSkeleton {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            SkeletonBar(width: 86, height: 14)
                            SkeletonBar(width: 150, height: 14)
                        }
                        HStack(spacing: 8) {
                            SkeletonBar(width: 86, height: 14)
                            SkeletonBar(width: 110, height: 14)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } else if displayedSwapRows.isEmpty && (displayedLeaves ?? []).isEmpty {
                Text("本月没有调班请假")
                    .appFont(size: AppFont.bodySmall)
                    .foregroundColor(.secondary)
            } else {
                ForEach(displayedSwapRows, id: \.key) { row in
                    VStack(alignment: .leading, spacing: 2) {
                                ForEach(row.records, id: \.date) { record in
                                    HStack(alignment: .center) {
                                        Circle()
                                            .fill(Color.blue)
                                            .frame(width: 8, height: 8)
                                        Text(record.date)
                                            .appFont(size: AppFont.bodySmall)
                                        Text("调成 \(record.shift ?? "")")
                                            .appFont(size: AppFont.bodySmall)
                                        if let partner = record.partner, !partner.isEmpty {
                                            Text("与 \(partner)班对调")
                                                .appFont(size: AppFont.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        if let note = record.note, !note.isEmpty {
                                            Text(note)
                                                .appFont(size: AppFont.caption)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                                if row.records.count > 1,
                                   let payback = row.records.compactMap({ $0.paybackDate ?? $0.coverDate }).first {
                                    Text("还班日：\(payback)")
                                        .appFont(size: AppFont.caption)
                                        .foregroundColor(.secondary)
                                        .padding(.leading, 16)
                                }
                            }
                            .padding(.vertical, 4)
                }
                ForEach(displayedLeaves ?? [], id: \.date) { leave in
                    HStack(alignment: .center) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 8, height: 8)
                        Text(leave.date)
                            .appFont(size: AppFont.bodySmall)
                        Text(leave.type ?? "请假")
                            .appFont(size: AppFont.bodySmall)
                            .foregroundColor(.red)
                        Spacer()
                        if let note = leave.note, !note.isEmpty {
                            Text(note)
                                .appFont(size: AppFont.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        // 通栏长条（2026-11-28 老爷亲口令）：和上面统计卡同宽——原来这张卡没有
        // 底栏已改成永不收起（.never），收起的小圆球不会再盖住这张卡的标题和第一条记录；
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppStyle.cardPadding)
        .background(AppStyle.surface1)
        .cornerRadius(AppStyle.cardRadius)
        // 骨架延迟 150ms（1.3.2.006）：加载开始计时、结束立刻消失、消失时取消任务。
        .onChange(of: isRecordsLoading) { loading in
            if loading { scheduleRecordsSkeleton() } else { hideRecordsSkeleton() }
        }
        .onAppear {
            if isRecordsLoading { scheduleRecordsSkeleton() }
        }
        .onDisappear {
            hideRecordsSkeleton()
        }
    }

    /// 数据更新时间（1.3.2.005，方案 §9 第四条）：本地缓存最后一次成功取数的时间；
    private var syncTimeFooter: some View {
        Group {
            if let at = store.lastSyncAt {
                Text("数据更新于 \(Self.syncTimeFormatter.string(from: at))")
                    .appFont(size: AppFont.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private static let syncTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private struct SwapRow: Identifiable {
        let key: String
        let records: [SwapRecord]
        var id: String { key }
    }

    

    private func yearMonth(from index: Int) -> (year: Int, month: Int) { (index / 12, index % 12 + 1) }

    /// 窗口外的旧页直接丢掉，只留 21 页；数据变了（日历数据/换班组/显示设置）
    /// 就整窗重算，已缓存的页直接复用、不重复算。
    /// 1.3.2.010：改成异步任务、中心优先——原来 21 页同步一口气算完，
    /// 任务可取消：快滑连续落定、旧任务被取消时，当前月也已经算好了，不会被打断。
    /// 1.3.2.011（Gemini）：当前页与左右邻页若缺失立刻同步补齐（保证滑过去零等待），
    private func preloadAround(_ center: Int, forceRebuild: Bool = false) {
        preloadTask?.cancel()
        let lo = max(pageRange.lowerBound, center - Self.preloadRadius)
        let hi = min(pageRange.upperBound - 1, center + Self.preloadRadius)

        var next: [Int: [MonthPageView.GridDay]] = [:]
        next.reserveCapacity(hi - lo + 1)
        if !forceRebuild {
            for idx in lo...hi {
                if let cached = preloadedGrids[idx] {
                    next[idx] = cached
                }
            }
        }

        // 当前页与左右邻页若缺失立刻补齐，保证滑过去零等待。
        let immediateIndices = [center, center + 1, center - 1].filter { $0 >= lo && $0 <= hi && next[$0] == nil }
        for idx in immediateIndices {
            let ym = yearMonth(from: idx)
            next[idx] = MonthPageView.buildGridDays(year: ym.year, month: ym.month, store: store)
        }
        if forceRebuild || !immediateIndices.isEmpty || next.count != preloadedGrids.count {
            preloadedGrids = next
        }

        var remaining: [Int] = []
        for d in 2...Self.preloadRadius {
            let p = center + d
            let m = center - d
            if p <= hi, next[p] == nil { remaining.append(p) }
            if m >= lo, next[m] == nil { remaining.append(m) }
        }
        guard !remaining.isEmpty else { return }

        preloadTask = Task { @MainActor in
            var batch: [Int: [MonthPageView.GridDay]] = [:]
            for idx in remaining {
                if Task.isCancelled { return }
                let ym = yearMonth(from: idx)
                batch[idx] = MonthPageView.buildGridDays(year: ym.year, month: ym.month, store: store)
                await Task.yield()
            }
            guard !Task.isCancelled, !batch.isEmpty else { return }
            var merged = preloadedGrids
            for (k, v) in batch where k >= lo && k <= hi {
                merged[k] = v
            }
            preloadedGrids = merged
        }
    }

    /// 箭头 / 今天 / 邻月点按切月（重做）：直接改 pageIndex（已落定），标题立刻淡入过去
    ///（1.3.2.011：标题走 MonthTitleState，慢速单次点按保留数字滚动）；分页器收到 selectedOffset
    /// 不碰视差——旧的 jumpToMonth（20pt 轻移 + 交叉淡入）整段删掉。
    private func goToMonth(_ index: Int) {
        let target = min(max(index, pageRange.lowerBound), pageRange.upperBound - 1)
        titleState.update(to: target)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .snappy(duration: 0.25)) {
            pageIndex = target
        }
    }

    /// 点“今天”（1.3.2.007，iOS.docx §3.2）：不在当月时平滑切回当月；目标日期格一次
    /// 已在当月时只闪格子，不跳页。减弱动态效果时不闪（当天已有绿边框标识）。
    private func goToToday() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let target = currentMonthIndex
        if target == pageIndex {
            flashTodayCell()
        } else {
            goToMonth(target)
            if !reduceMotion {
                // 页落定（0.25s）后再闪格子，免得格子还没滑到位就闪完了。
                flashTodayCell(after: 300_000_000)
            }
        }
    }

    private func flashTodayCell(after delayNanoseconds: UInt64 = 0) {
        todayFlashTask?.cancel()
        todayFlashTask = Task { @MainActor in
            if delayNanoseconds > 0 { try? await Task.sleep(nanoseconds: delayNanoseconds) }
            guard !Task.isCancelled else { return }
            todayFlashDate = DateUtil.string(from: Date())
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard !Task.isCancelled else { return }
            todayFlashDate = nil
        }
    }
    }


struct MonthPageView: View {
    @Environment(AppStore.self) private var store: AppStore
    let year: Int
    let month: Int
    /// 父视图预加载好的本页格子（前后 10 个月共 21 页）：有就直接用，不拍快照、
    /// 不等出现时现算；没有（窗口外、刚翻过来的新页）才走原来的快照兜底。
    /// 1.3.2.004（老爷 2026-11-28 11:32 亲口定预加载 21 页）。
    /// 1.3.2.011（Gemini）：格子改成预计算好的 GridDay（三薪标/假班标/阴历文案
    let preloadedDays: [GridDay]?
    let isSelected: (String) -> Bool
    let onSelectDay: (DaySchedule) -> Void
    let onSelectAdjacentMonth: (Int, Int) -> Void
    /// 点“今天”后要微闪的日期（1.3.2.007，iOS.docx §3.2）：等于今天的格子闪一次，平时是 nil。
    /// 注意：let 常量带默认值时不能在 init 里再赋值（会报“只能初始化一次”），
    let flashDate: String?

    /// 显式初始化（1.3.2.007：合成的 memberwise init 在这台工具链上不认新加的
    init(
        year: Int,
        month: Int,
        preloadedDays: [GridDay]?,
        isSelected: @escaping (String) -> Bool,
        onSelectDay: @escaping (DaySchedule) -> Void,
        onSelectAdjacentMonth: @escaping (Int, Int) -> Void,
        flashDate: String? = nil
    ) {
        self.year = year
        self.month = month
        self.preloadedDays = preloadedDays
        self.isSelected = isSelected
        self.onSelectDay = onSelectDay
        self.onSelectAdjacentMonth = onSelectAdjacentMonth
        self.flashDate = flashDate
    }

    enum GridDayKind { case leading, current, trailing }

    /// 预计算好三薪标、假/班标、阴历文案的格子数据，渲染 42 格时零字典分配、零线性扫描。
    struct GridDay {
        let day: DaySchedule
        let kind: GridDayKind
        let isTriplePay: Bool
        let holidayMark: String?
        let lunarText: String
        let isLunarRed: Bool
    }

    /// 只在三处重拍：刚出现（.task）、日历数据真变了（store.calendarVersion +1：
    @State private var snapDays: [GridDay] = []
    @State private var snapLoaded = false

    private func takeSnapshot() {
        snapDays = gridDays
        snapLoaded = true
    }

    private static func makeGridDay(_ day: DaySchedule, kind: GridDayKind, statutory: [String: String], store: AppStore) -> GridDay {
        let extra = ChineseCalendar.info(for: day.date)
        let lunarRaw = extra.lunarText
        // 1.3.2.012：龙抬头→龙头（见 displayLunarText 的注释），两处同步改。
        let lunarText = lunarRaw == "龙抬头" ? "龙头" : ((lunarRaw.count == 3 && lunarRaw.hasSuffix("节")) ? String(lunarRaw.dropLast()) : lunarRaw)
        let holidayMark: String?
        if let h = store.holiday(for: day.date) {
            switch h.kind {
            case "legal", "rest": holidayMark = "假"
            case "workday": holidayMark = "班"
            default: holidayMark = nil
            }
        } else if let mark = extra.mark {
            holidayMark = mark == .holiday ? "假" : "班"
        } else {
            holidayMark = nil
        }
        return GridDay(
            day: day,
            kind: kind,
            isTriplePay: kind == .current && statutory[day.date] != nil,
            holidayMark: holidayMark,
            lunarText: lunarText,
            isLunarRed: extra.isRedText
        )
    }

    /// LazyVGrid 懒加载重排、格子错位。改成固定 VStack + HStack：
    /// 每格固定 54pt、7 列写死，格子永远在固定位置。
    /// 1.3.2.004：格子算法抽成静态纯函数——父视图预加载 21 页时调这一份，
    /// 本页兜底也调这一份，不另写一份算法（两份算法迟早对不上）。
    /// 1.3.2.006（老爷 2026-11-28 12:53 亲口令「行距不一样，你改改我看看吧」）：
    /// 这是固定 6 行的正常样子，先让老爷看效果，不要藏起来。
    /// 1.3.2.011（Gemini）：三薪标/假班标/阴历文案在建格子时一次算好进 GridDay；
    /// 每页约 900 次字典分配），三薪只按法定表标（和原来 tripleDates 一个口径）。
    static func buildGridDays(year: Int, month: Int, store: AppStore) -> [GridDay] {
        let prev = month == 1 ? (year - 1, 12) : (year, month - 1)
        let next = month == 12 ? (year + 1, 1) : (year, month + 1)
        let mondayFirst = store.calendarDisplay.mondayFirst
        let firstWeekday = DateUtil.firstWeekday(year: year, month: month)
        let leading = mondayFirst ? (firstWeekday + 6) % 7 : firstWeekday
        let statutory = PayCalc.statutoryMap(year: year)

        var result: [GridDay] = []
        result.reserveCapacity(42)
        if leading > 0 {
            let prevMonth = store.monthFor(year: prev.0, month: prev.1)
            result += (prevMonth.days ?? []).suffix(leading).map {
                makeGridDay($0, kind: .leading, statutory: statutory, store: store)
            }
        }
        let current = store.monthFor(year: year, month: month)
        result += (current.days ?? []).map {
            makeGridDay($0, kind: .current, statutory: statutory, store: store)
        }
        let days = DateUtil.daysInMonth(year: year, month: month)
        let remainder = (leading + days) % 7
        let trailing = remainder == 0 ? 0 : 7 - remainder
        let nextMonth = store.monthFor(year: next.0, month: next.1)
        var usedTrailing = 0
        if trailing > 0 {
            result += (nextMonth.days ?? []).prefix(trailing).map {
                makeGridDay($0, kind: .trailing, statutory: statutory, store: store)
            }
            usedTrailing = trailing
        }
        while result.count < 42 {
            let extra = (nextMonth.days ?? []).dropFirst(usedTrailing).prefix(7)
            guard extra.count == 7 else { break }
            result += extra.map {
                makeGridDay($0, kind: .trailing, statutory: statutory, store: store)
            }
            usedTrailing += 7
        }
        return result
    }

    private var gridDays: [GridDay] {
        Self.buildGridDays(year: year, month: month, store: store)
    }

    var body: some View {
        // 1.3.2.006（老爷 2026-11-28 12:53 亲口令「行距不一样，你改改我看看吧」）：
        // 行下月开头的暗色日期（.trailing，跟现有尾随格一样），先让老爷看效果。
        // 1.3.2.011：payInputsVersion 订阅挪到 summaryLine（见 CalendarView），
        // 这里不再订阅——格子是快照/预计算，不依赖工资输入，输入到了不用整页重画。
        // 1.3.2.004：父视图预加载好的格子直接用（21 页窗口内）；窗口外才走快照兜底。
        let days = preloadedDays ?? (snapLoaded ? snapDays : gridDays)
        let weeks = max(1, days.count / 7)
        // 每页只格式化一次“今天”，避免在 42 格循环里重复调 DateFormatter。
        let todayStr = DateUtil.string(from: Date())
        // 固定 6 行：行距恒定 4pt（1.3.2.006）。以前按行数自适应（5 行 23.5pt、6 行 6pt），
        // 慢拖时两页行错位；现在 weeks 恒为 6，行距、行位置全月一致。总高 344pt、格高 54pt 不变。
        VStack(spacing: 4) {
            ForEach(0..<weeks, id: \.self) { w in
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { c in
                        let idx = w * 7 + c
                        if idx < days.count {
                            let item = days[idx]
                            let day = item.day
                                    let kind = item.kind
                                    if (kind == .leading || kind == .trailing) && !store.calendarDisplay.showAdjacentMonths {
                                        Color.clear.frame(height: calendarCellHeight)
                                            .frame(maxWidth: .infinity)
                                    } else {
                                        switch kind {
                                        case .leading:
                                            Button { onSelectAdjacentMonth(prevYearMonth.year, prevYearMonth.month) } label: {
                                                DayCell(
                                                    day: day, isToday: false, isSelected: false, isAdjacent: true,
                                                    precomputedHolidayMark: .some(item.holidayMark),
                                                    precomputedLunarText: item.lunarText,
                                                    precomputedLunarRed: item.isLunarRed
                                                )
                                                .frame(maxWidth: .infinity)
                                            }
                                            .buttonStyle(DayCellPressStyle())
                                        case .current:
                                            Button { onSelectDay(day) } label: {
                                                DayCell(
                                                    day: day,
                                                    isToday: day.date == todayStr,
                                                    isSelected: isSelected(day.date),
                                                    isTriplePay: item.isTriplePay,
                                                    precomputedHolidayMark: .some(item.holidayMark),
                                                    precomputedLunarText: item.lunarText,
                                                    precomputedLunarRed: item.isLunarRed,
                                                    isFlashing: flashDate == day.date
                                                )
                                                .frame(maxWidth: .infinity)
                                            }
                                            .buttonStyle(DayCellPressStyle())
                                        case .trailing:
                                            Button { onSelectAdjacentMonth(nextYearMonth.year, nextYearMonth.month) } label: {
                                                DayCell(
                                                    day: day, isToday: false, isSelected: false, isAdjacent: true,
                                                    precomputedHolidayMark: .some(item.holidayMark),
                                                    precomputedLunarText: item.lunarText,
                                                    precomputedLunarRed: item.isLunarRed
                                                )
                                                .frame(maxWidth: .infinity)
                                            }
                                            .buttonStyle(DayCellPressStyle())
                                        }
                                    }
                        } else {
                            Color.clear.frame(height: calendarCellHeight)
                        }
                    }
                }
            }
        }
        // 2026-12-02 切主题卡顿修：.drawingGroup 已删。整格 42 个 DayCell 拼成一层
        // 栅格化后，换色板那一下要把整层重栅格化一遍（约 500 个子视图），就是切浅色/
        // 深色卡那一下的根。它当初是 2026-11-28 为慢滑加的，但那会儿的慢滑是 0.28s
        // 选中弹簧每帧逼整层重栅格化，弹簧已在 2026-12-02 删掉；现在拖动只是平移已
        // 渲染好的层，合成器拼 500 个简单层没压力。删掉后换色板只按视图逐个改色，
        // 不再整层重栅格化。
        .clipped()
        // 1.3.2.004：有预加载的格子就不用拍快照（父视图算好直接给，不再出现时现算、
        // 再重画一遍）；只有窗口外的页才走原来的快照兜底。
        .task { if preloadedDays == nil { takeSnapshot() } }
        .onChange(of: store.calendarVersion) { _ in if preloadedDays == nil { takeSnapshot() } }
        .onChange(of: store.viewTeam) { _ in if preloadedDays == nil { takeSnapshot() } }
    }

    /// 「当月显示上下月」关了：上月/下月补的格子留空（占位不变，布局不抖），点不了。
    /// 1.3.2.007：格子用 Button + DayCellPressStyle（按下压暗至 0.75，0.08s；抬起 0.18s 恢复）——
    /// 以前只有 onTapGesture、没有任何按压反馈。Button 的按压态与 TabView 滑页共存（系统在
    private var prevYearMonth: (year: Int, month: Int) {
        month == 1 ? (year - 1, 12) : (year, month - 1)
    }
    private var nextYearMonth: (year: Int, month: Int) {
        month == 12 ? (year + 1, 1) : (year, month + 1)
    }
}


/// 法定节假日左上角绿“假”、调休上班日红“班”；当天描绿边。
/// 1.2.2：窄屏（<400pt，如 iPhone 15 的 393pt）阳历数字 16→15pt + 缩放兜底，
/// 三薪日：日期数字右侧小橙点；法定「假/班」保持原样，两套标法不混。
struct DayCell: View {
    @Environment(AppStore.self) private var store: AppStore
    /// 1.2.8.001：上下月补的日期在深色下 0.5 透明太暗、看着发虚，深色放宽到 0.65。
    @Environment(\.colorScheme) private var colorScheme

    let day: DaySchedule
    let isToday: Bool
    let isSelected: Bool
    var isAdjacent: Bool = false
    /// 三薪日（工资算法里 tripleDays 的那几天）：色块里加一行半透明「三薪」。
    var isTriplePay: Bool = false
    /// 预计算字段（Gemini 1.3.2.011）：MonthPageView.buildGridDays 里一次算好传进来，
    /// 渲染 42 格时不再每格重复查表/建字典；不传（nil）就按原来逻辑现算，兼容外部已有调用。
    var precomputedHolidayMark: String?? = nil
    var precomputedLunarText: String? = nil
    var precomputedLunarRed: Bool? = nil
    /// 点“今天”后的微闪（1.3.2.007，iOS.docx §3.2）：目标格一次底色微闪，不放大。
    var isFlashing: Bool = false
    @State private var flashOpacity: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pillHeight: CGFloat = 24

    /// 班次标签的身份（1.3.2.007）：换班组时 pill 内容变了就换身份，触发 0.2s 缩放 + 交叉淡入。
    private var pillKey: String { "\(day.shift)|\(day.isRest)|\(isTriplePay)" }

    private func startFlash() {
        guard !reduceMotion else { return }
        flashOpacity = 1
        withAnimation(.easeOut(duration: 0.55)) {
            flashOpacity = 0
        }
    }

    /// 日历显示设置（1.2.7.001）：法定节假日/农历显隐走这里。
    private var display: CalendarDisplaySettings { store.calendarDisplay }

    /// 当天的法定/调休标：服务端节假日数据优先（已按官方通知修正），
    /// 没有服务端数据时用内置 ChineseCalendar 的标。
    private var holidayMark: String? {
        if let pre = precomputedHolidayMark { return pre }
        if let h = store.holiday(for: day.date) {
            switch h.kind {
            case "legal", "rest": return "假"
            case "workday": return "班"
            default: return nil
            }
        }
        if let mark = extra.mark {
            return mark == .holiday ? "假" : "班"
        }
        return nil
    }

    /// 1.2.2：阳历数字字号按屏宽自适应——iPhone 15 标准版屏宽只有 393pt，
    /// 宽屏保持 16pt；再加 lineLimit(1) + minimumScaleFactor(0.75) 兜底，绝不截断。
    /// 屏宽只读一次（窄屏 <400pt 用 15pt，否则 16pt）；原来每格每次 body 都读一次 UIScreen.main.bounds。
    private static let isNarrowScreen = UIScreen.main.bounds.width < 400
    private var dayNumberFontSize: CGFloat {
        Self.isNarrowScreen ? 15 : 16
    }

    /// 当天的阴历/节气/节日/假班信息（查表 + 中国日历算，带缓存，渲染时不重算）。
    private var extra: ChineseCalendar.DayInfo {
        ChineseCalendar.info(for: day.date)
    }

    /// 1.3.2.012：龙抬头是唯一不带「节」的三字节日，竖排三行会顶到下面的班次 pill，
    /// 不动 ChineseCalendar 的原始数据（当天详情等别处不受影响）。
    /// 预计算在 makeGridDay 里也有一份同样的映射，两处同步改。
    private var displayLunarText: String {
        if let pre = precomputedLunarText { return pre }
        let t = extra.lunarText
        if t == "龙抬头" { return "龙头" }
        if t.count == 3 && t.hasSuffix("节") { return String(t.dropLast()) }
        return t
    }

    private var isLunarRed: Bool {
        precomputedLunarRed ?? extra.isRedText
    }

    var body: some View {
        VStack(spacing: 2) {
            dateRow
            shiftPill
        }
        .padding(2)
        .frame(height: calendarCellHeight)
        // 2026-12-02 切主题卡顿修（圆角层合并）：原来每格 3 个 RoundedRectangle 层
        //（选中底色 + 今天微闪 + 描边），换色板时 42 格 × 3 层逐个重画。
        // 改成只在真的要画时才挂上：没选中就没底色层、不闪就没微闪层、
        // 不是今天/选中就没描边层。平常 42 格里只剩今天格和选中格有 1–2 层，
        // 外观一点没变（被删掉的层本来就是透明/opacity 0，看不见）。
        // 1.3.2.014：选中色从系统蓝改成 navyAdaptive（老爷说蓝色框别扭）。
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 8).fill(AppStyle.navyAdaptive.opacity(0.10))
            }
        }
        // 今天格微闪（1.3.2.007）：底色微闪一次，0.55s 淡出，不放大。
        .overlay {
            if isFlashing {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.green.opacity(0.22))
                    .opacity(flashOpacity)
            }
        }
        .overlay {
            // 1.3.2.018（老爷 2026-11-28 21:33 亲口定）：描边做均匀——原来今天绿框 2pt、
            // 看着一边粗一边细。改成统一 1.5pt + .strokeBorder（描边全收进框内）。
            if isToday || isSelected {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(isToday ? Color.green : AppStyle.navyAdaptive, lineWidth: 1.5)
            }
        }
        // 2026-12-02 日历滑动卡顿修：选中框的 0.28s 弹簧删掉（1.3.2.007 那版留下的）。
        // 当时整格 42 个 DayCell 拼成了一层 .drawingGroup，弹簧每帧都要把整层重栅格化一次，
        // 正好撞上 sheet 弹出那一下；选中改成直接贴上，不再逐帧重画。.drawingGroup 本身
        // 已在 1.3.5.006（切主题卡顿修）删掉。
        .onChange(of: isFlashing) { flashing in
            if flashing { startFlash() }
        }
        .onAppear {
            if isFlashing { startFlash() }
        }
    }

    /// 日期行：数字层 + 左右列层叠放（1.3.3.009，老爷 2026-11-29 亲口令：数字要在格子正中间）。
    /// 数字中心就被顶偏 1.5pt，看着偏左。现在数字（含三薪小橙点）单独一层满宽居中，
    private var dateRow: some View {
        ZStack(alignment: .top) {
            // 号数 + 三薪小橙点（2026-11-28 老爷亲口令：角标缩小成一个小橙点，放日期数字右侧）。
            HStack(spacing: 2) {
                Text("\(day.dayNumber)")
                    .appFont(size: dayNumberFontSize, weight: isToday ? 700 : 600).monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .foregroundColor(isAdjacent ? .secondary : .primary)
                if isTriplePay && !isAdjacent {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 6, height: 6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            HStack(alignment: .top, spacing: 1) {
                leftMarkColumn
                Spacer()
                // 阴历/节气/节日小字（1.2.7.001）：显示农历关了就留空（占位不变，布局不抖）。
                lunarColumn
            }
        }
        .frame(height: 24)
    }

    private var leftMarkColumn: some View {
        VStack(alignment: .leading, spacing: 1) {
            // 法定假/班标（1.2.7.001）：显示开关关了就不显示；服务端节假日数据优先。
            if display.showHolidays, let mark = holidayMark, !isAdjacent {
                if mark == "假" {
                    Text("假")
                        .appFont(size: 9, weight: 700)
                        .foregroundColor(.white)
                        .padding(.horizontal, 1)
                        .padding(.vertical, 1)
                        .background(Color.green, in: RoundedRectangle(cornerRadius: 3))
                } else {
                    Text("班")
                        .appFont(size: 9, weight: 700)
                        .foregroundColor(.red)
                }
            } else {
                Color.clear.frame(width: 11, height: 9)
            }
            if day.onLeave == true && !isAdjacent {
                Text("假")
                    .appFont(size: 8, weight: 700)
                    .foregroundColor(.red)
                    .padding(.horizontal, 2)
                    .padding(.vertical, 1)
            }
        }
        .frame(width: 11, alignment: .leading)
    }

    private var lunarColumn: some View {
        VStack(spacing: 0) {
            if display.showLunar {
                ForEach(Array(displayLunarText.enumerated()), id: \.offset) { _, ch in
                    Text(String(ch))
                        .appFont(size: 9, weight: 400)
                        .foregroundColor(isLunarRed ? .red : AppStyle.tinySecondary)
                }
            }
        }
        .frame(width: 8, alignment: .leading)
        .padding(.top, 1)
    }

    /// 班次 pill + 换组动画（1.3.2.007，iOS.docx §3.2）：
    /// pill 固定 24pt；三薪不在色块上，改成日期数字右侧的小橙点（见 dateRow，
    /// 老爷 2026-11-28 亲口令）。所有格子的 pill 同高，视觉节奏一致。
    private var shiftPill: some View {
        shiftPillContent
            // 三薪标记不在 pill 上（2026-11-28 老爷亲口令：改成日期数字右侧的小橙点，见 dateRow）。
            // 班次标签变化（1.3.2.007，iOS.docx §3.2）：换班组时标签快速轻微缩放加交叉淡入，
            .id(pillKey)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.92).combined(with: .opacity))
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : .easeInOut(duration: 0.2), value: pillKey)
            .opacity(isAdjacent ? (colorScheme == .dark ? 0.65 : 0.5) : 1.0)
    }

    private var shiftPillContent: some View {
        Group {
            if day.isDouble == true {
                VStack(spacing: 2) {
                    ForEach(ShiftStyle.parts(of: day.shift), id: \.self) { part in
                        Text(TeamInfo.shortName(part))
                            .appFont(size: 9, weight: 700)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 11)
                            .background(ShiftStyle.color(for: part), in: RoundedRectangle(cornerRadius: 4))
                    }
                }
                .frame(height: pillHeight)
            } else {
                Text(day.isRest ? "休" : TeamInfo.shortName(day.shift))
                    .appFont(size: 13, weight: 700)
                    .foregroundColor(day.isRest ? ShiftStyle.color(for: "休息") : .white)
                    .frame(maxWidth: .infinity)
                    .frame(height: pillHeight)
                    .background(day.isRest ? ShiftStyle.background(for: "休息") : ShiftStyle.color(for: day.shift), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    /// 三薪角标已改成日期数字右侧的小橙点（见 dateRow），这里不再留 capsule 版。
}
