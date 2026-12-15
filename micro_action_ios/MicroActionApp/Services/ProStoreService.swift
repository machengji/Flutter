import Foundation
import StoreKit

/// 触发会员订购页的场景上下文（用于在付费墙顶部高亮提示用户当前想解锁的功能）
enum ProPaywallContext: String, Identifiable, Sendable {
    case general
    case appleReminders
    case appleCalendar
    case aiDataExport
    case aiBreakdown
    case aiHabitShrink
    case aiPlanAnalysis
    case customAiApi

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .general: return "crown.fill"
        case .appleReminders: return "checklist.checked"
        case .appleCalendar: return "calendar.badge.clock"
        case .aiDataExport: return "doc.text.magnifyingglass"
        case .aiBreakdown: return "list.bullet.indent"
        case .aiHabitShrink: return "leaf.fill"
        case .aiPlanAnalysis: return "brain.head.profile"
        case .customAiApi: return "key.fill"
        }
    }

    var bannerTitle: String? {
        switch self {
        case .general: return nil
        case .appleReminders: return "解锁 iOS 提醒事项双向同步"
        case .appleCalendar: return "解锁系统日历自动成长足迹"
        case .aiDataExport: return "解锁「导出给 AI 分析」记录"
        case .aiBreakdown: return "解锁 AI 一键拆解微步骤"
        case .aiHabitShrink: return "解锁 AI 微习惯降维起步"
        case .aiPlanAnalysis: return "解锁 AI 深度阻力剖析"
        case .customAiApi: return "解锁自定义 AI 接口与全站 AI 能力"
        }
    }

    var bannerSubtitle: String? {
        switch self {
        case .general: return nil
        case .appleReminders: return "升级微步 Pro 后，待办愿望与 iOS 提醒事项双向自动对齐，不再漏掉重要节点。"
        case .appleCalendar: return "升级微步 Pro 后，每次微行动打卡都会自动在系统日历留下专属成长足迹。"
        case .aiDataExport: return "升级微步 Pro 后，可一键导出近 7 天 / 30 天 / 全部结构化成长数据与提示词发给 AI 深度复盘。"
        case .aiBreakdown: return "升级微步 Pro 后，可将卡住的大目标一键拆成 2 分钟就能动手的微步骤。"
        case .aiHabitShrink: return "升级微步 Pro 后，AI 可帮你将起步发沉的习惯缩成零阻力的微起步动作。"
        case .aiPlanAnalysis: return "升级微步 Pro 后，可针对单个愿望调用 AI 进行阻力诊断与破局建议。"
        case .customAiApi: return "升级微步 Pro 后，可配置并启用个人 DeepSeek / OpenAI 兼容接口驱动全站 AI 功能。"
        }
    }

    /// 对应高亮的权益索引（0: 苹果生态同步, 1: 导出 AI 分析记录, 2: 全站 AI 拆解与剖析, 3: 专属自定义 AI 接口）
    var highlightedBenefitIndex: Int? {
        switch self {
        case .general: return nil
        case .appleReminders, .appleCalendar: return 0
        case .aiDataExport: return 1
        case .aiBreakdown, .aiHabitShrink, .aiPlanAnalysis: return 2
        case .customAiApi: return 3
        }
    }
}

/// Pro 会员套餐定义（对应 App Store Connect 内购商品 ID，严格零硬编码兜底假价格）
struct ProPlanOption: Identifiable, Sendable {
    var id: String { productId }
    let productId: String
    let title: String
    let badge: String
    let periodLabel: String
    let subtitle: String
    let isLifetime: Bool
    let isRecommended: Bool

    static let monthlyId = "com.microaction.pro.monthly"
    static let yearlyId = "com.microaction.pro.yearly"
    static let lifetimeId = "com.microaction.pro.lifetime"

    static let defaults: [ProPlanOption] = [
        ProPlanOption(
            productId: monthlyId,
            title: "月度 Pro",
            badge: "灵活体验",
            periodLabel: "/ 月",
            subtitle: "随时可取消，先轻松体验一个月",
            isLifetime: false,
            isRecommended: false
        ),
        ProPlanOption(
            productId: yearlyId,
            title: "年度 Pro",
            badge: "最受欢迎",
            periodLabel: "/ 年",
            subtitle: "按 App Store 实际定价展示，长伴微步成长",
            isLifetime: false,
            isRecommended: true
        ),
        ProPlanOption(
            productId: lifetimeId,
            title: "终身买断 Pro",
            badge: "一次付费 永久尊享",
            periodLabel: "买断",
            subtitle: "无续费焦虑，永久解锁提醒/日历同步与全站 AI 能力",
            isLifetime: true,
            isRecommended: false
        )
    ]

    static let allProductIds: Set<String> = [monthlyId, yearlyId, lifetimeId]

    static func title(for productId: String?) -> String {
        switch productId {
        case monthlyId: return "月度 Pro"
        case yearlyId: return "年度 Pro"
        case lifetimeId: return "终身买断 Pro"
        case "preview_mode": return "测试期 Pro 体验"
        default: return "微步 Pro"
        }
    }
}

/// 纯原生 StoreKit 2 商业化内购服务（订阅 + 终身买断 + 恢复购买 + 订阅状态 + 测试期体验开关）
@MainActor
final class ProStoreService: ObservableObject {
    @Published private(set) var isPro: Bool = false
    @Published private(set) var activePlanId: String? = nil
    @Published private(set) var activeExpirationDate: Date? = nil
    @Published private(set) var storeProducts: [String: Product] = [:]
    @Published private(set) var isLoadingProducts: Bool = false
    @Published private(set) var productsLoadError: String? = nil
    @Published private(set) var statusMessage: String? = nil

    private let previewUnlockedKey = "pro_preview_unlocked_v1"
    private var transactionListener: Task<Void, Never>?

    var activePlanDisplayName: String {
        ProPlanOption.title(for: activePlanId)
    }

    var isLifetimeActive: Bool {
        activePlanId == ProPlanOption.lifetimeId
    }

    var hasStoreSubscription: Bool {
        activePlanId == ProPlanOption.monthlyId || activePlanId == ProPlanOption.yearlyId
    }

    private static let expirationDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter
    }()

    var formattedExpirationDate: String? {
        guard let date = activeExpirationDate else { return nil }
        return Self.expirationDateFormatter.string(from: date)
    }

    /// 编译期开关：测试期允许在付费墙切换体验 Pro；正式提交 App Store 审核时将 Info.plist 的 ENABLE_PRO_PREVIEW 设为 NO 即可完全隐藏
    var allowPreviewToggle: Bool {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "ENABLE_PRO_PREVIEW") as? String ?? "YES")
            .uppercased()
        return raw == "YES" || raw == "TRUE" || raw == "1"
    }

    init() {
        if allowPreviewToggle && UserDefaults.standard.bool(forKey: previewUnlockedKey) {
            self.isPro = true
            self.activePlanId = "preview_mode"
        }
        startTransactionListener()
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    deinit {
        transactionListener?.cancel()
    }

    /// 严禁硬编码假价格兜底：仅返回 StoreKit 真实价格，未加载时如实反馈状态
    func realDisplayPrice(for option: ProPlanOption) -> String? {
        storeProducts[option.productId]?.displayPrice
    }

    func displayPrice(for option: ProPlanOption) -> String {
        if let real = storeProducts[option.productId]?.displayPrice {
            return real
        }
        return isLoadingProducts ? "价格加载中" : "价格加载中"
    }

    /// 测试期本地一键切换 Pro 体验（仅在 ENABLE_PRO_PREVIEW=YES 时生效）
    func setPreviewProEnabled(_ enabled: Bool) {
        guard allowPreviewToggle else { return }
        UserDefaults.standard.set(enabled, forKey: previewUnlockedKey)
        if enabled {
            isPro = true
            activePlanId = "preview_mode"
            activeExpirationDate = nil
            statusMessage = "已开启测试期 Pro 全功能体验"
        } else {
            isPro = false
            activePlanId = nil
            activeExpirationDate = nil
            statusMessage = "已切回免费版视角"
            Task { await refreshEntitlements() }
        }
    }

    func loadProducts() async {
        isLoadingProducts = true
        productsLoadError = nil
        defer { isLoadingProducts = false }
        do {
            let products = try await Product.products(for: ProPlanOption.allProductIds)
            var dict: [String: Product] = [:]
            for p in products {
                dict[p.id] = p
            }
            storeProducts = dict
            if dict.isEmpty {
                productsLoadError = "暂未从 App Store 拉取到商品信息（未上架或测试环境未配置商品 ID 时属正常现象）"
            }
        } catch {
            productsLoadError = "商品信息加载失败：\(error.localizedDescription)"
            print("[ProStoreService] 拉取 StoreKit 商品失败: \(error)")
        }
    }

    func purchase(productId: String) async -> (Bool, String) {
        if storeProducts[productId] == nil {
            await loadProducts()
        }
        guard let product = storeProducts[productId] else {
            return (false, "尚未从 App Store 获取到商品 \(productId)（请在 App Store Connect 配置对应商品 ID 后使用正式/沙盒账户拉起 Apple Pay）")
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    await refreshEntitlements()
                    return (true, "升级成功，欢迎成为微步 Pro 会员！")
                case .unverified(_, let error):
                    return (false, "交易校验失败：\(error.localizedDescription)")
                }
            case .userCancelled:
                return (false, "已取消支付")
            case .pending:
                return (false, "支付等待确认中，完成后将自动生效")
            @unknown default:
                return (false, "未知支付状态")
            }
        } catch {
            return (false, "发起购买失败：\(error.localizedDescription)")
        }
    }

    /// 恢复已购项目（App Store 审核强制要求）
    func restorePurchases() async -> (Bool, String) {
        do {
            try await AppStore.sync()
            await refreshEntitlements()
            if isPro {
                return (true, "已成功恢复您的微步 Pro 会员权益")
            }
            return (false, "未查询到有效的历史购买记录")
        } catch {
            return (false, "恢复购买失败：\(error.localizedDescription)")
        }
    }

    func refreshEntitlements() async {
        var foundActiveId: String? = nil
        var foundExpiration: Date? = nil
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               ProPlanOption.allProductIds.contains(transaction.productID),
               transaction.revocationDate == nil {
                // 优先保留终身买断权益，其次保留有效订阅
                if transaction.productID == ProPlanOption.lifetimeId {
                    foundActiveId = transaction.productID
                    foundExpiration = nil
                    break
                }
                foundActiveId = transaction.productID
                foundExpiration = transaction.expirationDate
            }
        }
        if let active = foundActiveId {
            isPro = true
            activePlanId = active
            activeExpirationDate = foundExpiration
        } else if allowPreviewToggle && UserDefaults.standard.bool(forKey: previewUnlockedKey) {
            isPro = true
            activePlanId = "preview_mode"
            activeExpirationDate = nil
        } else {
            isPro = false
            activePlanId = nil
            activeExpirationDate = nil
        }
    }

    private func startTransactionListener() {
        transactionListener = Task.detached { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
    }
}
