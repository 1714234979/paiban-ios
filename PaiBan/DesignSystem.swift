import SwiftUI
import UIKit // 自适应色用 UIColor 动态色（1.2.8.001）
import CoreText

/// 全 App 设计规范（1.1.4 统一，老爷 2026-11-24 06:09 定「统一整个软件的 UI 设计」）。
/// 顶部深 navy 大卡片、班次色（日绿/中红/早紫/休淡青，语义不动，只在 ShiftStyle 里）、
/// 圆角卡片。各页共用同一套，不再各写各的。
/// - AccentColor 资产深色（1.2.8.002 深色修）：深 navy 蓝字写在黑底上对比度只有 1.3:1，
///   设置页「切换管理员后台」「检查更新」「意见反馈」「欢迎评分」「自动选路」、
///   按钮底色、当天详情选中描边）跟着资产一起变，不用每处手写。
///   白底页面（当天详情 sheet）用浅灰卡——底色分层，卡片才看得见。
///   阴影只在白卡上用（0.05 / radius 8 / y 2），浅灰卡不用。
enum AppStyle {
    static let navy = Color(red: 0.11, green: 0.15, blue: 0.23)
    /// 深 navy 字（反馈页管理员名，1.2.8.001 深色修）：浅色沿用深 navy；
    static var navyText: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 0.65, green: 0.75, blue: 0.95, alpha: 1)
                : UIColor(red: 0.11, green: 0.15, blue: 0.23, alpha: 1)
        })
    }
    static var navyAdaptive: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 0.18, green: 0.23, blue: 0.34, alpha: 1)
                : UIColor(red: 0.11, green: 0.15, blue: 0.23, alpha: 1)
        })
    }
    /// 低饱和蓝（1.3.2.013，全站操作色规范）：轻量可编辑/链接态（「可改」徽标），
    static var editableBlue: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 0.58, green: 0.70, blue: 0.92, alpha: 1)
                : UIColor(red: 0.33, green: 0.46, blue: 0.66, alpha: 1)
        })
    }
    /// 半透明白字（1.2.8.001 深色修）：浅色保持原来那个透明度，深色改纯白。
    /// 深色下 75%/85%/90% 的白字发灰发虚，是「深色模式字体模糊」的头号原因。
    static func whiteText(opacity lightOpacity: Double) -> Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(white: 1, alpha: 1)
                : UIColor(white: 1, alpha: lightOpacity)
        })
    }
    /// 8–9pt 小灰字（阴历、脚注）（1.2.8.001 深色修）：浅色沿用系统 secondary；
    static var tinySecondary: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(white: 0.78, alpha: 1)
                : UIColor.secondaryLabel
        })
    }
    /// 当天详情连班禁令提示条（1.2.8.001 深色修）：浅色深棕字 + 浅黄底（原来那样）；
    static var banHintText: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 1.0, green: 0.85, blue: 0.55, alpha: 1)
                : UIColor(red: 0.45, green: 0.33, blue: 0.05, alpha: 1)
        })
    }
    static var banHintBackground: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 0.25, green: 0.19, blue: 0.08, alpha: 1)
                : UIColor(red: 1.0, green: 0.95, blue: 0.80, alpha: 1)
        })
    }
    /// 开屏渐变（1.2.8.001 深色修）：浅色白到极浅（原来那样）；深色改深灰渐变，
    static var splashTop: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 0.07, green: 0.08, blue: 0.10, alpha: 1)
                : UIColor(white: 1, alpha: 1)
        })
    }
    static var splashBottom: Color {
        Color(UIColor { t in
            t.userInterfaceStyle == .dark
                ? UIColor(red: 0.10, green: 0.11, blue: 0.13, alpha: 1)
                : UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1)
        })
    }
    static let cardRadius: CGFloat = 16
    static let cardPadding: CGFloat = 16
    static let pagePadding: CGFloat = 16
    static let sectionSpacing: CGFloat = 16
    static let buttonHeight: CGFloat = 48
    static let buttonRadius: CGFloat = 12

    // MARK: - 统一规范 v2（2026-11-28，老爷令：双端 UI 统一 + 视频 5 细节）

    static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { t in t.userInterfaceStyle == .dark ? dark : light })
    }

    static var pageBackground: Color {
        adaptive(light: UIColor(red: 0.949, green: 0.949, blue: 0.969, alpha: 1),
                 dark: UIColor(red: 0.043, green: 0.043, blue: 0.059, alpha: 1))
    }
    static var surface1: Color {
        adaptive(light: UIColor(white: 1, alpha: 1),
                 dark: UIColor(red: 0.082, green: 0.082, blue: 0.082, alpha: 1))
    }
    static var surface2: Color {
        adaptive(light: UIColor(red: 0.914, green: 0.914, blue: 0.933, alpha: 1),
                 dark: UIColor(red: 0.102, green: 0.102, blue: 0.106, alpha: 1))
    }
    static var surface3: Color {
        adaptive(light: UIColor(white: 1, alpha: 1),
                 dark: UIColor(red: 0.125, green: 0.125, blue: 0.122, alpha: 1))
    }
    static var outline: Color {
        adaptive(light: UIColor(red: 0.898, green: 0.898, blue: 0.918, alpha: 1),
                 dark: UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1))
    }
    static var onSurface: Color {
        adaptive(light: UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1),
                 dark: UIColor(red: 0.961, green: 0.961, blue: 0.969, alpha: 1))
    }
    static var onSurfaceVariant: Color {
        adaptive(light: UIColor(red: 0.424, green: 0.424, blue: 0.439, alpha: 1),
                 dark: UIColor(red: 0.631, green: 0.631, blue: 0.651, alpha: 1))
    }
}

/// 白底页面（当天详情 sheet）用 secondarySystemBackground（浅灰卡）。
struct AppCard: ViewModifier {
    var background: Color = AppStyle.surface1
    var shadow: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(AppStyle.cardPadding)
            .background(background)
            .cornerRadius(AppStyle.cardRadius)
            .shadow(color: shadow ? Color.black.opacity(0.05) : .clear, radius: 8, y: 2)
    }
}

extension View {
    /// 内容卡片（圆角 16、内边距 16）。shadow 只在白卡上用。
    func appCard(background: Color = AppStyle.surface1, shadow: Bool = false) -> some View {
        modifier(AppCard(background: background, shadow: shadow))
    }
}

/// 用 Label 上画背景（frame 撑满），按钮本身就是整格大小，不再是小 pill 居中。
struct AppPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: AppStyle.buttonHeight)
                .background(AppStyle.navyAdaptive)
                .foregroundColor(.white)
                .cornerRadius(AppStyle.buttonRadius)
        }
        .buttonStyle(.plain)
    }
}

struct AppSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .frame(height: AppStyle.buttonHeight)
                .background(Color(.secondarySystemBackground))
                .foregroundColor(.primary)
                .cornerRadius(AppStyle.buttonRadius)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 统一规范 v2：字号 / 字重 / 动效 / 晕入（2026-11-28）

enum AppFont {
    static let titleLarge: CGFloat = 22
    static let title: CGFloat = 18
    static let headline: CGFloat = 17
    static let body: CGFloat = 16
    static let bodySmall: CGFloat = 15
    static let caption: CGFloat = 13
    static let captionSmall: CGFloat = 12

    static func font(size: CGFloat, cssWeight: CGFloat, scheme: ColorScheme) -> Font {
        let css = scheme == .dark ? cssWeight - 40 : cssWeight
        // CSS 字重 → iOS 字重分段线性插值（UIFont.Weight 没有公开初始化器）。
        let weight: UIFont.Weight = {
            let stops: [(CGFloat, CGFloat)] = [
                (100, -0.8), (200, -0.6), (300, -0.4), (400, 0.0),
                (500, 0.23), (600, 0.3), (700, 0.4), (800, 0.56), (900, 0.62),
            ]
            let c = min(900, max(100, css))
            for i in 0..<(stops.count - 1) {
                let (x0, y0) = stops[i]
                let (x1, y1) = stops[i + 1]
                if c >= x0 && c <= x1 {
                    let t = (c - x0) / (x1 - x0)
                    return UIFont.Weight(rawValue: y0 + t * (y1 - y0))
                }
            }
            return .regular
        }()
        return Font(UIFont.systemFont(ofSize: size, weight: weight) as CTFont)
    }
}

struct AppFontModifier: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    let size: CGFloat
    let cssWeight: CGFloat
    func body(content: Content) -> some View {
        content.font(AppFont.font(size: size, cssWeight: cssWeight, scheme: scheme))
    }
}

/// 动效（1.3.2.007，iOS.docx + 分平台动画规范）：iOS 只用 easeInOut 与
/// spring(response/dampingFraction)，禁止自造 cubic-bezier。
/// 旧的 AppMotion 已整段删掉（standard/smooth 是自造 timingCurve；
/// drag/feedback 两个弹簧全 App 无调用、只有定义；fast/medium/slow 三个
/// 时长常量也无调用）——各处动画直接写 .easeInOut(duration:) 或

/// 出现淡入（1.3.2.007，iOS.docx + 规范 §4.1）：纯 opacity 淡入，0.25s ease-in-out；
/// 逐行 delay 30ms）已删掉，4 处调用改成这个。
struct FadeInModifier: ViewModifier {
    @State private var appeared = false
    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.25)) {
                    appeared = true
                }
            }
    }
}

extension View {
    func appFont(size: CGFloat, weight cssWeight: CGFloat = 400) -> some View {
        modifier(AppFontModifier(size: size, cssWeight: cssWeight))
    }
    func fadeIn() -> some View {
        modifier(FadeInModifier())
    }
    /// 行内图标下移 1/8 em（视频细节 3）：图标中心对齐文字中心，不再飘在基线上。
    func iconAligned() -> some View {
        baselineOffset(-2)
    }
    /// 最小触控热区（1.3.2.005，方案 §3.3 车间戴手套点得准）：
    func touchTarget(vertical: CGFloat, horizontal: CGFloat = 0) -> some View {
        padding(.vertical, vertical)
            .padding(.horizontal, horizontal)
            .contentShape(Rectangle())
    }

/// 输入框底线（1.3.2.018，老爷 2026-11-28 21:21 亲口令：灰底圆角框颜色加深太丑，
    /// 改成输入框下方只有一条横线——参考他发的微博改名字页样式：无填充、底下一条细线）。
    /// 改这里就全改了（改密码、改昵称、公积金及所有 .fieldBackground() 输入框）。
    /// 1.3.2.017 的灰底圆角框（surface2）已删，不再用。
    func fieldBackground() -> some View {
        padding(.vertical, 6)
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(AppStyle.outline)
                    .frame(height: 1)
            }
    }
}

/// 白卡表单（1.3.3.004，115 式干净白卡）：纯白圆角卡，行间只一条分隔线，
/// 行内输入框不再自己画下划线——找回密码、改密码、更换手机号三页共用。
struct WhiteCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        VStack(spacing: 0) { content }
            .background(AppStyle.surface1, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct WhiteCardDivider: View {
    var body: some View {
        Divider().padding(.horizontal, 16)
    }
}

/// 密码输入行（1.3.3.004）：小眼睛切换显示/隐藏，找回密码、改密码两页共用。
struct PasswordFieldRow: View {
    let placeholder: String
    @Binding var text: String
    @Binding var show: Bool
    var body: some View {
        HStack(spacing: 8) {
            Group {
                if show {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            Button { show.toggle() } label: {
                Image(systemName: show ? "eye" : "eye.slash")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }
}

/// 描边发码按钮（1.3.3.004，115 样式）：navy 描边 + navy 字胶囊，找回密码、改密码两页共用。
struct OutlinedCodeButton: View {
    let title: String
    let disabled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .monospacedDigit()
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .foregroundStyle(disabled ? Color(.systemGray) : AppStyle.navyAdaptive)
                .overlay(Capsule().stroke(disabled ? Color(.systemGray3) : AppStyle.navyAdaptive, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

/// 实心小按钮按压反馈（1.3.2.007，iOS.docx §3.3 + 规范 §4.2）：
/// 旧的 0.96 缩放 + brightness -0.06 已删掉（规范：iOS 按压是压暗/微缩，不是 brightness）。
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(configuration.isPressed ? .easeOut(duration: 0.1) : .spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 日期格按压反馈（1.3.2.007，iOS.docx §3.3）：按下整体压暗至 opacity 0.75，0.08s；
/// 抬起 0.18s 顺滑恢复。不做缩放、不做涟漪。日期格以前没有任何按压反馈（只有 onTapGesture），
struct DayCellPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1.0)
            .animation(configuration.isPressed ? .easeOut(duration: 0.08) : .easeInOut(duration: 0.18), value: configuration.isPressed)
    }
}

/// 骨架占位块（1.3.2.005，方案 §4.4 列表加载、§5.4 弱网与离线）：
/// 加载时按真实布局排的灰色块，不转圈、不闪烁；数据到了直接换真内容。
struct SkeletonBar: View {
    var width: CGFloat? = nil
    var height: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(AppStyle.surface2)
            .frame(width: width, height: height)
    }
}

