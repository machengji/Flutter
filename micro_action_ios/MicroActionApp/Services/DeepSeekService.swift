import Foundation

/// AI 全周期数据分析报告模型
struct AiAnalyticsReport: Codable, Sendable {
    struct HabitRank: Codable, Identifiable, Sendable {
        var id: String { name }
        let name: String
        let count: Int
    }

    struct LifeDimensions: Codable, Sendable {
        let health: Int
        let family: Int
        let career: Int
        let learning: Int
        let leisure: Int
        let wealth: Int
    }

    let summary: String
    let habitRank: [HabitRank]
    let lifeDimensions: LifeDimensions
    let highlights: [String]?
    let bottlenecks: [String]?
    let actionSuggestions: [String]?

    enum CodingKeys: String, CodingKey {
        case summary
        case habitRank = "habit_rank"
        case lifeDimensions = "life_dimensions"
        case highlights
        case bottlenecks
        case actionSuggestions = "action_suggestions"
    }

    init(
        summary: String,
        habitRank: [HabitRank],
        lifeDimensions: LifeDimensions,
        highlights: [String]? = nil,
        bottlenecks: [String]? = nil,
        actionSuggestions: [String]? = nil
    ) {
        self.summary = summary
        self.habitRank = habitRank
        self.lifeDimensions = lifeDimensions
        self.highlights = highlights
        self.bottlenecks = bottlenecks
        self.actionSuggestions = actionSuggestions
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        summary = try c.decode(String.self, forKey: .summary)
        habitRank = (try? c.decodeIfPresent([HabitRank].self, forKey: .habitRank)) ?? []
        lifeDimensions = try c.decode(LifeDimensions.self, forKey: .lifeDimensions)
        highlights = try? c.decodeIfPresent([String].self, forKey: .highlights)
        bottlenecks = try? c.decodeIfPresent([String].self, forKey: .bottlenecks)
        actionSuggestions = try? c.decodeIfPresent([String].self, forKey: .actionSuggestions)
    }
}

/// 单任务 AI 深度剖析结果模型
struct SinglePlanDiagnosis: Codable, Sendable {
    let difficultyScore: Int
    let difficultyReason: String
    let likelyBlocker: String
    let microSteps: [String]
    let suggestedAnchor: String

    enum CodingKeys: String, CodingKey {
        case difficultyScore = "difficulty_score"
        case difficultyReason = "difficulty_reason"
        case likelyBlocker = "likely_blocker"
        case microSteps = "micro_steps"
        case suggestedAnchor = "suggested_anchor"
    }
}

/// 小圆雀「在路上 · 反自我否定」倾诉卸压回复模型
struct BirdVentingReply: Codable, Sendable {
    let empathy: String
    let tinyStep: String
    let matchedPlanName: String?

    enum CodingKeys: String, CodingKey {
        case empathy
        case tinyStep = "tiny_step"
        case matchedPlanName = "matched_plan_name"
    }
}

/// 小圆雀 AI 情绪状态雷达结构化返回模型
struct BirdMoodRadarResult: Codable, Equatable, Sendable {
    let statusLabel: String
    let poseRaw: String
    let whisper: String
    let actionTitle: String
    let actionIntent: String

    enum CodingKeys: String, CodingKey {
        case statusLabel = "status_label"
        case poseRaw = "pose"
        case whisper
        case actionTitle = "action_title"
        case actionIntent = "action_intent"
    }
}

/// Build 20 AI 行动卡轻重排单条结果（仅允许引用真实候选 id）
struct AiNowRerankItem: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let reason: String
    let microStep: String?

    enum CodingKeys: String, CodingKey {
        case id
        case reason
        case microStep = "micro_step"
    }
}

/// Build 20 AI 明日推荐单条结果（仅允许引用真实待选池 id）
struct AiTomorrowPickItem: Codable, Equatable, Identifiable, Sendable {
    let id: String
    let reason: String
}

/// Build 20 AI 明日推荐汇总结果
struct AiTomorrowPickResult: Codable, Equatable, Sendable {
    let picks: [AiTomorrowPickItem]
    let summary: String
}

/// Build 20 AI 卡点排障与 30 秒微步建议
struct AiTroubleshootStepsResult: Codable, Equatable, Sendable {
    let diagnosis: String
    let microSteps: [String]
    let dailyAction: String

    enum CodingKeys: String, CodingKey {
        case diagnosis
        case microSteps = "micro_steps"
        case dailyAction = "daily_action"
    }
}

/// Build 20 低电量晚安收尾卡 AI 温情关怀结果
struct AiGoodnightCareResult: Codable, Equatable, Sendable {
    let headline: String
    let careLine: String
    let stampTitle: String

    enum CodingKeys: String, CodingKey {
        case headline
        case careLine = "care_line"
        case stampTitle = "stamp_title"
    }
}

/// 常见 OpenAI 兼容平台预设（一键填入接口地址与常用模型名）
enum AiProviderPreset: String, CaseIterable, Identifiable {
    case deepseek = "DeepSeek"
    case siliconflowFree = "硅基流动(免费)"
    case zhipuFree = "智谱(免费)"
    case aliyunTurbo = "阿里百炼"

    var id: String { rawValue }

    var baseURL: String {
        switch self {
        case .deepseek: return "https://api.deepseek.com/chat/completions"
        case .siliconflowFree: return "https://api.siliconflow.cn/v1/chat/completions"
        case .zhipuFree: return "https://open.bigmodel.cn/api/paas/v4/chat/completions"
        case .aliyunTurbo: return "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"
        }
    }

    var modelName: String {
        switch self {
        case .deepseek: return "deepseek-chat"
        case .siliconflowFree: return "Qwen/Qwen2.5-7B-Instruct"
        case .zhipuFree: return "glm-4-flash"
        case .aliyunTurbo: return "qwen-turbo"
        }
    }
}

/// 本地持久化用户自定义 AI 接口配置（纯本地存储，不经任何中转服务器）
struct AiApiConfig: Equatable {
    var baseURL: String
    var apiKey: String
    var model: String

    private static let baseUrlKey = "micro_action_custom_ai_base_url"
    private static let apiKeyKey = "micro_action_custom_ai_api_key"
    private static let modelKey = "micro_action_custom_ai_model"

    static func load() -> AiApiConfig {
        let d = UserDefaults.standard
        return AiApiConfig(
            baseURL: d.string(forKey: baseUrlKey) ?? "",
            apiKey: d.string(forKey: apiKeyKey) ?? "",
            model: d.string(forKey: modelKey) ?? ""
        )
    }

    func save() {
        let d = UserDefaults.standard
        d.set(baseURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.baseUrlKey)
        d.set(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.apiKeyKey)
        d.set(model.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.modelKey)
    }

    static func clear() {
        let d = UserDefaults.standard
        d.removeObject(forKey: baseUrlKey)
        d.removeObject(forKey: apiKeyKey)
        d.removeObject(forKey: modelKey)
    }
}

/// 统一 OpenAI 兼容 AI 服务（所有提示词全部本地精调内置，支持用户自带 API 地址 / Key / 模型）
final class DeepSeekService {
    enum ServiceError: LocalizedError {
        case missingApiKey
        case invalidEndpoint
        case httpError(Int, String? = nil)
        case emptyResponse
        case emptyDiagnostic(String)
        case invalidJSON

        var errorDescription: String? {
            switch self {
            case .missingApiKey: return "尚未配置 AI 接口，请前往「设置 → 自定义 AI 接口」填入个人 API Key"
            case .invalidEndpoint: return "AI 接口地址格式无效，请检查 Base URL"
            case .httpError(let code, let detail):
                if let detail, !detail.isEmpty {
                    return "AI 请求失败（HTTP \(code)）：\(detail)"
                }
                return "AI 服务请求失败（HTTP \(code)），请检查 Key 或模型名称"
            case .emptyResponse: return "AI 返回内容为空"
            case .emptyDiagnostic(let reason): return reason
            case .invalidJSON: return "AI 返回数据格式解析失败"
            }
        }
    }

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 90
        config.timeoutIntervalForResource = 120
        return URLSession(configuration: config)
    }()

    private var apiKey: String {
        let userKey = AiApiConfig.load().apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !userKey.isEmpty { return userKey }
        let raw = (Bundle.main.object(forInfoDictionaryKey: "DEEPSEEK_API_KEY") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix("$(") { return "" }
        return raw
    }

    var isApiConfigured: Bool {
        !apiKey.isEmpty
    }

    private var endpointURL: URL? {
        let userUrl = AiApiConfig.load().baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !userUrl.isEmpty {
            return normalizeChatEndpoint(userUrl)
        }
        let raw = (Bundle.main.object(forInfoDictionaryKey: "DEEPSEEK_BASE_URL") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !raw.isEmpty && !raw.hasPrefix("$(") {
            return normalizeChatEndpoint(raw)
        }
        return URL(string: "https://api.deepseek.com/chat/completions")
    }

    private var modelName: String {
        let userModel = AiApiConfig.load().model.trimmingCharacters(in: .whitespacesAndNewlines)
        if !userModel.isEmpty { return userModel }
        let raw = (Bundle.main.object(forInfoDictionaryKey: "AI_MODEL") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !raw.isEmpty && !raw.hasPrefix("$(") { return raw }
        return "deepseek-chat"
    }

    private func normalizeChatEndpoint(_ raw: String) -> URL? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        if !trimmed.hasSuffix("/chat/completions") {
            trimmed += "/chat/completions"
        }
        return URL(string: trimmed)
    }

    func fetchAvailableModels(baseURL: String, apiKey: String) async throws -> [String] {
        var trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            trimmed = "https://api.deepseek.com"
        }
        while trimmed.hasSuffix("/") { trimmed.removeLast() }
        if trimmed.hasSuffix("/chat/completions") {
            trimmed = String(trimmed.dropLast("/chat/completions".count)) + "/models"
        } else if !trimmed.hasSuffix("/models") {
            trimmed += "/models"
        }
        guard let url = URL(string: trimmed) else { throw ServiceError.invalidEndpoint }

        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw ServiceError.missingApiKey }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("MicroActionApp/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ServiceError.httpError(-1) }
        guard http.statusCode == 200 else {
            throw ServiceError.httpError(http.statusCode, extractServerErrorMessage(from: data))
        }

        struct ModelsResp: Decodable {
            struct Item: Decodable { let id: String }
            let data: [Item]?
        }
        let decoded = try JSONDecoder().decode(ModelsResp.self, from: data)
        return (decoded.data ?? []).map { $0.id }
    }

    private func extractServerErrorMessage(from data: Data) -> String? {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let err = json["error"] as? [String: Any],
           let msg = err["message"] as? String {
            return msg
        }
        let raw = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : String(raw.prefix(160))
    }

    func testConnection() async throws -> String {
        return try await chat(
            systemPrompt: "连接测试。",
            userPrompt: "只回复“连接成功”。",
            temperature: 0.2,
            maxTokens: 256
        )
    }

    private var supportsJsonObjectFormat: Bool {
        guard let host = endpointURL?.host?.lowercased() else { return false }
        return host.contains("deepseek.com")
            || host.contains("openai.com")
            || host.contains("siliconflow.cn")
            || host.contains("bigmodel.cn")
    }

    private var isLikelyReasoningModel: Bool {
        let m = modelName.lowercased()
        let markers = ["reasoner", "r1", "think", "qwen3", "gemini-2.5", "gemini-3", "glm-z1", "glm-4.5", "o1", "o3", "o4", "gpt-5"]
        return markers.contains { m.contains($0) }
    }

    private var shouldOmitTemperature: Bool {
        let m = modelName.lowercased()
        return m.contains("deepseek-reasoner")
            || m.hasPrefix("o1")
            || m.hasPrefix("o3")
            || m.hasPrefix("o4")
            || m.contains("gpt-5")
    }

    private func chat(
        systemPrompt: String,
        userPrompt: String,
        temperature: Double = 0.8,
        maxTokens: Int = 512,
        timeout: TimeInterval = 45,
        expectJsonObject: Bool = false
    ) async throws -> String {
        let key = apiKey
        guard !key.isEmpty else { throw ServiceError.missingApiKey }
        guard let url = endpointURL else { throw ServiceError.invalidEndpoint }

        let reasoningModel = isLikelyReasoningModel
        let effectiveMaxTokens = reasoningModel ? max(maxTokens, 2048) : maxTokens

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = reasoningModel ? max(timeout, 90) : timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("MicroActionApp/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")

        var payload: [String: Any] = [
            "model": modelName,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ],
            "max_tokens": effectiveMaxTokens
        ]
        if !shouldOmitTemperature {
            payload["temperature"] = temperature
        }
        if expectJsonObject && supportsJsonObjectFormat && !reasoningModel {
            payload["response_format"] = ["type": "json_object"]
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ServiceError.httpError(-1) }
        guard http.statusCode == 200 else {
            throw ServiceError.httpError(http.statusCode, extractServerErrorMessage(from: data))
        }

        return try parseChatCompletionResponse(data: data)
    }

    private func parseChatCompletionResponse(data: Data) throws -> String {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            let rawText = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if rawText.isEmpty {
                throw ServiceError.emptyDiagnostic("AI 返回空响应体（0 字节）")
            }
            throw ServiceError.emptyDiagnostic("AI 返回非 JSON 内容：\(String(rawText.prefix(120)))")
        }

        // 1. 先检查 HTTP 200 内嵌业务错误（常见于中转站/聚合平台余额不足、限流或模型名无效）
        if let errObj = root["error"] as? [String: Any] {
            let msg = (errObj["message"] as? String) ?? (errObj["msg"] as? String) ?? "服务返回未知错误"
            throw ServiceError.httpError(200, msg)
        }
        if let errStr = root["error"] as? String, !errStr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ServiceError.httpError(200, errStr)
        }
        if let codeNum = root["code"] as? Int, codeNum != 0 && codeNum != 200 {
            let msg = (root["msg"] as? String) ?? (root["message"] as? String) ?? "业务错误码 \(codeNum)"
            throw ServiceError.httpError(200, msg)
        }

        let choices = root["choices"] as? [[String: Any]]
        let firstChoice = choices?.first
        let message = firstChoice?["message"] as? [String: Any]
        let finishReason = (firstChoice?["finish_reason"] as? String) ?? ""

        // 2. 提取兼容格式正文（String / 分块数组 / legacy choices[0].text）
        var rawContent = ""
        if let str = message?["content"] as? String {
            rawContent = str
        } else if let parts = message?["content"] as? [[String: Any]] {
            rawContent = parts.compactMap { part in
                (part["text"] as? String) ?? (part["content"] as? String)
            }.joined()
        } else if let legacyText = firstChoice?["text"] as? String {
            rawContent = legacyText
        }

        let hadOpenThinkTag = rawContent.contains("<think>")
        var cleanedContent = rawContent.trimmingCharacters(in: .whitespacesAndNewlines)
        if let thinkRange = cleanedContent.range(of: "<think>[\\s\\S]*?</think>", options: .regularExpression) {
            cleanedContent.removeSubrange(thinkRange)
            cleanedContent = cleanedContent.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        // 若存在未闭合的 <think> 标签，截掉其后纯思考残片，严禁把未闭合思考内容当作正式答案
        if let unclosedThink = cleanedContent.range(of: "<think>[\\s\\S]*$", options: .regularExpression) {
            cleanedContent.removeSubrange(unclosedThink)
            cleanedContent = cleanedContent.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        if !cleanedContent.isEmpty {
            return cleanedContent
        }

        // 3. 精准诊断空正文原因（绝不静默兜底）
        if let refusal = (message?["refusal"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !refusal.isEmpty {
            throw ServiceError.emptyDiagnostic("AI 拒绝生成：\(refusal)")
        }
        let reasoningText = (message?["reasoning_content"] as? String)
            ?? (message?["reasoning"] as? String)
            ?? ""
        let hasReasoning = !reasoningText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hadOpenThinkTag

        if finishReason == "length" && hasReasoning {
            throw ServiceError.emptyDiagnostic("AI 模型将输出额度全部用于思考过程导致正文为空（finish_reason=length），建议在设置中改用非思考模型（如 deepseek-chat / qwen-turbo / glm-4-flash）")
        }
        if finishReason == "content_filter" {
            throw ServiceError.emptyDiagnostic("AI 响应被服务端安全策略过滤（finish_reason=content_filter）")
        }
        if finishReason == "length" {
            throw ServiceError.emptyDiagnostic("AI 响应被截断且无正文（finish_reason=length，模型 \(modelName)）")
        }

        let rawSnippet = String((String(data: data, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(120))
        let frLabel = finishReason.isEmpty ? "none" : finishReason
        throw ServiceError.emptyDiagnostic("AI 正文为空（finish_reason=\(frLabel)，摘要：\(rawSnippet)）")
    }

    private func stripCodeFences(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let thinkRange = text.range(of: "<think>[\\s\\S]*?</think>", options: .regularExpression) {
            text.removeSubrange(thinkRange)
            text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if text.hasPrefix("```json") {
            text = String(text.dropFirst(7))
        } else if text.hasPrefix("```") {
            text = String(text.dropFirst(3))
        }
        if text.hasSuffix("```") {
            text = String(text.dropLast(3))
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let braceIdx = text.firstIndex(of: "{")
        let bracketIdx = text.firstIndex(of: "[")
        if let b = bracketIdx,
           (braceIdx == nil || b < braceIdx!),
           let endB = text.lastIndex(of: "]"),
           b <= endB {
            return String(text[b...endB])
        }
        if let firstBrace = braceIdx,
           let lastBrace = text.lastIndex(of: "}"),
           firstBrace <= lastBrace {
            return String(text[firstBrace...lastBrace])
        }
        return text
    }

    // 统一精简系统前缀（固定前缀吃满 Prefix Context Caching，大幅降低输入成本）
    private static let sharedRolePrefix = "你是微步行动教练，口吻温柔克制有趣、绝不说教内卷，禁用表情符号。"

    private static let birdPoseByIndex: [String] = [
        "CanopyBirdCheer",
        "CanopyBirdClap",
        "CanopyBirdTea",
        "CanopyBirdNap",
        "CanopyBirdStamp",
        "CanopyBirdCelebrateL3",
        "CanopyBirdCurious",
        "CanopyBirdBlush",
        "CanopyBirdSing",
        "CanopyBirdFortune",
        "CanopyBirdTickle",
        "CanopyBirdBreathe"
    ]

    private static let birdIntentByIndex: [String] = [
        "shrink",
        "celebrate",
        "breathe",
        "softReset",
        "compassionBreak"
    ]

    /// 1. AI 专属夸夸官（精简高密度中文，<=28字）
    func generatePersonalizedCelebration(actionTitle: String, persona: AiCelebrationPersona) async throws -> String {
        let cleanTitle = sanitizeField(actionTitle, maxLen: 28)
        let styleHint: String
        switch persona {
        case .sweetBestie: styleHint = "嘴甜高情商夸夸，紧扣此事<=26字纯正文。"
        case .tsundereRoast: styleHint = "嘴硬心软傲娇轻调侃再狠夸，紧扣此事<=26字纯正文。"
        case .domineeringCeo: styleHint = "反差萌霸总宠溺肯定不油腻，紧扣此事<=26字纯正文。"
        case .coldJokeMaster: styleHint = "冷笑话大师紧扣此事写一问一答<=30字纯正文。"
        }

        let raw = try await chat(
            systemPrompt: Self.sharedRolePrefix + styleHint,
            userPrompt: cleanTitle,
            temperature: 0.85,
            maxTokens: 120
        )
        return raw.trimmingCharacters(in: CharacterSet(charactersIn: "「」『』\"“” "))
    }

    /// 2. AI 微行动拆解（支持愿望拆步与习惯 30 秒缩小模式）
    func breakdownGoalToMicroSteps(goalTitle: String, isHabitShrink: Bool = false) async throws -> [String] {
        let cleanTitle = sanitizeField(goalTitle, maxLen: 36)
        let countRule = isHabitShrink ? "3条30秒可做" : "3~5条2分钟可做"
        let systemPrompt = Self.sharedRolePrefix
            + "把目标拆为\(countRule)具体微步，动词开头各<=16字，只返JSON数组[\"步1\",\"步2\"]。"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: cleanTitle,
            temperature: 0.65,
            maxTokens: isHabitShrink ? 180 : 260
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let steps = try? JSONDecoder().decode([String].self, from: data) else {
            throw ServiceError.invalidJSON
        }
        let filtered = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !filtered.isEmpty else { throw ServiceError.emptyResponse }
        return Array(filtered.prefix(isHabitShrink ? 3 : 5))
    }

    /// 3. 单任务 AI 深度剖析（短键 JSON 节省输出 Token）
    func analyzeSinglePlan(planName: String, subtasks: [String]) async throws -> SinglePlanDiagnosis {
        let cleanPlan = sanitizeField(planName, maxLen: 36)
        let cleanSubs = subtasks
            .map { sanitizeField($0, maxLen: 18) }
            .filter { !$0.isEmpty }
            .prefix(6)
        let systemPrompt = Self.sharedRolePrefix
            + "分析阻力，只返JSON:{\"s\":1-10,\"r\":\"阻力<=18字\",\"b\":\"卡点<=18字\",\"m\":[\"3条2分钟微步各<=16字\"],\"a\":\"日常锚点<=10字\"}"
        let subDesc = cleanSubs.isEmpty ? "无" : cleanSubs.joined(separator: "、")
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: "\(cleanPlan)|子步:\(subDesc)",
            temperature: 0.55,
            maxTokens: 320,
            expectJsonObject: true
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }
        if let legacy = try? JSONDecoder().decode(SinglePlanDiagnosis.self, from: data) {
            return legacy
        }
        struct CompactDiagnosis: Decodable {
            let s: Int
            let r: String
            let b: String
            let m: [String]
            let a: String
        }
        guard let c = try? JSONDecoder().decode(CompactDiagnosis.self, from: data) else {
            throw ServiceError.invalidJSON
        }
        return SinglePlanDiagnosis(
            difficultyScore: min(10, max(1, c.s)),
            difficultyReason: c.r,
            likelyBlocker: c.b,
            microSteps: Array(c.m.prefix(4)),
            suggestedAnchor: c.a
        )
    }

    /// 4. 全周期数据洞察（本地已计算 habitRank，不再让 LLM 浪费输出 Token 复读）
    func analyzeOverview(
        compactSummary: String,
        localHabitRank: [AiAnalyticsReport.HabitRank]
    ) async throws -> AiAnalyticsReport {
        let cleanSummary = sanitizeField(compactSummary, maxLen: 480)
        let systemPrompt = Self.sharedRolePrefix
            + "按数据做零愧疚肯定复盘，只返JSON:{\"sum\":\"30~50字肯定画像\",\"hi\":[\"2条亮点<=16字\"],\"bn\":[\"2条降阻点<=16字\"],\"act\":[\"3条2分钟微步<=20字\"],\"dim\":[健康,家庭,事业,学习,休闲,财富0-10整数6位]}"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: cleanSummary,
            temperature: 0.5,
            maxTokens: 480,
            expectJsonObject: true
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }
        if let full = try? JSONDecoder().decode(AiAnalyticsReport.self, from: data) {
            return AiAnalyticsReport(
                summary: full.summary,
                habitRank: full.habitRank.isEmpty ? localHabitRank : full.habitRank,
                lifeDimensions: full.lifeDimensions,
                highlights: full.highlights,
                bottlenecks: full.bottlenecks,
                actionSuggestions: full.actionSuggestions
            )
        }
        struct CompactOverview: Decodable {
            let sum: String
            let hi: [String]?
            let bn: [String]?
            let act: [String]?
            let dim: [Int]?
        }
        guard let c = try? JSONDecoder().decode(CompactOverview.self, from: data) else {
            throw ServiceError.invalidJSON
        }
        let d = (c.dim ?? []).map { min(10, max(0, $0)) }
        let dims = AiAnalyticsReport.LifeDimensions(
            health: d.count > 0 ? d[0] : 5,
            family: d.count > 1 ? d[1] : 5,
            career: d.count > 2 ? d[2] : 5,
            learning: d.count > 3 ? d[3] : 5,
            leisure: d.count > 4 ? d[4] : 5,
            wealth: d.count > 5 ? d[5] : 5
        )
        return AiAnalyticsReport(
            summary: c.sum,
            habitRank: localHabitRank,
            lifeDimensions: dims,
            highlights: c.hi,
            bottlenecks: c.bn,
            actionSuggestions: c.act
        )
    }

    /// 5. 小圆雀 AI 情绪状态雷达（数字姿态索引 + 短键 JSON，支持可选昨日真实行动）
    func analyzeUserStateForBird(
        ongoingNames: [String],
        staleCount: Int,
        todayShines: Int,
        periodLabel: String,
        energyLabel: String,
        habitContext: String = "",
        yesterdayRealWin: String? = nil
    ) async throws -> BirdMoodRadarResult {
        let cleanYesterdayWin = yesterdayRealWin.map { sanitizeField($0, maxLen: 20) }.flatMap { $0.isEmpty ? nil : $0 }
        let yesterdayHint = cleanYesterdayWin != nil ? "，可轻提昨日实做" : ""
        let systemPrompt = Self.sharedRolePrefix
            + "作为老友小圆雀感知近况(不催打卡\(yesterdayHint))，只返JSON:{\"s\":\"4~6字标签\",\"p\":1-12姿态(1欢呼2鼓掌3喝茶4小憩5盖章6大庆7好奇8害羞9欢唱10抽签11偷笑12呼吸),\"w\":\"14~28字轻关怀\",\"a\":\"4~7字按钮\",\"i\":1-5意图(1拆小2庆祝3呼吸4轻重启5自怀)}"
        let cleanSamples = ongoingNames.prefix(4).map { sanitizeField($0, maxLen: 16) }.filter { !$0.isEmpty }
        let samplePlans = cleanSamples.isEmpty ? "无" : cleanSamples.joined(separator: ",")
        let cleanHabit = sanitizeField(habitContext, maxLen: 48)
        let habitSuffix = cleanHabit.isEmpty ? "" : "|习:\(cleanHabit)"
        let winSuffix = cleanYesterdayWin.map { "|昨:\($0)" } ?? ""
        let userPrompt = "\(sanitizeField(periodLabel, maxLen: 6))|电:\(sanitizeField(energyLabel, maxLen: 6))|今:\(todayShines)|停3天+:\(staleCount)|\(samplePlans)\(habitSuffix)\(winSuffix)"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.55,
            maxTokens: 200,
            expectJsonObject: true
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }
        if let legacy = try? JSONDecoder().decode(BirdMoodRadarResult.self, from: data) {
            return legacy
        }
        struct CompactRadar: Decodable {
            let s: String
            let p: Int
            let w: String
            let a: String
            let i: Int
        }
        guard let c = try? JSONDecoder().decode(CompactRadar.self, from: data) else {
            throw ServiceError.invalidJSON
        }
        let poseIdx = max(0, min(Self.birdPoseByIndex.count - 1, c.p - 1))
        let intentIdx = max(0, min(Self.birdIntentByIndex.count - 1, c.i - 1))
        return BirdMoodRadarResult(
            statusLabel: c.s,
            poseRaw: Self.birdPoseByIndex[poseIdx],
            whisper: c.w,
            actionTitle: c.a,
            actionIntent: Self.birdIntentByIndex[intentIdx]
        )
    }

    /// 6. 小圆雀「在路上 · 反自我否定」倾诉卸压对话（短键 JSON + 严格长度截断）
    func gentleVentingReply(
        userText: String,
        ongoingPlans: [String],
        todayShines: Int,
        habitContext: String = "",
        recentTurns: [String] = []
    ) async throws -> BirdVentingReply {
        let systemPrompt = Self.sharedRolePrefix
            + "先温和接住反对自责(允许留白)。若对方难过或很累，用天气波动共情并给休息或照顾动作，不强推任务。只返JSON:{\"e\":\"35~70字共情\",\"t\":\"10~18字微步或休息\",\"p\":\"匹配愿望原名或null\"}"
        let cleanUserText = sanitizeField(userText, maxLen: 180)
        let cleanPlans = ongoingPlans.prefix(5).map { sanitizeField($0, maxLen: 16) }.filter { !$0.isEmpty }
        let listText = cleanPlans.isEmpty ? "无" : cleanPlans.joined(separator: "、")
        let cleanHabit = sanitizeField(habitContext, maxLen: 40)
        let habitSuffix = cleanHabit.isEmpty ? "" : "|习:\(cleanHabit)"
        let cleanTurns = recentTurns
            .map { sanitizeField($0, maxLen: 45) }
            .filter { !$0.isEmpty }
            .suffix(2)
        let turnsSuffix = cleanTurns.isEmpty ? "" : "|近话:\(cleanTurns.joined(separator: "/"))"
        let userPrompt = "诉:\(cleanUserText)|今:\(todayShines)步|愿:\(listText)\(habitSuffix)\(turnsSuffix)"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.72,
            maxTokens: 280,
            expectJsonObject: true
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }
        if let legacy = try? JSONDecoder().decode(BirdVentingReply.self, from: data) {
            return BirdVentingReply(
                empathy: stripBannedEmojis(legacy.empathy),
                tinyStep: stripBannedEmojis(legacy.tinyStep),
                matchedPlanName: cleanOptionalAiText(legacy.matchedPlanName)
            )
        }
        struct CompactVenting: Decodable {
            let e: String
            let t: String
            let p: String?
        }
        guard let c = try? JSONDecoder().decode(CompactVenting.self, from: data) else {
            throw ServiceError.invalidJSON
        }
        return BirdVentingReply(
            empathy: stripBannedEmojis(c.e),
            tinyStep: stripBannedEmojis(c.t),
            matchedPlanName: cleanOptionalAiText(c.p)
        )
    }

    /// 7. 常温降档器：把高门槛愿望降档为 35°C 可轻松完成的常温迷你版（仅在已配个人 API Key 时按需调用）
    func suggestWarmthDowngrade(planName: String, originSpark: String?) async throws -> [String] {
        let cleanTitle = sanitizeField(planName, maxLen: 36)
        let sparkHint = originSpark.map { sanitizeField($0, maxLen: 36) }.flatMap { $0.isEmpty ? nil : $0 } ?? "无"
        let systemPrompt = Self.sharedRolePrefix
            + "把偏重愿望降档为3条35°C常温迷你版，保留初心减小体量各<=18字，只返JSON数组[\"迷你1\",\"迷你2\",\"迷你3\"]。"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: "原:\(cleanTitle)|初心:\(sparkHint)",
            temperature: 0.70,
            maxTokens: 180
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8),
              let items = try? JSONDecoder().decode([String].self, from: data) else {
            throw ServiceError.invalidJSON
        }
        let filtered = items.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !filtered.isEmpty else { throw ServiceError.emptyResponse }
        return Array(filtered.prefix(3))
    }

    // MARK: - Build 20：全链路零兜底 AI 增强能力（非推理模型 16s 短超时，严格白名单解析）

    private static let enhancementShortTimeout: TimeInterval = 16
    private static let bannedAiEmojis: Set<Character> = Set("\u{2728}\u{2B50}\u{2605}\u{1F31F}\u{1F4AB}\u{1F389}\u{1F38A}\u{1F440}\u{1F525}")

    private func stripBannedEmojis(_ raw: String) -> String {
        String(raw.filter { !Self.bannedAiEmojis.contains($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func cleanOptionalAiText(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = stripBannedEmojis(raw)
        guard !trimmed.isEmpty else { return nil }
        let lower = trimmed.lowercased()
        if lower == "null" || lower == "nil" || lower == "none" || trimmed == "无" || trimmed == "无。" {
            return nil
        }
        return trimmed
    }

    private func sanitizeField(_ raw: String, maxLen: Int) -> String {
        let cleaned = raw
            .replacingOccurrences(of: "|", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > maxLen else { return cleaned }
        return String(cleaned.prefix(maxLen))
    }

    private enum FlexibleIndexValue: Decodable {
        case int(Int)
        case string(String)

        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let v = try? c.decode(Int.self) {
                self = .int(v)
            } else if let s = try? c.decode(String.self) {
                self = .string(s)
            } else {
                throw DecodingError.typeMismatch(
                    Int.self,
                    .init(codingPath: decoder.codingPath, debugDescription: "Expected Int or String index")
                )
            }
        }

        var resolvedInt: Int? {
            switch self {
            case .int(let v):
                return v
            case .string(let s):
                return Int(s.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
    }

    /// 8. 行动舞台 AI 轻重排：本地短序号 1...N 映射真实 UUID（彻底免传 36 位长 ID）并校验 Top 3
    func rerankNowActions(
        candidates: [(id: String, title: String, kindLabel: String, meta: String)],
        moodLabel: String,
        energyLabel: String,
        periodLabel: String
    ) async throws -> [AiNowRerankItem] {
        guard !candidates.isEmpty else { return [] }
        let limited = Array(candidates.prefix(12))
        var indexToId: [Int: String] = [:]
        var lines: [String] = []
        lines.reserveCapacity(limited.count)
        for (offset, item) in limited.enumerated() {
            let idx = offset + 1
            indexToId[idx] = item.id
            let kind = sanitizeField(item.kindLabel, maxLen: 4)
            let title = sanitizeField(item.title, maxLen: 22)
            let meta = sanitizeField(item.meta, maxLen: 18)
            lines.append(meta.isEmpty ? "\(idx)|\(kind)|\(title)" : "\(idx)|\(kind)|\(title)|\(meta)")
        }

        let systemPrompt = Self.sharedRolePrefix
            + "按状态从候选编号选最顺手Top3(不足3项全排)，严禁编造编号。只返JSON:{\"items\":[{\"i\":编号整数,\"r\":\"<=14字理由\",\"s\":\"<=14字30秒起手步或null\"}]}"
        let userPrompt = "\(sanitizeField(periodLabel, maxLen: 6)) \(sanitizeField(energyLabel, maxLen: 6)) \(sanitizeField(moodLabel, maxLen: 10))\n\(lines.joined(separator: "\n"))"

        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.35,
            maxTokens: 220,
            timeout: Self.enhancementShortTimeout,
            expectJsonObject: true
        )
        return try parseRerankNowResponse(raw, indexToId: indexToId)
    }

    /// 供单元测试与主路径共用：将短序号映射回真实 UUID，越界或重复编号严格丢弃
    func parseRerankNowResponse(_ raw: String, indexToId: [Int: String]) throws -> [AiNowRerankItem] {
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }

        struct CompactItem: Decodable {
            let i: FlexibleIndexValue?
            let id: FlexibleIndexValue?
            let r: String?
            let reason: String?
            let s: String?
            let micro_step: String?
        }
        struct CompactWrapper: Decodable {
            let items: [CompactItem]
        }

        let decodedItems: [CompactItem]
        if let wrapper = try? JSONDecoder().decode(CompactWrapper.self, from: data) {
            decodedItems = wrapper.items
        } else if let direct = try? JSONDecoder().decode([CompactItem].self, from: data) {
            decodedItems = direct
        } else {
            throw ServiceError.invalidJSON
        }

        var seenIds = Set<String>()
        var result: [AiNowRerankItem] = []
        for item in decodedItems {
            guard let num = (item.i ?? item.id)?.resolvedInt,
                  let realId = indexToId[num],
                  seenIds.insert(realId).inserted else { continue }
            let rawReason = stripBannedEmojis(item.r ?? item.reason ?? "")
            guard !rawReason.isEmpty else { continue }
            let cleanReason = String(rawReason.prefix(14))
            let cleanStep = cleanOptionalAiText(item.s ?? item.micro_step).map { String($0.prefix(14)) }
            result.append(AiNowRerankItem(id: realId, reason: cleanReason, microStep: cleanStep))
            if result.count >= 3 { break }
        }

        guard !result.isEmpty else { throw ServiceError.invalidJSON }
        return result
    }

    /// 9. 明日安排 AI 挑选：本地短序号 1...N 映射真实 UUID 选 1...capacity 项
    func selectTomorrowPlans(
        pool: [(id: String, title: String, meta: String)],
        capacity: Int,
        energyLabel: String,
        todayCarryoverCount: Int
    ) async throws -> AiTomorrowPickResult {
        guard !pool.isEmpty, capacity > 0 else { throw ServiceError.emptyResponse }
        let limited = Array(pool.prefix(16))
        let safeCapacity = min(capacity, limited.count)
        var indexToId: [Int: String] = [:]
        var lines: [String] = []
        lines.reserveCapacity(limited.count)
        for (offset, item) in limited.enumerated() {
            let idx = offset + 1
            indexToId[idx] = item.id
            let title = sanitizeField(item.title, maxLen: 22)
            let meta = sanitizeField(item.meta, maxLen: 18)
            lines.append(meta.isEmpty ? "\(idx)|\(title)" : "\(idx)|\(title)|\(meta)")
        }

        let systemPrompt = Self.sharedRolePrefix
            + "从候选编号选1到\(safeCapacity)件明日轻事，严禁编造编号。只返JSON:{\"picks\":[{\"i\":编号整数,\"r\":\"<=14字理由\"}],\"sum\":\"<=22字总评\"}"
        let userPrompt = "选\(safeCapacity)件 \(sanitizeField(energyLabel, maxLen: 6)) 今未完\(todayCarryoverCount)\n\(lines.joined(separator: "\n"))"

        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.4,
            maxTokens: 240,
            timeout: Self.enhancementShortTimeout,
            expectJsonObject: true
        )
        return try parseSelectTomorrowResponse(raw, indexToId: indexToId, safeCapacity: safeCapacity)
    }

    /// 供单元测试与主路径共用：将短序号映射回真实 UUID 并按 safeCapacity 与白名单校验
    func parseSelectTomorrowResponse(
        _ raw: String,
        indexToId: [Int: String],
        safeCapacity: Int
    ) throws -> AiTomorrowPickResult {
        guard safeCapacity > 0 else { throw ServiceError.invalidJSON }
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }

        struct CompactPick: Decodable {
            let i: FlexibleIndexValue?
            let id: FlexibleIndexValue?
            let r: String?
            let reason: String?
        }
        struct CompactTomorrow: Decodable {
            let picks: [CompactPick]
            let sum: String?
            let summary: String?
        }
        guard let decoded = try? JSONDecoder().decode(CompactTomorrow.self, from: data) else {
            throw ServiceError.invalidJSON
        }

        var seenIds = Set<String>()
        var picks: [AiTomorrowPickItem] = []
        for item in decoded.picks {
            guard let num = (item.i ?? item.id)?.resolvedInt,
                  let realId = indexToId[num],
                  seenIds.insert(realId).inserted else { continue }
            let rawReason = stripBannedEmojis(item.r ?? item.reason ?? "")
            guard !rawReason.isEmpty else { continue }
            picks.append(AiTomorrowPickItem(id: realId, reason: String(rawReason.prefix(14))))
            if picks.count >= safeCapacity { break }
        }

        let rawSum = stripBannedEmojis(decoded.sum ?? decoded.summary ?? "")
        guard !picks.isEmpty, !rawSum.isEmpty else {
            throw ServiceError.invalidJSON
        }
        return AiTomorrowPickResult(picks: picks, summary: String(rawSum.prefix(22)))
    }

    /// 10. PAM 排障卡 AI 针对性 30 秒微步建议
    func suggestTroubleshootMicroSteps(
        targetTitle: String,
        stageLabel: String,
        blockerHint: String? = nil
    ) async throws -> AiTroubleshootStepsResult {
        let cleanTitle = sanitizeField(targetTitle, maxLen: 36)
        guard !cleanTitle.isEmpty else { throw ServiceError.emptyResponse }
        let cleanStage = sanitizeField(stageLabel, maxLen: 12)
        let cleanHint = blockerHint.map { sanitizeField($0, maxLen: 64) }.flatMap { $0.isEmpty ? nil : $0 }

        let systemPrompt = Self.sharedRolePrefix
            + "针对任务与卡点给零压力排障。只返JSON:{\"d\":\"<=20字温和诊断\",\"s\":[\"3条紧扣任务名的30秒微步各<=16字\"],\"a\":\"<=10字顺手日常动作\"}"
        let hintSuffix = cleanHint.map { "|\($0)" } ?? ""
        let userPrompt = "\(cleanTitle)|卡点:\(cleanStage)\(hintSuffix)"

        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.55,
            maxTokens: 260,
            timeout: Self.enhancementShortTimeout,
            expectJsonObject: true
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }

        if let full = try? JSONDecoder().decode(AiTroubleshootStepsResult.self, from: data) {
            let steps = full.microSteps.compactMap { cleanOptionalAiText($0) }.prefix(3).map { String($0.prefix(16)) }
            let diag = stripBannedEmojis(full.diagnosis)
            let daily = stripBannedEmojis(full.dailyAction)
            guard !diag.isEmpty, !steps.isEmpty, !daily.isEmpty else { throw ServiceError.invalidJSON }
            return AiTroubleshootStepsResult(
                diagnosis: String(diag.prefix(20)),
                microSteps: steps,
                dailyAction: String(daily.prefix(10))
            )
        }

        struct CompactTroubleshoot: Decodable {
            let d: String
            let s: [String]
            let a: String
        }
        guard let c = try? JSONDecoder().decode(CompactTroubleshoot.self, from: data) else {
            throw ServiceError.invalidJSON
        }
        let diag = stripBannedEmojis(c.d)
        let steps = c.s.compactMap { cleanOptionalAiText($0) }.prefix(3).map { String($0.prefix(16)) }
        let daily = stripBannedEmojis(c.a)
        guard !diag.isEmpty, !steps.isEmpty, !daily.isEmpty else { throw ServiceError.invalidJSON }
        return AiTroubleshootStepsResult(
            diagnosis: String(diag.prefix(20)),
            microSteps: steps,
            dailyAction: String(daily.prefix(10))
        )
    }

    /// 11. 低电量森林庇护所 AI 温情关怀（按 isEvening 严格区分白天歇息与晚间收尾；todayDone 为空时严禁虚构完成了事）
    func generateLowEnergyGoodnightCare(
        todayDone: [String],
        moodLabel: String,
        hour: Int,
        isEvening: Bool = true
    ) async throws -> AiGoodnightCareResult {
        let cleanDone = todayDone.prefix(4).map { sanitizeField($0, maxLen: 16) }.filter { !$0.isEmpty }
        let cleanMood = sanitizeField(moodLabel, maxLen: 12)
        let doneSummary = cleanDone.isEmpty ? "0件" : cleanDone.joined(separator: "、")
        let emptyGuard = cleanDone.isEmpty ? "今日0完成，严禁虚构完成任何事！只肯定照顾自己与休息。" : "结合今日实做温柔肯定，不催未做。"

        let systemPrompt: String
        let userPrompt: String
        if isEvening {
            systemPrompt = Self.sharedRolePrefix
                + emptyGuard
                + "只返JSON:{\"h\":\"<=14字晚安短题\",\"c\":\"<=36字温情收尾语\",\"t\":\"<=14字休息印章名\"}"
            userPrompt = "晚间\(hour)点|\(cleanMood)|今做:\(doneSummary)"
        } else {
            systemPrompt = Self.sharedRolePrefix
                + "白天低电量歇息，禁用「晚安」「早点睡」「睡吧」「今晚」！"
                + emptyGuard
                + "只返JSON:{\"h\":\"<=14字白天短题\",\"c\":\"<=28字温和肯定加轻伴建议\",\"t\":\"<=14字歇息印章名\"}"
            userPrompt = "白天\(hour)点|\(cleanMood)|今做:\(doneSummary)"
        }

        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.65,
            maxTokens: 180,
            timeout: Self.enhancementShortTimeout,
            expectJsonObject: true
        )
        return try parseLowEnergyGoodnightCareResponse(raw, isEvening: isEvening)
    }

    /// 供单元测试与主路径共用：严格校验昼夜词汇边界与长度约束，绝不兜底
    func parseLowEnergyGoodnightCareResponse(_ raw: String, isEvening: Bool) throws -> AiGoodnightCareResult {
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }
        let careMaxLength = isEvening ? 36 : 28

        let resolved: AiGoodnightCareResult
        if let full = try? JSONDecoder().decode(AiGoodnightCareResult.self, from: data) {
            let h = stripBannedEmojis(full.headline)
            let c = stripBannedEmojis(full.careLine)
            let t = stripBannedEmojis(full.stampTitle)
            guard !h.isEmpty, !c.isEmpty, !t.isEmpty else { throw ServiceError.invalidJSON }
            resolved = AiGoodnightCareResult(
                headline: String(h.prefix(14)),
                careLine: String(c.prefix(careMaxLength)),
                stampTitle: String(t.prefix(14))
            )
        } else {
            struct CompactGoodnight: Decodable {
                let h: String
                let c: String
                let t: String
            }
            guard let decoded = try? JSONDecoder().decode(CompactGoodnight.self, from: data) else {
                throw ServiceError.invalidJSON
            }
            let h = stripBannedEmojis(decoded.h)
            let c = stripBannedEmojis(decoded.c)
            let t = stripBannedEmojis(decoded.t)
            guard !h.isEmpty, !c.isEmpty, !t.isEmpty else { throw ServiceError.invalidJSON }
            resolved = AiGoodnightCareResult(
                headline: String(h.prefix(14)),
                careLine: String(c.prefix(careMaxLength)),
                stampTitle: String(t.prefix(14))
            )
        }

        if !isEvening {
            let forbiddenNightTerms = ["晚安", "早点睡", "睡吧", "今晚"]
            let combined = resolved.headline + resolved.careLine + resolved.stampTitle
            if forbiddenNightTerms.contains(where: { combined.contains($0) }) {
                throw ServiceError.invalidJSON
            }
        }
        return resolved
    }

    /// 12. 情绪天气关怀卡 AI 轻语（先接重量再谈天气波动，<=32 字）
    func generateEmotionWeatherWhisper(
        emotionTitle: String,
        weatherLabel: String,
        recentWeatherSummary: String? = nil
    ) async throws -> String {
        let cleanEmotion = sanitizeField(emotionTitle, maxLen: 14)
        let cleanWeather = sanitizeField(weatherLabel, maxLen: 10)
        guard !cleanEmotion.isEmpty, !cleanWeather.isEmpty else { throw ServiceError.emptyResponse }

        let systemPrompt = Self.sharedRolePrefix
            + "先接住当下情绪重量，再引出情绪如天气(\(cleanWeather))会流动变化，不催行动，<=32字纯正文。"
        let summarySuffix = recentWeatherSummary
            .map { sanitizeField($0, maxLen: 32) }
            .flatMap { $0.isEmpty ? nil : "|\($0)" } ?? ""
        let userPrompt = "\(cleanEmotion) \(cleanWeather)\(summarySuffix)"

        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.72,
            maxTokens: 120,
            timeout: Self.enhancementShortTimeout
        )
        let cleaned = stripBannedEmojis(raw)
            .trimmingCharacters(in: CharacterSet(charactersIn: "「」『』\"“” \n\r"))
        guard !cleaned.isEmpty else { throw ServiceError.emptyResponse }
        return cleaned.count > 32 ? String(cleaned.prefix(32)) : cleaned
    }

    /// 13. 情绪手记福格 4 招化解 AI 轻引导（零兜底校验）
    func generateMoodFoggRelief(
        emotionTitle: String,
        weatherLabel: String,
        reasonTags: [String],
        reasonText: String,
        preferredStrategy: MoodFoggStrategy? = nil,
        deskPlanHints: [String] = []
    ) async throws -> AiMoodFoggReliefResult {
        let cleanEmotion = sanitizeField(emotionTitle, maxLen: 12)
        let cleanWeather = sanitizeField(weatherLabel, maxLen: 12)
        let cleanTags = reasonTags
            .map { sanitizeField($0, maxLen: 16) }
            .filter { !$0.isEmpty }
        let cleanReason = sanitizeField(reasonText, maxLen: 120)

        guard !cleanEmotion.isEmpty, !cleanWeather.isEmpty,
              (!cleanTags.isEmpty || !cleanReason.isEmpty) else {
            throw ServiceError.emptyResponse
        }

        let tagsJoined = cleanTags.joined(separator: "、")
        let combinedReason: String
        if !tagsJoined.isEmpty && !cleanReason.isEmpty {
            combinedReason = "\(tagsJoined)；\(cleanReason)"
        } else {
            combinedReason = tagsJoined.isEmpty ? cleanReason : tagsJoined
        }

        let systemPrompt = Self.sharedRolePrefix
            + "不做医学诊断。针对坏心情原因先轻共情，再按福格行为模型选1招最轻化解(1情绪珍珠2缩成30秒微步3隔开诱因4低电量照顾)。只返JSON:{\"e\":\"<=34字共情\",\"l\":1-4,\"a\":\"<=16字触发时机(策略4可空)\",\"b\":\"<=20字30秒微小行动\",\"c\":\"<=16字即时温柔庆祝\",\"t\":[\"2条备选轻步各<=18字\"]}"

        let strategySuffix = preferredStrategy.map { "|向:\($0.rawValue)" } ?? ""
        let hints = deskPlanHints
            .map { sanitizeField($0, maxLen: 12) }
            .filter { !$0.isEmpty }
        let hintsSuffix = hints.isEmpty ? "" : "|事:\(hints.prefix(3).joined(separator: ","))"
        let userPrompt = "态:\(cleanEmotion)/\(cleanWeather)|因:\(combinedReason)\(strategySuffix)\(hintsSuffix)"

        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.60,
            maxTokens: 300,
            timeout: Self.enhancementShortTimeout,
            expectJsonObject: true
        )
        return try parseMoodFoggReliefResponse(raw)
    }

    /// 供单元测试与主路径共用：严格校验情绪手记福格化解 JSON 响应，零兜底
    func parseMoodFoggReliefResponse(_ raw: String) throws -> AiMoodFoggReliefResult {
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }

        struct CompactMoodRelief: Decodable {
            let e: String?
            let l: FlexibleIndexValue?
            let a: String?
            let b: String?
            let c: String?
            let t: [String]?
        }

        guard let decoded = try? JSONDecoder().decode(CompactMoodRelief.self, from: data),
              let strategyCode = decoded.l?.resolvedInt,
              let strategy = MoodFoggStrategy(rawValue: strategyCode) else {
            throw ServiceError.invalidJSON
        }

        guard let empathy = cleanOptionalAiText(decoded.e).map({ String($0.prefix(34)) }),
              let tinyBehavior = cleanOptionalAiText(decoded.b).map({ String($0.prefix(20)) }),
              let celebrationCue = cleanOptionalAiText(decoded.c).map({ String($0.prefix(16)) }) else {
            throw ServiceError.invalidJSON
        }
        let anchorCue = cleanOptionalAiText(decoded.a).map { String($0.prefix(16)) }
        let alternativeSteps = Array(
            (decoded.t ?? [])
                .compactMap { cleanOptionalAiText($0) }
                .map { String($0.prefix(18)) }
                .prefix(2)
        )

        if (strategy == .pearlHabit || strategy == .untanglePrompt),
           (anchorCue?.isEmpty ?? true) {
            throw ServiceError.invalidJSON
        }

        return AiMoodFoggReliefResult(
            empathy: empathy,
            recommendedStrategy: strategy,
            anchorCue: anchorCue,
            tinyBehavior: tinyBehavior,
            celebrationCue: celebrationCue,
            alternativeSteps: alternativeSteps
        )
    }
}
