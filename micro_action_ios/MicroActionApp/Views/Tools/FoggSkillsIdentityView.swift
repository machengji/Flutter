import SwiftUI

/// 第三批：5 大改变技能与身份印记（完全由真实记录自然推导，零虚构、零默认伪造）
struct FoggSkillsIdentitySectionCard: View {
    @EnvironmentObject private var appState: AppState

    private var snapshot: FoggSkillsAndIdentitySnapshot {
        appState.foggSkillsAndIdentitySnapshot
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            skillsOverviewCard
            identityGalleryCard
        }
    }

    private var skillsOverviewCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("我的改变能力", systemImage: "compass.drawing")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("已点亮 \(snapshot.activeSkillsCount)/5")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
            }

            ForEach(snapshot.skills) { skill in
                skillProgressRow(skill)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.primaryLight, interactive: false, shadowRadius: 8)
    }

    private func skillProgressRow(_ skill: FoggChangeSkillProgress) -> some View {
        let activeColor: Color = skill.realActionCount > 0 ? BotanicalTheme.primary : BotanicalTheme.textHint
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: skill.kind.symbolName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(activeColor)
                Text(skill.kind.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(BotanicalTheme.textPrimary)
                Spacer()
                Text("\(skill.stageLabel) · \(skill.realActionCount)/\(skill.targetForMastery)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(activeColor)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(BotanicalTheme.surfaceMuted)
                        .frame(height: 6)
                    Capsule()
                        .fill(BotanicalTheme.primary)
                        .frame(width: max(0, geo.size.width * skill.progressRatio), height: 6)
                }
            }
            .frame(height: 6)

            Text(skill.evidenceSummary)
                .font(.system(size: 11))
                .foregroundColor(BotanicalTheme.textSecondary)
        }
        .padding(.vertical, 3)
    }

    private var identityGalleryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("成长印记", systemImage: "seal.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
                Spacer()
                Text("\(snapshot.unlockedIdentityCount)/\(snapshot.identities.count)")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.warmInk)
            }

            ForEach(snapshot.identities) { item in
                identityRowCard(item)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 20, tint: BotanicalTheme.gold, interactive: false, shadowRadius: 8)
    }

    private func identityRowCard(_ item: IdentityImprintItem) -> some View {
        let iconColor: Color = item.isUnlocked ? BotanicalTheme.gold : BotanicalTheme.textHint
        let rowBg: Color = item.isUnlocked ? BotanicalTheme.warmBg : BotanicalTheme.surfaceMuted.opacity(0.65)
        let strokeColor: Color = item.isUnlocked ? BotanicalTheme.gold.opacity(0.45) : BotanicalTheme.border

        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: item.symbolName)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(iconColor)
                .frame(width: 30, height: 30)
                .background(BotanicalTheme.surface)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(item.isUnlocked ? BotanicalTheme.warmInk : BotanicalTheme.textSecondary)
                    Spacer()
                    Text(item.isUnlocked ? "已认出自己" : "\(min(item.realEvidenceCount, item.targetEvidenceCount))/\(item.targetEvidenceCount)")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(item.isUnlocked ? BotanicalTheme.primaryDark : BotanicalTheme.textHint)
                }

                Text(item.isUnlocked ? item.identityStatement : "解锁足迹：\(item.unlockRequirement)")
                    .font(.system(size: 11.5))
                    .foregroundColor(item.isUnlocked ? BotanicalTheme.textPrimary : BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .background(rowBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(strokeColor, lineWidth: 0.8))
    }
}

/// 独立弹窗封装版，方便侧边栏 / 洞察页 / 帮助页直接作为 Sheet 打开
struct FoggSkillsIdentitySheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                FoggSkillsIdentitySectionCard()
                    .padding(18)
            }
            .liquidSheetCanvasBackground()
            .navigationTitle("改变技能与身份印记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(BotanicalTheme.textSecondary)
                }
            }
        }
        .liquidGlassSheet(detents: [.large], cornerRadius: 34)
    }
}
