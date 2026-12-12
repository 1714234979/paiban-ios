import Foundation

/// 主备两条（1.3.8 起交换）：
///   ① 域名 https://paiban-space.xyz（云服务器，主连）
///   ② http://47.97.168.14:3003（备用服务器，只有主连连不上时才切）
/// Tailscale（100.66.88.28:3003）与局域网（192.168.1.101:3003）不再进地址链。
/// 任何地方都不要再写死第二个地址；改地址只改这里。
enum ServerConfig {

    // 云服务器（主连）：域名 paiban-space.xyz。变量名保留 cloudBaseURL 不改。
    static let cloudBaseURL = "https://paiban-space.xyz"

    // 备用服务器：旧主连 http://47.97.168.14:3003，只有主连连不上时才用。
    // 变量名保留 nasTunnelBaseURL 不改（已不是 NAS 隧道）。
    // 手动 override 若存的是旧主连 IP，正好等于这个备用地址，会被识别为备用服务器；
    // 探活不过时 resolve() 会落到自动选路，不会卡死。
    // 注意：不要带末尾斜杠，不要带 /app 之类的路径，只要根地址。
    static let nasTunnelBaseURL: String? = "http://47.97.168.14:3003"

    // 清单地址 = 当前 baseURL + "/api/v1/version"（跟 baseURL 走，不用另写一个域名）。
    // 约定：downloadUrl 为空表示没有更新——即使 latestVersion 高于当前版也不弹提示；
    // 只有 latestVersion 高于当前版且 downloadUrl 非空时才提示更新。
    // downloadUrl 与 extractionCode 是服务端可配的（服务端版本文件 / 管理端接口里改），不要写死在 App 里；
    // 老爷只需要在服务端把新版 IPA 的网盘链接填进 downloadUrl，App 就会提示更新。
    // App 内不直接下载安装包：点「更新」先把 extractionCode 复制到剪贴板，
    // 再在系统浏览器里打开 downloadUrl，用户在网盘里粘贴提取码、下载新 IPA 再安装。
    static let versionPath = "/api/v1/version"

    private static let overrideKey = "paiban.serverOverride"

    static var manualOverride: String? {
        get { UserDefaults.standard.string(forKey: overrideKey) }
        set {
            if let value = newValue {
                UserDefaults.standard.set(value, forKey: overrideKey)
            } else {
                UserDefaults.standard.removeObject(forKey: overrideKey)
            }
        }
    }

    static var allCandidates: [(kind: ServerKind, baseURL: String)] {
        var list: [(ServerKind, String)] = [(.cloud, cloudBaseURL)]
        if let tunnel = nasTunnelBaseURL, !tunnel.isEmpty {
            list.append((.nasTunnel, tunnel))
        }
        return list
    }

    static func resolve() async -> (baseURL: String, kind: ServerKind)? {
        if let manual = manualOverride, !manual.isEmpty, await probe(baseURL: manual) {
            return (manual, manual == cloudBaseURL ? .cloud : manual == nasTunnelBaseURL ? .nasTunnel : .manual)
        }
        for (kind, baseURL) in allCandidates {
            if await probe(baseURL: baseURL) {
                return (baseURL, kind)
            }
        }
        return nil
    }

    static func probe(baseURL: String) async -> Bool {
        guard let url = URL(string: baseURL + "/health") else { return false }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.httpMethod = "GET"
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }
}

enum ServerKind: String {
    case cloud
    case nasTunnel
    case manual

    var displayName: String {
        switch self {
        case .cloud: return "云服务器"
        case .nasTunnel: return "备用服务器"
        case .manual: return "手动指定"
        }
    }
}
