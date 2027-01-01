import SwiftUI
import UIKit

struct HomeView: View {
    @EnvironmentObject private var store: SessionStore
    @Binding var showReceiveSheet: Bool
    @Binding var showNewSaveSheet: Bool
    @Binding var showFileImporter: Bool

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("iOS 原生版")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())

                    Text("在 iPhone 上編輯存檔")
                        .font(.title2.bold())

                    Text("開啟《貓咪大戰爭》存檔，透過轉移碼收發或從「檔案」App 匯入 SAVE_DATA，在本機離線檢視與編輯。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 10) {
                        Button {
                            showReceiveSheet = true
                        } label: {
                            Label("使用轉移碼接收存檔", systemImage: "arrow.down.doc.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            showFileImporter = true
                        } label: {
                            Label("從「檔案」App 開啟存檔", systemImage: "folder.fill")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            showNewSaveSheet = true
                        } label: {
                            Label("建立新存檔", systemImage: "plus.circle")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.top, 4)
                }
                .padding(18)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))

                if !store.sessions.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("最近的工作階段")
                            .font(.headline)

                        ForEach(store.sessions) { session in
                            Button {
                                do {
                                    try store.openSession(session.id)
                                } catch {
                                    store.showToast(error.localizedDescription, isError: true)
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(session.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text("\(session.region.shortName) · v\(session.gameVersion) · \(session.updatedAt)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }

                Text("提醒：修改存檔前請務必保留一份原始備份。過高數值（如貓罐頭超過 45,000、稀有券超過 299）可能觸發官方異常偵測。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(16)
        }
        .background(Color(.systemGroupedBackground))
    }
}
