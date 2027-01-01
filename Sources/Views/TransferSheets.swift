import SwiftUI
import UIKit

struct TransferReceiveSheet: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var transferCode = ""
    @State private var pin = ""
    @State private var region: SaveRegion = .tw
    @State private var gameVersion = "16.0.1"
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("輸入轉移資訊") {
                    TextField("轉移碼（例如 a1b2c3d4e）", text: $transferCode)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("認證碼（4 位數字）", text: $pin)
                        .keyboardType(.numberPad)
                    Picker("存檔地區", selection: $region) {
                        ForEach(SaveRegion.allCases) { r in
                            Text(r.displayName).tag(r)
                        }
                    }
                    TextField("遊戲版本（例如 16.0.1）", text: $gameVersion)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                if let errorText {
                    Section {
                        Text(errorText)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                if !store.catalog.transferHelpGetSteps.isEmpty {
                    Section("如何取得轉移碼？") {
                        ForEach(Array(store.catalog.transferHelpGetSteps.enumerated()), id: \.offset) { idx, step in
                            Text("\(idx + 1). \(step)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("接收存檔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.isBusy ? "接收中…" : "接收") {
                        Task {
                            errorText = nil
                            do {
                                try await store.receiveTransfer(
                                    transferCode: transferCode,
                                    pin: pin,
                                    region: region,
                                    gameVersion: gameVersion
                                )
                                store.showToast("已接收存檔並建立新工作階段")
                                dismiss()
                            } catch {
                                errorText = error.localizedDescription
                            }
                        }
                    }
                    .disabled(store.isBusy || transferCode.trimmingCharacters(in: .whitespaces).isEmpty || pin.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct TransferUploadSheet: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var replaceAccount = false
    @State private var uploadManagedItems = true
    @State private var resultCodes: (transferCode: String, pin: String)?
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("上傳選項") {
                    Toggle("上傳前先建立替代帳號", isOn: $replaceAccount)
                    Toggle("同步託管道具（罐頭／券）", isOn: $uploadManagedItems)
                }

                if let res = resultCodes {
                    Section("轉移成功！請保存下方代碼") {
                        HStack {
                            Text("轉移碼")
                            Spacer()
                            Text(res.transferCode)
                                .font(.headline.monospaced())
                                .textSelection(.enabled)
                        }
                        HStack {
                            Text("認證碼")
                            Spacer()
                            Text(res.pin)
                                .font(.headline.monospaced())
                                .textSelection(.enabled)
                        }
                        Button {
                            UIPasteboard.general.string = "轉移碼：\(res.transferCode)\n認證碼：\(res.pin)"
                            store.showToast("已複製到剪貼簿")
                        } label: {
                            Label("複製轉移碼與認證碼", systemImage: "doc.on.doc")
                        }
                    }
                }

                if let errorText {
                    Section {
                        Text(errorText)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                if !store.catalog.transferHelpUseSteps.isEmpty {
                    Section("如何回遊戲領回存檔？") {
                        ForEach(Array(store.catalog.transferHelpUseSteps.enumerated()), id: \.offset) { idx, step in
                            Text("\(idx + 1). \(step)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("上傳轉移碼")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(store.isBusy ? "上傳中…" : "開始上傳") {
                        Task {
                            errorText = nil
                            do {
                                let res = try await store.uploadTransfer(
                                    replaceAccount: replaceAccount,
                                    uploadManagedItems: uploadManagedItems
                                )
                                resultCodes = res
                                store.showToast("上傳成功！")
                            } catch {
                                errorText = error.localizedDescription
                            }
                        }
                    }
                    .disabled(store.isBusy)
                }
            }
        }
    }
}

struct NewSaveSheet: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    @State private var region: SaveRegion = .tw
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("選擇地區") {
                    Picker("存檔地區", selection: $region) {
                        ForEach(SaveRegion.allCases) { r in
                            Text(r.displayName).tag(r)
                        }
                    }
                    .pickerStyle(.inline)
                }

                Section("名稱（選填）") {
                    TextField("留空將自動命名", text: $name)
                }
            }
            .navigationTitle("建立新存檔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("建立") {
                        do {
                            try store.createNewSave(region: region, name: name)
                            store.showToast("已建立新存檔")
                            dismiss()
                        } catch {
                            store.showToast(error.localizedDescription, isError: true)
                        }
                    }
                }
            }
        }
    }
}
