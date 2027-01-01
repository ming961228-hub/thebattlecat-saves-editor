import Foundation

enum SaveParseError: LocalizedError {
    case invalidSize
    case regionDetectionFailed
    case unsupportedVersion(Int)
    case corruptedStructure(String)

    var errorDescription: String? {
        switch self {
        case .invalidSize:
            return "檔案過小或格式不正確，不是有效的《貓咪大戰爭》存檔。"
        case .regionDetectionFailed:
            return "無法自動辨識存檔地區，請手動選擇台版／日版／美版／韓版後再試。"
        case .unsupportedVersion(let gv):
            return "不支援此存檔版本（\(gv)），僅支援 11.1 以上現代存檔格式。"
        case .corruptedStructure(let detail):
            return "存檔結構解析失敗：\(detail)"
        }
    }
}

final class BattleCatsSave {
    static let storyRealIndices = [0, 1, 2, 4, 5, 6, 7, 8, 9]
    static let validSpecialSkillIndices = [0, 2, 3, 4, 5, 6, 7, 8, 9, 10]

    private(set) var buffer: BinaryBuffer
    let region: SaveRegion

    // Indexed offsets
    private var gameVersionInt: Int = 0
    private var catfoodOffset = 7
    private var xpOffset = 0
    private var tutorialOffset = 0
    private var koreaTreasureOffset = 0
    private var ui6Offset = 0
    private var newDialogs2Offset = 0

    private var storySelectedOffset = 0
    private var storyProgressOffset = 0
    private var storyClearTimesOffset = 0
    private var storyTreasuresOffset = 0

    private(set) var catCount = 0
    private var catsUnlockedOffset = 0
    private var catsUpgradeOffset = 0
    private var catsCurrentFormOffset = 0
    private var catsGatyaSeenOffset = 0
    private var catsUnlockedFormsOffset = 0
    private var catsFourthFormOffset = 0

    private var specialSkillsOffset = 0
    private var battleItemsOffset = 0
    private var normalTicketsOffset = 0
    private var rareTicketsOffset = 0
    private var platinumTicketsOffset = 0
    private var legendTicketsOffset = 0
    private var platinumShardsOffset = 0
    private var npOffset = 0
    private var leadershipOffset = 0
    private var goldenCpuCountOffset = 0

    private var rareSeedOffset = 0
    private var normalSeedOffset = 0
    private var eventSeedOffset = 0

    private var inquiryCodeOffset = 0
    private var playTimeOffset = 0
    private var passwordRefreshTokenOffset = 0
    private var energyPenaltyTimestampOffset = 0
    private var showBanMessageOffset = 0

    private var catfruitOffset = 0
    private var catfruitCount = 0
    private var catseyesOffset = 0
    private var catseyesCount = 0
    private var cataminsOffset = 0
    private var cataminsCount = 0
    private var gamatotoXpOffset = 0

    private var baseMaterialsOffset = 0
    private var baseMaterialsCount = 0
    private var engineersOffset = 0
    private var cannonsOffset = 0
    private var shrineXpOffset = 0
    private var akuOffset = 0

    // MARK: - Init & Region Detection

    static func detectRegion(data: Data) -> SaveRegion? {
        guard data.count > 1000 else { return nil }
        let body = data.subdata(in: 0..<(data.count - 32))
        let tailData = data.subdata(in: (data.count - 32)..<data.count)
        guard let currentHash = String(data: tailData, encoding: .ascii)?.lowercased() else {
            return nil
        }
        for r in SaveRegion.allCases {
            var salted = Data(r.md5Salt.utf8)
            salted.append(body)
            if BinaryBuffer.md5Hex(salted) == currentHash {
                return r
            }
        }
        return nil
    }

    init(data: Data, region: SaveRegion? = nil) throws {
        guard data.count > 10000 else { throw SaveParseError.invalidSize }
        let resolved = region ?? BattleCatsSave.detectRegion(data: data)
        guard let finalRegion = resolved else {
            throw SaveParseError.regionDetectionFailed
        }
        self.region = finalRegion
        self.buffer = BinaryBuffer(data)
        try reindex()
    }

    func serializedData() -> Data {
        var out = buffer.data
        let body = out.subdata(in: 0..<(out.count - 32))
        var salted = Data(region.md5Salt.utf8)
        salted.append(body)
        let hashBytes = Data(BinaryBuffer.md5Hex(salted).utf8)
        out.replaceSubrange((out.count - 32)..<out.count, with: hashBytes)
        return out
    }

    func verifyHash() -> Bool {
        BattleCatsSave.detectRegion(data: buffer.data) == region
    }

    // MARK: - Reindex Binary Offsets

    func reindex() throws {
        let isJP = (region == .jp)
        let dst = isJP ? 0 : 1

        gameVersionInt = Int(buffer.readUInt32(0))
        guard gameVersionInt >= 110100 else {
            throw SaveParseError.unsupportedVersion(gameVersionInt)
        }

        catfoodOffset = 7
        xpOffset = 75 + dst
        tutorialOffset = xpOffset + 4
        koreaTreasureOffset = xpOffset + 12
        ui6Offset = xpOffset + 36

        var p = xpOffset + 57
        let lineupsCount = Int(buffer.readUInt8(p))
        p += 1 + lineupsCount * 40
        p += 132 // StampData

        storySelectedOffset = p; p += 40
        storyProgressOffset = p; p += 40
        storyClearTimesOffset = p; p += 10 * 51 * 4
        storyTreasuresOffset = p; p += 10 * 49 * 4

        let enemyGuideLen = Int(buffer.readUInt32(p))
        p += 4 + enemyGuideLen * 4

        catCount = Int(buffer.readUInt32(p))
        guard catCount > 100 && catCount < 5000 else {
            throw SaveParseError.corruptedStructure("catCount=\(catCount)")
        }
        catsUnlockedOffset = p + 4; p += 4 + catCount * 4
        catsUpgradeOffset = p + 4; p += 4 + Int(buffer.readUInt32(p)) * 4
        catsCurrentFormOffset = p + 4; p += 4 + Int(buffer.readUInt32(p)) * 4

        specialSkillsOffset = p; p += 44
        p += 4 + Int(buffer.readUInt32(p)) * 4 // menu_unlocks
        p += 4 + Int(buffer.readUInt32(p)) * 4 // unlock_popups_0

        battleItemsOffset = p; p += 24
        newDialogs2Offset = p; p += 4 + Int(buffer.readUInt32(p)) * 4
        p += 80 + 4 + 4 + 7 + dst + 24 + 5 * 10 * 4 + dst + 24 + 24

        let hashLen = Int(buffer.readUInt32(p))
        p += 4 + hashLen // save_data_4_hash

        // MySale varint dicts
        let (v1, pAfterV1) = buffer.readVarInt(p)
        p = pAfterV1
        for _ in 0..<v1 {
            (_, p) = buffer.readVarInt(p)
            (_, p) = buffer.readVarInt(p)
        }
        let (v2, pAfterV2) = buffer.readVarInt(p)
        p = pAfterV2
        for _ in 0..<v2 {
            (_, p) = buffer.readVarInt(p)
            p += 1
        }
        p += 16 // chara_flags + chara_flags_2

        normalTicketsOffset = p; p += 4
        rareTicketsOffset = p; p += 4

        catsGatyaSeenOffset = p + 4; p += 4 + Int(buffer.readUInt32(p)) * 4
        p += 40 // special_skills.gatya_seen (10 valid)

        let storageCount = Int(buffer.readUInt16(p))
        p += 2 + storageCount * 8

        let evM = Int(buffer.readUInt8(p))
        let evS = Int(buffer.readUInt16(p + 1))
        let evSt = Int(buffer.readUInt8(p + 3))
        let evSg = Int(buffer.readUInt8(p + 4))
        p += 5 + evM * evS * evSt * (2 + evSg * 2 + 1)

        p += 8 + 36 * 4
        p += 4 + Int(buffer.readUInt32(p)) * 4 // unit_drops

        rareSeedOffset = p; p += 4
        normalSeedOffset = p; p += 4
        p += 1 + 7 + 4 + dst + 24 + 23 // gatya.read2

        if !isJP {
            p += 4 + Int(buffer.readUInt32(p)) // player_id
        }
        let ordCount = Int(buffer.readUInt32(p)); p += 4
        for _ in 0..<ordCount {
            p += 4 + Int(buffer.readUInt32(p))
        }
        if !isJP {
            p += 24
            let uslCount = Int(buffer.readUInt32(p)); p += 4
            for _ in 0..<uslCount {
                p += 4 + Int(buffer.readUInt32(p))
            }
            p += 5
        }
        p += 5 // lineups.read_2

        let lrM = Int(buffer.readUInt32(p))
        let lrS = Int(buffer.readUInt32(p + 4))
        p += 8 + lrM * lrS * 4

        p += 36 + (isJP ? 4 : 8)
        p += 4 + Int(buffer.readUInt32(p)) * 4 // cats.max_upgrade_levels
        p += 44 // special_skills.max_upgrade_levels
        p += 4 + Int(buffer.readUInt32(p)) // user_rank_rewards
        if isJP { p += 8 }

        let ufCount = Int(buffer.readUInt32(p))
        guard ufCount == catCount else {
            throw SaveParseError.corruptedStructure("unlockedFormsCount=\(ufCount) != \(catCount)")
        }
        catsUnlockedFormsOffset = p + 4; p += 4 + ufCount * 4

        p += 4 + Int(buffer.readUInt32(p)) // transfer_code
        p += 4 + Int(buffer.readUInt32(p)) // confirmation_code
        p += 1 // transfer_flag

        let irSc = Int(buffer.readUInt32(p))
        let irSg = Int(buffer.readUInt32(p + 4))
        let irSt = Int(buffer.readUInt32(p + 8))
        p += 12 + irSc * irSt * irSg

        let tsSc = Int(buffer.readUInt32(p))
        let tsSg = Int(buffer.readUInt32(p + 4))
        let tsSt = Int(buffer.readUInt32(p + 8))
        p += 12 + tsSc * tsSt * tsSg * 4

        inquiryCodeOffset = p
        let iqLen = Int(buffer.readUInt32(p))
        p += 4 + iqLen

        playTimeOffset = p
        p += 4 + 5 + (isJP ? 0 : 1)
        guard buffer.readUInt32(p) == 44 else {
            throw SaveParseError.corruptedStructure("找不到標記 44（offset \(p)）")
        }
        let p44 = p

        // Sentinel 45, 46 -> eventSeed
        guard let p45 = buffer.findAllUInt32(45, startingAt: p44).first(where: {
            $0 + 8 <= buffer.count && buffer.readUInt32($0 + 4) == 46
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 45/46")
        }
        eventSeedOffset = p45 + 8

        // Sentinel 49, 50, 51 -> 52 -> catfruit, fourth_forms, catseyes, catamins, gamatoto -> 53 -> 54 -> 54 -> platinumTickets -> 55
        let pat495051: [UInt8] = [49, 0, 0, 0, 50, 0, 0, 0, 51, 0, 0, 0]
        guard let p49 = buffer.findBytes(pat495051, startingAt: p45) else {
            throw SaveParseError.corruptedStructure("找不到標記 49/50/51")
        }
        showBanMessageOffset = p49 - 19
        let cgLen = Int(buffer.readUInt32(p49 + 12))
        let p52 = p49 + 12 + 4 + cgLen
        guard p52 + 48 <= buffer.count, buffer.readUInt32(p52) == 52 else {
            throw SaveParseError.corruptedStructure("找不到標記 52")
        }

        var q = p52 + 44
        catfruitCount = Int(buffer.readUInt32(q)); catfruitOffset = q + 4; q += 4 + catfruitCount * 4
        let ffCount = Int(buffer.readUInt32(q))
        guard ffCount == catCount else {
            throw SaveParseError.corruptedStructure("fourthFormsCount=\(ffCount)")
        }
        catsFourthFormOffset = q + 4; q += 4 + ffCount * 4
        q += 4 + Int(buffer.readUInt32(q)) * 4 // catseyes_used
        catseyesCount = Int(buffer.readUInt32(q)); catseyesOffset = q + 4; q += 4 + catseyesCount * 4
        cataminsCount = Int(buffer.readUInt32(q)); cataminsOffset = q + 4; q += 4 + cataminsCount * 4
        gamatotoXpOffset = q + 9; q += 29
        q += 4 + Int(buffer.readUInt32(q)) // unlock_popups_6
        q += 4 + Int(buffer.readUInt32(q)) * 48 // ex_stages
        guard buffer.readUInt32(q) == 53 else {
            throw SaveParseError.corruptedStructure("找不到標記 53")
        }
        q += 4
        q += 4 + Int(buffer.readUInt32(q)) * 4 + 1 // helpers
        guard buffer.readUInt32(q) == 54 else {
            throw SaveParseError.corruptedStructure("找不到標記 54a")
        }
        q += 4
        let packCount = Int(buffer.readUInt32(q)); q += 4
        for _ in 0..<packCount {
            q += 4
            let subCount = Int(buffer.readUInt32(q)); q += 4
            for _ in 0..<subCount {
                q += 4 + Int(buffer.readUInt32(q)) + 1
            }
        }
        guard buffer.readUInt32(q) == 54 else {
            throw SaveParseError.corruptedStructure("找不到標記 54b")
        }
        q += 4 + 4 // 54 + gamatoto.skin
        platinumTicketsOffset = q; q += 4
        q += 4 + Int(buffer.readUInt32(q)) * 8 + 160 // logins + fixed fields
        guard buffer.readUInt32(q) == 55 else {
            throw SaveParseError.corruptedStructure("找不到標記 55")
        }
        let p55 = q

        // Sentinel 63 -> Ototo -> 64
        var found63: (p63: Int, pBm: Int, bmCnt: Int, pEng: Int, pCan: Int)? = nil
        for x in buffer.findAllUInt32(63, startingAt: p55) {
            let r = x + 4
            guard r + 4 <= buffer.count else { continue }
            let nbm = Int(buffer.readUInt32(r))
            guard (8...32).contains(nbm) else { continue }
            let rEng = r + 4 + nbm * 4 + 13
            guard rEng + 8 <= buffer.count else { continue }
            var rC = rEng + 4
            let ncan = Int(buffer.readUInt32(rC)); rC += 4
            guard (1...20).contains(ncan) else { continue }
            var ok = true
            for _ in 0..<ncan {
                if rC + 8 > buffer.count { ok = false; break }
                let tot = Int(buffer.readUInt32(rC + 4)); rC += 8
                if !(1...10).contains(tot) || rC + tot * 4 > buffer.count { ok = false; break }
                rC += tot * 4
            }
            guard ok, rC < buffer.count else { continue }
            rC += 1 + Int(buffer.readUInt8(rC)) * 3 + 8
            if rC + 4 <= buffer.count, buffer.readUInt32(rC) == 64 {
                found63 = (x, r + 4, nbm, rEng, rEng + 4)
                break
            }
        }
        guard let ototo = found63 else {
            throw SaveParseError.corruptedStructure("找不到標記 63/64（城堡開發隊）")
        }
        baseMaterialsOffset = ototo.pBm
        baseMaterialsCount = ototo.bmCnt
        engineersOffset = ototo.pEng
        cannonsOffset = ototo.pCan

        // Sentinel 60 (between p55 and p63, followed by catCount)
        if let p60 = buffer.findAllUInt32(60, startingAt: p55).first(where: {
            $0 < ototo.p63 && $0 >= p55 + 8 && buffer.readUInt32($0 + 4) == UInt32(catCount)
        }) {
            energyPenaltyTimestampOffset = p60 - 8
        }

        // Sentinel 80000 -> 80200
        guard let p80k = buffer.findAllUInt32(80000, startingAt: ototo.p63).first(where: {
            $0 + 15 <= buffer.count && buffer.readUInt32($0 + 11) == 80200
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 80000/80200")
        }
        npOffset = p80k - 5
        leadershipOffset = p80k + 5

        // Sentinel 90800 -> 90900 (CatShrine)
        guard let p908 = buffer.findAllUInt32(90800, startingAt: p80k).first(where: { x in
            guard x + 23 < buffer.count else { return false }
            let flLen = Int(buffer.readUInt8(x + 22))
            guard flLen < 50, x + 23 + flLen + 28 <= buffer.count else { return false }
            return buffer.readUInt32(x + 23 + flLen + 24) == 90900
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 90800/90900")
        }
        let shrineFlagsLen = Int(buffer.readUInt8(p908 + 22))
        shrineXpOffset = p908 + 23 + shrineFlagsLen

        // Sentinel 91000 -> 100000 (legendTickets & passwordRefreshToken)
        guard let p91k = buffer.findAllUInt32(91000, startingAt: p908).first(where: { x in
            guard x + 9 < buffer.count else { return false }
            let nUiil = Int(buffer.readUInt8(x + 8))
            let prtPos = x + 8 + 1 + nUiil * 5 + 2
            guard prtPos + 4 <= buffer.count else { return false }
            let slen = Int(buffer.readUInt32(prtPos))
            guard slen >= 0 && slen <= 256 else { return false }
            let endPos = prtPos + 4 + slen + 19
            return endPos + 4 <= buffer.count && buffer.readUInt32(endPos) == 100000
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 91000/100000")
        }
        legendTicketsOffset = p91k + 4
        let nUiil = Int(buffer.readUInt8(p91k + 8))
        passwordRefreshTokenOffset = p91k + 8 + 1 + nUiil * 5 + 2

        // Sentinel 100400 -> 100600
        guard let p1004 = buffer.findAllUInt32(100400, startingAt: p91k).first(where: {
            $0 + 21 <= buffer.count && buffer.readUInt32($0 + 17) == 100600
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 100400/100600")
        }
        platinumShardsOffset = p1004 + 12

        // Sentinel 100700 (Aku)
        guard let p1007 = buffer.findAllUInt32(100700, startingAt: p1004).first(where: {
            $0 + 8 < buffer.count && buffer.readUInt16($0 + 4) == 1 && (45...60).contains(Int(buffer.readUInt8($0 + 6)))
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 100700")
        }
        akuOffset = p1007 + 4

        // Sentinel 120400 -> 120500 (golden_cpu_count)
        guard let p1204 = buffer.findAllUInt32(120400, startingAt: p1007).first(where: {
            $0 + 16 <= buffer.count && buffer.readUInt32($0 + 12) == 120500
        }) else {
            throw SaveParseError.corruptedStructure("找不到標記 120400/120500")
        }
        goldenCpuCountOffset = p1204 + 11
    }

    // MARK: - Basic Properties

    var gameVersionString: String {
        let major = gameVersionInt / 10000
        let minor = (gameVersionInt / 100) % 100
        let patch = gameVersionInt % 100
        return "\(major).\(minor).\(patch)"
    }

    var gameVersionCode: Int { gameVersionInt }

    var catfood: Int {
        get { Int(buffer.readInt32(catfoodOffset)) }
        set { buffer.writeInt32(catfoodOffset, Int32(clamping: max(0, newValue))) }
    }

    var xp: Int {
        get { Int(buffer.readInt32(xpOffset)) }
        set { buffer.writeInt32(xpOffset, Int32(clamping: max(0, newValue))) }
    }

    var normalTickets: Int {
        get { Int(buffer.readInt32(normalTicketsOffset)) }
        set { buffer.writeInt32(normalTicketsOffset, Int32(clamping: max(0, newValue))) }
    }

    var rareTickets: Int {
        get { Int(buffer.readInt32(rareTicketsOffset)) }
        set { buffer.writeInt32(rareTicketsOffset, Int32(clamping: max(0, newValue))) }
    }

    var platinumTickets: Int {
        get { Int(buffer.readInt32(platinumTicketsOffset)) }
        set { buffer.writeInt32(platinumTicketsOffset, Int32(clamping: max(0, newValue))) }
    }

    var legendTickets: Int {
        get { Int(buffer.readInt32(legendTicketsOffset)) }
        set { buffer.writeInt32(legendTicketsOffset, Int32(clamping: max(0, newValue))) }
    }

    var platinumShards: Int {
        get { Int(buffer.readInt32(platinumShardsOffset)) }
        set { buffer.writeInt32(platinumShardsOffset, Int32(clamping: max(0, newValue))) }
    }

    var np: Int {
        get { Int(buffer.readInt32(npOffset)) }
        set { buffer.writeInt32(npOffset, Int32(clamping: max(0, newValue))) }
    }

    var leadership: Int {
        get { Int(buffer.readUInt16(leadershipOffset)) }
        set { buffer.writeUInt16(leadershipOffset, UInt16(clamping: max(0, min(65535, newValue)))) }
    }

    var goldenCpuCount: Int {
        get { Int(buffer.readUInt8(goldenCpuCountOffset)) }
        set { buffer.writeUInt8(goldenCpuCountOffset, UInt8(clamping: max(0, min(255, newValue)))) }
    }

    var rareSeed: UInt32 {
        get { buffer.readUInt32(rareSeedOffset) }
        set { buffer.writeUInt32(rareSeedOffset, newValue) }
    }

    var normalSeed: UInt32 {
        get { buffer.readUInt32(normalSeedOffset) }
        set { buffer.writeUInt32(normalSeedOffset, newValue) }
    }

    var eventSeed: UInt32 {
        get { buffer.readUInt32(eventSeedOffset) }
        set { buffer.writeUInt32(eventSeedOffset, newValue) }
    }

    var playTime: Int {
        Int(buffer.readInt32(playTimeOffset))
    }

    var energyPenaltyTimestamp: Double {
        get { energyPenaltyTimestampOffset > 0 ? buffer.readDouble(energyPenaltyTimestampOffset) : Date().timeIntervalSince1970 }
        set {
            if energyPenaltyTimestampOffset > 0 {
                buffer.writeDouble(energyPenaltyTimestampOffset, newValue)
            }
        }
    }

    var showBanMessage: Bool {
        get { buffer.readUInt8(showBanMessageOffset) != 0 }
        set { buffer.writeUInt8(showBanMessageOffset, newValue ? 1 : 0) }
    }

    var inquiryCode: String {
        get { buffer.readLengthPrefixedString(inquiryCodeOffset)?.0 ?? "" }
        set {
            buffer.replaceLengthPrefixedString(at: inquiryCodeOffset, with: newValue)
            try? reindex()
        }
    }

    var passwordRefreshToken: String {
        get { buffer.readLengthPrefixedString(passwordRefreshTokenOffset)?.0 ?? "" }
        set {
            buffer.replaceLengthPrefixedString(at: passwordRefreshTokenOffset, with: newValue)
            try? reindex()
        }
    }

    var tutorialCleared: Bool {
        buffer.readInt32(tutorialOffset) >= 1
    }

    // MARK: - Items & Materials

    var battleItems: [Int] {
        get { (0..<6).map { Int(buffer.readInt32(battleItemsOffset + $0 * 4)) } }
        set {
            for i in 0..<min(6, newValue.count) {
                buffer.writeInt32(battleItemsOffset + i * 4, Int32(clamping: max(0, newValue[i])))
            }
        }
    }

    var catseyes: [Int] {
        get { (0..<catseyesCount).map { Int(buffer.readInt32(catseyesOffset + $0 * 4)) } }
        set {
            for i in 0..<min(catseyesCount, newValue.count) {
                buffer.writeInt32(catseyesOffset + i * 4, Int32(clamping: max(0, newValue[i])))
            }
        }
    }

    var catfruit: [Int] {
        get { (0..<catfruitCount).map { Int(buffer.readInt32(catfruitOffset + $0 * 4)) } }
        set {
            for i in 0..<min(catfruitCount, newValue.count) {
                buffer.writeInt32(catfruitOffset + i * 4, Int32(clamping: max(0, newValue[i])))
            }
        }
    }

    var catamins: [Int] {
        get { (0..<cataminsCount).map { Int(buffer.readInt32(cataminsOffset + $0 * 4)) } }
        set {
            for i in 0..<min(cataminsCount, newValue.count) {
                buffer.writeInt32(cataminsOffset + i * 4, Int32(clamping: max(0, newValue[i])))
            }
        }
    }

    var baseMaterials: [Int] {
        get { (0..<baseMaterialsCount).map { Int(buffer.readInt32(baseMaterialsOffset + $0 * 4)) } }
        set {
            for i in 0..<min(baseMaterialsCount, newValue.count) {
                buffer.writeInt32(baseMaterialsOffset + i * 4, Int32(clamping: max(0, newValue[i])))
            }
        }
    }

    // MARK: - Cats & User Rank

    func isCatUnlocked(_ id: Int) -> Bool {
        guard id >= 0 && id < catCount else { return false }
        return buffer.readInt32(catsUnlockedOffset + id * 4) == 1
    }

    func catBaseLevel(_ id: Int) -> Int {
        guard id >= 0 && id < catCount else { return 1 }
        return Int(buffer.readUInt16(catsUpgradeOffset + id * 4 + 2)) + 1
    }

    func catPlusLevel(_ id: Int) -> Int {
        guard id >= 0 && id < catCount else { return 0 }
        return Int(buffer.readUInt16(catsUpgradeOffset + id * 4))
    }

    func catCurrentForm(_ id: Int) -> Int {
        guard id >= 0 && id < catCount else { return 0 }
        return Int(buffer.readInt32(catsCurrentFormOffset + id * 4))
    }

    func catUnlockedForms(_ id: Int) -> Int {
        guard id >= 0 && id < catCount else { return 0 }
        return Int(buffer.readInt32(catsUnlockedFormsOffset + id * 4))
    }

    var unlockedCatsCount: Int {
        (0..<catCount).reduce(0) { $0 + (isCatUnlocked($1) ? 1 : 0) }
    }

    func calculateUserRank() -> Int {
        var rank = 0
        for id in 0..<catCount where isCatUnlocked(id) {
            rank += catBaseLevel(id) + catPlusLevel(id)
        }
        for idx in BattleCatsSave.validSpecialSkillIndices {
            let (base, plus) = specialSkillLevel(at: idx)
            rank += base + plus
        }
        return rank
    }

    func setCat(id: Int, unlocked: Bool? = nil, baseLevel: Int? = nil, plusLevel: Int? = nil, form: Int? = nil) {
        guard id >= 0 && id < catCount else { return }
        if let u = unlocked {
            buffer.writeInt32(catsUnlockedOffset + id * 4, u ? 1 : 0)
            if u {
                buffer.writeInt32(catsGatyaSeenOffset + id * 4, 1)
            }
        }
        if let base = baseLevel {
            buffer.writeUInt16(catsUpgradeOffset + id * 4 + 2, UInt16(clamping: max(0, base - 1)))
        }
        if let plus = plusLevel {
            buffer.writeUInt16(catsUpgradeOffset + id * 4, UInt16(clamping: max(0, plus)))
        }
        if let f = form {
            let clamped = max(0, min(3, f))
            buffer.writeInt32(catsCurrentFormOffset + id * 4, Int32(clamped))
            if clamped > catUnlockedForms(id) {
                buffer.writeInt32(catsUnlockedFormsOffset + id * 4, Int32(clamped))
            }
            if clamped >= 3 {
                buffer.writeInt32(catsFourthFormOffset + id * 4, 1)
            }
        }
    }

    func resetCat(id: Int) {
        guard id >= 0 && id < catCount else { return }
        buffer.writeInt32(catsUnlockedOffset + id * 4, 0)
        buffer.writeUInt32(catsUpgradeOffset + id * 4, 0)
        buffer.writeInt32(catsCurrentFormOffset + id * 4, 0)
        buffer.writeInt32(catsGatyaSeenOffset + id * 4, 0)
        buffer.writeInt32(catsUnlockedFormsOffset + id * 4, 0)
        buffer.writeInt32(catsFourthFormOffset + id * 4, 0)
    }

    func unlockAllCats() {
        for id in 0..<catCount {
            buffer.writeInt32(catsUnlockedOffset + id * 4, 1)
            buffer.writeInt32(catsGatyaSeenOffset + id * 4, 1)
        }
    }

    func setAllOwnedCatsBaseLevel(_ level: Int) {
        let rawBase = UInt16(clamping: max(0, level - 1))
        for id in 0..<catCount where isCatUnlocked(id) {
            buffer.writeUInt16(catsUpgradeOffset + id * 4 + 2, rawBase)
        }
    }

    func setAllOwnedCatsPlusLevel(_ level: Int) {
        let rawPlus = UInt16(clamping: max(0, level))
        for id in 0..<catCount where isCatUnlocked(id) {
            buffer.writeUInt16(catsUpgradeOffset + id * 4, rawPlus)
        }
    }

    func unlockAllOwnedCatsTrueForm() {
        for id in 0..<catCount where isCatUnlocked(id) {
            if catUnlockedForms(id) < 2 {
                buffer.writeInt32(catsUnlockedFormsOffset + id * 4, 2)
            }
            if catCurrentForm(id) < 2 {
                buffer.writeInt32(catsCurrentFormOffset + id * 4, 2)
            }
        }
    }

    func unlockAllOwnedCatsFourthForm() {
        for id in 0..<catCount where isCatUnlocked(id) {
            if catUnlockedForms(id) < 3 {
                buffer.writeInt32(catsUnlockedFormsOffset + id * 4, 3)
            }
            buffer.writeInt32(catsFourthFormOffset + id * 4, 1)
            buffer.writeInt32(catsCurrentFormOffset + id * 4, 3)
        }
    }

    // MARK: - Story & Aku

    func storySummaries(names: [String]) -> [StoryChapterSummary] {
        BattleCatsSave.storyRealIndices.enumerated().map { (idx, realIdx) in
            let progress = Int(buffer.readInt32(storyProgressOffset + realIdx * 4))
            var gold = 0
            let treasBase = storyTreasuresOffset + realIdx * 49 * 4
            for st in 0..<48 {
                if buffer.readInt32(treasBase + st * 4) == 3 {
                    gold += 1
                }
            }
            let name = idx < names.count ? names[idx] : "第 \(idx + 1) 章"
            return StoryChapterSummary(index: idx, realIndex: realIdx, name: name, progress: progress, goldTreasures: gold)
        }
    }

    func clearTutorial() {
        if buffer.readInt32(tutorialOffset) < 1 {
            buffer.writeInt32(tutorialOffset, 1)
        }
        if buffer.readInt32(koreaTreasureOffset) < 2 {
            buffer.writeInt32(koreaTreasureOffset, 2)
        }
        if buffer.readInt32(ui6Offset) < 1 {
            buffer.writeInt32(ui6Offset, 1)
        }
        let ndLen = Int(buffer.readUInt32(newDialogs2Offset))
        if ndLen >= 6 {
            if buffer.readInt32(newDialogs2Offset + 4 + 1 * 4) < 2 {
                buffer.writeInt32(newDialogs2Offset + 4 + 1 * 4, 2)
            }
            if buffer.readInt32(newDialogs2Offset + 4 + 5 * 4) < 2 {
                buffer.writeInt32(newDialogs2Offset + 4 + 5 * 4, 2)
            }
        }
        if buffer.readInt32(storyClearTimesOffset) == 0 {
            buffer.writeInt32(storyClearTimesOffset, 1)
        }
    }

    func clearStoryChapter(_ index: Int) {
        guard index >= 0 && index < BattleCatsSave.storyRealIndices.count else { return }
        let realIdx = BattleCatsSave.storyRealIndices[index]
        buffer.writeInt32(storyProgressOffset + realIdx * 4, 48)
        let base = storyClearTimesOffset + realIdx * 51 * 4
        for st in 0..<48 {
            if buffer.readInt32(base + st * 4) == 0 {
                buffer.writeInt32(base + st * 4, 1)
            }
        }
    }

    func maxTreasuresChapter(_ index: Int) {
        guard index >= 0 && index < BattleCatsSave.storyRealIndices.count else { return }
        let realIdx = BattleCatsSave.storyRealIndices[index]
        let base = storyTreasuresOffset + realIdx * 49 * 4
        for st in 0..<48 {
            buffer.writeInt32(base + st * 4, 3)
        }
    }

    func clearAllStory() {
        clearTutorial()
        for i in 0..<BattleCatsSave.storyRealIndices.count {
            clearStoryChapter(i)
        }
    }

    func maxAllStoryTreasures() {
        for i in 0..<BattleCatsSave.storyRealIndices.count {
            maxTreasuresChapter(i)
        }
    }

    var akuClearedCount: Int {
        let totalChapters = Int(buffer.readUInt16(akuOffset))
        let totalStages = Int(buffer.readUInt8(akuOffset + 2))
        let totalStars = Int(buffer.readUInt8(akuOffset + 3))
        guard totalChapters >= 1, totalStars >= 1 else { return 0 }
        let stagesStart = akuOffset + 4 + totalChapters * totalStars * 4
        var cleared = 0
        for st in 0..<totalStages {
            if buffer.readInt32(stagesStart + st * 4) > 0 {
                cleared += 1
            }
        }
        return cleared
    }

    func clearAku() {
        let totalChapters = Int(buffer.readUInt16(akuOffset))
        let totalStages = Int(buffer.readUInt8(akuOffset + 2))
        let totalStars = Int(buffer.readUInt8(akuOffset + 3))
        var p = akuOffset + 4
        for _ in 0..<(totalChapters * totalStars) {
            buffer.writeInt32(p, Int32(totalStages))
            p += 4
        }
        for _ in 0..<(totalChapters * totalStars * totalStages) {
            if buffer.readInt32(p) == 0 {
                buffer.writeInt32(p, 1)
            }
            p += 4
        }
    }

    // MARK: - Special Skills, Ototo, Gamatoto, Shrine

    func specialSkillLevel(at rawIndex: Int) -> (base: Int, plus: Int) {
        let plus = Int(buffer.readUInt16(specialSkillsOffset + rawIndex * 4))
        let base = Int(buffer.readUInt16(specialSkillsOffset + rawIndex * 4 + 2)) + 1
        return (base, plus)
    }

    func setSpecialSkill(at rawIndex: Int, base: Int, plus: Int) {
        buffer.writeUInt16(specialSkillsOffset + rawIndex * 4, UInt16(clamping: max(0, plus)))
        buffer.writeUInt16(specialSkillsOffset + rawIndex * 4 + 2, UInt16(clamping: max(0, base - 1)))
    }

    var engineers: Int {
        get { Int(buffer.readInt32(engineersOffset)) }
        set { buffer.writeInt32(engineersOffset, Int32(clamping: max(0, min(5, newValue)))) }
    }

    func maxAllCannons() {
        var p = cannonsOffset
        let total = Int(buffer.readInt32(p)); p += 4
        for _ in 0..<total {
            p += 4 // cannonId
            let itemCount = Int(buffer.readInt32(p)); p += 4
            buffer.writeInt32(p, 3); p += 4 // development = 3 (Effect)
            for _ in 0..<(itemCount - 1) {
                buffer.writeInt32(p, 30); p += 4 // level = 30
            }
        }
    }

    var gamatotoXp: Int {
        get { Int(buffer.readInt32(gamatotoXpOffset)) }
        set { buffer.writeInt32(gamatotoXpOffset, Int32(clamping: max(0, newValue))) }
    }

    var shrineXp: UInt64 {
        get { buffer.readUInt64(shrineXpOffset) }
        set { buffer.writeUInt64(shrineXpOffset, newValue) }
    }
}
