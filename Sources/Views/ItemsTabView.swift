import SwiftUI

struct ItemsTabView: View {
    @EnvironmentObject private var store: SessionStore
    @State private var selectedGroup: ItemGroupKind = .battleItems
    @State private var values: [String] = []
    @State private var batchValue = ""

    var body: some View {
        VStack(spacing: 0) {
            Picker("道具分類", selection: $selectedGroup) {
                ForEach(ItemGroupKind.allCases) { group in
                    Text(group.title).tag(group)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Form {
                Section("一鍵全部設定") {
                    HStack {
                        TextField("數量（例如 999）", text: $batchValue)
                            .keyboardType(.numberPad)
                        Button("一鍵全設") {
                            guard let v = Int(batchValue) else {
                                store.showToast("請輸入有效數字", isError: true)
                                return
                            }
                            let clamped = max(0, min(9999, v))
                            values = Array(repeating: "\(clamped)", count: values.count)
                            applyValues()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }

                Section(selectedGroup.title) {
                    let names = currentNames()
                    ForEach(values.indices, id: \.self) { idx in
                        HStack {
                            Text(idx < names.count ? names[idx] : "項目 \(idx)")
                                .font(.subheadline)
                            Spacer()
                            TextField("0", text: Binding(
                                get: { idx < values.count ? values[idx] : "0" },
                                set: { if idx < values.count { values[idx] = $0 } }
                            ))
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 110)
                        }
                    }
                }

                Section {
                    Button {
                        applyValues()
                    } label: {
                        Text("套用\(selectedGroup.title)數量")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .onAppear(perform: syncFromSave)
        .onChange(of: selectedGroup) { _ in
            batchValue = ""
            syncFromSave()
        }
        .onChange(of: store.activeSession?.cursor) { _ in syncFromSave() }
    }

    private func currentNames() -> [String] {
        switch selectedGroup {
        case .battleItems: return store.catalog.battleItemNames
        case .catseyes: return store.catalog.catseyeNames
        case .catfruit: return store.catalog.catfruitNames
        case .catamins: return store.catalog.cataminNames
        case .baseMaterials: return store.catalog.baseMaterialNames
        }
    }

    private func syncFromSave() {
        guard let save = store.activeSave else { return }
        let raw: [Int]
        switch selectedGroup {
        case .battleItems: raw = save.battleItems
        case .catseyes: raw = save.catseyes
        case .catfruit: raw = save.catfruit
        case .catamins: raw = save.catamins
        case .baseMaterials: raw = save.baseMaterials
        }
        values = raw.map { "\($0)" }
    }

    private func applyValues() {
        let parsed = values.map { max(0, min(9999, Int($0) ?? 0)) }
        store.commitEdit(label: "編輯\(selectedGroup.title)") { save in
            switch selectedGroup {
            case .battleItems: save.battleItems = parsed
            case .catseyes: save.catseyes = parsed
            case .catfruit: save.catfruit = parsed
            case .catamins: save.catamins = parsed
            case .baseMaterials: save.baseMaterials = parsed
            }
        }
        syncFromSave()
        store.showToast("\(selectedGroup.title)數量已套用")
    }
}
