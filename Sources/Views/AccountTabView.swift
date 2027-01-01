import SwiftUI

struct AccountTabView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var showReplaceConfirm = false

    var body: some View {
        List {
            if let save = store.activeSave, let session = store.activeSession {
                Section("帳號憑證") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("查詢碼（Inquiry Code）")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(save.inquiryCode.isEmpty ? "（空）" : save.inquiryCode)
                            .font(.body.monospaced())
                            .textSelection(.enabled)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("密碼重新整理權杖")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(save.passwordRefreshToken.isEmpty ? "（無）" : save.passwordRefreshToken)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                    }
                }

                Section("伺服器帳號操作") {
                    Button(store.isBusy ? "處理中…" : "建立替代帳號（解除封鎖）") {
                        showReplaceConfirm = true
                    }
                    .disabled(store.isBusy)

                    Button(store.isBusy ? "處理中…" : "僅上傳託管道具") {
                        Task {
                            do {
                                try await store.uploadManagedItems()
                            } catch {
                                store.showToast(error.localizedDescription, isError: true)
                            }
                        }
                    }
                    .disabled(store.isBusy)
                }

                Section("操作紀錄（最近 15 步）") {
                    ForEach(Array(session.history.suffix(15).reversed())) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("#\(entry.step) \(entry.label)\(entry.step == session.cursor ? "（目前）" : "")")
                                    .font(.subheadline.weight(entry.step == session.cursor ? .semibold : .regular))
                                Text(entry.at)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                }
            }
        }
        .confirmationDialog("確定建立替代帳號？", isPresented: $showReplaceConfirm, titleVisibility: .visible) {
            Button("建立替代帳號", role: .destructive) {
                Task {
                    do {
                        try await store.replaceAccount()
                    } catch {
                        store.showToast(error.localizedDescription, isError: true)
                    }
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作會向伺服器申請新帳號，並替換目前工作存檔內的查詢碼與權杖，原帳號不會被修改。")
        }
    }
}
