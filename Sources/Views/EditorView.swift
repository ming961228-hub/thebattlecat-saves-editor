import SwiftUI
import UIKit

enum EditorTab: String, CaseIterable, Identifiable {
    case resources = "基礎資源"
    case items = "道具素材"
    case cats = "角色貓咪"
    case story = "關卡寶物"
    case misc = "開發隊／其他"
    case account = "帳號與紀錄"

    var id: String { rawValue }
}

struct EditorView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var selectedTab: EditorTab = .resources
    @State private var showUploadSheet = false
    @State private var showExporter = false
    @State private var exportDocument = SaveBinaryDocument()

    var body: some View {
        VStack(spacing: 0) {
            if let session = store.activeSession, let save = store.activeSave {
                // Active Session Banner + Stats
                VStack(spacing: 10) {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(session.name)
                                    .font(.headline)
                                    .lineLimit(1)
                                Text(session.region.shortName)
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor, in: Capsule())
                                    .foregroundStyle(.white)
                                Text("v\(session.gameVersion)")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color(.tertiarySystemFill), in: Capsule())
                            }
                            Text("修改於 \(session.updatedAt) · SHA-256 \(session.sha256)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Menu {
                            Button {
                                showUploadSheet = true
                            } label: {
                                Label("上傳並產生轉移碼", systemImage: "arrow.up.doc")
                            }
                            Button {
                                exportDocument = SaveBinaryDocument(data: save.serializedData())
                                showExporter = true
                            } label: {
                                Label("匯出 SAVE_DATA", systemImage: "square.and.arrow.up")
                            }
                        } label: {
                            Label("輸出", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }

                    // 4 Quick Stats
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        StatTile(title: "等級排行", value: "\(save.calculateUserRank())")
                        StatTile(title: "貓罐頭", value: "\(save.catfood)")
                        StatTile(title: "XP", value: compactXP(save.xp))
                        StatTile(title: "已擁有貓咪", value: "\(save.unlockedCatsCount)/\(save.catCount)")
                    }

                    // Horizontal Tab Selector
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(EditorTab.allCases) { tab in
                                Button {
                                    selectedTab = tab
                                } label: {
                                    Text(tab.rawValue)
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(
                                            selectedTab == tab ? Color.accentColor : Color(.tertiarySystemGroupedBackground),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(selectedTab == tab ? Color.white : Color.primary)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemGroupedBackground))

                Divider()

                // Tab Content
                Group {
                    switch selectedTab {
                    case .resources:
                        ResourcesTabView()
                    case .items:
                        ItemsTabView()
                    case .cats:
                        CatsTabView()
                    case .story:
                        StoryTabView()
                    case .misc:
                        MiscTabView()
                    case .account:
                        AccountTabView()
                    }
                }
                .environmentObject(store)
            }
        }
        .background(Color(.systemGroupedBackground))
        .sheet(isPresented: $showUploadSheet) {
            TransferUploadSheet()
                .environmentObject(store)
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .data,
            defaultFilename: "SAVE_DATA"
        ) { result in
            switch result {
            case .success:
                store.showToast("已匯出 SAVE_DATA")
            case .failure(let err):
                store.showToast("匯出失敗：\(err.localizedDescription)", isError: true)
            }
        }
    }

    private func compactXP(_ xp: Int) -> String {
        if xp >= 1_000_000 {
            return String(format: "%.1fM", Double(xp) / 1_000_000.0)
        }
        if xp >= 10_000 {
            return String(format: "%.1fK", Double(xp) / 1_000.0)
        }
        return "\(xp)"
    }
}

private struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
    }
}
