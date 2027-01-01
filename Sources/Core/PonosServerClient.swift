import CryptoKit
import Foundation

enum PonosServerError: LocalizedError {
    case network(String)
    case serverRejected(Int?, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .network(let msg): return "網路連線錯誤：\(msg)"
        case .serverRejected(let code, let msg):
            if let code { return "伺服器拒絕請求（HTTP \(code)）：\(msg)" }
            return "伺服器拒絕請求：\(msg)"
        case .invalidResponse: return "伺服器回傳格式無效。"
        }
    }
}

final class PonosServerClient {
    static let authURL = "https://nyanko-auth.ponosgames.com"
    static let saveURL = "https://nyanko-save.ponosgames.com"
    static let backupsURL = "https://nyanko-backups.ponosgames.com"
    static let awsURL = "https://nyanko-service-data-prd.s3.amazonaws.com"
    static let managedItemURL = "https://nyanko-managed-item.ponosgames.com"

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }

    // MARK: - Crypto & Headers

    static func randomHex(_ length: Int) -> String {
        let chars = Array("0123456789abcdef")
        return String((0..<length).map { _ in chars.randomElement()! })
    }

    static func generateSignatureV2(inquiryCode: String, body: String) -> String {
        let rand = randomHex(64)
        let key = SymmetricKey(data: Data((inquiryCode + rand).utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: Data(body.utf8), using: key)
        let hex = mac.map { String(format: "%02x", $0) }.joined()
        return rand + hex
    }

    static func generateSignatureV1(inquiryCode: String, body: String) -> String {
        let rand = randomHex(40)
        let key = SymmetricKey(data: Data((inquiryCode + rand).utf8))
        let repeated = Data((body + body).utf8)
        let mac = HMAC<Insecure.SHA1>.authenticationCode(for: repeated, using: key)
        let hex = mac.map { String(format: "%02x", $0) }.joined()
        return rand + hex
    }

    static func accountHeaders(inquiryCode: String, body: String, authToken: String? = nil) -> [String: String] {
        var headers: [String: String] = [
            "accept-encoding": "gzip",
            "connection": "keep-alive",
            "content-type": "application/json",
            "nyanko-signature": generateSignatureV2(inquiryCode: inquiryCode, body: body),
            "nyanko-timestamp": String(Int(Date().timeIntervalSince1970)),
            "nyanko-signature-version": "1",
            "nyanko-signature-algorithm": "HMACSHA256",
            "user-agent": "Dalvik/2.1.0 (Linux; U; Android 9; SM-G955F Build/N2G48B)"
        ]
        if let token = authToken {
            headers["authorization"] = "Bearer " + token
        }
        return headers
    }

    static func clientInfoDictionary(region: SaveRegion, gameVersionCode: Int) -> [String: Any] {
        [
            "clientInfo": [
                "client": [
                    "countryCode": region.clientInfoCode,
                    "version": gameVersionCode
                ],
                "device": ["model": "SM-G955F"],
                "os": ["type": "android", "version": "9"]
            ],
            "nonce": randomHex(32)
        ]
    }

    static func compactJSON(_ obj: Any) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    static func parseGameVersionCode(_ versionString: String) -> Int {
        let parts = versionString.split(separator: ".").compactMap { Int($0) }
        let major = parts.indices.contains(0) ? parts[0] : 16
        let minor = parts.indices.contains(1) ? parts[1] : 0
        let patch = parts.indices.contains(2) ? parts[2] : 1
        return major * 10000 + minor * 100 + patch
    }

    // MARK: - Receive Transfer

    func receiveTransfer(
        transferCode: String,
        pin: String,
        region: SaveRegion,
        gameVersionString: String
    ) async throws -> (data: Data, password: String?, refreshToken: String?) {
        let gvCode = Self.parseGameVersionCode(gameVersionString)
        var bodyObj = Self.clientInfoDictionary(region: region, gameVersionCode: gvCode)
        bodyObj["pin"] = pin
        let bodyStr = try Self.compactJSON(bodyObj)

        guard let url = URL(string: "\(Self.saveURL)/v2/transfers/\(transferCode)/reception") else {
            throw PonosServerError.invalidResponse
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = Data(bodyStr.utf8)
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.setValue("gzip", forHTTPHeaderField: "accept-encoding")
        req.setValue("keep-alive", forHTTPHeaderField: "connection")
        req.setValue("Dalvik/2.1.0 (Linux; U; Android 9; SM-G955F Build/N2G48B)", forHTTPHeaderField: "user-agent")

        let (respData, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else {
            throw PonosServerError.invalidResponse
        }
        let ct = http.value(forHTTPHeaderField: "content-type") ?? ""
        guard http.statusCode == 200, ct.contains("application/octet-stream"), respData.count > 1000 else {
            let text = String(data: respData, encoding: .utf8) ?? "請檢查轉移碼、認證碼與地區設定。"
            throw PonosServerError.serverRejected(http.statusCode, text)
        }
        let password = http.value(forHTTPHeaderField: "Nyanko-Password")
        let refreshToken = http.value(forHTTPHeaderField: "Nyanko-Password-Refresh-Token")
        return (respData, password, refreshToken)
    }

    // MARK: - Auth & Password Flow

    private func postJSON(urlString: String, body: [String: Any], inquiryCode: String, authToken: String? = nil) async throws -> (payload: [String: Any], timestamp: Int?) {
        let bodyStr = try Self.compactJSON(body)
        guard let url = URL(string: urlString) else { throw PonosServerError.invalidResponse }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = Data(bodyStr.utf8)
        for (k, v) in Self.accountHeaders(inquiryCode: inquiryCode, body: bodyStr, authToken: authToken) {
            req.setValue(v, forHTTPHeaderField: k)
        }
        let (data, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw PonosServerError.invalidResponse }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PonosServerError.serverRejected(http.statusCode, "無法解析伺服器 JSON 回應")
        }
        let statusCode = json["statusCode"] as? Int ?? 0
        guard statusCode == 1, let payload = json["payload"] as? [String: Any] else {
            let msg = json["message"] as? String ?? "statusCode=\(statusCode)"
            throw PonosServerError.serverRejected(http.statusCode, msg)
        }
        let ts = json["timestamp"] as? Int
        return (payload, ts)
    }

    func fetchNewInquiryCode() async throws -> String {
        guard let url = URL(string: "\(Self.backupsURL)/?action=createAccount&referenceId=") else {
            throw PonosServerError.invalidResponse
        }
        let (data, _) = try await session.data(from: url)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let accountId = json["accountId"] as? String, !accountId.isEmpty else {
            throw PonosServerError.invalidResponse
        }
        return accountId
    }

    func createReplacementAccount(save: BattleCatsSave) async throws -> String {
        let newIQ = try await fetchNewInquiryCode()
        save.inquiryCode = newIQ
        save.passwordRefreshToken = "__________EXPECT_THIS_TO_FAIL__________"
        save.showBanMessage = false

        let password = try await fetchNewPassword(save: save)
        _ = try await fetchAuthToken(save: save, password: password)
        _ = try? await uploadManagedItems(save: save, password: password)
        return password
    }

    func fetchNewPassword(save: BattleCatsSave) async throws -> String {
        let body: [String: Any] = [
            "accountCode": save.inquiryCode,
            "accountCreatedAt": Int(save.energyPenaltyTimestamp),
            "nonce": Self.randomHex(32)
        ]
        let (payload, ts) = try await postJSON(urlString: "\(Self.authURL)/v1/users", body: body, inquiryCode: save.inquiryCode)
        return try applyPasswordPayload(payload, timestamp: ts, save: save)
    }

    func refreshPassword(save: BattleCatsSave) async throws -> String {
        let body: [String: Any] = [
            "accountCode": save.inquiryCode,
            "passwordRefreshToken": save.passwordRefreshToken,
            "nonce": Self.randomHex(32)
        ]
        let (payload, ts) = try await postJSON(urlString: "\(Self.authURL)/v1/user/password", body: body, inquiryCode: save.inquiryCode)
        return try applyPasswordPayload(payload, timestamp: ts, save: save)
    }

    private func applyPasswordPayload(_ payload: [String: Any], timestamp: Int?, save: BattleCatsSave) throws -> String {
        guard let password = payload["password"] as? String,
              let prt = payload["passwordRefreshToken"] as? String else {
            throw PonosServerError.invalidResponse
        }
        save.passwordRefreshToken = prt
        if let acct = payload["accountCode"] as? String, !acct.isEmpty {
            save.inquiryCode = acct
            if let timestamp {
                save.energyPenaltyTimestamp = Double(timestamp)
            }
        }
        return password
    }

    func ensurePassword(save: BattleCatsSave, cachedPassword: String?) async throws -> String {
        if let cachedPassword, !cachedPassword.isEmpty {
            return cachedPassword
        }
        if !save.passwordRefreshToken.isEmpty, let pw = try? await refreshPassword(save: save) {
            return pw
        }
        if let pw = try? await fetchNewPassword(save: save) {
            return pw
        }
        return try await createReplacementAccount(save: save)
    }

    func fetchAuthToken(save: BattleCatsSave, password: String) async throws -> String {
        var body = Self.clientInfoDictionary(region: save.region, gameVersionCode: save.gameVersionCode)
        body["password"] = password
        body["accountCode"] = save.inquiryCode
        let (payload, _) = try await postJSON(urlString: "\(Self.authURL)/v1/tokens", body: body, inquiryCode: save.inquiryCode)
        guard let token = payload["token"] as? String else {
            throw PonosServerError.invalidResponse
        }
        return token
    }

    // MARK: - Managed Items & Transfer Upload

    func uploadManagedItems(save: BattleCatsSave, password: String) async throws {
        let token = try await fetchAuthToken(save: save, password: password)
        let body: [String: Any] = [
            "catfoodAmount": save.catfood,
            "isPaid": true,
            "legendTicketAmount": save.legendTickets,
            "nonce": Self.randomHex(32),
            "platinumTicketAmount": save.platinumTickets,
            "rareTicketAmount": save.rareTickets
        ]
        _ = try await postJSON(
            urlString: "\(Self.managedItemURL)/v1/managed-items",
            body: body,
            inquiryCode: save.inquiryCode,
            authToken: token
        )
    }

    private func fetchSaveKey(authToken: String) async throws -> [String: String] {
        let nonce = Self.randomHex(32)
        guard let url = URL(string: "\(Self.saveURL)/v2/save/key?nonce=\(nonce)") else {
            throw PonosServerError.invalidResponse
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("gzip", forHTTPHeaderField: "accept-encoding")
        req.setValue("keep-alive", forHTTPHeaderField: "connection")
        req.setValue("Bearer " + authToken, forHTTPHeaderField: "authorization")
        req.setValue(String(Int(Date().timeIntervalSince1970)), forHTTPHeaderField: "nyanko-timestamp")
        req.setValue("Dalvik/2.1.0 (Linux; U; Android 9; SM-G955F Build/N2G48B)", forHTTPHeaderField: "user-agent")

        let (data, resp) = try await session.data(for: req)
        guard resp is HTTPURLResponse,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (json["statusCode"] as? Int) == 1,
              let payload = json["payload"] as? [String: Any] else {
            throw PonosServerError.serverRejected((resp as? HTTPURLResponse)?.statusCode, "無法取得 S3 上傳授權")
        }
        var result: [String: String] = [:]
        for (k, v) in payload {
            result[k] = String(describing: v)
        }
        return result
    }

    private func uploadSaveBinaryToS3(saveData: Data, saveKey: [String: String]) async throws {
        let uploadURLStr = saveKey["url"] ?? "\(Self.awsURL)/"
        guard let url = URL(string: uploadURLStr) else { throw PonosServerError.invalidResponse }

        let boundary = "----SavesEditorBoundary" + Self.randomHex(12)
        var body = Data()
        for (key, value) in saveKey where key != "url" {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"file.sav\"\r\n".utf8))
        body.append(Data("Content-Type: application/octet-stream\r\n\r\n".utf8))
        body.append(saveData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("gzip", forHTTPHeaderField: "accept-encoding")
        req.setValue("Dalvik/2.1.0 (Linux; U; Android 9; SM-G955F Build/N2G48B)", forHTTPHeaderField: "user-agent")

        let (_, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 204 else {
            throw PonosServerError.serverRejected((resp as? HTTPURLResponse)?.statusCode, "上傳存檔檔案至伺服器失敗")
        }
    }

    func uploadAndGenerateCodes(
        save: BattleCatsSave,
        cachedPassword: String?,
        replaceAccount: Bool,
        uploadManagedItems: Bool,
        managedDeltas: [ManagedItemDelta]
    ) async throws -> (transferCode: String, pin: String, password: String) {
        var password: String
        if replaceAccount {
            password = try await createReplacementAccount(save: save)
        } else {
            password = try await ensurePassword(save: save, cachedPassword: cachedPassword)
        }

        let authToken = try await fetchAuthToken(save: save, password: password)
        let saveKey = try await fetchSaveKey(authToken: authToken)
        guard let keyName = saveKey["key"] else { throw PonosServerError.invalidResponse }

        try await uploadSaveBinaryToS3(saveData: save.serializedData(), saveKey: saveKey)

        let itemsArr: [[String: Any]] = uploadManagedItems
            ? managedDeltas.filter { $0.amount > 0 }.map { $0.asPayloadDictionary() }
            : []
        let itemsStr = try Self.compactJSON(itemsArr)
        let metadata: [String: Any] = [
            "managedItemDetails": itemsArr,
            "nonce": Self.randomHex(32),
            "playTime": save.playTime,
            "rank": save.calculateUserRank(),
            "receiptLogIds": [] as [Any],
            "saveKey": keyName,
            "signature_v1": Self.generateSignatureV1(inquiryCode: save.inquiryCode, body: itemsStr)
        ]

        let (payload, _) = try await postJSON(
            urlString: "\(Self.saveURL)/v2/transfers",
            body: metadata,
            inquiryCode: save.inquiryCode,
            authToken: authToken
        )
        guard let transferCode = payload["transferCode"] as? String,
              let pin = payload["pin"] as? String else {
            throw PonosServerError.invalidResponse
        }
        return (transferCode, pin, password)
    }
}
