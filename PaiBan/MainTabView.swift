import SwiftUI

/// 1.3.0.015（第 46 条终点，老爷 2026-11-26 20:36 亲口定：「回归最开始的样子吧，
/// 别做液态玻璃了」；20:38 又补：「直接用液态玻璃之前的那个版本吧」+「除了液态玻璃，
/// 底栏直接用液态玻璃之前的那个版本——1.3.0 正式版（build 34）那套原生 TabView：
/// 系统自带的底栏，图标 + 文字就是系统默认那套，不再做任何自定义底栏。
/// 液态玻璃测试页也一起删掉。底栏左右滑切页接不上原生 TabView——不硬接、不为它
/// 再造一个自定义栏（老爷亲口允的）。
/// 更新弹窗修法（012 内测线读公开 beta.ios + 014 双保险：查之前现解析服务器、
/// 公积金自填（第 47 条，1.3.0.001 加的，Models / PayCalc / 弹窗都在）。

/// 底栏重做（老爷 2026-11-28 14:36 亲口令：改回 SwiftUI 原生 TabView）：
/// 本来就是原生 TabView（1.3.0.015 已撤掉全部自定义底栏），这次只做三件事——
/// ① 删掉 PaiBanApp.init 里 UITabBar.appearance() 的全局改色（改 appearance 的全删掉，
/// 未选中态改回系统默认）；② 删掉两页为躲底栏垫的 88pt 大额留白（见 CalendarView /
/// PayView），安全区交由原生底栏自动处理；③ iOS 26+ 底栏永不收起
/// 第一条记录（2026-11-28 实拍），所以改成永不收起，底栏一直在、内容不被盖。
/// 只有三个 Tab，不加第四个“统计”Tab（示例代码里的第四个只是模板）。
struct MainTabView: View {
    @Environment(AppStore.self) private var store: AppStore

    var body: some View {
        TabView(selection: Bindable(store).selectedTab) {
            NavigationStack {
                CalendarView()
                    .navigationTitle("排班")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .tabItem {
                Label("排班", systemImage: "calendar")
            }
            .tag(0)

            // 工资 Tab：只有有工资权限的人才显示（1.2.7.001，第 23 条）。
            // 没权限的人只有排班 / 设置两个 Tab；年休假跟着工资走，也一并隐藏。
            if store.payAccess {
                NavigationStack {
                    PayView()
                        .navigationTitle("预估工资")
                        .navigationBarTitleDisplayMode(.inline)
                }
                .tabItem {
                    Label("工资", systemImage: "yensign.circle")
                }
                .tag(1)
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("设置", systemImage: "gearshape")
            }
            .tag(2)
        }
        //（PaiBanApp.init 里的 UITabBar.appearance() 改色已按老爷令删掉）。
        .tint(Color.accentColor)
        // iOS 26+ 底栏往下滚自动收起（老爷 2026-11-28 14:36 亲口令）：滑到底看统计栏、
        // 奖金卡时底栏自己让开，不挡内容；往回滚就恢复。iOS 17–25 没有这个 API，原样显示。
        // 2026-11-28 改回 .never：收起后缩成左下角一个小圆球，盖住调班/请假卡的
        .modifier(iOS26TabBarEnhancement())
        .task {
            if let tab = store.pendingDeepLinkTab {
                store.pendingDeepLinkTab = nil
                store.selectedTab = tab
            }
            // 1.3.2.004：启动时就把工资算好——不然第一次点工资 Tab 才现算现取，
                // 切换过去要等一下，快不起来。没权限 / 设定没填完时 refreshPay 自己会停。
                // 1.3.2.011（Gemini）：进 App 就在后台把前后 5 年工资先预热好。
                if store.payAccess {
                    if store.pay == nil {
                        await store.refreshPay()
                    }
                    let now = DateUtil.yearMonth(of: Date())
                    store.prewarmPayAround(year: now.year, month: now.month, radius: 30)
                }
            }
            // 工资权限没了（管理员关了）而当前正停在工资 Tab：切回排班。
            .onChange(of: store.payAccess) { newValue in
                if !newValue && store.selectedTab == 1 {
                    store.selectedTab = 0
                }
            }
            // 工资权限获批弹窗（1.3.2.017）：管理员给了工资权限（false→true），
            // 下次同步到时弹一次；「去填写」切设置 Tab 并推工资设置页，
            .alert("您已获得工资计算权限，是否填写", isPresented: Bindable(store).needsPayAccessGrantedAlert) {
                Button("去填写") {
                    store.selectedTab = 2
                    store.navigateToPaySettings = true
                }
                Button("以后再说", role: .cancel) { }
            } message: {
                Text("管理员已为您开通工资计算权限，现在去填写工资设置吗？")
            }
            // 管理员通知弹窗（2026-12-04，老爷定）：App 内弹窗，不走系统推送；
            // 标题 + 正文 + 「知道了」，点过这条以后不再弹。
            .alert(store.announcementToShow?.title ?? "通知", isPresented: Bindable(store).needsAnnouncementAlert) {
                Button("知道了") {
                    store.markAnnouncementSeen()
                }
            } message: {
                Text(store.announcementToShow?.body ?? "")
            }
    }
}

/// iOS 26 底栏增强（老爷 2026-11-28 14:36 亲口令）：原生 TabView 在 iOS 26+ 上
/// 左下角一个小圆球，盖住「本月调班 / 请假」卡的标题和第一条记录（2026-11-28 实拍），
/// 所以改成永不收起。iOS 17–25 没有这个 API，直接原样显示。
/// 注意：.tabBarMinimizeBehavior 是 iOS 26 SDK 的 API，必须包在 #available 里，
/// 不然部署目标 iOS 17 的包编不过。
private struct iOS26TabBarEnhancement: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.never)
        } else {
            content
        }
    }
}

/// 常显滚动指示条（1.3.0.013，第 46 条；老爷 19:24 说「没有滑动框」）。
/// 所以自己画一条：iOS 18+ 用 onScrollGeometryChange 读滚动几何（contentOffset /
/// 原生指示条同时藏掉（.scrollIndicators(.hidden)），免得两条重影。iOS 17 及以下没有
private struct ScrollGeo: Equatable {
    var offsetY: CGFloat = 0
    var contentHeight: CGFloat = 0
    var viewportHeight: CGFloat = 0
}

struct AlwaysVisibleScrollIndicator: ViewModifier {
    @State private var geo = ScrollGeo()

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for: ScrollGeo.self) { g in
                    ScrollGeo(offsetY: g.contentOffset.y,
                              contentHeight: g.contentSize.height,
                              viewportHeight: g.containerSize.height)
                } action: { _, new in geo = new }
                .overlay(alignment: .topTrailing) { thumb }
        } else {
            content.scrollIndicators(.visible)
        }
    }

    @ViewBuilder
    private var thumb: some View {
        if geo.contentHeight > geo.viewportHeight + 1, geo.viewportHeight > 0 {
            let thumbH = max(44, geo.viewportHeight * geo.viewportHeight / geo.contentHeight)
            let clampedH = min(thumbH, geo.viewportHeight)
            let maxOffset = max(1, geo.contentHeight - geo.viewportHeight)
            let progress = min(1, max(0, geo.offsetY / maxOffset))
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.primary.opacity(0.35))
                .frame(width: 4, height: clampedH)
                .padding(.trailing, 2)
                .offset(y: progress * max(0, geo.viewportHeight - clampedH))
        }
    }
}
