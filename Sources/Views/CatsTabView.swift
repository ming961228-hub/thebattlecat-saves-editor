import SwiftUI

struct CatsTabView: View {
    @EnvironmentObject private var store: SessionStore

    @State private var searchText = ""
    @State private var ownedOnly = false
    @State private var editingCat: CatSummary?

    @State private var showBatchBaseAlert = false
    @State private var showBatchPlusAlert = false
    @State private var batchInput = "50"

    var body: some View {
        let cats = store.filteredCats(query: searchText, ownedOnly: ownedOnly)

        List {
            Section("批次角色操作") {
                Button("解鎖全部貓咪") {
                    store.commitEdit(label: "解鎖全部貓咪") { $0.unlockAllCats() }
                    store.showToast("已解鎖全部貓咪")
                }
                Button("解鎖全部三階形態") {
                    store.commitEdit(label: "解鎖全部三階形態") { $0.unlockAllOwnedCatsTrueForm() }
                    store.showToast("已解鎖全部三階形態")
                }
                Button("解鎖全部四階形態") {
                    store.commitEdit(label: "解鎖全部四階形態") { $0.unlockAllOwnedCatsFourthForm() }
                    store.showToast("已解鎖全部四階形態")
                }
                Button("設定全部已擁有貓咪基礎等級") {
                    batchInput = "50"
                    showBatchBaseAlert = true
                }
                Button("設定全部已擁有貓咪加值等級") {
                    batchInput = "10"
                    showBatchPlusAlert = true
                }
            }

            Section {
                Toggle("僅顯示已擁有貓咪", isOn: $ownedOnly)
            }

            Section("貓咪清單（共 \(cats.count) 隻）") {
                ForEach(cats.prefix(150)) { cat in
                    Button {
                        editingCat = cat
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(cat.name) (#\(cat.id))")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                if cat.unlocked {
                                    Text("已擁有 · Lv.\(cat.baseLevel) + \(cat.plusLevel) · \(formName(cat.currentForm))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("未擁有")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "slider.horizontal.3")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
                if cats.count > 150 {
                    Text("目前顯示前 150 筆結果，請使用上方搜尋欄精準搜尋 ID 或名稱。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .searchable(text: $searchText, prompt: "搜尋貓咪 ID 或名稱")
        .sheet(item: $editingCat) { cat in
            CatDetailSheet(cat: cat)
                .environmentObject(store)
        }
        .alert("設定全部基礎等級（1–60）", isPresented: $showBatchBaseAlert) {
            TextField("基礎等級", text: $batchInput)
                .keyboardType(.numberPad)
            Button("取消", role: .cancel) {}
            Button("套用") {
                let lv = max(1, min(60, Int(batchInput) ?? 50))
                store.commitEdit(label: "設定全部基礎等級為 \(lv)") { $0.setAllOwnedCatsBaseLevel(lv) }
                store.showToast("已設定全部基礎等級為 \(lv)")
            }
        }
        .alert("設定全部加值等級（0–90）", isPresented: $showBatchPlusAlert) {
            TextField("加值等級", text: $batchInput)
                .keyboardType(.numberPad)
            Button("取消", role: .cancel) {}
            Button("套用") {
                let lv = max(0, min(90, Int(batchInput) ?? 0))
                store.commitEdit(label: "設定全部加值等級為 +\(lv)") { $0.setAllOwnedCatsPlusLevel(lv) }
                store.showToast("已設定全部加值等級為 +\(lv)")
            }
        }
    }

    private func formName(_ f: Int) -> String {
        switch f {
        case 0: return "一階"
        case 1: return "二階"
        case 2: return "三階"
        case 3: return "四階"
        default: return "\(f)階"
        }
    }
}

private struct CatDetailSheet: View {
    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss

    let cat: CatSummary

    @State private var unlocked: Bool
    @State private var baseLevel: String
    @State private var plusLevel: String
    @State private var form: Int

    init(cat: CatSummary) {
        self.cat = cat
        _unlocked = State(initialValue: cat.unlocked)
        _baseLevel = State(initialValue: "\(cat.baseLevel)")
        _plusLevel = State(initialValue: "\(cat.plusLevel)")
        _form = State(initialValue: cat.currentForm)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("基本狀態") {
                    Toggle("已解鎖（擁有此貓咪）", isOn: $unlocked)
                    NumberFieldRow(title: "基礎等級（1–60）", text: $baseLevel)
                    NumberFieldRow(title: "加值等級（0–90）", text: $plusLevel)
                    Picker("目前形態", selection: $form) {
                        Text("一階（0）").tag(0)
                        Text("二階（1）").tag(1)
                        Text("三階（2）").tag(2)
                        Text("四階（3）").tag(3)
                    }
                }

                Section {
                    Button(role: .destructive) {
                        store.commitEdit(label: "重置貓咪 ID \(cat.id)") { $0.resetCat(id: cat.id) }
                        store.showToast("已重置貓咪資料")
                        dismiss()
                    } label: {
                        Text("移除並完全重置這隻貓")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("\(cat.name) · ID \(cat.id)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("套用") {
                        let base = max(1, min(60, Int(baseLevel) ?? 1))
                        let plus = max(0, min(90, Int(plusLevel) ?? 0))
                        store.commitEdit(label: "編輯貓咪 ID \(cat.id)") { save in
                            save.setCat(id: cat.id, unlocked: unlocked, baseLevel: base, plusLevel: plus, form: form)
                        }
                        store.showToast("貓咪資料已更新")
                        dismiss()
                    }
                }
            }
        }
    }
}
