import SwiftUI

struct StoryTabView: View {
    @EnvironmentObject private var store: SessionStore

    var body: some View {
        List {
            if let save = store.activeSave {
                Section("快速通關與全金寶物") {
                    Button("完成新手教學") {
                        store.commitEdit(label: "完成新手教學") { $0.clearTutorial() }
                        store.showToast("已完成新手教學")
                    }
                    Button("一鍵通關全部主線（9 章）") {
                        store.commitEdit(label: "一鍵通關全部主線") { $0.clearAllStory() }
                        store.showToast("已通關全部主線")
                    }
                    Button("全部主線獲得全金寶物") {
                        store.commitEdit(label: "獲得全部主線金寶物") { $0.maxAllStoryTreasures() }
                        store.showToast("已設為全部金寶物")
                    }
                    Button("通關魔界篇全部關卡（目前 \(save.akuClearedCount) / 49）") {
                        store.commitEdit(label: "通關魔界篇全部關卡") { $0.clearAku() }
                        store.showToast("已通關魔界篇")
                    }
                }

                Section("主線章節（世界篇／未來篇／宇宙篇）") {
                    let chapters = save.storySummaries(names: store.catalog.storyChapterNames)
                    ForEach(chapters) { ch in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(ch.name)
                                    .font(.headline)
                                Spacer()
                                Text("進度 \(ch.progress)/48 · 金寶物 \(ch.goldTreasures)/48")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            HStack(spacing: 10) {
                                Button("通關本章") {
                                    store.commitEdit(label: "通關 \(ch.name)") { $0.clearStoryChapter(ch.index) }
                                    store.showToast("已通關 \(ch.name)")
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("全金寶物") {
                                    store.commitEdit(label: "全金寶物：\(ch.name)") { $0.maxTreasuresChapter(ch.index) }
                                    store.showToast("\(ch.name) 已設為全金寶物")
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
    }
}
