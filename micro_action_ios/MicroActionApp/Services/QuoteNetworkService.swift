import Foundation

/// 庆祝语料来源模式
enum QuoteSourceMode: String, Codable, CaseIterable, Sendable {
    case onlineFirst = "onlineFirst"
    case localOnly = "localOnly"

    var displayName: String {
        switch self {
        case .onlineFirst: return "在线接口优先"
        case .localOnly: return "仅本地离线库"
        }
    }
}

/// 庆祝语料双引擎服务（v4 温柔养小孩纯净级）：
/// 1) 已彻底下线土味情话/彩虹屁接口（api.shadiao.pro/chp）与 sweet 池；
/// 2) 55% 本地温柔核心库（praise/healing）+ 45% 纯净诗文源（今日诗词 + Hitokoto 文学诗词哲学，叠加悲戚/恋爱/说教过滤器）；
/// 3) 16 条跨重启持久化 LRU 去重队列，避免相邻复读。
actor QuoteNetworkService {
    private static let poolStatesKey = "micro_quotes_pool_states_v4"
    private static let onlineCacheRainbowKey = "quote_cache_rainbow_v4"
    private static let onlineCacheJokeKey = "quote_cache_joke_v4"
    private static let recentLruKey = "quote_recent_lru_v4"
    private static let lruLimit = 16

    // 旧版缓存键（升级至 v4 后自动清理，彻底清除旧版土味/悲戚缓存）
    private static let legacyKeys = [
        "micro_quotes_pool_states_v2",
        "quote_cache_rainbow_v2",
        "quote_cache_joke_v2",
        "micro_quotes_pool_states_v3",
        "quote_cache_rainbow_v3",
        "quote_cache_joke_v3"
    ]

    private struct BundleCorpus: Decodable {
        let praise: [String]
        let healing: [String]
        let sweet: [String]
        let joke: [String]
        let witty: [String]
    }

    private enum PoolKey: String, CaseIterable {
        case praise, healing, joke, witty
    }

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

    private var corpus: BundleCorpus?
    private var didAttemptLoad: Bool = false
    private var poolStates: [String: PoolCursorState] = [:]
    private var shuffledIndicesCache: [PoolKey: [Int]] = [:]

    private var onlinePoemQueue: [String] = []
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
        self.onlinePoemQueue = (UserDefaults.standard.stringArray(forKey: Self.onlineCacheRainbowKey) ?? [])
            .compactMap { Self.sanitizeQuote($0) }
        self.onlineJokeQueue = (UserDefaults.standard.stringArray(forKey: Self.onlineCacheJokeKey) ?? [])
            .compactMap { Self.sanitizeQuote($0, maxLength: 82) }
        self.recentLru = Array((UserDefaults.standard.stringArray(forKey: Self.recentLruKey) ?? []).suffix(Self.lruLimit))
    }

    func warmUp(preferOnline: Bool = true) async {
        loadBundleIfNeeded()
        if preferOnline {
            await ensureWarmedUp(preferOnline: true)
        }
    }

    func ensureWarmedUp(preferOnline: Bool = true) async {
        loadBundleIfNeeded()
        guard preferOnline, !isWarmingUp else { return }
        isWarmingUp = true
        defer { isWarmingUp = false }

        var poemAttempts = 0
        while onlinePoemQueue.count < 5 && poemAttempts < 7 {
            poemAttempts += 1
            await fetchNextPoemFromOnline()
            if onlinePoemQueue.count < 5 && poemAttempts < 7 {
                try? await Task.sleep(nanoseconds: 550_000_000)
            }
        }

        var jokeAttempts = 0
        while onlineJokeQueue.count < 3 && jokeAttempts < 5 {
            jokeAttempts += 1
            await fetchNextJokeFromOnline()
            if onlineJokeQueue.count < 3 && jokeAttempts < 5 {
                try? await Task.sleep(nanoseconds: 550_000_000)
            }
        }
        persistOnlineQueues()
    }

    /// 55% 本地温柔核心库 + 45% 纯净诗文源（叠加 16 条跨重启 LRU 去重）
    func takeRainbowQuote(preferOnline: Bool = true) async -> String {
        loadBundleIfNeeded()
        let useOnlineBranch = preferOnline && Int.random(in: 0..<100) >= 55
        if useOnlineBranch {
            if onlinePoemQueue.isEmpty {
                await fetchWithFastDeadline(timeoutSeconds: 1.6) {
                    await self.fetchNextPoemFromOnline()
                }
            }
            Task { await self.ensureWarmedUp(preferOnline: true) }
            while !onlinePoemQueue.isEmpty {
                let pickIndex = Int.random(in: 0..<onlinePoemQueue.count)
                let candidate = onlinePoemQueue.remove(at: pickIndex)
                if Self.isSafeCleanText(candidate), !recentLru.contains(candidate) {
                    recordLru(candidate)
                    persistOnlineQueues()
                    return candidate
                }
            }
            persistOnlineQueues()
        } else if preferOnline {
            Task { await self.ensureWarmedUp(preferOnline: true) }
        }
        let local = takeLocalGentleQuote()
        recordLru(local)
        return local
    }

    /// 获取下一条纯净冷笑话（本地温柔冷笑话优先 + 60s 纯净源补充）
    func takeColdJokeQuote(preferOnline: Bool = true) async -> String {
        loadBundleIfNeeded()
        if preferOnline && Int.random(in: 0..<100) >= 55 {
            if onlineJokeQueue.isEmpty {
                await fetchWithFastDeadline(timeoutSeconds: 1.6) {
                    await self.fetchNextJokeFromOnline()
                }
            }
            Task { await self.ensureWarmedUp(preferOnline: true) }
            while !onlineJokeQueue.isEmpty {
                let pickIndex = Int.random(in: 0..<onlineJokeQueue.count)
                let candidate = onlineJokeQueue.remove(at: pickIndex)
                if Self.isSafeCleanText(candidate), !recentLru.contains(candidate) {
                    recordLru(candidate)
                    persistOnlineQueues()
                    return candidate
                }
            }
            persistOnlineQueues()
        }
        let local = takeLocalColdJokeQuote()
        recordLru(local)
        return local
    }

    // MARK: - 在线纯净诗文源（仅今日诗词 + Hitokoto 文学诗词哲学，严格剔除土味情话接口）

    private func fetchNextPoemFromOnline() async {
        let roll = Int.random(in: 0..<100)
        let urlString: String
        let isJinrishici: Bool
        if roll < 52 {
            urlString = "https://v2.jinrishici.com/one.json"
            isJinrishici = true
        } else {
            urlString = "https://v1.hitokoto.cn/?c=d&c=i&c=k"
            isJinrishici = false
        }
        guard let url = URL(string: urlString) else { return }

        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 3.8
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }

            var extracted: String?
            if isJinrishici {
                struct JinrishiciResp: Decodable {
                    struct Payload: Decodable { let content: String? }
                    let data: Payload?
                }
                extracted = (try? JSONDecoder().decode(JinrishiciResp.self, from: data))?.data?.content
            } else {
                struct HitokotoResp: Decodable { let hitokoto: String? }
                extracted = (try? JSONDecoder().decode(HitokotoResp.self, from: data))?.hitokoto
            }

            if let clean = Self.sanitizeQuote(extracted),
               !onlinePoemQueue.contains(clean),
               !recentLru.contains(clean) {
                onlinePoemQueue.append(clean)
            }
        } catch {
            // 网络异常时跳过，由本地温柔核心库无缝承接
        }
    }

    private func fetchNextJokeFromOnline() async {
        guard let url = URL(string: "https://60s.viki.moe/v2/dad-joke") else { return }

        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 3.8
            req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await session.data(for: req)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }

            struct Joke60sResp: Decodable {
                struct Payload: Decodable { let content: String? }
                let data: Payload?
            }
            let extracted = (try? JSONDecoder().decode(Joke60sResp.self, from: data))?.data?.content

            if let clean = Self.sanitizeQuote(extracted, maxLength: 82),
               !onlineJokeQueue.contains(clean),
               !recentLru.contains(clean) {
                onlineJokeQueue.append(clean)
            }
        } catch {
            // 网络异常或过滤拦截时由本地纯净冷笑话接管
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
        UserDefaults.standard.set(Array(onlinePoemQueue.prefix(10)), forKey: Self.onlineCacheRainbowKey)
        UserDefaults.standard.set(Array(onlineJokeQueue.prefix(10)), forKey: Self.onlineCacheJokeKey)
    }

    // MARK: - 温柔纯净级内容安全过滤（叠加悲戚/恋爱/说教/内卷拦截）

    private static let bannedTerms: [String] = [
        // 广告、代码残片与限流提示
        "微信", "QQ", "qq", "公众号", "关注", "http", "www.", "点击", "下载", "二维码",
        "广告", "客服", "代购", "淘宝", "京东", "拼多多", "加群", "私信", "转发",
        "blockquote", "script", "href", "src=", "div", "span",
        "访问太快", "请稍后再试", "禁爬虫",
        // 低俗脏话与极端负能量
        "嫖", "妓", "性交", "做爱", "强奸", "乱伦", "裸聊", "出轨", "小三", "一夜情",
        "傻逼", "沙雕", "草泥马", "他妈", "她妈", "你妈", "妈的", "卧槽", "我操", "我靠",
        "滚蛋", "去死", "神经病", "弱智", "脑残", "智障", "贱人", "混蛋", "畜生", "废物", "垃圾",
        "自杀", "割腕", "跳楼", "棺材", "骨灰", "癌症", "绝望", "崩溃", "抑郁",
        // 悲戚 / 丧 / 离别
        "眼泪", "泪水", "流泪", "哭泣", "悲伤", "伤心", "难过", "痛苦", "心碎", "断肠", "荒凉", "凋零", "凄凉",
        "孤独", "寂寞", "遗憾", "错过", "别离", "离别", "苍老", "散场", "委屈", "煎熬",
        // 恋爱 / 土味情话 / 男女相思
        "爱你", "想你", "喜欢你", "情话", "表白", "分手", "失恋", "前任", "初恋", "暗恋", "相思", "想念", "思念",
        "恋", "吻", "嫁", "娶", "伴侣", "恋人", "暧昧", "红颜", "伊人", "执子之手", "白头", "藏在心里",
        "情书", "宝贝", "亲爱", "老婆", "老公", "男友", "女友", "脱单", "约会", "结婚", "婚礼", "双向奔赴",
        // 说教 / 内卷 / 催促
        "必须", "一定要", "应该", "不努力", "活该", "淘汰", "成功学", "逆袭", "拼命", "内卷",
        "鸡血", "逼自己", "狠一点", "吃苦", "配不上", "平庸"
    ]

    private static func isSafeCleanText(_ text: String) -> Bool {
        let dirtyTokens = ["<", ">", "\\n", "\\t", "{", "}", "blockquote", "http://", "https://"]
        if dirtyTokens.contains(where: { text.contains($0) }) { return false }
        if bannedTerms.contains(where: { text.contains($0) }) { return false }
        return true
    }

    private static func sanitizeQuote(_ raw: String?, maxLength: Int = 68) -> String? {
        guard var text = raw else { return nil }
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 6, text.count <= maxLength else { return nil }
        guard isSafeCleanText(text) else { return nil }
        return text
    }

    // MARK: - 本地温柔核心压缩包（彻底剔除 sweet 池）

    private func loadBundleIfNeeded() {
        guard !didAttemptLoad else { return }
        didAttemptLoad = true
        guard let url = Bundle.main.url(forResource: "MicroQuotesBundle", withExtension: "zlib"),
              let compressed = try? Data(contentsOf: url),
              let decompressed = try? (compressed as NSData).decompressed(using: .zlib) as Data,
              let decoded = try? JSONDecoder().decode(BundleCorpus.self, from: decompressed) else {
            return
        }
        corpus = decoded
    }

    private func takeLocalGentleQuote() -> String {
        if let corpus {
            let roll = Int.random(in: 0..<100)
            let targetKey: PoolKey = roll < 62 ? .praise : .healing
            for _ in 0..<5 {
                if let picked = drawNext(from: targetKey, corpus: corpus)
                    ?? drawNext(from: .praise, corpus: corpus)
                    ?? drawNext(from: .healing, corpus: corpus),
                   Self.isSafeCleanText(picked),
                   !recentLru.contains(picked) {
                    return picked
                }
            }
        }
        let freshBuiltin = CelebrationLibrary.playfulQuotes.filter { !recentLru.contains($0) }
        return (freshBuiltin.isEmpty ? CelebrationLibrary.playfulQuotes : freshBuiltin).randomElement()
            ?? "这一小步落地得很稳，今天的节奏被你轻轻点亮了。"
    }

    private func takeLocalColdJokeQuote() -> String {
        if let corpus {
            let roll = Int.random(in: 0..<100)
            let targetKey: PoolKey = roll < 75 ? .joke : .witty
            for _ in 0..<4 {
                if let picked = drawNext(from: targetKey, corpus: corpus)
                    ?? drawNext(from: .joke, corpus: corpus)
                    ?? drawNext(from: .witty, corpus: corpus),
                   Self.isSafeCleanText(picked),
                   !recentLru.contains(picked) {
                    return picked
                }
            }
        }
        let freshJokes = CelebrationLibrary.coldJokes.filter { !recentLru.contains($0) }
        return (freshJokes.isEmpty ? CelebrationLibrary.coldJokes : freshJokes).randomElement()
            ?? "为什么橡树从来不担心自己忘记带伞？因为它每天都在认真长叶子，自己就是一把大绿伞。"
    }

    private func items(for key: PoolKey, in corpus: BundleCorpus) -> [String] {
        switch key {
        case .praise: return corpus.praise
        case .healing: return corpus.healing
        case .joke: return corpus.joke
        case .witty: return corpus.witty
        }
    }

    private func drawNext(from key: PoolKey, corpus: BundleCorpus) -> String? {
        let pool = items(for: key, in: corpus)
        guard !pool.isEmpty else { return nil }

        var state = poolStates[key.rawValue] ?? PoolCursorState(seed: UInt64.random(in: 1...UInt64.max), cursor: 0, lastText: nil)
        if state.cursor >= pool.count || state.cursor < 0 {
            state.seed = UInt64.random(in: 1...UInt64.max)
            state.cursor = 0
            shuffledIndicesCache[key] = nil
        }

        let indices: [Int]
        if let cached = shuffledIndicesCache[key], cached.count == pool.count {
            indices = cached
        } else {
            var rng = SeededRNG(seed: state.seed)
            var arr = Array(0..<pool.count)
            arr.shuffle(using: &rng)
            shuffledIndicesCache[key] = arr
            indices = arr
        }

        var chosen = pool[indices[state.cursor]]
        state.cursor += 1
        if chosen == state.lastText, pool.count > 1 {
            if state.cursor >= pool.count {
                state.seed = UInt64.random(in: 1...UInt64.max)
                state.cursor = 0
                var rng = SeededRNG(seed: state.seed)
                var arr = Array(0..<pool.count)
                arr.shuffle(using: &rng)
                shuffledIndicesCache[key] = arr
                chosen = pool[arr[0]]
                state.cursor = 1
            } else {
                chosen = pool[indices[state.cursor]]
                state.cursor += 1
            }
        }

        state.lastText = chosen
        poolStates[key.rawValue] = state
        persistStates()
        return chosen
    }

    private func persistStates() {
        if let data = try? JSONEncoder().encode(poolStates) {
            UserDefaults.standard.set(data, forKey: Self.poolStatesKey)
        }
    }
}
