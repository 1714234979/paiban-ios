import SwiftUI
import UIKit

/// 主题切换扩散动画（2026-12-02，03 圆形扩散换肤，老爷选的）：
/// 切主题是全 App 换色板重组，那一帧在老爷手机上会卡一下。用一张旧屏截图盖住，
/// 圆洞里透出新主题，600ms 从点按处扩满全屏，卡顿被动画盖住。
/// 安卓端同款（截图 + 从点按处扩大的圆洞），两端一致。
struct ThemeReveal {
    let id = UUID()
    let image: UIImage
    let center: CGPoint
    let maxRadius: CGFloat
}

/// 旧屏截图 + 系统深色：切之前截（换色板之后截到的就是新主题了）。
enum ThemeRevealCapture {
    static func keyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }
    }

    static func snapshot() -> (image: UIImage, size: CGSize, systemDark: Bool)? {
        guard let window = keyWindow() else { return nil }
        let size = window.bounds.size
        guard size.width > 0, size.height > 0 else { return nil }
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        return (image, size, window.traitCollection.userInterfaceStyle == .dark)
    }
}

/// 扩散遮罩：整屏旧截图，只留一个从点按处扩大的圆洞透出新主题。
/// 圆扩满全屏时遮罩全空，动画一停就撤掉；遮罩不吃点按。
struct ThemeRevealOverlay: View {
    @Environment(AppStore.self) private var store: AppStore

    var body: some View {
        if let reveal = store.themeReveal {
            Image(uiImage: reveal.image)
                .resizable()
                .ignoresSafeArea()
                .mask {
                    InverseCircle(center: reveal.center, radius: store.themeRevealRadius)
                        .fill(style: FillStyle(eoFill: true))
                }
                .allowsHitTesting(false)
        }
    }
}

/// 整屏矩形挖一个圆洞（even-odd 填充：矩形 + 圆，圆里不填）。
private struct InverseCircle: Shape {
    var center: CGPoint
    var radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        path.addEllipse(in: CGRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        return path
    }
}
