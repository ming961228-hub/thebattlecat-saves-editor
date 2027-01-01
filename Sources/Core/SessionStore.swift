import CryptoKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct SaveBinaryDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
final class SessionStore: ObservableObject {
    @Published var sessions: [SessionMeta] = []
    @Published var activeSession: SessionMeta?
    @Published var activeSave: BattleCatsSave?
    @Published var managedDeltas: [ManagedItemDelta] = []
    @Published var toastMessage: String?
    @Published var toastIsError: Bool = false
    @Published var isBusy: Bool = false

    let catalog: GameCatalog
    let serverClient = PonosServerClient()

    private let maxHistory = 50
    private let sessionsRoot: URL
    private let indexURL: URL
    private var toastTask: Task<Void, Never>?

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df
    }()

    init() {
        self.catalog = GameCatalog.loadFromBundle()
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.sessionsRoot = docs.appendingPathComponent("Sessions", isDirectory: true)
        self.indexURL = sessionsRoot.appendingPathComponent("index.json")
        try? FileManager.default.createDirectory(at: sessionsRoot, withIntermediateDirectories: true)
        loadSessionsIndex()
    }

    func showToast(_ message: String, isError: Bool = false) {
        toastMessage = message
        toastIsError = isError
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }

    // MARK: - Persistence

    private func loadSessionsIndex() {
        guard let data = try? Data(contentsOf: indexURL),
              let map = try? JSONDecoder().decode([String: SessionMeta].self, from: data) else {
            sessions = []
            return
        }
        sessions = map.values.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func saveSessionsIndex(_ map: [String: SessionMeta]) {
        if let encoded = try? JSONEncoder().encode(map) {
            try? encoded.write(to: indexURL, options: .atomic)
        }
        sessions = map.values.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func indexMap() -> [String: SessionMeta] {
        guard let data = try? Data(contentsOf: indexURL),
              let map = try? JSONDecoder().decode([String: SessionMeta].self, from: data) else {
            return [:]
        }
        return map
    }

    private func sessionDir(_ id: String) -> URL {
        sessionsRoot.appendingPathComponent(id, isDirectory: true)
    }

    private func historyDir(_ id: String) -> URL {
        sessionDir(id).appendingPathComponent("history", isDirectory: true)
    }

    private func cachedPassword(for id: String) -> String? {
        let url = sessionDir(id).appendingPathComponent("password.txt")
        return try? String(contentsOf: url, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func saveCachedPassword(_ password: String?, for id: String) {
        let url = sessionDir(id).appendingPathComponent("password.txt")
        if let password, !password.isEmpty {
            try? Data(password.utf8).write(to: url, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func shortSha256(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Session Lifecycle

    func createNewSave(region: SaveRegion, name: String?) throws {
        guard let url = Bundle.main.url(forResource: region.rawValue, withExtension: "save", subdirectory: "new_saves")
                ?? Bundle.main.url(forResource: region.rawValue, withExtension: "save") else {
            throw SaveParseError.invalidSize
        }
        let raw = try Data(contentsOf: url)
        let finalName = (name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? "新存檔（\(region.shortName)）"
        try createSession(name: finalName, rawData: raw, regionHint: region, password: nil)
    }

    func importSave(data: Data, name: String, regionHint: SaveRegion?) throws {
        try createSession(name: name, rawData: data, regionHint: regionHint, password: nil)
    }

    func receiveTransfer(transferCode: String, pin: String, region: SaveRegion, gameVersion: String) async throws {
        isBusy = true
        defer { isBusy = false }
        let res = try await serverClient.receiveTransfer(
            transferCode: transferCode.trimmingCharacters(in: .whitespacesAndNewlines),
            pin: pin.trimmingCharacters(in: .whitespacesAndNewlines),
            region: region,
            gameVersionString: gameVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        try createSession(
            name: "轉移存檔（\(region.shortName)）",
            rawData: res.data,
            regionHint: region,
            password: res.password,
            refreshToken: res.refreshToken
        )
    }

    private func createSession(
        name: String,
        rawData: Data,
        regionHint: SaveRegion?,
        password: String?,
        refreshToken: String? = nil
    ) throws {
        let save = try BattleCatsSave(data: rawData, region: regionHint)
        if let refreshToken, !refreshToken.isEmpty {
            save.passwordRefreshToken = refreshToken
        }
        let verified = save.serializedData()
        let sid = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12)).lowercased()
        let sdir = sessionDir(sid)
        let hdir = historyDir(sid)
        try FileManager.default.createDirectory(at: hdir, withIntermediateDirectories: true)
        try verified.write(to: sdir.appendingPathComponent("current.save"), options: .atomic)
        try verified.write(to: hdir.appendingPathComponent("0.save"), options: .atomic)
        saveCachedPassword(password, for: sid)

        let now = Self.dateFormatter.string(from: Date())
        let meta = SessionMeta(
            id: sid,
            name: name,
            region: save.region,
            gameVersion: save.gameVersionString,
            updatedAt: now,
            size: verified.count,
            sha256: shortSha256(verified),
            history: [HistoryEntry(step: 0, label: "初始匯入狀態", at: now)],
            cursor: 0
        )
        var map = indexMap()
        map[sid] = meta
        saveSessionsIndex(map)

        activeSession = meta
        activeSave = save
        managedDeltas = []
    }

    func openSession(_ id: String) throws {
        let map = indexMap()
        guard let meta = map[id] else { throw SaveParseError.invalidSize }
        let raw = try Data(contentsOf: sessionDir(id).appendingPathComponent("current.save"))
        let save = try BattleCatsSave(data: raw, region: meta.region)
        activeSession = meta
        activeSave = save
        managedDeltas = []
    }

    func renameSession(_ id: String, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var map = indexMap()
        guard var meta = map[id] else { return }
        meta.name = trimmed
        map[id] = meta
        saveSessionsIndex(map)
        if activeSession?.id == id {
            activeSession = meta
        }
    }

    func deleteSession(_ id: String) {
        var map = indexMap()
        map.removeValue(forKey: id)
        saveSessionsIndex(map)
        try? FileManager.default.removeItem(at: sessionDir(id))
        if activeSession?.id == id {
            activeSession = nil
            activeSave = nil
            managedDeltas = []
        }
    }

    // MARK: - Edit & Undo/Redo

    var canUndo: Bool {
        guard let s = activeSession else { return false }
        return (s.history.firstIndex(where: { $0.step == s.cursor }) ?? 0) > 0
    }

    var canRedo: Bool {
        guard let s = activeSession else { return false }
        guard let pos = s.history.firstIndex(where: { $0.step == s.cursor }) else { return false }
        return pos < s.history.count - 1
    }

    func commitEdit(label: String, _ mutate: (BattleCatsSave) -> Void) {
        guard let save = activeSave, var meta = activeSession else { return }
        let oldCatfood = save.catfood
        let oldRare = save.rareTickets
        let oldPlat = save.platinumTickets
        let oldLegend = save.legendTickets

        mutate(save)

        recordDelta(type: "catfood", old: oldCatfood, new: save.catfood)
        recordDelta(type: "rare_ticket", old: oldRare, new: save.rareTickets)
        recordDelta(type: "platinum_ticket", old: oldPlat, new: save.platinumTickets)
        recordDelta(type: "legend_ticket", old: oldLegend, new: save.legendTickets)

        let raw = save.serializedData()
        let sdir = sessionDir(meta.id)
        let hdir = historyDir(meta.id)
        try? FileManager.default.createDirectory(at: hdir, withIntermediateDirectories: true)
        try? raw.write(to: sdir.appendingPathComponent("current.save"), options: .atomic)

        var history = meta.history.filter { $0.step <= meta.cursor }
        let nextStep = meta.cursor + 1
        try? raw.write(to: hdir.appendingPathComponent("\(nextStep).save"), options: .atomic)
        let now = Self.dateFormatter.string(from: Date())
        history.append(HistoryEntry(step: nextStep, label: label, at: now))

        if history.count > maxHistory + 1 {
            let dropped = history[1..<(history.count - maxHistory)]
            for h in dropped {
                try? FileManager.default.removeItem(at: hdir.appendingPathComponent("\(h.step).save"))
            }
            history = [history[0]] + Array(history.suffix(maxHistory))
        }

        meta.history = history
        meta.cursor = nextStep
        meta.updatedAt = now
        meta.size = raw.count
        meta.sha256 = shortSha256(raw)
        meta.gameVersion = save.gameVersionString

        var map = indexMap()
        map[meta.id] = meta
        saveSessionsIndex(map)
        activeSession = meta
        objectWillChange.send()
    }

    private func recordDelta(type: String, old: Int, new: Int) {
        let diff = new - old
        guard diff != 0 else { return }
        managedDeltas.append(ManagedItemDelta(
            amount: abs(diff),
            type: type,
            detailType: diff > 0 ? "get" : "use"
        ))
    }

    func undo() {
        guard var meta = activeSession,
              let pos = meta.history.firstIndex(where: { $0.step == meta.cursor }),
              pos > 0 else { return }
        let target = meta.history[pos - 1].step
        restoreSnapshot(step: target, meta: &meta)
        showToast("已復原上一步")
    }

    func redo() {
        guard var meta = activeSession,
              let pos = meta.history.firstIndex(where: { $0.step == meta.cursor }),
              pos < meta.history.count - 1 else { return }
        let target = meta.history[pos + 1].step
        restoreSnapshot(step: target, meta: &meta)
        showToast("已重做修改")
    }

    private func restoreSnapshot(step: Int, meta: inout SessionMeta) {
        let hfile = historyDir(meta.id).appendingPathComponent("\(step).save")
        guard let raw = try? Data(contentsOf: hfile),
              let save = try? BattleCatsSave(data: raw, region: meta.region) else {
            showToast("無法還原歷史快照", isError: true)
            return
        }
        try? raw.write(to: sessionDir(meta.id).appendingPathComponent("current.save"), options: .atomic)
        meta.cursor = step
        meta.size = raw.count
        meta.sha256 = shortSha256(raw)
        meta.updatedAt = Self.dateFormatter.string(from: Date())

        var map = indexMap()
        map[meta.id] = meta
        saveSessionsIndex(map)
        activeSession = meta
        activeSave = save
    }

    // MARK: - Server Actions

    func uploadTransfer(replaceAccount: Bool, uploadManagedItems: Bool) async throws -> (transferCode: String, pin: String) {
        guard let save = activeSave, let meta = activeSession else {
            throw SaveParseError.invalidSize
        }
        isBusy = true
        defer { isBusy = false }
        let res = try await serverClient.uploadAndGenerateCodes(
            save: save,
            cachedPassword: cachedPassword(for: meta.id),
            replaceAccount: replaceAccount,
            uploadManagedItems: uploadManagedItems,
            managedDeltas: managedDeltas
        )
        saveCachedPassword(res.password, for: meta.id)
        managedDeltas = []
        commitEdit(label: "上傳並產生轉移碼") { _ in }
        return (res.transferCode, res.pin)
    }

    func replaceAccount() async throws {
        guard let save = activeSave, let meta = activeSession else { return }
        isBusy = true
        defer { isBusy = false }
        let newPw = try await serverClient.createReplacementAccount(save: save)
        saveCachedPassword(newPw, for: meta.id)
        managedDeltas = []
        commitEdit(label: "建立替代帳號") { _ in }
        showToast("已建立替代帳號並永久儲存")
    }

    func uploadManagedItems() async throws {
        guard let save = activeSave, let meta = activeSession else { return }
        isBusy = true
        defer { isBusy = false }
        let pw = try await serverClient.ensurePassword(save: save, cachedPassword: cachedPassword(for: meta.id))
        saveCachedPassword(pw, for: meta.id)
        try await serverClient.uploadManagedItems(save: save, password: pw)
        managedDeltas = []
        commitEdit(label: "上傳託管道具") { _ in }
        showToast("託管道具已上傳")
    }

    // MARK: - Cats Query

    func filteredCats(query: String, ownedOnly: Bool) -> [CatSummary] {
        guard let save = activeSave else { return [] }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var out: [CatSummary] = []
        for id in 0..<save.catCount {
            let unlocked = save.isCatUnlocked(id)
            if ownedOnly && !unlocked { continue }
            let rawTW = id < catalog.catNamesTW.count ? catalog.catNamesTW[id] : ""
            let name = rawTW.trimmingCharacters(in: CharacterSet(charactersIn: " /"))
            let displayName = name.isEmpty ? "貓咪 \(id)" : name
            let en = id < catalog.catNamesEN.count ? catalog.catNamesEN[id] : ""
            if !q.isEmpty {
                let match = String(id).contains(q) || displayName.lowercased().contains(q) || en.lowercased().contains(q)
                if !match { continue }
            }
            out.append(CatSummary(
                id: id,
                name: displayName,
                englishName: en,
                unlocked: unlocked,
                baseLevel: save.catBaseLevel(id),
                plusLevel: save.catPlusLevel(id),
                currentForm: save.catCurrentForm(id),
                unlockedForms: save.catUnlockedForms(id)
            ))
        }
        return out
    }
}
