import SwiftUI
import UIKit // 1.3.2.017：保存成功轻震动用 UIImpactFeedbackGenerator（iOS 16 可用，不用 iOS 17 的 sensoryFeedback）

/// 预估工资页：月份步进（1.3.2.016 冷启动回默认月：默认上个月，工资压一个月发），只按月看（全年视图已删）。
/// 数字在手机本地算（服务端只给排班与工资配置原始数据），切月秒出。
/// 1.1.4：切月改成原生 TabView 分页滑（和排班页一样，跟着手指走、左右月预渲染）。
struct PayView: View {
    @Environment(AppStore.self) private var store: AppStore

    /// 单月可改的 inline 编辑框：一次只改一行（科室绩效 / 绩效系数 / 奖金系数 / 加班天数 / 水电费），
    /// 样式与收起规则五种字段完全一致。点外面或切页面就收起，丢弃未保存的改动。
    @State private var editingField: PayRecordField? = nil
    @State private var editText = ""
    @State private var editSaving = false
    @State private var editError: String?
    @FocusState private var editFieldFocused: Bool
    /// 工资设定还没填完时，工资页显示空状态（2026-11-27 10:28）：点按钮进引导。
    @State private var showPayGuide = false
    /// 专项扣除询问弹窗里点「有，去填写」后打开的编辑页（第 52 条）。
    @State private var showSpecialDeductions = false
    /// 年月快选弹窗（1.3.2.013）：点月份标题弹出，选年月直接跳过去。
    @State private var showMonthJump = false
    /// 1.3.2.016（老爷令：工资压一个月发）：默认上个月，不是当月。
    @State private var pageIndex: Int = PayView.defaultMonthIndex()
    /// 标题跟的月份（2026-11-28 改，取代落定才变）：拖过一半就换（分页器的过半回调写这里），
    /// 落定时跟 pageIndex 同步；拖一半松手弹回时跟着回来。工资数据仍只跟 pageIndex（落定页）。
    /// 1.3.2.011（Gemini）：改成 MonthTitleState——过半变月只刷新标题，滑动中不重算
    /// PayView.body，也不叠糊数字；滑动中/0.28s 内连变禁动画，慢速单次点按保留数字滚动。
    @State private var titleState: MonthTitleState = {
        return MonthTitleState(monthIndex: PayView.defaultMonthIndex())
    }()
    /// 再跳回默认月；有了标志，只有第一次创建时才回默认月。
    @State private var didInitialMonthAlign = false
    /// 基准月（视图第一次创建时的当月，之后不再动）：月份偏移数组相对它算。
    /// 月份切换重做（老爷 2026-11-28 14:30 亲口令「直接重做」）：分页走 SmoothMonthPager
    /// 覆盖 10 年窗口 2016-11～2036-10），数组本身永远不变。pageIndex 是已落定的月份
    ///（标题 + 工资数据都跟它走），拖拽中不动，只在分页落定时才变——标题绝不提前跳变。
    @State private var baseIndex: Int = {
        let now = DateUtil.yearMonth(of: Date())
        return PayView.monthIndex(year: now.year, month: now.month)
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

    /// 工资页默认月（1.3.2.016，老爷令：工资压一个月发，默认看上个月）。
    /// 「回到今天」按钮与切 Tab 回来都落到这里，不是当月。
    static func defaultMonthIndex() -> Int {
        let now = Date()
        if let prev = DateUtil.calendar.date(byAdding: .month, value: -1, to: now) {
            let ym = DateUtil.yearMonth(of: prev)
            return monthIndex(year: ym.year, month: ym.month)
        }
        let ym = DateUtil.yearMonth(of: now)
        return monthIndex(year: ym.year, month: ym.month) - 1
    }
    private var defaultMonth: Int { Self.defaultMonthIndex() }

    /// 月明细骨架延迟 150ms 的在途任务（1.3.2.006）：加载开始后 150ms 再现骨架，
    @State private var paySkeletonTask: Task<Void, Never>?
    @State private var showPaySkeleton = false
    /// 减弱动态效果（重做，1.3.2.008）：月份切换只做 0.15s 淡入，不做位移、不做数字滚动。
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 黑卡（Gemini 整改模块 4d，老爷 2026-11-28 14:49 亲口改回）：上一轮按 14:31 的意思
    /// 把只写「预估工资」四个字的黑卡删掉了，现在恢复——当月实发合计作为大号核心数据
    /// 放进去，和排班页顶部顶卡视觉统一（1.3.2.014 起是白框 AppStyle.surface1 + 16pt 圆角，
    /// 不再是黑底 navyAdaptive）。
    /// 数从当月工资数据里取已有的 grandTotal（下面合计行同一个数），不重算、不改公式；
    /// 当月工资还没算出来显示“—”；12h/6h 方式工资口径待定时也显示“—”，构成条
    /// 与三列小字用 opacity 0 占位（1.3.2.016 固定高度，不再另注一行）。
    /// 1.3.3.006：正在后台算时不闪“—”，金额处放一块灰条（跟下面骨架同款），
    /// 算完换真数；只有真算不出来才显示“—”。
    /// 2026-11-28 改：从固定在分页器上方改成每个月页面的页眉（见 body），
    /// 跟着月份一起翻页；所以改成函数、按页面的年月取数，不再读 pageIndex。
    /// 1.3.2.010：页眉放在页内、纵向 ScrollView 外（之前在 ScrollView 顶部，
    /// 顶卡（1.3.2.014，Gemini 排版 + 白框）：本月实发合计 + 眼睛；下面大号总数；
    /// 1.3.2.014 老爷令：顶卡从黑底（navyAdaptive）改成白框——浅色白、深色深，
    /// 跟随系统浅深色变（AppStyle.surface1），字也全改成自适应色（主字 onSurface、
    /// 次字 secondary），黑底那套白字不再用。隐藏金额时总数与三列变 ¥****，
    
    /// 「当月」按钮（1.3.2.014 老爷令，1.3.2.017 文案由「回到今天」改成「当月」、
    /// 并从顶卡底部单独一行挪进标题行；1.3.2.019：补上和排班页「回到今天」一样的
    /// 落点不变：还是默认月（上个月），不是当月。样式跟顶卡角标同款（surface2 底
    /// + 主字），轻，不抢顶卡的数字。热区只上下各扩 2pt——标题行本身只有约 28pt 高，
    private var backToTodayButton: some View {
        Button(action: goToCurrentMonth) {
            HStack(spacing: 4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .semibold))
                Text("当月")
                    .appFont(size: AppFont.caption, weight: 600)
            }
            .foregroundColor(AppStyle.onSurface)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(AppStyle.surface2)
            .clipShape(Capsule())
            .touchTarget(vertical: 2, horizontal: 4)
        }
        .buttonStyle(.plain)
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
        .accessibilityLabel("回到当月")
    }

/// 本月实发构成条（1.3.2.014，Gemini 排版）：实发工资（绿）+ 实发奖金（蓝）+
private struct PayCompositionBar: View {
    let salary: Double
    let bonus: Double
    let meal: Double
    let hidden: Bool

    var body: some View {
        if hidden {
            Capsule()
                .fill(AppStyle.surface2)
                .frame(height: 6)
        } else {
            let total = max(0, salary) + max(0, bonus) + max(0, meal)
            if total > 0 {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        Color.green.frame(width: geo.size.width * (max(0, salary) / total))
                        Color.blue.frame(width: geo.size.width * (max(0, bonus) / total))
                        Color.gray.frame(width: geo.size.width * (max(0, meal) / total))
                    }
                }
                .frame(height: 6)
                .clipShape(Capsule())
            }
        }
    }
}

    static func monthIndex(year: Int, month: Int) -> Int { year * 12 + (month - 1) }
    private func yearMonth(from index: Int) -> (year: Int, month: Int) { (index / 12, index % 12 + 1) }

    /// 某个月的整页内容（1.3.2.010，1.3.2.017 改）：顶卡放进纵向 ScrollView 里，
    /// 跟工资明细一起上下滑（滑上去滑出视野、滑回来就回来），不再冻结在顶端。
    /// 只有白顶卡跟着内容滚；切 Tab 回位、「当月」按钮、构成条、眼睛隐藏都不动。
    /// 落定纠偏那层不要了（编包三连挂的教训）：竖滚位置纠偏要用 ScrollPosition /
    /// .scrollPosition(point:)，全是 iOS 18 才有的 API，部署目标 17.0 编不过；
    /// iOS 17 的 .scrollPosition(id:) 只认视图 id、读不到偏移量，纠不了。
    
    /// 当前月还在加载：服务端兜底（isLoadingPay）或后台正在算（isComputingPay），
    /// 任一为真骨架就留着；两边都完了才消失（1.3.3.006）。
    private var isCurrentMonthLoading: Bool {
        let ym = yearMonth(from: pageIndex)
        return store.isLoadingPay || store.isComputingPay(year: ym.year, month: ym.month)
    }

    /// 骨架延迟 150ms（1.3.2.006）：加载开始后 150ms 再现骨架，数据快回来就不闪；
    private func schedulePaySkeleton() {
        paySkeletonTask?.cancel()
        paySkeletonTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 150_000_000)
            guard !Task.isCancelled else { return }
            showPaySkeleton = true
        }
    }
    private func hidePaySkeleton() {
        paySkeletonTask?.cancel()
        paySkeletonTask = nil
        showPaySkeleton = false
    }

    var body: some View {
        // 工资权限兜底（1.2.7.001，第 23 条）：没权限的人工资 Tab 本来就隐藏，
        // 这里是万一从别处进了工资页的兜底——只显示提示，不崩、不拉数据。
        if !store.payAccess {
            VStack(spacing: 12) {
                Image(systemName: "lock.fill")
                    .font(.largeTitle)
                    .foregroundColor(.secondary)
                Text("没有工资权限")
                    .appFont(size: AppFont.headline, weight: 600)
                Text("你的账号没有查看工资的权限。如需开通，请联系管理员。")
                    .appFont(size: AppFont.bodySmall)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppStyle.pageBackground)
        } else if store.needsPaySetup {
            // 工资设定还没填完（2026-11-27 10:28，老爷亲口定，取代第 30 条自动弹窗）：
            // 干净的空页面，中间只有一个按钮，不显示任何空数字或零；点进去走一遍
            // 工资设置引导（基本工资、奖金系数、缴费基数、岗位、入职时间、剩余年休假），
            VStack(spacing: 20) {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 44))
                    .foregroundColor(.secondary)
                Text("还没填工资设置")
                    .appFont(size: AppFont.headline, weight: 600)
                Text("基本工资、奖金系数、缴费基数、岗位、入职时间和剩余年休假填好后，工资页就按你的数算。")
                    .appFont(size: AppFont.bodySmall)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Button {
                    showPayGuide = true
                } label: {
                    Text("填写工资设置")
                        .appFont(size: AppFont.headline, weight: 600)
                        .frame(maxWidth: 240)
                        .frame(height: AppStyle.buttonHeight)
                        .background(AppStyle.navyAdaptive)
                        .foregroundColor(.white)
                        .cornerRadius(AppStyle.buttonHeight / 2)
                }
                .buttonStyle(.plain)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppStyle.pageBackground)
            .sheet(isPresented: $showPayGuide) {
                PayGuideView()
            }
        } else {
        VStack(spacing: 16) {
            // 标题走 titleState（过半就换），“回到今天”按钮不在标题栏里（1.3.2.014：
            ObservedMonthHeaderView(
                state: titleState,
                onPrevious: { goToMonth(pageIndex - 1) },
                onNext: { goToMonth(pageIndex + 1) },
                onTitleTap: { showMonthJump = true }
            )
            .padding(.top, 8)
            // 1.3.2.017（老爷 2026-11-28 20:45 亲口令）：月份标题栏左右箭头与排班页对齐——
            .padding(.horizontal, 16)
            .sheet(isPresented: $showMonthJump) {
                MonthJumpSheet(currentIndex: pageIndex, range: pageRange) { goToMonth($0) }
            }
            // 月份分页重做（老爷 2026-11-28 14:30 亲口令）：共用的 SmoothMonthPager——
            // 不抢手势。旧的 TabView 分页 + 20pt 轻移 + 交叉淡入整段删掉。
            // 分页器只预渲染当前页与相邻页，切月不整页重算（工资走 payFor 缓存）。
            // 黑卡进页（2026-11-28 改，1.3.2.010 再改）：原来固定在标题栏下方、分页器上方，
            // 不跟页内滚动走，切月时黑卡不动、只有下面明细在滑，看着像卡住了；.009 放进
            // 顶部横切。1.3.2.010 改成每页固定页眉：放在页内、ScrollView 外，
            // 不改公式），只是位置从 ScrollView 里改成页眉。
            SmoothMonthPager(monthOffsets: monthOffsets, selectedOffset: selectedOffsetBinding, pagePadding: 0, fillHeight: true, onMidpointPageChange: { offset in
                titleState.update(to: baseIndex + offset)
            }, onScrollingChange: { scrolling in
                titleState.setScrolling(scrolling)
            }) { offset in
                let ym = yearMonth(from: baseIndex + offset)
                        ScrollView {
                            VStack(spacing: 16) {
                                let pay = store.cachedPay(year: ym.year, month: ym.month)
                                        // 1.3.2.017（老爷 2026-11-28 20:40 亲口令，顶卡白框优化）：「当月」按钮从单独
                                        // 一行挪进标题行（眼睛左边），只占横向空间、不占纵向空间；整行占位删掉。
                                        // 但不再用整行透明占位撑高。
                                        // 1.3.2.018（老爷 2026-11-28 21:11 亲口令，标题行重排）：小眼睛挪到标题后面、
                                        // 紧挨「本月实发合计」；「当月」按钮挪到最右边（原来小眼睛的位置）；行距 10→6，
                                        VStack(alignment: .leading, spacing: 6) {
                                            HStack(spacing: 6) {
                                                // 1.3.2.016：看当月仍叫「本月实发合计」；看别的月叫「{M}月实发合计」
                                                //（默认月是上个月，标题写明是几月，免得以为看的是本月）。
                                                Text(PayView.monthIndex(year: ym.year, month: ym.month) == currentMonthIndex ? "本月实发合计" : "\(ym.month)月实发合计")
                                                    .appFont(size: AppFont.bodySmall)
                                                    .foregroundColor(.secondary)
                                                // 金额一键隐藏（1.3.2.013）：眼睛紧挨标题（1.3.2.018 从最右边挪过来），
                                                HideAmountsEyeButton()
                                                Spacer()
                                                // 「当月」按钮：不在默认月（上个月）时才画在标题行最右边（1.3.2.018 从
                                                // 眼睛左边挪过来）；默认月时直接不画——标题行高度由标题 + 眼睛定，
                                                if PayView.monthIndex(year: ym.year, month: ym.month) != defaultMonth {
                                                    backToTodayButton
                                                }
                                            }
                                            // 顶卡固定高度（1.3.2.016，老爷令）：有工资和 TBD 两套结构等高——
                                            // opacity 0 的同结构占位，不直接省掉，否则卡片在 TBD 时变矮。
                                            if let pay = pay, !isPayTBD {
                                                Text(store.moneyText(pay.grandTotal))
                                                    .appFont(size: 32, weight: 700).monospacedDigit()
                                                    .foregroundColor(AppStyle.onSurface)
                                                PayCompositionBar(
                                                    salary: pay.salaryNet ?? 0,
                                                    bonus: pay.bonusAfterTax ?? 0,
                                                    meal: pay.mealAllowance ?? 0,
                                                    hidden: store.hideAmounts
                                                )
                                                HStack(spacing: 0) {
                                                    payMiniColumn(label: "实发工资", value: store.moneyText(pay.salaryNet))
                                                    Rectangle().fill(AppStyle.outline).frame(width: 1, height: 28)
                                                    payMiniColumn(label: "实发奖金", value: store.moneyText(pay.bonusAfterTax))
                                                    Rectangle().fill(AppStyle.outline).frame(width: 1, height: 28)
                                                    payMiniColumn(label: "餐贴", value: store.moneyText(pay.mealAllowance))
                                                }
                                            } else {
                                                if store.isComputingPay(year: ym.year, month: ym.month) && !isPayTBD {
                                                    // 1.3.3.006：正在算，别闪“—”——金额处放一块灰条（跟下面骨架同款），
                                                    SkeletonBar(width: 160, height: 40)
                                                } else {
                                                    Text("—")
                                                        .appFont(size: 32, weight: 700).monospacedDigit()
                                                        .foregroundColor(AppStyle.onSurface)
                                                }
                                                // hidden:true 强制画出 6pt 灰条当占位（三者为 0 时原组件不画、
                                                PayCompositionBar(salary: 0, bonus: 0, meal: 0, hidden: true)
                                                    .opacity(0)
                                                HStack(spacing: 0) {
                                                    payMiniColumn(label: "实发工资", value: "—")
                                                    Rectangle().fill(AppStyle.outline).frame(width: 1, height: 28)
                                                    payMiniColumn(label: "实发奖金", value: "—")
                                                    Rectangle().fill(AppStyle.outline).frame(width: 1, height: 28)
                                                    payMiniColumn(label: "餐贴", value: "—")
                                                }
                                                .opacity(0)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 12)
                                        .background(AppStyle.surface1)
                                        .cornerRadius(16)
                                        .padding(.horizontal, 16)
                                let year = ym.year
                                let month = ym.month
                                if let pay = store.cachedPay(year: year, month: month) {
                                            VStack(spacing: 16) {
                                                // 1.2.7.002：12h/6h 方式工资口径待定——金额不算，只显示班次统计。
                                                if isPayTBD {
                                                    let mode = store.rotation.mode
                                                            let hours = (mode?.shiftHours ?? 8)
                                                            let tbdCounts = shiftCountsForMonth(year: year, month: month)
                                                            let workShifts = tbdCounts.filter { $0.name != "休息" }.reduce(0) { $0 + $1.count }
                                                            VStack(alignment: .leading, spacing: 6) {
                                                                Text("工资口径待定")
                                                                    .appFont(size: AppFont.headline, weight: 600)
                                                                Text("\(mode?.name ?? "")是 \(hours) 小时班，工资口径还没定（12 小时/6 小时班的加班与津贴规则与 8 小时班不一样），金额暂不算，只显示班次统计。")
                                                                    .appFont(size: AppFont.bodySmall)
                                                                    .foregroundColor(.secondary)
                                                                Text("当月共上 \(workShifts) 个班 · \(workShifts * hours) 小时")
                                                                    .appFont(size: AppFont.bodySmall, weight: 700)
                                                                    .monospacedDigit()
                                                            }
                                                            .padding(AppStyle.cardPadding)
                                                            .background(AppStyle.surface1)
                                                            .cornerRadius(AppStyle.cardRadius)
                                                            .padding(.horizontal, 16)
                                                    let counts = shiftCountsForMonth(year: year, month: month)
                                                    paySection(title: "出勤", rows: [
                                                        ("当月应出勤", pay.basicDays.map { "\($0) 天" } ?? "—"),
                                                        ("实际出勤", attendanceText(pay.attendance)),
                                                        ("班次统计", counts.isEmpty ? "—" : counts.map { "\($0.name) \($0.count) 个" }.joined(separator: "、")),
                                                        ("请假", pay.leaveDays.map { "\($0) 天" } ?? "—"),
                                                        ("年假剩余", pay.annualLeaveRemaining.map { "\($0) 天（全年 \(pay.annualLeaveTotal ?? 5) 天，已用 \(pay.annualLeaveYearUsed ?? 0) 天）" } ?? "—"),
                                                    ])
                                                } else {
                                                VStack(alignment: .leading, spacing: 6) {
                                                            Text("工资明细")
                                                                .appFont(size: AppFont.bodySmall)
                                                                .foregroundColor(.secondary)
                                                                .padding(.horizontal, 16)
                                                            VStack(alignment: .leading, spacing: 0) {
                                                            staticRow(title: "基本工资", valueText: store.moneyText(pay.baseSalary), bold: false)
                                                            staticRow(title: "岗位", valueText: pay.position ?? "—", bold: false)
                                                            staticRow(title: "早夜班补贴", valueText: store.moneyText(pay.allowance), bold: false, dimmed: (pay.allowance ?? 0) == 0)
                                                            staticRow(title: "学历补贴", valueText: store.moneyText(pay.educationSubsidy), bold: false, dimmed: (pay.educationSubsidy ?? 0) == 0)
                                                            staticRow(title: "高温费", valueText: store.moneyText(pay.heat), bold: false, dimmed: (pay.heat ?? 0) == 0)
                                                            staticRow(title: "工龄津贴", valueText: store.moneyText(pay.seniority), bold: false)
                                                            staticRow(title: "应发工资", valueText: store.moneyText(pay.salarySubtotal), bold: true)
                                                            staticRow(title: "养老（8%）", valueText: store.moneyText(pay.pension), bold: false, deduction: true)
                                                            staticRow(title: "医疗（2%）", valueText: store.moneyText(pay.medical), bold: false, deduction: true)
                                                            staticRow(title: "失业（0.3%）", valueText: store.moneyText(pay.unemployment), bold: false, deduction: true)
                                                            staticRow(title: "五险一金合计", valueText: store.moneyText(pay.contributionTotal), bold: true, deduction: true)
                                                            staticRow(title: {
                                                                guard let hf = pay.housingFund, hf > 0, let base = pay.contributionBase, base > 0 else {
                                                                    return "公积金"
                                                                }
                                                                let pct = hf / base * 100
                                                                let s = String(format: "%.1f", pct)
                                                                let trimmed = s.hasSuffix(".0") ? String(s.dropLast(2)) : s
                                                                return "公积金（\(trimmed)%）"
                                                            }(), valueText: store.moneyText(pay.housingFund), bold: false, deduction: true)
                                                            editableRow(title: "水电费", valueText: store.moneyText(pay.utilities), field: .utilities,
                                                                        currentValue: pay.utilities.map { String(format: "%.2f", $0) } ?? "0",
                                                                        placeholder: "水电费（如 60）", deduction: true)
                                                            staticRow(title: "实发工资", valueText: store.moneyText(pay.salaryNet), bold: true)
                                                            }
                                                            .padding(AppStyle.cardPadding)
                                                            .background(AppStyle.surface1)
                                                            .cornerRadius(AppStyle.cardRadius)
                                                            .padding(.horizontal, 16)
                                                        }
                                                VStack(alignment: .leading, spacing: 6) {
                                                            Text("奖金明细")
                                                                .appFont(size: AppFont.bodySmall)
                                                                .foregroundColor(.secondary)
                                                                .padding(.horizontal, 16)
                                                            VStack(alignment: .leading, spacing: 0) {
                                                            editableRow(title: "科室绩效", valueText: store.moneyText(pay.deptPerf), field: .deptPerf,
                                                                        currentValue: pay.deptPerf.map { String(format: "%.2f", $0) } ?? "4000",
                                                                        placeholder: "科室绩效（如 3800）")
                                                            staticRow(title: "其他奖罚", valueText: store.moneyText(pay.otherReward), bold: false, dimmed: (pay.otherReward ?? 0) == 0)
                                                            staticRow(title: "缺员补贴", valueText: store.moneyText(pay.shortageSubsidy), bold: false, dimmed: (pay.shortageSubsidy ?? 0) == 0)
                                                            editableRow(title: "绩效系数", valueText: MoneyUtil.number(pay.perfCoef), field: .perfCoef,
                                                                        currentValue: pay.perfCoef.map { String(format: "%.2f", $0) } ?? "1",
                                                                        placeholder: "绩效系数（如 1.2）")
                                                            editableRow(title: "奖金系数", valueText: MoneyUtil.number(pay.bonusCoef), field: .bonusCoef,
                                                                        currentValue: pay.bonusCoef.map { String(format: "%.2f", $0) } ?? "1",
                                                                        placeholder: "奖金系数（如 1.2）")
                                                            staticRow(title: "加班费（含三薪）", valueText: store.moneyText(pay.overtimePay), bold: false, dimmed: (pay.overtimePay ?? 0) == 0)
                                                            staticRow(title: "三薪天数", valueText: pay.tripleDays.map { String(format: "%.1f 天", $0) } ?? "—", bold: false)
                                                            staticRow(title: "三薪金额", valueText: store.moneyText(pay.triplePay), bold: false, dimmed: (pay.triplePay ?? 0) == 0)
                                                            editableRow(title: "加班天数", valueText: pay.overtimeDays.map { String(format: "%.1f 天", $0) } ?? "—", field: .overtimeDays,
                                                                        currentValue: pay.overtimeDays.map { String(format: "%.1f", $0) } ?? "0",
                                                                        placeholder: "加班天数（如 2）")
                                                            staticRow(title: "税前奖金", valueText: store.moneyText(pay.bonusTotal), bold: true)
                                                            // 专项附加扣除（第 52 条）：这个月扣了多少，一眼就能看到税少了是因为扣了专项。
                                                            // 负号改走 staticRow 的 deduction 旗标（和别的扣款行同一套样式），值里不再自带“−”。
                                                            if (pay.specialDeductionMonthly ?? 0) > 0 {
                                                                staticRow(title: "专项附加扣除", valueText: "\(store.moneyText(pay.specialDeductionMonthly))/月", bold: false, deduction: true)
                                                            }
                                                            if let selfPay = store.user?.paySettings?.specialDeductions?.medicalSelfPayAnnual, selfPay > 0 {
                                                                Text("大病医疗需在次年汇算时扣除，未计入本月预扣；年度自付 \(store.moneyText(selfPay))，预计汇算可扣 \(store.moneyText(PayCalc.medicalAnnualDeduction(store.user?.paySettings?.specialDeductions)))。")
                                                                    .appFont(size: AppFont.caption)
                                                                    .foregroundColor(.secondary)
                                                                    .padding(.vertical, 4)
                                                            }
                                                            staticRow(title: "个税（累计预扣，税从奖金里扣）", valueText: store.moneyText(pay.incomeTax), bold: false, deduction: true, dimmed: (pay.incomeTax ?? 0) == 0)
                                                            staticRow(title: "实发奖金", valueText: store.moneyText(pay.bonusAfterTax), bold: true)
                                                            }
                                                            .padding(AppStyle.cardPadding)
                                                            .background(AppStyle.surface1)
                                                            .cornerRadius(AppStyle.cardRadius)
                                                            .padding(.horizontal, 16)
                                                        }
                                                paySection(title: "合计", rows: [
                                                    ("实发工资 + 实发奖金", store.moneyText(pay.grandTotal)),
                                                    ("餐贴", store.moneyText(pay.mealAllowance)),
                                                ])
                                                paySection(title: "出勤", rows: [
                                                    ("当月应出勤", pay.basicDays.map { "\($0) 天" } ?? "—"),
                                                    ("实际出勤", attendanceText(pay.attendance)),
                                                    ("日班 / 早班 / 中班", "\(MoneyUtil.int(pay.counts?.day)) / \(MoneyUtil.int(pay.counts?.early)) / \(MoneyUtil.int(pay.counts?.mid)) 个"),
                                                    ("请假", pay.leaveDays.map { "\($0) 天" } ?? "—"),
                                                    ("年假剩余", pay.annualLeaveRemaining.map { "\($0) 天（全年 \(pay.annualLeaveTotal ?? 5) 天，已用 \(pay.annualLeaveYearUsed ?? 0) 天）" } ?? "—"),
                                                ])
                                                }
                                                if let tripleDates = pay.tripleDates, !tripleDates.isEmpty {
                                                    // 1.3.2.014：标题小灰字放白卡外面（Gemini 排版，与工资/奖金明细同款）。
                                                    VStack(alignment: .leading, spacing: 6) {
                                                        Text("三薪明细")
                                                            .appFont(size: AppFont.bodySmall)
                                                            .foregroundColor(.secondary)
                                                            .padding(.horizontal, 16)
                                                        VStack(alignment: .leading, spacing: 6) {
                                                        ForEach(tripleDates, id: \.date) { item in
                                                            HStack {
                                                                Text(item.date ?? "")
                                                                Text(item.name ?? "")
                                                                Spacer()
                                                                Text(item.shift ?? "")
                                                                    .foregroundColor(.secondary)
                                                            }
                                                            .appFont(size: AppFont.bodySmall)
                                                        }
                                                        }
                                                        .padding(AppStyle.cardPadding)
                                                        .background(AppStyle.surface1)
                                                        .cornerRadius(AppStyle.cardRadius)
                                                        .padding(.horizontal, 16)
                                                    }
                                                }
                                            }
                                        } else if store.isLoadingPay || store.isComputingPay(year: year, month: month) {
                                            // 骨架屏（1.3.2.005，方案 §4.4/§5.4）：四块灰卡，按真布局排
                                            // 输入到了直接换真内容。加载逻辑本身没动。
                                            // 1.3.2.006：加载开始 150ms 后才出现，数据快回来时不闪骨架；
                                            if showPaySkeleton {
                                                VStack(spacing: 16) {
                                                    SkeletonBar(height: 450)
                                                    SkeletonBar(height: 420)
                                                    SkeletonBar(height: 120)
                                                    SkeletonBar(height: 210)
                                                }
                                                .padding(.horizontal, 16)
                                            }
                                        } else {
                                            Text("暂无工资数据，稍后再试")
                                                .foregroundColor(.secondary)
                                                .padding()
                                        }
                                syncTimeFooter
                            }
                            // 底部留白（1.3.2.012）：右下角悬浮「今天」按钮已挪到导航栏，
                            .padding(.bottom, 24)
                            .onTapGesture {
                                if editingField != nil { dismissEdit() }
                            }
                        }
                        // 嵌套 ScrollView 的自动 safe-area 顶边距关掉（1.3.2.010）：
                        .contentMargins(.top, 0)
                        // 1.3.2.020：自绘常显滑块 AlwaysVisibleScrollIndicator 拿掉（老爷 22:28 说
                        // 竖向拖动条不要跟着左右移动）——那条滑块画在页内、切月横滑时跟着页面一起
                        // 横移，看着在两页中间跑。系统指示条也隐藏，竖滚照常、只是不再有竖条。
                        .scrollIndicators(.hidden)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(AppStyle.pageBackground)
        // 1.3.2.014：导航栏右上角「本月」胶囊删了（老爷令）——回到今天改成顶卡
        .toolbarBackground(.automatic, for: .navigationBar)
        // 1.3.2.011：落定那帧不同步算，未命中 pay 置空、后台 prewarm 算好再换）；
        .onChange(of: pageIndex) { newIndex in
            // 落定就跟标题同步（标题平时跟过半回调走，落定时一定等于 pageIndex）。
            titleState.update(to: newIndex)
            let ym = yearMonth(from: newIndex)
            dismissEdit()
            store.setPayMonth(year: ym.year, month: ym.month)
            store.prewarmPayAround(year: ym.year, month: ym.month, radius: 30)
        }
        // 切 Tab 回来自动归位（1.3.2.016，老爷令）：切到别的 Tab（排班/设置）再回来，
        // 工资页回到默认月（上个月）。只认 Tab 选中态变化——弹出的 sheet / 推入的
        .onChange(of: store.selectedTab) { newTab in
            if newTab == 1 {
                goToMonth(defaultMonth)
            }
        }
        .onDisappear { dismissEdit(); hidePaySkeleton() }
        // 骨架延迟 150ms（1.3.2.006）：加载开始计时、结束立刻消失。
        // 1.3.3.006：骨架跟“当前月还在算”走——切到还没算好的月份时，后台 prewarm
        .onChange(of: isCurrentMonthLoading) { loading in
            if loading { schedulePaySkeleton() } else { hidePaySkeleton() }
        }
        .onAppear {
            if store.isLoadingPay { schedulePaySkeleton() }
        }
        .task {
            // 1.3.2.016 冷启动回默认月：进页先对齐到默认月（上个月，不再跟 Store 恢复的月份走）。
            // 基准月（baseIndex）只在创建时定一次，这里不再重定——动态改基准会让
            if !didInitialMonthAlign {
                didInitialMonthAlign = true
                // 1.3.2.016：冷启动对齐到默认月（上个月），不是当月。
                pageIndex = Self.defaultMonthIndex()
                titleState.update(to: pageIndex)
                let ym0 = yearMonth(from: pageIndex)
                store.setPayMonth(year: ym0.year, month: ym0.month)
            }
            let ym = yearMonth(from: pageIndex)
            if store.cachedPay(year: ym.year, month: ym.month) == nil {
                await store.refreshPay()
            }
            store.prewarmPayAround(year: ym.year, month: ym.month, radius: 30)
            // 专项扣除询问（第 52 条，2026-11-27）：有工资权限、设定已填完、还没问过、
            if store.payAccess && !store.needsPaySetup && !store.specialDeductionAsked
                && PayCalc.specialDeductionMonthly(store.user?.paySettings?.specialDeductions) == 0 {
                store.needsSpecialDeductionAsk = true
            }
        }
        .alert("有没有专项附加扣除？", isPresented: Bindable(store).needsSpecialDeductionAsk) {
            Button("有，去填写") {
                store.markSpecialDeductionAsked()
                showSpecialDeductions = true
            }
            Button("没有", role: .cancel) {
                store.markSpecialDeductionAsked()
            }
        } message: {
            Text("子女教育、房贷利息、赡养老人这些，每月能从应纳税所得额里扣，个税会少交。有的话填一下，没有就跳过，只问一次。")
        }
        .sheet(isPresented: $showSpecialDeductions) {
            NavigationStack {
                SpecialDeductionsView()
            }
        }
        .onChange(of: store.payInputsVersion) { _ in
            let ym = yearMonth(from: pageIndex)
            store.prewarmPayAround(year: ym.year, month: ym.month, radius: 30)
        }
        } // else: 有工资权限时显示工资页
    }


    /// 当前倒班方式的工资是否待定（1.2.7.002：12h/6h 方式工资口径未定，金额不可信）。
    private var isPayTBD: Bool { store.rotation.mode?.isPayTBD == true }

    /// 当月各班次个数（按实际班次名统计，12h/6h 方式用这个，不走 8h 的日/早/中计数）。
    private func shiftCountsForMonth(year: Int, month: Int) -> [(name: String, count: Int)] {
        let m = store.monthFor(year: year, month: month)
        var counts: [String: Int] = [:]
        for d in (m.days ?? []) {
            let parts = ShiftStyle.parts(of: d.shift)
            for p in parts { counts[p, default: 0] += 1 }
        }
        let order = ["白班", "夜班", "日班", "中班", "早班", "前夜", "下午", "早", "后夜", "第一班", "第二班", "第三班", "第四班", "休息"]
        return counts.map { (name: $0.key, count: $0.value) }
            .sorted { (order.firstIndex(of: $0.name) ?? 99) < (order.firstIndex(of: $1.name) ?? 99) }
    }

    /// 某月的工资明细：工资取 store.cachedPay（只读缓存，1.3.2.011）——
    /// 切月那一刻主线程上不许有同步工资计算，body 只能读缓存；未命中且后台正在算
    /// 相邻月预渲染时直接读缓存、不现算、不发网络；输入没到齐算不出时先显示加载，
    /// refreshPay 把输入补齐后重画。只看当前页这一份，不用等整页刷新。
    @ViewBuilder
    
    /// 工资待定提示卡（1.2.7.002）：12h/6h 方式的工资口径还没定，金额暂不算，
    
    /// 明细分区（1.3.2.014，Gemini 排版）：标题是小灰字、放在白卡外面、上面，
    /// 合计/出勤/三薪明细都走这套，标题字不变（合计、出勤），工资/奖金那两张
    /// 标题改成“工资明细”“奖金明细”。
    private func paySection(title: String, rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .appFont(size: AppFont.bodySmall)
                .foregroundColor(.secondary)
                .padding(.horizontal, 16)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(rows, id: \.0) { row in
                    HStack {
                        Text(row.0)
                            .foregroundColor(.secondary)
                        Spacer()
                        Text(row.1)
                            .appFont(size: AppFont.bodySmall, weight: row.0.hasPrefix("实发") || row.0.hasPrefix("应发") || row.0.hasPrefix("税前") || row.0.contains("合计") ? 700 : 400)
                            .monospacedDigit()
                    }
                    .appFont(size: AppFont.bodySmall)
                    .padding(.vertical, 5)
                    Divider()
                }
            }
            .padding(AppStyle.cardPadding)
            .background(AppStyle.surface1)
            .cornerRadius(AppStyle.cardRadius)
            .padding(.horizontal, 16)
        }
    }

    /// 奖金区：科室绩效、绩效系数、奖金系数、加班天数四行点一下就能改当月那个数
    ///（只有老爷能改，改完存服务端、本地立刻重算）。其余行只看。行顺序跟原来一样。
    /// 1.3.2.014：标题“奖金明细”是小灰字、放在白卡外面（Gemini 排版），卡片里只留行。
    
    /// 公积金标题（1.3.2.013）：费率是反推的（公积金金额 ÷ 缴费基数），不是存量——
    /// 老爷的是 403 ÷ 5938 = 6.8%，不是别的 AI 猜的 12%；算不出来（没填公积金或
    /// 没基数）就不标，只写「公积金」。
    
    /// 工资区：水电费那行点一下就能改当月那个数（只有老爷能改），其余行只看。
    /// 1.3.2.014：标题“工资明细”是小灰字、放在白卡外面（Gemini 排版），卡片里只留行。
    
    /// 1.3.2.013：扣款项（deduction）补负号并用浅色（.secondary）区分——养老/医疗/
    /// 失业/五险一金合计/公积金/水电费都是从应发里扣减的；金额为 0 的行（dimmed）
    private func staticRow(title: String, valueText: String, bold: Bool, deduction: Bool = false, dimmed: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .foregroundColor(.secondary)
                Spacer()
                Text(deduction ? "−\(valueText)" : valueText)
                    .appFont(size: AppFont.bodySmall, weight: bold ? 700 : 400)
                    .monospacedDigit()
                    .foregroundColor(deduction || dimmed ? .secondary : .primary)
            }
            .appFont(size: AppFont.bodySmall)
            .padding(.vertical, 5)
            Divider()
        }
    }

    /// 一行可改的数值：点“可改”弹出 inline 编辑框（输入框 + 保存/取消），下面再跟分隔线。
    /// 只有老爷能改；点外面或切页面自动收起（dismissEdit）。
    /// 1.1.3：只有「可改」这个小徽标是按钮（明确的编辑入口），整行不再是按钮。
    /// Button 就当成一次点按、把编辑框打开了。现在行本身不可点，横滑只会触发切月；
    /// TabView 的横滑手势优先），这条保留、继续有效。
    /// 1.3.2.012（Gemini 2026-11-28 逐帧复核）：「可改」徽标放金额左边——
    private func editableRow(title: String, valueText: String, field: PayRecordField, currentValue: String, placeholder: String, deduction: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(title)
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    editText = currentValue
                    editError = nil
                    editSaving = false
                    editingField = field
                    editFieldFocused = true
                } label: {
                    Text("可改")
                        .appFont(size: AppFont.caption)
                        .foregroundColor(AppStyle.editableBlue)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(AppStyle.editableBlue.opacity(0.10))
                        .cornerRadius(6)
                        // 1.3.2.005（方案 §3.3）：徽标只有约 20pt 高，透明留白扩到 48pt；
                        .touchTarget(vertical: 14, horizontal: 4)
                }
                .buttonStyle(.plain)
                // 扣款项（水电费，1.3.2.013）同样补负号并用浅色，和 staticRow 的扣款行一致。
                Text(deduction ? "−\(valueText)" : valueText)
                    .monospacedDigit()
                    .foregroundColor(deduction ? .secondary : .primary)
            }
            .appFont(size: AppFont.bodySmall)
            .padding(.vertical, 5)
            if editingField == field {
                VStack(spacing: 8) {
                    HStack {
                        TextField(placeholder, text: $editText)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.plain)
                            .padding(10)
                            .background(editFieldFocused ? AppStyle.surface2 : AppStyle.surface1)
                            .cornerRadius(8)
                            .shadow(color: editFieldFocused ? Color.black.opacity(0.12) : .clear, radius: 4, y: 1)
                            .focused($editFieldFocused)
                        Button("保存") {
                            Task {
                        guard let field = editingField else { return }
                                editError = nil
                                guard let value = Double(editText.trimmingCharacters(in: .whitespaces)) else {
                                    editError = "输个数字"
                                    return
                                }
                                let range: ClosedRange<Double>
                                let hint: String
                                switch field {
                                case .deptPerf:
                                    range = 0...10000; hint = "0–10000"
                                case .perfCoef, .bonusCoef:
                                    range = 0...3; hint = "0–3"
                                case .overtimeDays:
                                    range = 0...31; hint = "0–31"
                                case .utilities:
                                    range = 0...1000; hint = "0–1000"
                                }
                                guard range.contains(value) else {
                                    editError = "输个 \(hint) 之间的数"
                                    return
                                }
                                editSaving = true
                                let key = String(format: "%04d-%02d", store.payYearMonth.year, store.payYearMonth.month)
                                await store.updatePayMonthField(monthKey: key, field: field, value: value)
                                editSaving = false
                                // 1.3.2.017：保存成功轻震一下确认（编辑框收起 + 数已更新，再加触感才 unmistakable）。
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                dismissEdit()
                            }
                        }
                            .buttonStyle(.borderedProminent)
                            // 1.3.2.005（方案 §3.3）：系统按钮只有约 34pt 高，透明留白扩到 48pt。
                            .touchTarget(vertical: 7)
                            .disabled(editSaving)
                        Button("取消") { dismissEdit() }
                            .buttonStyle(.bordered)
                            // 1.3.2.005（方案 §3.3）：同上，透明留白扩到 48pt。
                            .touchTarget(vertical: 7)
                    }
                    if let editError {
                        Text(editError)
                            .appFont(size: AppFont.caption)
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 8)
            }
            Divider()
        }
    }

    /// 打开某行的 inline 编辑框（1.2.7 起每人改自己的当月数，不再只对老爷开放；打开时填当前值、弹键盘）。
    
    /// 收起编辑框（丢弃未保存的改动：输入框恢复成原来的值——下次打开时重新填当前值；同时收键盘）。
    private func dismissEdit() {
        editingField = nil
        editText = ""
        editError = nil
        editSaving = false
        editFieldFocused = false
    }

    /// 保存当前编辑框（按字段校验范围，写服务端，本地立刻重算；保存完收起）。
    
    /// 实际出勤可能是小数（如录入的 23.4、24.31）：整数按整数显示，小数保留 1 位。
    private func attendanceText(_ value: Double?) -> String {
        guard let value else { return "—" }
        if value == value.rounded() { return "\(Int(value)) 天" }
        return String(format: "%.1f 天", value)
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

    /// 箭头 / 今天点按切月（重做）：直接改 pageIndex（已落定），标题立刻淡入过去
    ///（1.3.2.011：标题走 MonthTitleState，慢速单次点按保留数字滚动）；分页器收到
    /// 不做位移、不做交叉淡入——旧的 jumpToMonth 整段删掉。
    private func goToMonth(_ index: Int) {
        let target = min(max(index, pageRange.lowerBound), pageRange.upperBound - 1)
        titleState.update(to: target)
        withAnimation(reduceMotion ? .easeInOut(duration: 0.15) : .snappy(duration: 0.25)) {
            pageIndex = target
        }
    }

    /// 点顶卡右下角“回到今天”：切回默认月（上个月，1.3.2.016 工资压一个月发；
    private func goToCurrentMonth() {
        goToMonth(defaultMonth)
    }

    private func payMiniColumn(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .appFont(size: AppFont.caption)
                .foregroundColor(.secondary)
            Text(value)
                .appFont(size: AppFont.bodySmall, weight: 700).monospacedDigit()
                .foregroundColor(AppStyle.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}
