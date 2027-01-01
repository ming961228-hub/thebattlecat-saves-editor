import SwiftUI

struct ResourcesTabView: View {
    @EnvironmentObject private var store: SessionStore

    @State private var catfood = ""
    @State private var xp = ""
    @State private var normalTickets = ""
    @State private var rareTickets = ""
    @State private var platinumTickets = ""
    @State private var legendTickets = ""
    @State private var platinumShards = ""
    @State private var np = ""
    @State private var leadership = ""

    var body: some View {
        Form {
            Section("基礎貨幣") {
                NumberFieldRow(title: "貓罐頭（建議 ≤ 45000）", text: $catfood)
                NumberFieldRow(title: "XP 經驗值（上限 99,999,999）", text: $xp)
            }

            Section("轉蛋票券") {
                NumberFieldRow(title: "普通券", text: $normalTickets)
                NumberFieldRow(title: "稀有券（建議 ≤ 299）", text: $rareTickets)
                NumberFieldRow(title: "白金券（建議 ≤ 9）", text: $platinumTickets)
                NumberFieldRow(title: "傳說券（建議 ≤ 4）", text: $legendTickets)
            }

            Section("進階道具") {
                NumberFieldRow(title: "白金碎片", text: $platinumShards)
                NumberFieldRow(title: "NP", text: $np)
                NumberFieldRow(title: "統率力", text: $leadership)
                Button("重置黃金貓型電腦次數") {
                    store.commitEdit(label: "重置黃金貓型電腦") { $0.goldenCpuCount = 0 }
                    store.showToast("已重置黃金貓型電腦次數")
                }
            }

            Section {
                Button {
                    saveAll()
                } label: {
                    Text("套用全部資源修改")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .onAppear(perform: syncFromSave)
        .onChange(of: store.activeSession?.cursor) { _ in syncFromSave() }
    }

    private func syncFromSave() {
        guard let save = store.activeSave else { return }
        catfood = "\(save.catfood)"
        xp = "\(save.xp)"
        normalTickets = "\(save.normalTickets)"
        rareTickets = "\(save.rareTickets)"
        platinumTickets = "\(save.platinumTickets)"
        legendTickets = "\(save.legendTickets)"
        platinumShards = "\(save.platinumShards)"
        np = "\(save.np)"
        leadership = "\(save.leadership)"
    }

    private func saveAll() {
        store.commitEdit(label: "修改基礎資源") { save in
            if let v = Int(catfood) { save.catfood = min(999_999, max(0, v)) }
            if let v = Int(xp) { save.xp = min(99_999_999, max(0, v)) }
            if let v = Int(normalTickets) { save.normalTickets = min(9999, max(0, v)) }
            if let v = Int(rareTickets) { save.rareTickets = min(9999, max(0, v)) }
            if let v = Int(platinumTickets) { save.platinumTickets = min(99, max(0, v)) }
            if let v = Int(legendTickets) { save.legendTickets = min(99, max(0, v)) }
            if let v = Int(platinumShards) { save.platinumShards = min(999, max(0, v)) }
            if let v = Int(np) { save.np = min(99_999, max(0, v)) }
            if let v = Int(leadership) { save.leadership = min(9999, max(0, v)) }
        }
        syncFromSave()
        store.showToast("基礎資源修改已套用")
    }
}

struct NumberFieldRow: View {
    let title: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)
            Spacer()
            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 130)
        }
    }
}
