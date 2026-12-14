import SwiftUI

/// 常驻「30 秒轻装整理台」：单卡聚焦、零积压总分母、支持留在温室 / 时光胶囊沉睡 / 冬眠留白 / 主动放下盖章庆祝
struct LightenDeclutterSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var skippedIds: Set<String> = []
    @State private var showSnoozePicker: Bool = false
    @State private var releaseNote: String = ""
    @State private var showReleaseNoteField: Bool = false
    @State private var feedbackBanner: String? = nil

    private var candidates: [PlanItem] {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        return appState.greenhousePlans
            .filter { !skippedIds.contains($0.id) }
            .sorted { a, b in
                let aAge = nowMs - a.effectiveLastTouchedMs
                let bAge = nowMs - b.effectiveLastTouchedMs
                if aAge != bAge { return aAge > bAge }
                return a.createTime < b.createTime
            }
    }

    private var currentPlan: PlanItem? {
        candidates.first
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let feedbackBanner {
                    HStack(spacing: 7) {
                        Image(systemName: "leaf.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(BotanicalTheme.primary)
                        Text(feedbackBanner)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(BotanicalTheme.primaryDark)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .transition(.opacity)
                }

                if let plan = currentPlan {
                    declutterCard(for: plan)
                } else {
                    emptyDeclutterState
                }

                Spacer(minLength: 0)
            }
            .padding(18)
            .liquidSheetCanvasBackground()
            .navigationTitle("30 秒轻装整理台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        SensoryFeedbackService.shared.lightTap()
                        dismiss()
                    }
                    .foregroundColor(BotanicalTheme.primary)
                }
            }
        }
    }

    private func declutterCard(for plan: PlanItem) -> some View {
        let staleDays = appState.staleDays(for: plan)
        let subCount = appState.directSubPlans(of: plan.id).count

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 6) {
                Text(staleDays == 0 ? "今天刚放进温室" : "已在温室安静待了 \(staleDays) 天")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())

                if let tag = plan.categoryTag?.trimmingCharacters(in: .whitespacesAndNewlines), !tag.isEmpty {
                    Text("#\(tag)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }

                Spacer()
            }

            Text(plan.name)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let original = plan.originalWarmName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !original.isEmpty,
               original != plan.name {
                Text("曾写下：\(original)")
                    .font(.system(size: 12))
                    .foregroundColor(BotanicalTheme.textHint)
            }

            if let spark = plan.originSpark?.trimmingCharacters(in: .whitespacesAndNewlines),
               !spark.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Label("当初为什么想做", systemImage: "flame")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(BotanicalTheme.warmInk)
                    Text(spark)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BotanicalTheme.warmBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BotanicalTheme.warmBorder, lineWidth: 0.8)
                )
            }

            if let notes = plan.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 12.5))
                    .foregroundColor(BotanicalTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BotanicalTheme.surfaceMuted.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            if subCount > 0 {
                Text("含 \(subCount) 个子步骤")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(BotanicalTheme.textSecondary)
            }

            Text("不用每一颗念头都变成负担，按此刻的心意替它挑一个去处就好。")
                .font(.system(size: 12))
                .foregroundColor(BotanicalTheme.textSecondary)

            // 1. 主动放下 · 盖章告别
            if showReleaseNoteField {
                TextField("写一句轻松告别的话（选填）…", text: $releaseNote)
                    .font(.system(size: 13))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(BotanicalTheme.surfaceMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            Button {
                SensoryFeedbackService.shared.lightTap()
                let note = releaseNote
                releaseNote = ""
                showReleaseNoteField = false
                showSnoozePicker = false
                Task { @MainActor in
                    await appState.releasePlanMindfully(id: plan.id, note: note, celebrate: true)
                    dismiss()
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "seal.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("主动放下 · 盖章告别")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(BotanicalTheme.warmInk)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(BotanicalTheme.warmBg)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.warmBorder, lineWidth: 1))
            }
            .buttonStyle(ScaleBounceButtonStyle(scale: 0.97))

            if !showReleaseNoteField {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showReleaseNoteField = true
                    }
                } label: {
                    Text("+ 留一句放下感言（可选）")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(BotanicalTheme.textHint)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
            }

            // 2. 时光胶囊：先睡一会儿，改天再敲我
            VStack(spacing: 8) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        showSnoozePicker.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "moon.zzz.fill")
                            .font(.system(size: 13))
                        Text("先睡一会儿，改天再敲我")
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .foregroundColor(BotanicalTheme.primaryDark)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(BotanicalTheme.primarySoft)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if showSnoozePicker {
                    HStack(spacing: 8) {
                        snoozeOptionButton("下周末", days: nextWeekendDaysOffset(), plan: plan)
                        snoozeOptionButton("两周后", days: 14, plan: plan)
                        snoozeOptionButton("下个月", days: 30, plan: plan)
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }

            // 3. 留在温室 / 收进冬眠留白匣
            HStack(spacing: 10) {
                Button {
                    SensoryFeedbackService.shared.selection()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        skippedIds.insert(plan.id)
                        showSnoozePicker = false
                        showReleaseNoteField = false
                        feedbackBanner = "「\(plan.name)」继续留在温室"
                    }
                } label: {
                    Text("留在温室")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.surfaceMuted)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    SensoryFeedbackService.shared.lightTap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        appState.archivePlan(id: plan.id)
                        showSnoozePicker = false
                        showReleaseNoteField = false
                        feedbackBanner = "已收进冬眠留白匣，随时可唤醒"
                    }
                } label: {
                    Text("收进冬眠留白匣")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(BotanicalTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(BotanicalTheme.surfaceMuted.opacity(0.8))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(BotanicalTheme.border, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(BotanicalTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(BotanicalTheme.borderStrong, lineWidth: 0.9)
        )
        .id(plan.id)
        .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .trailing)), removal: .opacity.combined(with: .move(edge: .leading))))
    }

    private func snoozeOptionButton(_ label: String, days: Int, plan: PlanItem) -> some View {
        Button {
            SensoryFeedbackService.shared.lightTap()
            let targetDate = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
            let targetMs = Int64(Calendar.current.startOfDay(for: targetDate).timeIntervalSince1970 * 1000) + 9 * 3_600_000
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                appState.snoozePlanResurface(planId: plan.id, resurfaceAtMs: targetMs)
                showSnoozePicker = false
                feedbackBanner = "「\(plan.name)」已安睡，\(label)再轻轻敲你"
            }
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(BotanicalTheme.primaryDark)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(BotanicalTheme.surfaceMuted)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(BotanicalTheme.primary.opacity(0.26), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func nextWeekendDaysOffset() -> Int {
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: Date())
        let daysToSat = (7 - wd + 7) % 7
        return daysToSat == 0 ? 7 : daysToSat
    }

    private var emptyDeclutterState: some View {
        VStack(spacing: 14) {
            Image("CanopyEmptyArchive")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)

            Text("温室已经轻装透亮啦")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(BotanicalTheme.textPrimary)

            Text("这一轮看过的愿望都已经各得其所，剩下的只管慢慢走。")
                .font(.system(size: 13))
                .foregroundColor(BotanicalTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            if !skippedIds.isEmpty {
                Button("再看一遍刚才留下的") {
                    withAnimation {
                        skippedIds.removeAll()
                        feedbackBanner = nil
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(BotanicalTheme.primary)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .background(BotanicalTheme.surface.opacity(0.86))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
