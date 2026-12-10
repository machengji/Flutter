import SwiftUI

/// App Store 上架合规：隐私政策与用户服务协议视图（含新版 AppIcon 品牌卡）
struct LegalSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // 新版 1B+ AppIcon 品牌卡
                    HStack(spacing: 14) {
                        Image("BrandAppIcon1B")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(BotanicalTheme.borderStrong, lineWidth: 1)
                            )
                            .shadow(color: BotanicalTheme.shadowLight, radius: 10, y: 4)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("微步 · 本地优先")
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundColor(BotanicalTheme.textPrimary)
                            Text("温柔陪伴每一小步 · 所有核心记录默认仅保存于您的设备本地")
                                .font(.system(size: 12))
                                .foregroundColor(BotanicalTheme.textSecondary)
                                .lineSpacing(3)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .background(BotanicalTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(BotanicalTheme.border, lineWidth: 1)
                    )

                    section(
                        title: "1. 数据存储与本地优先原则",
                        body: "「微步」高度重视您的个人隐私。您的愿望、子任务、微习惯打卡记录、时间锚点及成长树微光记录默认均仅保存在您的设备本地。您可随时在「设置 → 本地 JSON 文件备份与恢复」中导出完整备份，或通过卸载应用清除全部本地数据。"
                    )
                    section(
                        title: "2. 系统权限用途说明",
                        body: "• 系统日历权限：仅在您开启「完成足迹自动记入系统日历」时使用，用于向专属「微步」日历写入已完成事项足迹。\n• 系统提醒事项权限：仅在您开启双向同步或将愿望加入提醒事项时使用，用于在「微步」列表中同步待办状态。\n• 本地通知权限：用于按您设定的时间锚点发送本地定时提醒。\n• 相册写入权限：仅在您主动点击「存海报」时使用，用于将庆祝海报保存至系统相册，我们不会读取您的相册内容。"
                    )
                    section(
                        title: "3. 第三方接口与智能 AI 服务说明",
                        body: "• 在线诗文与轻松一笑：仅通过加密 HTTPS 获取公开纯净诗文与冷笑话，不向接口上传您的个人任务、身份或设备隐私信息；也可随时在设置中切换为「仅本地离线库」。\n• 自定义 AI 接口：仅在您主动配置个人 API Key 并点击触发 AI 功能时，直接由本机将当前选择的任务名称或统计摘要发送至您指定的兼容 OpenAI 接口，不经过任何第三方中转。"
                    )
                    section(
                        title: "4. 订阅与内购说明",
                        body: "微步 Pro 会员支持月度订阅、年度订阅与终身买断，全部通过 Apple App Store 内购（StoreKit 2）完成结算。您可随时在系统「设置 -> Apple ID -> 订阅」中管理或取消自动续期，亦可在会员订购页随时点击「恢复购买」。"
                    )
                    section(
                        title: "5. 免责声明",
                        body: "AI 生成的拆解建议、庆祝语与成长洞察仅供日常自我激励与效率参考，不构成医疗、心理诊疗或专业建议。"
                    )
                }
                .padding(20)
            }
            .background(BotanicalTheme.canvas.ignoresSafeArea())
            .navigationTitle("隐私政策与用户协议")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private func section(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(BotanicalTheme.primary)
            Text(body)
                .font(.system(size: 13.5))
                .foregroundColor(BotanicalTheme.textSecondary)
                .lineSpacing(4)
        }
    }
}
