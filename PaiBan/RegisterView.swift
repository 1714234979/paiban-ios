import SwiftUI

/// 注册页（1.3.2.017 向登录页看齐）：昵称 + 手机号 + 手机验证码 + 密码 + 确认密码，
/// 校验提示中文；成功后直接登录并进引导。用户名就是手机号（11 位大陆手机号，1 开头）；
/// 昵称是显示名，可空，空着就用手机号当显示名；验证码发到注册的手机号，
/// 服务端核验通过才建账号（1.2.6）。
/// 大标题不再单独占一行（navigationTitle inline），副标题已按砍提示规矩删掉。
struct RegisterView: View {
    @Environment(AppStore.self) private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var nickname = ""
    @State private var username = ""
    @State private var smsCode = ""
    @State private var smsCountdown = 0
    @State private var smsSending = false
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var showPassword = false
    @State private var showConfirmPassword = false
    /// 协议勾选（1.3.2.017）：默认未勾选；未勾选点注册拦住并提示。
    @State private var agreedToTerms = false
    @State private var errorText: String?
    @State private var isBusy = false
    /// 注销冷静期（1.3.2.018）：该手机号 30 天内注销过账号，服务端返回 cancelledAccount
    /// 标志时弹出选择——找回旧账号数据，还是注册新账号（旧数据立即删除）。
    @State private var showCancelledChoice = false
    @State private var showDeleteOldConfirm = false
    @State private var cancelledDeleteAt: String?
    @FocusState private var focusedField: RegField?
    private enum RegField { case nickname, username, smsCode, password, confirmPassword }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        underlineField(focused: focusedField == .nickname) {
                            TextField("昵称", text: $nickname)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($focusedField, equals: .nickname)
                                .onChange(of: nickname) { _, new in
                                    if new.count > 10 { nickname = String(new.prefix(10)) }
                                }
                        }
                        HStack {
                            Spacer()
                            Text("\(nickname.count)/10")
                                .appFont(size: AppFont.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        underlineField(focused: focusedField == .username) {
                            TextField("手机号（11 位大陆手机号）", text: $username)
                                .keyboardType(.numberPad)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($focusedField, equals: .username)
                        }
                        underlineField(focused: focusedField == .smsCode) {
                            HStack(spacing: 12) {
                                TextField("6 位验证码", text: $smsCode)
                                    .keyboardType(.numberPad)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .focused($focusedField, equals: .smsCode)
                                Button {
                                    Task { await sendSmsCode() }
                                } label: {
                                    Text(smsCountdown > 0 ? "\(smsCountdown) 秒后重发" : "获取验证码")
                                        .appFont(size: AppFont.bodySmall)
                                        .monospacedDigit()
                                        .foregroundColor(.blue)
                                }
                                .disabled(smsSending || smsCountdown > 0 || !PhoneUtil.isValid(username))
                            }
                        }
                        underlineField(focused: focusedField == .password) {
                            HStack(spacing: 8) {
                                Group {
                                    if showPassword {
                                        TextField(PasswordUtil.placeholder, text: $password)
                                            .focused($focusedField, equals: .password)
                                    } else {
                                        SecureField(PasswordUtil.placeholder, text: $password)
                                            .focused($focusedField, equals: .password)
                                    }
                                }
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                Button { showPassword.toggle() } label: {
                                    Image(systemName: showPassword ? "eye" : "eye.slash")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        underlineField(focused: focusedField == .confirmPassword) {
                            HStack(spacing: 8) {
                                Group {
                                    if showConfirmPassword {
                                        TextField("请再输一次密码", text: $confirmPassword)
                                            .focused($focusedField, equals: .confirmPassword)
                                    } else {
                                        SecureField("请再输一次密码", text: $confirmPassword)
                                            .focused($focusedField, equals: .confirmPassword)
                                    }
                                }
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                Button { showConfirmPassword.toggle() } label: {
                                    Image(systemName: showConfirmPassword ? "eye" : "eye.slash")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                        // 1.3.2.017：密码规则提醒（小字、次要色）；冒号限制已去掉，不再提冒号。
                        Text(PasswordUtil.ruleHint)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 12)
                    }
                    if let errorText {
                        Text(errorText)
                            .appFont(size: AppFont.bodySmall)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    Button {
Task {
                        let name = username.trimmingCharacters(in: .whitespaces)
                                // 1.3.2.017：未勾选协议先拦住并提示（别静默失败）。
                                guard agreedToTerms else {
                                    errorText = "请先阅读并同意《用户使用协议》和《隐私协议》"
                                    return
                                }
                                // 用户名就是手机号：11 位数字、1 开头（共用 PhoneUtil），不对不让提交。
                                if !PhoneUtil.isValid(name) {
                                    errorText = "请输入 11 位大陆手机号（1 开头）"
                                    return
                                }
                                if smsCode.count != 6 {
                                    errorText = "请输入 6 位验证码"
                                    return
                                }
                                if !PasswordUtil.isValid(password) {
                                    errorText = PasswordUtil.ruleHint
                                    return
                                }
                                if password != confirmPassword {
                                    errorText = "两次输入的密码不一致"
                                    return
                                }
                                errorText = nil
                                isBusy = true
                                defer { isBusy = false }
                                do {
                                    let nick = nickname.trimmingCharacters(in: .whitespaces)
                                    try await store.register(username: name, password: password,
                                                             displayName: nick.isEmpty ? nil : nick,
                                                             code: smsCode.trimmingCharacters(in: .whitespaces))
                                    dismiss()
                                } catch {
                                    // 注销冷静期：该手机号 30 天内注销过账号，弹出「找回旧账号 / 注册新账号」选择，
                                    if let apiErr = error as? APIError, let deleteAt = apiErr.cancelledDeleteAt {
                                        cancelledDeleteAt = deleteAt
                                        showCancelledChoice = true
                                    } else {
                                        errorText = (error as? APIError)?.message ?? error.localizedDescription
                                    }
                                }
                    }
                    } label: {
                        Group {
                            if isBusy {
                                ProgressView().tint(.white)
                            } else {
                                Text("注册并登录").appFont(size: AppFont.headline, weight: 600)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: AppStyle.buttonHeight)
                        .background(canRegister ? AppStyle.navyAdaptive : Color(.systemGray3))
                        .foregroundColor(.white)
                        .cornerRadius(AppStyle.buttonHeight / 2)
                    }
                    .buttonStyle(.plain)
                    .disabled(isBusy || !canRegister)
                    AgreementConsentRow(agreed: $agreedToTerms)
                }
                .padding(.horizontal, 32)
                .padding(.top, 32)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("注册账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            // 注销冷静期选择（1.3.2.018）：该手机号 30 天内注销过账号。
            .alert("这个手机号注销过账号", isPresented: $showCancelledChoice) {
                Button("找回旧账号数据") {
Task {
                    errorText = nil
                            isBusy = true
                            defer { isBusy = false }
                            do {
                                try await store.restoreCancelledAccount(username: username.trimmingCharacters(in: .whitespaces),
                                                                       password: password)
                                dismiss()
                            } catch {
                                errorText = (error as? APIError)?.message ?? error.localizedDescription
                            }
                }
                }
                Button("注册新账号", role: .destructive) {
                    showDeleteOldConfirm = true
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("这个手机号在 30 天内注销过账号\(cancelledDeleteAt.map { "，旧账号数据将在 \($0) 删除" } ?? "")。选「找回旧账号数据」恢复原来的排班与工资；选「注册新账号」则旧账号数据立即删除、无法恢复。")
            }
            .alert("确认注册新账号吗？", isPresented: $showDeleteOldConfirm) {
                Button("取消", role: .cancel) { }
                Button("确认注册新账号", role: .destructive) {
Task {
                    errorText = nil
                            isBusy = true
                            defer { isBusy = false }
                            do {
                                let nick = nickname.trimmingCharacters(in: .whitespaces)
                                try await store.register(username: username.trimmingCharacters(in: .whitespaces),
                                                         password: password,
                                                         displayName: nick.isEmpty ? nil : nick,
                                                         code: smsCode.trimmingCharacters(in: .whitespaces),
                                                         confirmDeleteCancelled: true)
                                dismiss()
                            } catch {
                                errorText = (error as? APIError)?.message ?? error.localizedDescription
                            }
                }
                }
            } message: {
                Text("注册新账号后，旧账号的排班、请假与工资数据会立即删除，且无法恢复。")
            }
        }
    }

    private var canRegister: Bool {
        PhoneUtil.isValid(username) && smsCode.count == 6
            && PasswordUtil.isValid(password) && password == confirmPassword
    }

    /// 下划线输入框：和登录页同一套（只有底部一条细线）。
    private func underlineField<Content: View>(focused: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
                .padding(.vertical, 12)
                .padding(.horizontal, 12)
            Rectangle()
                .fill(Color(.separator))
                .frame(height: 1)
        }
        .background(focused ? AppStyle.surface2 : Color.clear)
        .cornerRadius(10)
        .shadow(color: focused ? Color.black.opacity(0.12) : .clear, radius: 4, y: 1)
    }

    
    /// 找回旧账号数据（1.3.2.018）：调恢复接口，成功后直接登录并进引导。
    
    /// 注册新账号并确认删除旧数据（1.3.2.018）：用户在二次确认里点过「确认」才走到这里，
    
    /// 发验证码：成功后开始 60 秒倒计时（每秒 -1）；失败把服务端中文错误显示出来。
    private func sendSmsCode() async {
        errorText = nil
        smsSending = true
        defer { smsSending = false }
        do {
            try await store.api.sendSmsCode(phone: username.trimmingCharacters(in: .whitespaces))
            smsCountdown = 60
            Task {
                while smsCountdown > 0 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    smsCountdown -= 1
                }
            }
        } catch {
            errorText = (error as? APIError)?.message ?? error.localizedDescription
        }
    }
}
