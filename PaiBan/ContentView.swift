import SwiftUI
import UIKit

/// 开屏（1.2.7.010，按老爷定稿的 v4 图做，不改样子）：
/// 背景白到极浅的柔和渐变（1.2.8.001：深色改深灰渐变，不闪白屏）；屏幕正中间是我们自己的 App 图标，周围飘着班次色的
struct SplashView: View {
    private struct Particle: Identifiable {
        let id = UUID()
        let x: CGFloat
        let y: CGFloat
        let w: CGFloat
        let h: CGFloat
        let color: Color
        let opacity: Double
        let isDot: Bool
    }

    private let dayGreen = Color(red: 0.16, green: 0.65, blue: 0.32)
    private let nightPurple = Color(red: 0.55, green: 0.40, blue: 0.85)
    private let midPink = Color(red: 0.92, green: 0.35, blue: 0.45)
    private let restTeal = Color(red: 0.10, green: 0.65, blue: 0.65)

    private var particles: [Particle] {
        [
            Particle(x: -55, y: -115, w: 26, h: 8, color: dayGreen, opacity: 0.6, isDot: false),
            Particle(x: 15, y: -130, w: 10, h: 10, color: nightPurple, opacity: 0.65, isDot: true),
            Particle(x: 70, y: -120, w: 22, h: 8, color: midPink, opacity: 0.6, isDot: false),
            Particle(x: 35, y: -100, w: 30, h: 8, color: restTeal, opacity: 0.6, isDot: false),
            Particle(x: -15, y: -105, w: 9, h: 9, color: dayGreen, opacity: 0.65, isDot: true),
            Particle(x: 95, y: -95, w: 8, h: 8, color: restTeal, opacity: 0.65, isDot: true),
            Particle(x: -85, y: -90, w: 24, h: 8, color: midPink, opacity: 0.6, isDot: false),
            Particle(x: -125, y: -45, w: 28, h: 8, color: restTeal, opacity: 0.6, isDot: false),
            Particle(x: -145, y: 5, w: 10, h: 10, color: nightPurple, opacity: 0.65, isDot: true),
            Particle(x: -115, y: 55, w: 26, h: 8, color: dayGreen, opacity: 0.6, isDot: false),
            Particle(x: -135, y: -85, w: 20, h: 8, color: midPink, opacity: 0.6, isDot: false),
            Particle(x: -100, y: -25, w: 8, h: 8, color: dayGreen, opacity: 0.65, isDot: true),
            Particle(x: 125, y: -35, w: 30, h: 8, color: restTeal, opacity: 0.6, isDot: false),
            Particle(x: 145, y: 15, w: 9, h: 9, color: nightPurple, opacity: 0.65, isDot: true),
            Particle(x: 120, y: 65, w: 26, h: 8, color: midPink, opacity: 0.6, isDot: false),
            Particle(x: 140, y: -75, w: 8, h: 8, color: dayGreen, opacity: 0.65, isDot: true),
            Particle(x: 105, y: 0, w: 24, h: 8, color: nightPurple, opacity: 0.6, isDot: false),
            Particle(x: -55, y: 115, w: 28, h: 8, color: midPink, opacity: 0.6, isDot: false),
            Particle(x: 20, y: 130, w: 10, h: 10, color: nightPurple, opacity: 0.65, isDot: true),
            Particle(x: 75, y: 120, w: 26, h: 8, color: dayGreen, opacity: 0.6, isDot: false),
            Particle(x: -15, y: 145, w: 30, h: 8, color: restTeal, opacity: 0.6, isDot: false),
            Particle(x: 55, y: 150, w: 9, h: 9, color: restTeal, opacity: 0.65, isDot: true),
            Particle(x: -85, y: 100, w: 8, h: 8, color: midPink, opacity: 0.65, isDot: true),
            Particle(x: 100, y: 100, w: 22, h: 8, color: nightPurple, opacity: 0.6, isDot: false),
        ]
    }

    var body: some View {
        ZStack {
            // 背景：白到极浅的柔和渐变（1.2.8.001：深色改深灰渐变，不闪白屏）。
            LinearGradient(
                gradient: Gradient(colors: [AppStyle.splashTop, AppStyle.splashBottom]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            ZStack {
                ForEach(particles) { p in
                    Group {
                        if p.isDot {
                            Circle().fill(p.color)
                        } else {
                            Capsule().fill(p.color)
                        }
                    }
                    .frame(width: p.w, height: p.h)
                    .opacity(p.opacity)
                    .offset(x: p.x, y: p.y)
                }
                Image("SplashLogo")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 120, height: 120)
                    .cornerRadius(28)
            }
            VStack {
                Spacer()
                Text("倒班排班 · 一目了然")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 48)
            }
        }
    }
}

/// 根视图（原 WKWebView 壳已整体删掉，全部原生）：
/// 否则 → 四个 Tab 的主界面。
/// 新版本提示（Alert）也挂在这里：启动检查或设置页手动检查到新版时弹出。
struct ContentView: View {
    @Environment(AppStore.self) private var store: AppStore
    /// 1.2.7：回到前台时再查一次更新（第 16 条 iOS 一半；启动时已查过，见 startup）。
    /// 安卓 1.2.7 同款（ON_RESUME 再查）；当天已点「稍后」的不重复弹（checkAfterLaunch 里拦）。
    @Environment(\.scenePhase) private var scenePhase

    /// 本次启动里已放行过强制绑定门（只在短信服务没开通/查不到状态时才放行；
    /// 换账号登录时重置，免得另一个没绑手机号的账号也被放行）。
    @State private var bindGateDismissedForSession = false

    /// 1.2.7.010 开屏：冷启动先盖住加载/过渡。最少 0.5 秒，且主界面准备好
    @State private var showSplash = true
    @State private var splashMinTimePassed = false

    private var needsForcedBind: Bool {
        guard store.isLoggedIn, store.user?.onboardingDone == true else { return false }
        guard let phone = store.user?.phone, phone.isEmpty else { return false }
        return !bindGateDismissedForSession
    }

    var body: some View {
        ZStack {
            Group {
                if store.isStarting {
                    ProgressView("正在连接服务器…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if store.isLoggedIn {
                    if store.user?.onboardingDone == false {
                        OnboardingView()
                    } else if needsForcedBind {
                        // 1.1.3 强制绑手机号：老账号首次打开必须绑完才能进主界面，没有跳过。
                        // 短信服务没开通时只提示、可先进入（见 ForcedBindGateView），
                        ForcedBindGateView(onEnterAnyway: { bindGateDismissedForSession = true })
                    } else {
                        MainTabView()
                            // 年度工资提醒（2026-12-01）：养老保险 > 公积金一次弹窗 >
                            // 公积金年度 > 社保基数；关掉一个，下一个该弹的再弹。
                            .sheet(isPresented: Bindable(store).needsPensionReminder) {
                                PensionReminderView()
                            }
                            // 第 47 条：公积金没填时，弹一次窗让用户填（框里留空，照工资条填；
                            .sheet(isPresented: Bindable(store).needsHousingFundPrompt) {
                                HousingFundPromptView()
                            }
                            .sheet(isPresented: Bindable(store).needsHFAnnual) {
                                HFYearlyView()
                            }
                            .sheet(isPresented: Bindable(store).needsSocialBaseReminder) {
                                SocialBaseReminderView()
                            }
                            // 1.3.0.014：主界面稳了 2 秒后再查一次更新——冷启动那次检查可能
                            // 赶在开屏/切页动画里、或者解析服务器那一下还没稳，弹窗没弹出来
                            // 又没重试（012 在老爷 012 上就是这么漏的，只能手动装 013）。
                            // 界面稳了再查一次补上；当天已点「稍后」的不重复弹
                            .task {
                                try? await Task.sleep(nanoseconds: 2_000_000_000)
                                await store.checkForUpdateAfterLaunch()
                                // 管理员通知弹窗（2026-12-04）：主界面稳了再拉一次，
                                // 有没看过的通知就弹 App 内弹窗（不走系统推送）。
                                await store.checkAnnouncement()
                            }
                    }
                } else if let startupError = store.startupError {
                    OfflineView(message: startupError) {
                        Task { await store.startup() }
                    }
                } else {
                    LoginView()
                }
            }
            .task {
                await store.startup()
            }
            .task {
                try? await Task.sleep(nanoseconds: 500_000_000)
                splashMinTimePassed = true
                maybeDismissSplash()
            }
            .onChange(of: store.isLoggedIn) { _ in bindGateDismissedForSession = false }
            .onChange(of: store.isStarting) { _ in maybeDismissSplash() }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active {
                    Task { await store.checkForUpdateAfterLaunch() }
                    // 管理员通知弹窗（2026-12-04）：回到前台再拉一次通知。
                    Task { await store.checkAnnouncement() }
                }
            }
            .alert("发现新版本", isPresented: updateAlertBinding) {
                if let info = store.pendingUpdate, info.hasDownloadURL {
                    Button("更新") {
                        if let urlString = info.downloadUrl, let url = URL(string: urlString) {
                            if let code = info.trimmedExtractionCode {
                                UIPasteboard.general.string = code
                            }
                            store.pendingUpdate = nil
                            UIApplication.shared.open(url)
                        }
                    }
                    Button("稍后", role: .cancel) {
                        store.dismissUpdate()
                    }
                } else {
                    Button("知道了", role: .cancel) {
                        store.dismissUpdate()
                    }
                }
            } message: {
                if let info = store.pendingUpdate {
                    // 1.2.7.002：跨渠道的版本（数字上不比装的新、但是另一条线的）要标明渠道，
        // 如「正式版 1.2.7 可安装（当前是内测版 1.2.7.001）」，让用户自己决定装不装。
                    let updateText: String = {
                        let current = UpdateChecker.currentVersion
                            let isCrossChannel = !UpdateChecker.isNewer(latest: info.latestVersion, than: current)
                                && !UpdateChecker.isSameVersion(info.latestVersion, current)
                            var text: String
                            if isCrossChannel {
                                let offeredLabel = UpdateChecker.channelLabel(for: info.latestVersion)
                                let currentLabel = UpdateChecker.channelLabel(for: current)
                                text = "\(offeredLabel) \(info.latestVersion) 可安装（当前是\(currentLabel) \(current)）。"
                            } else {
                                text = "最新版本 \(info.latestVersion)，当前版本 \(current)。"
                            }
                            if let notes = info.releaseNotes, !notes.isEmpty {
                                text += "\n\n\(notes)"
                            } else {
                                text += "\n\n新版本已发布，建议更新到最新版使用。"
                            }
                            if !info.hasDownloadURL {
                                text += "\n\n（暂无下载链接，请稍后再试）"
                            }
                            // 1.1.3：提取码直接写进提示框里——之前只写“会自动复制”，
                            // 剪贴板一旦出问题用户看不到码（1.1.2 报的“点更新没复制”就是这么来的，
                            // 1.2.2：没有提取码 = 服务器直链，提示里不写提取码那句，改写直接下载。
                            if let code = info.trimmedExtractionCode {
                                text += "\n\n提取码：\(code)（点「更新」会自动复制，打开网盘后粘贴即可；粘贴不到就手动输入这个码）"
                            } else {
                                text += "\n\n点「更新」直接下载安装包，无需提取码。"
                            }
                            return text
                    }()
                    Text(updateText)
                }
            }
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
    }

    private func maybeDismissSplash() {
        guard showSplash, splashMinTimePassed, !store.isStarting else { return }
        // 1.3.2.007：开屏淡出 0.25s ease-in-out（iOS.docx §4.1）；旧的 AppMotion.standard 已删掉。
        withAnimation(.easeInOut(duration: 0.25)) {
            showSplash = false
        }
    }

    private var updateAlertBinding: Binding<Bool> {
        Binding(
            get: { store.pendingUpdate != nil },
            set: { newValue in
                if !newValue { store.pendingUpdate = nil }
            }
        )
    }

    
    /// 1.2.2 起没有提取码 = 服务器 IPA 直链，不复制、直接在系统浏览器里打开 downloadUrl 下载安装。
    /// 复制在先、打开在后：复制失败也不影响打开链接，提示框里也直接写了提取码可手动输入。
    }

struct OfflineView: View {
    let message: String
    var onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text("连不上服务器")
                .font(.title2).bold()
            Text(message)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Text("平时走云服务器，云连不上时自动切 NAS 备份；两条都不通就是离线，本地缓存先顶着。")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Button("重新连接", action: onRetry)
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 先查短信服务是否已开通（GET /api/v1/auth/sms/status）：
/// 不是给用户的跳过；配好后下次打开自动变严格，不用等 App 更新）；
struct ForcedBindGateView: View {
    @Environment(AppStore.self) private var store: AppStore
    var onEnterAnyway: () -> Void
    @State private var smsConfigured: Bool?
    @State private var loadFailed = false

    var body: some View {
        Group {
            if smsConfigured == true {
                BindPhoneSheet(forced: true)
            } else if smsConfigured == false {
                    gateNotice(
                        title: "手机号绑定尚未开通",
                        body: "短信绑定服务还没配置好，暂时绑不了手机号。先进入 App，等服务开通后，下次打开会提醒绑定。",
                        buttonTitle: "先进入 App"
                    )
            } else if loadFailed {
                gateNotice(
                    title: "查不到绑定服务状态",
                    body: "现在连不上服务器，查不到短信绑定服务开没开通。先进入 App，联网后下次打开会提醒绑定。",
                    buttonTitle: "先进入 App"
                )
            } else {
                ProgressView("正在检查绑定服务…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            do {
                smsConfigured = try await store.api.fetchSmsStatus()
            } catch {
                loadFailed = true
            }
        }
    }

    private func gateNotice(title: String, body: String, buttonTitle: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "iphone.slash")
                .font(.largeTitle)
                .foregroundColor(.secondary)
            Text(title)
                .font(.title2).bold()
            Text(body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Button(buttonTitle) {
                onEnterAnyway()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    }
