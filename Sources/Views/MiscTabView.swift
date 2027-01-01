import SwiftUI

struct MiscTabView: View {
    @EnvironmentObject private var store: SessionStore

    @State private var skillBase: [Int: String] = [:]
    @State private var skillPlus: [Int: String] = [:]
    @State private var engineers = ""
    @State private var gamatotoXp = ""
    @State private var shrineXp = ""
    @State private var rareSeed = ""
    @State private var normalSeed = ""
    @State private var eventSeed = ""

    var body: some View {
        Form {
            Section {
                let names = store.catalog.specialSkillNames
                ForEach(Array(BattleCatsSave.validSpecialSkillIndices.enumerated()), id: \.offset) { dispIdx, rawIdx in
                    let label = dispIdx < names.count ? names[dispIdx] : "技能 \(dispIdx)"
                    HStack {
                        Text(label)
                            .font(.subheadline)
                        Spacer()
                        TextField("20", text: Binding(
                            get: { skillBase[rawIdx] ?? "1" },
                            set: { skillBase[rawIdx] = $0 }
                        ))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .frame(width: 52)
                        .textFieldStyle(.roundedBorder)

                        Text("+")
                            .foregroundStyle(.secondary)

                        TextField("10", text: Binding(
                            get: { skillPlus[rawIdx] ?? "0" },
                            set: { skillPlus[rawIdx] = $0 }
                        ))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .frame(width: 52)
                        .textFieldStyle(.roundedBorder)
                    }
                }

                HStack {
                    Button("一鍵設為 20+10") {
                        for rawIdx in BattleCatsSave.validSpecialSkillIndices {
                            skillBase[rawIdx] = "20"
                            skillPlus[rawIdx] = "10"
                        }
                    }
                    .buttonStyle(.bordered)

                    Spacer()

                    Button("套用基礎升級") {
                        store.commitEdit(label: "編輯基礎升級") { save in
                            for rawIdx in BattleCatsSave.validSpecialSkillIndices {
                                let b = max(1, min(30, Int(skillBase[rawIdx] ?? "20") ?? 20))
                                let p = max(0, min(10, Int(skillPlus[rawIdx] ?? "0") ?? 0))
                                save.setSpecialSkill(at: rawIdx, base: b, plus: p)
                            }
                        }
                        syncFromSave()
                        store.showToast("基礎升級已套用")
                    }
                    .buttonStyle(.borderedProminent)
                }
            } header: {
                Text("基礎升級（10 項）")
            }

            Section("貓咪城開發隊、加碼多多與神社") {
                HStack {
                    Text("工程師數量（0–5）")
                    Spacer()
                    TextField("5", text: $engineers)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                    Button("套用") {
                        let v = max(0, min(5, Int(engineers) ?? 5))
                        store.commitEdit(label: "設定工程師：\(v)") { $0.engineers = v }
                        syncFromSave()
                        store.showToast("工程師數量已更新")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                Button("全部貓咪砲升至最高級") {
                    store.commitEdit(label: "全部貓咪砲升至最高級") { $0.maxAllCannons() }
                    store.showToast("全部貓咪砲已升至最高級")
                }

                HStack {
                    Text("加碼多多經驗")
                    Spacer()
                    TextField("0", text: $gamatotoXp)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 110)
                    Button("套用") {
                        let v = max(0, Int(gamatotoXp) ?? 0)
                        store.commitEdit(label: "編輯加碼多多經驗") { $0.gamatotoXp = v }
                        syncFromSave()
                        store.showToast("加碼多多經驗已更新")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                HStack {
                    Text("貓咪神社經驗")
                    Spacer()
                    TextField("0", text: $shrineXp)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 110)
                    Button("套用") {
                        let v = UInt64(max(0, Int(shrineXp) ?? 0))
                        store.commitEdit(label: "編輯貓咪神社經驗") { $0.shrineXp = v }
                        syncFromSave()
                        store.showToast("貓咪神社經驗已更新")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            Section("轉蛋種子") {
                NumberFieldRow(title: "稀有種子", text: $rareSeed)
                NumberFieldRow(title: "普通種子", text: $normalSeed)
                NumberFieldRow(title: "活動種子", text: $eventSeed)
                Button("儲存轉蛋種子") {
                    store.commitEdit(label: "修改轉蛋種子") { save in
                        if let v = UInt32(rareSeed) { save.rareSeed = v }
                        if let v = UInt32(normalSeed) { save.normalSeed = v }
                        if let v = UInt32(eventSeed) { save.eventSeed = v }
                    }
                    syncFromSave()
                    store.showToast("轉蛋種子已更新")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .onAppear(perform: syncFromSave)
        .onChange(of: store.activeSession?.cursor) { _ in syncFromSave() }
    }

    private func syncFromSave() {
        guard let save = store.activeSave else { return }
        for rawIdx in BattleCatsSave.validSpecialSkillIndices {
            let (b, p) = save.specialSkillLevel(at: rawIdx)
            skillBase[rawIdx] = "\(b)"
            skillPlus[rawIdx] = "\(p)"
        }
        engineers = "\(save.engineers)"
        gamatotoXp = "\(save.gamatotoXp)"
        shrineXp = "\(save.shrineXp)"
        rareSeed = "\(save.rareSeed)"
        normalSeed = "\(save.normalSeed)"
        eventSeed = "\(save.eventSeed)"
    }
}
