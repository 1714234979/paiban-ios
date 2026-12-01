import PhotosUI
import SwiftUI
import UIKit

struct FeedbackView: View {
    enum FeedbackType: String, CaseIterable, Identifiable {
        case bug = "bug"
        case suggestion = "suggestion"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .bug: return "问题反馈"
            case .suggestion: return "建议"
            }
        }
    }

    static let locations = ["排班页", "工资页", "设置页", "登录/注册", "管理后台", "其他"]

    @Environment(AppStore.self) private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var type: FeedbackType = .bug
    @State private var location = "排班页"
    @State private var message = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var screenshot: UIImage?
    @State private var isSending = false
    @State private var resultText: String?

    /// 1.2.2 反馈双向回复：自己的反馈列表（最新在前），点开一条看回复 thread、能继续回。
    @State private var myFeedback: [FeedbackItem] = []
    @State private var isLoadingMyFeedback = false
    @State private var myFeedbackError: String?
    @State private var expandedFile: String?
    @State private var replyText = ""
    @State private var isReplying = false
    @State private var replyError: String?

    private var isSendDisabled: Bool {
        message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSending
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                Text("请选择问题类型与所在页面，并简要描述具体情况。提交时将自动附带近 24 小时运行日志（不含任何账号密码及隐私数据），以便快速定位。")
                    .appFont(size: AppFont.bodySmall)
                    .foregroundColor(.secondary)

                // 两个下拉项加轻微底块，提示可点击切换（1.3.2.013）。
                HStack {
                    Text("反馈类型")
                    Spacer()
                    Picker("反馈类型", selection: $type) {
                        ForEach(FeedbackType.allCases) { t in
                            Text(t.label).tag(t)
                        }
                    }
                    .pickerStyle(.menu)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(AppStyle.surface2)
                .cornerRadius(AppStyle.buttonRadius)

                HStack {
                    Text("出问题的页面")
                    Spacer()
                    Picker("出问题的页面", selection: $location) {
                        ForEach(Self.locations, id: \.self) { loc in
                            Text(loc).tag(loc)
                        }
                    }
                    .pickerStyle(.menu)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(AppStyle.surface2)
                .cornerRadius(AppStyle.buttonRadius)

                HStack(alignment: .top, spacing: 12) {
                    PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                        Label("上传截图", systemImage: "photo")
                    }
                    .buttonStyle(.bordered)
                    if let screenshot {
                        ZStack(alignment: .topTrailing) {
                            Image(uiImage: screenshot)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 96, height: 96)
                                .cornerRadius(8)
                            Button {
                                self.screenshot = nil
                                pickerItem = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                                    .background(Circle().fill(AppStyle.surface1))
                            }
                            .offset(x: 6, y: -6)
                        }
                    }
                }
                .onChange(of: pickerItem?.itemIdentifier) { _ in
                    Task {
                        guard let item = pickerItem else { return }
                        do {
                            if let data = try await item.loadTransferable(type: Data.self),
                               let image = UIImage(data: data) {
                                screenshot = image
                            }
                        } catch {
                            AppLogger.shared.log("截图读取失败：\(error.localizedDescription)", tag: "Feedback")
                            resultText = "截图读取失败，请再试一次"
                        }
                    }
                }

                Text("问题描述")
                    .appFont(size: AppFont.bodySmall, weight: 700)
                ZStack(alignment: .topLeading) {
                    TextEditor(text: $message)
                        .frame(minHeight: 100, maxHeight: 180)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(AppStyle.surface2)
                        .cornerRadius(AppStyle.buttonRadius)
                    if message.isEmpty {
                        Text("请简述操作步骤或异常现象…")
                            .appFont(size: AppFont.bodySmall)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .allowsHitTesting(false)
                    }
                }
                if let resultText {
                    Text(resultText)
                        .appFont(size: AppFont.bodySmall)
                        .foregroundColor(resultText.hasPrefix("已发送") ? .green : .red)
                }
                Button {
                    Task {
                        isSending = true
                        defer { isSending = false }
                        let logs = AppLogger.shared.recentLogs(hours: 24)
                        let imageBase64 = screenshot.flatMap(Self.jpegBase64)
                        do {
                            try await store.api.sendFeedback(
                                message: message.trimmingCharacters(in: .whitespacesAndNewlines),
                                logs: logs,
                                type: type.rawValue,
                                location: location,
                                imageBase64: imageBase64
                            )
                            AppLogger.shared.log("反馈已发送", tag: "Feedback")
                            resultText = "已发送，谢谢！"
                            try? await Task.sleep(nanoseconds: 800_000_000)
                            dismiss()
                        } catch {
                            AppLogger.shared.log("反馈发送失败：\((error as? APIError)?.message ?? error.localizedDescription)", tag: "Feedback")
                            resultText = (error as? APIError)?.message ?? error.localizedDescription
                        }
                    }
                } label: {
                    Text(isSending ? "发送中…" : "发送反馈")
                        .appFont(size: AppFont.headline, weight: 600)
                        .frame(maxWidth: .infinity)
                        .frame(height: AppStyle.buttonHeight)
                        .background(isSendDisabled ? Color(red: 229 / 255, green: 231 / 255, blue: 235 / 255) : AppStyle.navyAdaptive)
                        .foregroundColor(isSendDisabled ? Color(red: 156 / 255, green: 163 / 255, blue: 175 / 255) : .white)
                        .cornerRadius(AppStyle.buttonRadius)
                }
                .buttonStyle(.plain)
                .disabled(isSendDisabled)

                Divider()
                    .padding(.top, 4)
                myFeedbackSection
            }
            .padding(AppStyle.pagePadding)
            }
            .navigationTitle("反馈问题")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .task {
                isLoadingMyFeedback = true
                defer { isLoadingMyFeedback = false }
                do {
                    myFeedback = try await store.api.fetchMyFeedback()
                    myFeedbackError = nil
                } catch {
                    myFeedbackError = (error as? APIError)?.message ?? error.localizedDescription
                }
            }
        }
    }

    private static func jpegBase64(_ image: UIImage) -> String? {
        let maxEdge: CGFloat = 1280
        let size = image.size
        let scale = min(1, maxEdge / max(size.width, size.height))
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
        guard let data = resized.jpegData(compressionQuality: 0.8) else { return nil }
        return data.base64EncodedString()
    }

    
    
    // MARK: - 我的反馈（1.2.2 双向回复）

    private var myFeedbackSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("我的反馈")
                    .appFont(size: AppFont.headline, weight: 600)
                Spacer()
                if isLoadingMyFeedback { ProgressView() }
            }
            if let myFeedbackError {
                Text(myFeedbackError)
                    .appFont(size: AppFont.bodySmall)
                    .foregroundColor(.red)
            } else if myFeedback.isEmpty && !isLoadingMyFeedback {
                Text("还没有反馈记录，上面提交后会出现在这里。")
                    .appFont(size: AppFont.bodySmall)
                    .foregroundColor(.secondary)
            }
            ForEach(myFeedback) { item in
                VStack(alignment: .leading, spacing: 8) {
                            Button {
                                // 1.3.2.007：默认 withAnimation 改成显式 0.25s ease-in-out（规范 §4.1）。
                                withAnimation(.easeInOut(duration: 0.25)) {
                                    if expandedFile == item.file {
                                        expandedFile = nil
                                    } else {
                                        expandedFile = item.file
                                        replyText = ""
                                        replyError = nil
                                    }
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text({
                                            let typeLabel: String
                                            switch item.type {
                                            case "bug": typeLabel = "Bug"
                                            case "suggestion": typeLabel = "建议"
                                            default: typeLabel = item.type ?? "反馈"
                                            }
                                            var title = "\(typeLabel) · \(item.location ?? "其他")"
                                            if item.hasImage == true { title += " · 有截图" }
                                            return title
                                        }())
                                            .appFont(size: AppFont.bodySmall, weight: 700)
                                            .foregroundColor(.primary)
                                        Text(Self.displayTime(item.at))
                                            .appFont(size: AppFont.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text({
                                        let count = item.replies?.count ?? 0
                                        return count == 0 ? "暂无回复" : "\(count) 条回复"
                                    }())
                                        .appFont(size: AppFont.caption)
                                        .foregroundColor(.secondary)
                                    Image(systemName: expandedFile == item.file ? "chevron.up" : "chevron.down")
                                        .appFont(size: AppFont.caption)
                                        .foregroundColor(.secondary)
                                }
                                // 1.3.3.006：contentShape 放 label 里（放 Button 上不起效），整行都能点；
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if expandedFile == item.file {
                                Divider()
                                let replies = (item.replies ?? []).sorted { $0.at < $1.at }
                                        VStack(alignment: .leading, spacing: 8) {
                                            if replies.isEmpty {
                                                Text("还没有回复，管理员回复后会出现在这里。")
                                                    .appFont(size: AppFont.bodySmall)
                                                    .foregroundColor(.secondary)
                                            }
                                            ForEach(replies) { reply in
                                                VStack(alignment: .leading, spacing: 2) {
                                                    HStack {
                                                        Text({
                                                            if let by = reply.by, !by.isEmpty { return by }
                                                            return reply.from == "admin" ? "管理员" : "我"
                                                        }())
                                                            .appFont(size: AppFont.caption, weight: 700)
                                                            .foregroundColor(reply.from == "admin" ? AppStyle.navyText : .primary)
                                                        Text(Self.displayTime(reply.at))
                                                            .appFont(size: AppFont.caption)
                                                            .foregroundColor(.secondary)
                                                    }
                                                    Text(reply.text)
                                                        .appFont(size: AppFont.bodySmall)
                                                }
                                                .padding(8)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .background(reply.from == "admin" ? AppStyle.navy.opacity(0.08) : AppStyle.surface1)
                                                .cornerRadius(8)
                                            }
                                        }
                                VStack(alignment: .leading, spacing: 6) {
                                            HStack(spacing: 8) {
                                                TextField("继续回复…", text: $replyText)
                                                    .textFieldStyle(.plain)
                                                    .padding(10)
                                                    .background(AppStyle.surface1)
                                                    .cornerRadius(8)
                                                Button {
                                                    Task {
                                                        let text = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
                                                        guard !text.isEmpty else { return }
                                                        isReplying = true
                                                        defer { isReplying = false }
                                                        do {
                                                            let reply = try await store.api.postFeedbackReply(file: item.file, text: text)
                                                            if let idx = myFeedback.firstIndex(where: { $0.file == item.file }) {
                                                                var updated = myFeedback[idx]
                                                                var replies = updated.replies ?? []
                                                                replies.append(reply)
                                                                updated.replies = replies
                                                                myFeedback[idx] = updated
                                                            }
                                                            replyText = ""
                                                            replyError = nil
                                                            AppLogger.shared.log("反馈回复已发送", tag: "Feedback")
                                                        } catch {
                                                            AppLogger.shared.log("反馈回复失败：\((error as? APIError)?.message ?? error.localizedDescription)", tag: "Feedback")
                                                            replyError = (error as? APIError)?.message ?? error.localizedDescription
                                                        }
                                                    }
                                                } label: {
                                                    Text(isReplying ? "发送中…" : "发送")
                                                        .appFont(size: AppFont.bodySmall, weight: 700)
                                                        .padding(.horizontal, 12)
                                                        .padding(.vertical, 8)
                                                        .background(AppStyle.navyAdaptive)
                                                        .foregroundColor(.white)
                                                        .cornerRadius(8)
                                                }
                                                .buttonStyle(.plain)
                                                .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isReplying)
                                            }
                                            if let replyError {
                                                Text(replyError)
                                                    .appFont(size: AppFont.bodySmall)
                                                    .foregroundColor(.red)
                                            }
                                        }
                            }
                        }
                        .padding(12)
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(AppStyle.buttonRadius)
            }
        }
    }

    
    
    
    /// 回复 thread：管理员和自己的回复按时间排；管理员那条带浅 navy 底、名字写「管理员」，
    /// 自己的那条写「我」（服务端 by 有名字时显示名字）。
    
    /// 回复人名字：服务端 by 有名字显示名字，没有时管理员写「管理员」、自己写「我」。
    
    /// 回复框：输入 + 发送；失败显示服务端中文错误（1–2000 字是服务端校验）。
    
    
    
    /// 服务端 at 是 ISO 时间戳，显示成“11-24 10:31”；解析不出就原样截一段显示。
    private static func displayTime(_ iso: String) -> String {
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let date = parser.date(from: iso) ?? ISO8601DateFormatter().date(from: iso)
        guard let date else {
            return String(iso.prefix(16)).replacingOccurrences(of: "T", with: " ")
        }
        let out = DateFormatter()
        out.locale = Locale(identifier: "zh_CN")
        out.dateFormat = "MM-dd HH:mm"
        return out.string(from: date)
    }
}
