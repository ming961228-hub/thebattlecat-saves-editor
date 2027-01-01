import SwiftUI

struct SessionDrawerSheet: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    let onNewSaveTapped: () -> Void

    @State private var renamingSession: SessionMeta?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        onNewSaveTapped()
                    } label: {
                        Label("開啟／建立新存檔", systemImage: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                    }
                }

                Section("已儲存的工作階段") {
                    if store.sessions.isEmpty {
                        Text("目前沒有已儲存的工作階段。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.sessions) { session in
                            HStack {
                                Button {
                                    do {
                                        try store.openSession(session.id)
                                        dismiss()
                                    } catch {
                                        store.showToast(error.localizedDescription, isError: true)
                                    }
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(session.name)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(.primary)
                                            if store.activeSession?.id == session.id {
                                                Text("目前")
                                                    .font(.caption2.bold())
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Color.accentColor, in: Capsule())
                                                    .foregroundStyle(.white)
                                            }
                                        }
                                        Text("\(session.region.shortName) · v\(session.gameVersion) · \(session.updatedAt)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer()

                                Button {
                                    renamingSession = session
                                    renameText = session.name
                                } label: {
                                    Image(systemName: "pencil")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.borderless)
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    store.deleteSession(session.id)
                                    store.showToast("已刪除工作階段")
                                } label: {
                                    Label("刪除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("工作階段")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("關閉") { dismiss() }
                }
            }
            .alert("重新命名工作階段", isPresented: Binding(
                get: { renamingSession != nil },
                set: { if !$0 { renamingSession = nil } }
            )) {
                TextField("工作階段名稱", text: $renameText)
                Button("取消", role: .cancel) { renamingSession = nil }
                Button("儲存") {
                    if let target = renamingSession {
                        store.renameSession(target.id, to: renameText)
                        store.showToast("已重新命名")
                    }
                    renamingSession = nil
                }
            }
        }
    }
}
