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
        let cleanTitle = String(actionTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
        let styleHint: String
        switch persona {
        case .sweetBestie: styleHint = "人设：嘴甜高情商夸夸官。紧扣此事写1句一眼记住的中文彩虹屁，<=26字，纯正文无引号。"
        case .tsundereRoast: styleHint = "人设：嘴硬心软傲娇吐槽。先轻调侃再狠夸，紧扣此事，<=26字，纯正文无引号。"
        case .domineeringCeo: styleHint = "人设：反差萌霸总宠溺肯定。趣味不油腻，紧扣此事，<=26字，纯正文无引号。"
        case .coldJokeMaster: styleHint = "人设：中文冷笑话大师。紧扣此事写1条一问一答中文短冷笑话，<=30字，纯正文无引号。"
        }

        let raw = try await chat(
            systemPrompt: Self.sharedRolePrefix + styleHint,
            userPrompt: cleanTitle,
            temperature: 0.85,
            maxTokens: 512
        )
        return raw.trimmingCharacters(in: CharacterSet(charactersIn: "「」『』\"“” "))
    }

    /// 2. AI 微行动拆解（支持愿望拆步与习惯 30 秒缩小模式）
    func breakdownGoalToMicroSteps(goalTitle: String, isHabitShrink: Bool = false) async throws -> [String] {
        let cleanTitle = String(goalTitle.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48))
        let countRule = isHabitShrink ? "3条30秒可做" : "3~5条2分钟可做"
        let systemPrompt = Self.sharedRolePrefix
            + "把目标拆为\(countRule)具体微步，动词开头各<=16字，只返回JSON字符串数组如[\"步1\",\"步2\"]。"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: cleanTitle,
            temperature: 0.65,
            maxTokens: isHabitShrink ? 600 : 800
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

    /// 3. 单任务 AI 深度剖析（短键 JSON 节省 40% 输出 Token）
    func analyzeSinglePlan(planName: String, subtasks: [String]) async throws -> SinglePlanDiagnosis {
        let systemPrompt = Self.sharedRolePrefix
            + "分析愿望阻力，只返回JSON:{\"s\":1-10整数,\"r\":\"阻力<=18字\",\"b\":\"卡点<=18字\",\"m\":[\"3个2分钟微步各<=16字\"],\"a\":\"推荐生活锚点<=10字\"}"
        let subDesc = subtasks.isEmpty ? "无" : subtasks.prefix(8).joined(separator: "、")
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: "任务:\(planName)|子步:\(subDesc)",
            temperature: 0.55,
            maxTokens: 900,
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
        let systemPrompt = Self.sharedRolePrefix
            + "按数据做零愧疚肯定复盘，只返回JSON:{\"sum\":\"30~50字肯定画像\",\"hi\":[\"2条亮点<=16字\"],\"bn\":[\"2条温和降阻点<=16字\"],\"act\":[\"3条2分钟微行动<=20字\"],\"dim\":[健康,家庭,事业,学习,休闲,财富0-10整数6位]}"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: compactSummary,
            temperature: 0.5,
            maxTokens: 1400,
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

    /// 5. 小圆雀 AI 情绪状态雷达（数字姿态索引 + 短键 JSON，节省 65% Token）
    func analyzeUserStateForBird(
        ongoingNames: [String],
        staleCount: Int,
        todayShines: Int,
        periodLabel: String,
        energyLabel: String,
        habitContext: String = ""
    ) async throws -> BirdMoodRadarResult {
        let systemPrompt = Self.sharedRolePrefix
            + "作为老友小圆雀感知用户状态(允许非每日习惯与主动留白，绝不催打卡)，只返回JSON:{\"s\":\"4~6字标签\",\"p\":1-12姿态整数(1欢呼2鼓掌3喝茶4小憩5盖章6大庆7好奇8害羞9欢唱10抽签11偷笑12呼吸),\"w\":\"14~28字轻关怀\",\"a\":\"4~7字按钮文案\",\"i\":1-5意图整数(1拆小2庆祝3呼吸4轻重启5自我关怀)}"
        let samplePlans = ongoingNames.isEmpty ? "无" : ongoingNames.prefix(4).joined(separator: ",")
        let habitSuffix = habitContext.isEmpty ? "" : "|习:\(habitContext)"
        let userPrompt = "\(periodLabel)|电:\(energyLabel)|今:\(todayShines)|停3天+:\(staleCount)|\(samplePlans)\(habitSuffix)"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.55,
            maxTokens: 600,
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

    /// 6. 小圆雀「在路上 · 反自我否定」倾诉卸压对话（短键 JSON）
    func gentleVentingReply(
        userText: String,
        ongoingPlans: [String],
        todayShines: Int,
        habitContext: String = "",
        recentTurns: [String] = []
    ) async throws -> BirdVentingReply {
        let systemPrompt = Self.sharedRolePrefix
            + "像夸学步小朋友般肯定用户、反对自责(强调习惯允许留白且不必每天做到)，给出1件2分钟极小事。只返回JSON:{\"e\":\"35~70字温柔接住\",\"t\":\"10~18字唯一微步\",\"p\":\"匹配的愿望原名或null\"}"
        let listText = ongoingPlans.isEmpty ? "无" : ongoingPlans.prefix(6).joined(separator: "、")
        let habitSuffix = habitContext.isEmpty ? "" : "|习惯节奏:\(habitContext)"
        let cleanTurns = recentTurns.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.suffix(4)
        let turnsSuffix = cleanTurns.isEmpty ? "" : "|刚聊过:\(cleanTurns.joined(separator: " / "))"
        let userPrompt = "诉:\(userText)|今:\(todayShines)步|愿望:\(listText)\(habitSuffix)\(turnsSuffix)"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            temperature: 0.72,
            maxTokens: 800,
            expectJsonObject: true
        )
        let cleaned = stripCodeFences(raw)
        guard let data = cleaned.data(using: .utf8) else { throw ServiceError.invalidJSON }
        if let legacy = try? JSONDecoder().decode(BirdVentingReply.self, from: data) {
            return legacy
        }
        struct CompactVenting: Decodable {
            let e: String
            let t: String
            let p: String?
        }
        guard let c = try? JSONDecoder().decode(CompactVenting.self, from: data) else {
            throw ServiceError.invalidJSON
        }
        return BirdVentingReply(empathy: c.e, tinyStep: c.t, matchedPlanName: c.p)
    }

    /// 7. 常温降档器：把高门槛愿望降档为 35°C 可轻松完成的常温迷你版（仅在已配个人 API Key 时按需调用）
    func suggestWarmthDowngrade(planName: String, originSpark: String?) async throws -> [String] {
        let cleanTitle = String(planName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48))
        let sparkHint = (originSpark?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "无"
        let systemPrompt = Self.sharedRolePrefix
            + "把偏重的高期待愿望降档为3条35°C常温可轻松完成的迷你版本，保留初心但大幅减小体量，各<=18字，只返回JSON字符串数组如[\"迷你1\",\"迷你2\",\"迷你3\"]。"
        let raw = try await chat(
            systemPrompt: systemPrompt,
            userPrompt: "原愿望:\(cleanTitle)|初心:\(sparkHint)",
            temperature: 0.70,
            maxTokens: 600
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
}
