import Foundation

enum SaveRegion: String, CaseIterable, Codable, Identifiable {
    case tw
    case jp
    case en
    case kr

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .tw: return "台版（TW）"
        case .jp: return "日版（JP）"
        case .en: return "美版（EN）"
        case .kr: return "韓版（KR）"
        }
    }

    var shortName: String {
        switch self {
        case .tw: return "台版"
        case .jp: return "日版"
        case .en: return "美版"
        case .kr: return "韓版"
        }
    }

    var patchingCode: String {
        switch self {
        case .jp: return ""
        case .tw, .en, .kr: return rawValue
        }
    }

    var clientInfoCode: String {
        switch self {
        case .jp: return "ja"
        case .tw, .en, .kr: return rawValue
        }
    }

    var md5Salt: String {
        "battlecats" + patchingCode
    }
}

struct GameCatalog: Codable {
    let catNamesTW: [String]
    let catNamesEN: [String]
    let medalNamesTW: [String]
    let battleItemNames: [String]
    let catseyeNames: [String]
    let catfruitNames: [String]
    let cataminNames: [String]
    let baseMaterialNames: [String]
    let specialSkillNames: [String]
    let cannonNames: [String]
    let storyChapterNames: [String]
    let catFormStages: [String]
    let treasureGrades: [String]
    let transferHelpGetSteps: [String]
    let transferHelpUseSteps: [String]

    enum CodingKeys: String, CodingKey {
        case catNamesTW = "cat_names_tw"
        case catNamesEN = "cat_names_en"
        case medalNamesTW = "medal_names_tw"
        case battleItemNames = "battle_item_names"
        case catseyeNames = "catseye_names"
        case catfruitNames = "catfruit_names"
        case cataminNames = "catamin_names"
        case baseMaterialNames = "base_material_names"
        case specialSkillNames = "special_skill_names"
        case cannonNames = "cannon_names"
        case storyChapterNames = "story_chapter_names"
        case catFormStages = "cat_form_stages"
        case treasureGrades = "treasure_grades"
        case transferHelpGetSteps = "transfer_help_get_steps"
        case transferHelpUseSteps = "transfer_help_use_steps"
    }

    static func loadFromBundle() -> GameCatalog {
        if let url = Bundle.main.url(forResource: "catalog_tw", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(GameCatalog.self, from: data) {
            return decoded
        }
        return GameCatalog(
            catNamesTW: [],
            catNamesEN: [],
            medalNamesTW: [],
            battleItemNames: ["加速", "寶物雷達", "土豪貓", "貓型電腦", "洞悉先機", "狙擊手"],
            catseyeNames: ["EX 貓眼石", "稀有貓眼石", "激稀有貓眼石", "超激稀有貓眼石", "傳說稀有貓眼石", "暗黑貓眼石"],
            catfruitNames: (0..<29).map { "貓薄荷／獸石 \($0)" },
            cataminNames: ["喵力達 A", "喵力達 B", "喵力達 C"],
            baseMaterialNames: (0..<16).map { "城堡素材 \($0)" },
            specialSkillNames: ["攻擊力", "射程", "充電", "工作", "錢包", "耐力", "研究", "會計", "學習", "統率力"],
            cannonNames: ["貓咪砲", "緩速砲", "鐵壁砲", "閃雷砲", "水鐵砲", "天使砲", "斬盾砲", "詛咒砲"],
            storyChapterNames: ["世界篇 第1章", "世界篇 第2章", "世界篇 第3章", "未來篇 第1章", "未來篇 第2章", "未來篇 第3章", "宇宙篇 第1章", "宇宙篇 第2章", "宇宙篇 第3章"],
            catFormStages: ["一階（0）", "二階（1）", "三階（2）", "四階（3）"],
            treasureGrades: ["無(0)", "銅(1)", "銀(2)", "金(3)"],
            transferHelpGetSteps: [],
            transferHelpUseSteps: []
        )
    }
}

struct HistoryEntry: Codable, Identifiable, Equatable {
    var id: Int { step }
    let step: Int
    let label: String
    let at: String
}

struct SessionMeta: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var region: SaveRegion
    var gameVersion: String
    var updatedAt: String
    var size: Int
    var sha256: String
    var history: [HistoryEntry]
    var cursor: Int
}

struct ManagedItemDelta: Codable, Equatable {
    let amount: Int
    let type: String
    let detailType: String

    func asPayloadDictionary() -> [String: Any] {
        [
            "amount": amount,
            "detailCode": "",
            "detailCreatedAt": Int(Date().timeIntervalSince1970),
            "detailType": detailType,
            "managedItemType": type
        ]
    }
}

struct CatSummary: Identifiable, Equatable {
    let id: Int
    let name: String
    let englishName: String
    let unlocked: Bool
    let baseLevel: Int
    let plusLevel: Int
    let currentForm: Int
    let unlockedForms: Int
}

struct StoryChapterSummary: Identifiable, Equatable {
    var id: Int { index }
    let index: Int
    let realIndex: Int
    let name: String
    let progress: Int
    let goldTreasures: Int
}

enum ItemGroupKind: String, CaseIterable, Identifiable {
    case battleItems = "battle_items"
    case catseyes = "catseyes"
    case catfruit = "catfruit"
    case catamins = "catamins"
    case baseMaterials = "base_materials"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .battleItems: return "戰鬥道具"
        case .catseyes: return "貓眼石"
        case .catfruit: return "貓薄荷與獸石"
        case .catamins: return "喵力達"
        case .baseMaterials: return "城堡素材"
        }
    }
}
