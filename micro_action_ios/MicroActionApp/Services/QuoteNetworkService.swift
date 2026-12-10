import Foundation

/// 庆祝语料来源模式
enum QuoteSourceMode: String, Codable, CaseIterable, Sendable {
    case localOnly = "localOnly"
    case onlineFirst = "onlineFirst"

    var displayName: String {
        switch self {
        case .localOnly: return "万条离线库（0延迟）"
        case .onlineFirst: return "离线库 + 在线补充"
        }
    }
}

/// 庆祝语料四大独立频道
enum QuoteChannel: String, CaseIterable, Sendable {
    case praise
    case sweet
    case joke
    case famous

    var resourceName: String {
        switch self {
        case .praise: return "QuotesPraise"
        case .sweet: return "QuotesSweet"
        case .joke: return "QuotesJoke"
        case .famous: return "QuotesFamous"
        }
    }
}

/// 庆祝语料四分片引擎（v5 万条离线优先）：
/// 1) 内置 4 个 raw deflate `.zlib` 独立分片（总计 10,800+ 条：彩虹屁 / 微甜情话 / 双段冷笑话 / 真实名人名言与诗词）；
/// 2) 分频道确定性 Fisher-Yates 洗牌游标 + 64 条跨重启持久化滑动 LRU 去重队列；
/// 3) 情境感知加权（`{action}` 动态插槽零兜底安全渲染、深夜/低电量柔和偏好）；
/// 4) 严格区分全局禁词与频道守卫，消除旧版对治愈微甜表达的误杀。
actor QuoteNetworkService {
    private static let poolStatesKey = "micro_quotes_pool_states_v5"
    private static let onlineCachePoemKey = "quote_cache_poem_v5"
    private static let onlineCacheJokeKey = "quote_cache_joke_v5"
    private static let recentLruKey = "quote_recent_lru_v5"
    private static let lruLimit = 64

    // 旧版缓存键（升级至 v5 后自动清理）
    private static let legacyKeys = [
        "micro_quotes_pool_states_v2",
        "quote_cache_rainbow_v2",
        "quote_cache_joke_v2",
        "micro_quotes_pool_states_v3",
        "quote_cache_rainbow_v3",
        "quote_cache_joke_v3",
        "micro_quotes_pool_states_v4",
        "quote_cache_rainbow_v4",
        "quote_cache_joke_v4",
        "quote_recent_lru_v4"
    ]

    private struct PoolCursorState: Codable {
        var seed: UInt64
        var cursor: Int
        var lastText: String?
    }

    private struct SeededRNG: RandomNumberGenerator {
        private var state: UInt64
        init(seed: UInt64) {
            self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
        }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    private var praisePool: [String] = []
    private var praiseActionPool: [String] = []
    private var praisePlainPool: [String] = []
    private var sweetPool: [String] = []
    private var jokePool: [String] = []
    private var famousPool: [FamousQuoteItem] = []
    private var loadedChannels: Set<QuoteChannel> = []

    private var poolStates: [String: PoolCursorState] = [:]
    private var shuffledIndicesCache: [String: [Int]] = [:]

    private var onlinePoemQueue: [FamousQuoteItem] = []
    private var onlineJokeQueue: [String] = []
    private var recentLru: [String] = []
    private var isWarmingUp: Bool = false

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 4.0
        config.timeoutIntervalForResource = 5.5
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148",
            "Accept": "application/json, text/plain, */*"
        ]
        return URLSession(configuration: config)
    }()

    init() {
        for legacy in Self.legacyKeys {
            UserDefaults.standard.removeObject(forKey: legacy)
        }
        if let data = UserDefaults.standard.data(forKey: Self.poolStatesKey),
           let decoded = try? JSONDecoder().decode([String: PoolCursorState].self, from: data) {
            self.poolStates = decoded
        }
        if let poemData = UserDefaults.standard.data(forKey: Self.onlineCachePoemKey),
           let decodedPoems = try? JSONDecoder().decode([FamousQuoteItem].self, from: poemData) {
            self.onlinePoemQueue = decodedPoems.filter { Self.isSafeText($0.text, channel: .famous) }
        }
        self.onlineJokeQueue = (UserDefaults.standard.stringArray(forKey: Self.onlineCacheJokeKey) ?? [])
            .compactMap { Self.sanitizeQuote($0, channel: .joke, maxLength: 86) }
            .filter { CelebrationLibrary.splitColdJoke($0).punchline != nil }
        self.recentLru = Array((UserDefaults.standard.stringArray(forKey: Self.recentLruKey) ?? []).suffix(Self.lruLimit))
    }

    func warmUp(preferOnline: Bool = false) async {
        for ch in QuoteChannel.allCases {
            loadShardIfNeeded(ch)
        }
        if preferOnline {
            await ensureWarmedUp(preferOnline: true)
        }
    }

    func ensureWarmedUp(preferOnline: Bool = false) async {
        loadShardIfNeeded(.praise)
        guard preferOnline, !isWarmingUp else { return }
        isWarmingUp = true
        defer { isWarmingUp = false }

        var poemAttempts = 0
        while onlinePoemQueue.count < 4 && poemAttempts < 6 {
            poemAttempts += 1
            await fetchNextPoemFromOnline()
            if onlinePoemQueue.count < 4 && poemAttempts < 6 {
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }

        var jokeAttempts = 0
        while onlineJokeQueue.count < 3 && jokeAttempts < 5 {
            jokeAttempts += 1
            await fetchNextJokeFromOnline()
            if onlineJokeQueue.count < 3 && jokeAttempts < 5 {
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
        persistOnlineQueues()
    }

    // MARK: - 四大频道主抽取接口

    /// 1. 彩虹屁 / 内在小孩温柔肯定（支持 `{action}` 动态插槽，严禁空任务名兜底）
    func takePraiseQuote(
        actionTitle: String = "",
        energy: DailyEnergyLevel = .light,
        date: Date = Date(),
        preferOnline: Bool = false
    ) async -> String {
        loadShardIfNeeded(.praise)
        let trimmedAction = actionTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeAction = trimmedAction.count > 14 ? "\(trimmedAction.prefix(14))…" : trimmedAction
        let hour = Calendar.current.component(.hour, from: date)
        let isQuietMoment = (energy == .low) || (hour >= 21 || hour < 5)

        if !praisePool.isEmpty {
            let canUseActionSlot = !safeAction.isEmpty && !praiseActionPool.isEmpty
            let preferActionSlot = canUseActionSlot && Int.random(in: 0..<100) < (isQuietMoment ? 35 : 52)
            let useActionPool = preferActionSlot || (praisePlainPool.isEmpty && canUseActionSlot)
            let targetKey = useActionPool ? "praise_action" : "praise_plain"
            let effectivePool = useActionPool ? praiseActionPool : praisePlainPool

            for _ in 0..<8 {
                if let raw = drawNext(from: effectivePool, stateKey: targetKey),
                   Self.isSafeText(raw, channel: .praise) {
                    let rendered = raw.replacingOccurrences(of: "{action}", with: safeAction)
                    if !recentLru.contains(rendered) {
                        recordLru(rendered)
                        return rendered
                    }
                }
            }

            if let raw = drawNext(from: effectivePool, stateKey: targetKey) {
                let rendered = raw.replacingOccurrences(of: "{action}", with: safeAction)
                recordLru(rendered)
                return rendered
            }
        }

        let builtin = CelebrationLibrary.renderGentlePraise(for: safeAction, recentIds: [])
        recordLru(builtin.text)
        return builtin.text
    }

    /// 兼容旧调用签名
    func takeRainbowQuote(preferOnline: Bool = false) async -> String {
        await takePraiseQuote(actionTitle: "", energy: .light, preferOnline: preferOnline)
    }

    /// 2. 微甜不油腻治愈土味情话
    func takeSweetQuote() async -> String {
        loadShardIfNeeded(.sweet)
        if !sweetPool.isEmpty {
            for _ in 0..<8 {
                if let picked = drawNext(from: sweetPool, stateKey: "sweet"),
                   Self.isSafeText(picked, channel: .sweet),
                   !recentLru.contains(picked) {
                    recordLru(picked)
                    return picked
                }
            }
            if let picked = drawNext(from: sweetPool, stateKey: "sweet") {
                recordLru(picked)
                return picked
            }
        }
        return "今天这阵风吹得格外轻，大概是想替我悄悄夸一句：认真照顾自己的你真的超可爱。"
    }

    /// 3. 双段可拆冷笑话（100% 保证 `splitColdJoke` 可揭底）
    func takeColdJokeQuote(preferOnline: Bool = false) async -> String {
        loadShardIfNeeded(.joke)
        if preferOnline && Int.random(in: 0..<100) < 20 {
            if onlineJokeQueue.isEmpty {
                await fetchWithFastDeadline(timeoutSeconds: 1.4) {
                    await self.fetchNextJokeFromOnline()
                }
            }
            Task { await self.ensureWarmedUp(preferOnline: true) }
            while !onlineJokeQueue.isEmpty {
                let pickIndex = Int.random(in: 0..<onlineJokeQueue.count)
                let candidate = onlineJokeQueue.remove(at: pickIndex)
                if Self.isSafeText(candidate, channel: .joke),
                   CelebrationLibrary.splitColdJoke(candidate).punchline != nil,
                   !recentLru.contains(candidate) {
                    recordLru(candidate)
                    persistOnlineQueues()
                    return candidate
                }
            }
            persistOnlineQueues()
        }

        if !jokePool.isEmpty {
            for _ in 0..<8 {
                if let picked = drawNext(from: jokePool, stateKey: "joke"),
                   Self.isSafeText(picked, channel: .joke),
                   CelebrationLibrary.splitColdJoke(picked).punchline != nil,
                   !recentLru.contains(picked) {
                    recordLru(picked)
                    return picked
                }
            }
            if let picked = drawNext(from: jokePool, stateKey: "joke") {
                recordLru(picked)
                return picked
            }
        }

        let freshJokes = CelebrationLibrary.coldJokes.filter { !recentLru.contains($0) }
        let chosen = (freshJokes.isEmpty ? CelebrationLibrary.coldJokes : freshJokes).randomElement()
            ?? "为什么橡树从来不担心自己忘记带伞？因为它每天都在认真长叶子，自己就是一把大绿伞。"
        recordLru(chosen)
        return chosen
    }

    /// 4. 真实经典名人名言与传世诗词（带真实作者与出处）
    func takeFamousQuote(preferOnline: Bool = false) async -> FamousQuoteItem {
        loadShardIfNeeded(.famous)
        if preferOnline && Int.random(in: 0..<100) < 20 {
            if onlinePoemQueue.isEmpty {
                await fetchWithFastDeadline(timeoutSeconds: 1.4) {
                    await self.fetchNextPoemFromOnline()
                }
            }
            Task { await self.ensureWarmedUp(preferOnline: true) }
            while !onlinePoemQueue.isEmpty {
                let pickIndex = Int.random(in: 0..<onlinePoemQueue.count)
                let candidate = onlinePoemQueue.remove(at: pickIndex)
                if Self.isSafeText(candidate.text, channel: .famous), !recentLru.contains(candidate.text) {
                    recordLru(candidate.text)
                    persistOnlineQueues()
                    return candidate
                }
            }
            persistOnlineQueues()
        }

        if !famousPool.isEmpty {
            for _ in 0..<8 {
                if let picked = drawNextItem(from: famousPool, stateKey: "famous"),
                   Self.isSafeText(picked.text, channel: .famous),
                   !recentLru.contains(picked.text) {
                    recordLru(picked.text)
                    return picked
                }
            }
            if let picked = drawNextItem(from: famousPool, stateKey: "famous") {
                recordLru(picked.text)
                return picked
            }
        }

        return FamousQuoteItem(
            text: "行到水穷处，坐看云起时。",
            author: "王维",
            source: "终南别业"
        )
    }

    // MARK: - 在线纯净诗文与冷笑话补充源（仅在 onlineFirst 模式下按 20% 补充）

    private func fetchNextPoemFromOnline() async {
        let roll = Int.random(in: 0..<100)
        let urlString = roll < 55
            ? "https://v2.jinrishici.com/one.json"
            : "https://v1.hitokoto.cn/?c=i&c=k"
        let isJinrishici = roll < 55
        guard let url = URL(string: urlString) else { return }

        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 3.5
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }

            var extracted: FamousQuoteItem?
            if isJinrishici {
                struct JinrishiciResp: Decodable {
                    struct Origin: Decodable {
                        let title: String?
                        let author: String?
                    }
                    struct Payload: Decodable {
                        let content: String?
                        let origin: Origin?
                    }
                    let data: Payload?
                }
                if let resp = try? JSONDecoder().decode(JinrishiciResp.self, from: data),
                   let clean = Self.sanitizeQuote(resp.data?.content, channel: .famous, maxLength: 64),
                   let author = resp.data?.origin?.author?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !author.isEmpty {
                    extracted = FamousQuoteItem(
                        text: clean,
                        author: author,
                        source: resp.data?.origin?.title?.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                }
            } else {
                struct HitokotoResp: Decodable {
                    let hitokoto: String?
                    let from: String?
                    let from_who: String?
                }
                if let resp = try? JSONDecoder().decode(HitokotoResp.self, from: data),
                   let clean = Self.sanitizeQuote(resp.hitokoto, channel: .famous, maxLength: 64),
                   let author = resp.from_who?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !author.isEmpty {
                    extracted = FamousQuoteItem(
                        text: clean,
                        author: author,
                        source: resp.from?.trimmingCharacters(in: .whitespacesAndNewlines)
                    )
                }
            }

            if let item = extracted,
               !onlinePoemQueue.contains(item),
               !recentLru.contains(item.text) {
                onlinePoemQueue.append(item)
            }
        } catch {
            // 网络异常时跳过，由本地万条离线库无缝服务
        }
    }

    private func fetchNextJokeFromOnline() async {
        guard let url = URL(string: "https://60s.viki.moe/v2/dad-joke") else { return }
        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 3.5
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }

            struct Joke60sResp: Decodable {
                struct Payload: Decodable { let content: String? }
                let data: Payload?
            }
            let extracted = (try? JSONDecoder().decode(Joke60sResp.self, from: data))?.data?.content
            if let clean = Self.sanitizeQuote(extracted, channel: .joke, maxLength: 86),
               CelebrationLibrary.splitColdJoke(clean).punchline != nil,
               !onlineJokeQueue.contains(clean),
               !recentLru.contains(clean) {
                onlineJokeQueue.append(clean)
            }
        } catch {
            // 静默回交本地双段冷笑话分片
        }
    }

    private func fetchWithFastDeadline(timeoutSeconds: Double, operation: @escaping @Sendable () async -> Void) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await operation() }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(timeoutSeconds * 1_000_000_000))
            }
            await group.next()
            group.cancelAll()
        }
    }

    private func recordLru(_ text: String) {
        recentLru.removeAll { $0 == text }
        recentLru.append(text)
        if recentLru.count > Self.lruLimit {
            recentLru = Array(recentLru.suffix(Self.lruLimit))
        }
        UserDefaults.standard.set(recentLru, forKey: Self.recentLruKey)
    }

    private func persistOnlineQueues() {
        if let encoded = try? JSONEncoder().encode(Array(onlinePoemQueue.prefix(8))) {
            UserDefaults.standard.set(encoded, forKey: Self.onlineCachePoemKey)
        }
        UserDefaults.standard.set(Array(onlineJokeQueue.prefix(8)), forKey: Self.onlineCacheJokeKey)
    }

    // MARK: - 频道分级安全守卫（修正旧版误杀微甜情话的问题）

    private static let forbiddenSymbols: [String] = ["⭐", "✨", "🌟", "💫", "🎉", "🎊", "👀", "🔥", "💢"]

    private static let globalBannedTerms: [String] = [
        // 广告、代码残片与限流提示
        "微信", "QQ", "qq", "公众号", "关注", "http", "www.", "点击", "下载", "二维码",
        "广告", "客服", "代购", "淘宝", "京东", "拼多多", "加群", "私信", "转发",
        "blockquote", "script", "href", "src=", "<div", "<span", "访问太快", "请稍后再试", "禁爬虫",
        // 低俗脏话、暴力与自残负能量
        "嫖", "妓", "性交", "做爱", "强奸", "乱伦", "裸聊", "出轨", "小三", "一夜情",
        "傻逼", "沙雕", "草泥马", "他妈", "她妈", "你妈", "妈的", "卧槽", "我操", "我靠",
        "滚蛋", "去死", "神经病", "弱智", "脑残", "智障", "贱人", "混蛋", "畜生", "废物", "垃圾",
        "自杀", "割腕", "跳楼", "棺材", "骨灰", "癌症", "绝望", "崩溃", "抑郁",
        "毁灭", "愚蠢", "战争", "战场", "卷死", "小愧疚", "苦作舟", "雪案萤窗",
        "白首方悔", "朽木不可雕", "粪土之墙", "美人不可见其夭", "葬楚宫", "中心是悼",
        // 内卷羞辱 / PUA / 油腻擦边
        "不努力", "活该", "淘汰", "成功学", "鸡血", "逼自己", "狠一点", "配不上", "平庸",
        "床单", "滚床", "睡你", "身材真好", "性感", "勾引", "舔狗", "渣男", "渣女", "绿茶",
        // 悲戚 / 失恋创伤
        "分手", "失恋", "前任", "心碎", "断肠", "凄凉", "哭泣", "流泪", "泪水", "眼泪", "悲伤", "伤心", "痛苦"
    ]

    private static let praiseExtraBannedTerms: [String] = [
        "女朋友", "男朋友", "老公", "老婆", "初恋", "暗恋", "约会", "结婚", "婚礼", "脱单"
    ]

    static func isSafeText(_ text: String, channel: QuoteChannel) -> Bool {
        let strippedSlot = text.replacingOccurrences(of: "{action}", with: "")
        let dirtyTokens = ["<", ">", "\\n", "\\t", "{", "}", "blockquote", "http://", "https://"]
        if dirtyTokens.contains(where: { strippedSlot.contains($0) }) { return false }
        if forbiddenSymbols.contains(where: { text.contains($0) }) { return false }
        if globalBannedTerms.contains(where: { text.contains($0) }) { return false }
        if channel == .praise && praiseExtraBannedTerms.contains(where: { text.contains($0) }) {
            return false
        }
        return true
    }

    private static func sanitizeQuote(_ raw: String?, channel: QuoteChannel, maxLength: Int = 78) -> String? {
        guard var text = raw else { return nil }
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 8, text.count <= maxLength else { return nil }
        guard isSafeText(text, channel: channel) else { return nil }
        return text
    }

    // MARK: - 四分片 raw deflate `.zlib` 按需懒加载

    private func shardURL(for channel: QuoteChannel) -> URL? {
        if let mainUrl = Bundle.main.url(forResource: channel.resourceName, withExtension: "zlib") {
            return mainUrl
        }
        for bundle in Bundle.allBundles {
            if let url = bundle.url(forResource: channel.resourceName, withExtension: "zlib") {
                return url
            }
        }
        return nil
    }

    private func loadShardIfNeeded(_ channel: QuoteChannel) {
        guard !loadedChannels.contains(channel) else { return }
        loadedChannels.insert(channel)
        guard let url = shardURL(for: channel),
              let compressed = try? Data(contentsOf: url),
              let decompressed = try? (compressed as NSData).decompressed(using: .zlib) as Data else {
            return
        }
        switch channel {
        case .praise:
            if let decoded = try? JSONDecoder().decode([String].self, from: decompressed) {
                praisePool = decoded
                praiseActionPool = decoded.filter { $0.contains("{action}") }
                praisePlainPool = decoded.filter { !$0.contains("{action}") }
            }
        case .sweet:
            if let decoded = try? JSONDecoder().decode([String].self, from: decompressed) {
                sweetPool = decoded
            }
        case .joke:
            if let decoded = try? JSONDecoder().decode([String].self, from: decompressed) {
                jokePool = decoded
            }
        case .famous:
            if let decoded = try? JSONDecoder().decode([FamousQuoteItem].self, from: decompressed) {
                famousPool = decoded
            }
        }
    }

    // MARK: - 确定性 Fisher-Yates 洗牌游标（零重复全轮询）

    private func drawNext(from pool: [String], stateKey: String) -> String? {
        guard !pool.isEmpty else { return nil }
        let idx = nextShuffledIndex(count: pool.count, stateKey: stateKey, textAt: { pool[$0] })
        return pool[idx]
    }

    private func drawNextItem(from pool: [FamousQuoteItem], stateKey: String) -> FamousQuoteItem? {
        guard !pool.isEmpty else { return nil }
        let idx = nextShuffledIndex(count: pool.count, stateKey: stateKey, textAt: { pool[$0].text })
        return pool[idx]
    }

    private func nextShuffledIndex(count: Int, stateKey: String, textAt: (Int) -> String) -> Int {
        var state = poolStates[stateKey] ?? PoolCursorState(
            seed: UInt64.random(in: 1...UInt64.max),
            cursor: 0,
            lastText: nil
        )
        if state.cursor >= count || state.cursor < 0 {
            state.seed = UInt64.random(in: 1...UInt64.max)
            state.cursor = 0
            shuffledIndicesCache[stateKey] = nil
        }

        let indices: [Int]
        if let cached = shuffledIndicesCache[stateKey], cached.count == count {
            indices = cached
        } else {
            var rng = SeededRNG(seed: state.seed)
            var arr = Array(0..<count)
            arr.shuffle(using: &rng)
            shuffledIndicesCache[stateKey] = arr
            indices = arr
        }

        var chosenIndex = indices[state.cursor]
        state.cursor += 1
        if textAt(chosenIndex) == state.lastText, count > 1 {
            if state.cursor >= count {
                state.seed = UInt64.random(in: 1...UInt64.max)
                state.cursor = 0
                var rng = SeededRNG(seed: state.seed)
                var arr = Array(0..<count)
                arr.shuffle(using: &rng)
                shuffledIndicesCache[stateKey] = arr
                chosenIndex = arr[0]
                state.cursor = 1
            } else {
                chosenIndex = indices[state.cursor]
                state.cursor += 1
            }
        }

        state.lastText = textAt(chosenIndex)
        poolStates[stateKey] = state
        persistStates()
        return chosenIndex
    }

    private func persistStates() {
        if let data = try? JSONEncoder().encode(poolStates) {
            UserDefaults.standard.set(data, forKey: Self.poolStatesKey)
        }
    }
}
