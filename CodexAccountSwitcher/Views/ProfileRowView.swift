import SwiftUI

struct ProfileRowView: View {
    let profile: CodexProfile
    let isBusy: Bool
    let isProbingQuota: Bool
    let onSwitch: () -> Void
    let onRefreshQuota: () -> Void
    let onRefreshSnapshot: () -> Void
    let onOpenFolder: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    private var displayedQuotaStatus: QuotaStatus {
        isProbingQuota ? .probing : profile.effectiveQuotaStatus
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Label(profile.name, systemImage: profile.accountType.systemImage)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(Color.primary)

                        Text(profile.accountType.title)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(profile.accountType == .business ? Color.blue.opacity(0.15) : Color.teal.opacity(0.15))
                            .foregroundStyle(profile.accountType == .business ? Color.blue : Color.teal)
                            .clipShape(Capsule())

                        if profile.isActive {
                            Label("当前激活", systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.blue)
                        }
                    }

                    Text(profile.displaySubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let identityLine = profile.identityLine {
                        Text(identityLine)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if profile.requiresReauthentication {
                        Label("需要在 Codex 中重新登录", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.orange)
                    }
                }

                Spacer()

                statusBadge(for: displayedQuotaStatus)
            }

            Divider()
                .background(Color.blue.opacity(0.1))

            quotaSection

            HStack {
                Button(profile.isActive ? "当前" : "切换", action: onSwitch)
                    .disabled(isBusy || profile.isActive)
                    .buttonStyle(.borderedProminent)
                    .tint(.blue)

                Button(profile.isActive ? "刷新额度" : "检测额度", action: onRefreshQuota)
                    .disabled(isBusy || isProbingQuota || profile.requiresReauthentication)

                Button("更新快照", action: onRefreshSnapshot)
                    .disabled(isBusy)

                Button("目录", action: onOpenFolder)

                Spacer()

                Button("重命名", action: onRename)
                Button("删除", role: .destructive, action: onDelete)
                    .disabled(isBusy)
                    .tint(.red)
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white.opacity(0.85))
                .shadow(color: Color.black.opacity(0.06), radius: 20, x: 0, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.8), lineWidth: 1.0)
        )
        .scaleEffect(isHovered ? 1.01 : 1.0)
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)
    }

    @ViewBuilder
    private var quotaSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Label(
                    profile.quotaSnapshot?.planDisplayTitle ?? "尚未检测",
                    systemImage: "gauge.with.dots.needle.33percent"
                )
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.primary.opacity(0.8))

                if let creditsTitle = profile.quotaSnapshot?.credits?.displayTitle {
                    Text(creditsTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            if let snapshot = profile.quotaSnapshot {
                HStack(alignment: .top, spacing: 12) {
                    if let primaryWindow = snapshot.primaryWindow {
                        quotaMetricCard(for: primaryWindow)
                    }
                    if let secondaryWindow = snapshot.secondaryWindow {
                        quotaMetricCard(for: secondaryWindow)
                    }
                }
            } else {
                Label(profile.quotaFreshnessLine, systemImage: displayedQuotaStatus.systemImage)
                    .font(.caption)
                    .foregroundStyle(color(for: displayedQuotaStatus))
                    .padding(.top, 4)
            }

            HStack {
                Text(profile.quotaFreshnessLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                if let source = profile.quotaLastSource, let checkedAt = profile.quotaLastCheckedAt {
                    Text("·")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text("来源：\(source.title) (\(checkedAt.formatted(date: .omitted, time: .shortened)))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 2)

            if !profile.isActive {
                Text("检测额度会发起一次极轻量官方请求，可能轻微消耗该档案的少量额度。")
                    .font(.caption2)
                    .foregroundStyle(.secondary.opacity(0.8))
            }
        }
    }

    private func quotaMetricCard(for window: QuotaWindow) -> some View {
        let remainingRatio = window.remainingPercent / 100.0
        let progressColor: Color = {
            if remainingRatio >= 0.9 { return .blue }
            if remainingRatio >= 0.2 { return .green }
            return .red
        }()
        
        return VStack(alignment: .leading, spacing: 8) {
            Text(window.windowTitle)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.primary)
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(progressColor.opacity(0.12))
                        .frame(height: 8)
                    
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [progressColor.opacity(0.6), progressColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, min(geometry.size.width, geometry.size.width * CGFloat(remainingRatio))), height: 8)
                        .shadow(color: progressColor.opacity(0.4), radius: 4, x: 0, y: 2)
                }
            }
            .frame(height: 8)

            HStack {
                Text("剩余 \(Int(window.remainingPercent.rounded()))%")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(progressColor)
                
                Spacer()
                
                Text(window.resetDescription())
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(progressColor.opacity(0.04))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(progressColor.opacity(0.1), lineWidth: 1)
                )
        )
    }

    private func statusBadge(for status: QuotaStatus) -> some View {
        Label(status.title, systemImage: status.systemImage)
            .font(.caption.weight(.bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color(for: status).opacity(0.12))
            .foregroundStyle(color(for: status))
            .clipShape(Capsule())
    }

    private func color(for status: QuotaStatus) -> Color {
        switch status {
        case .fresh:
            return .blue
        case .stale:
            return .orange
        case .unavailable:
            return .secondary
        case .requiresReauth:
            return .orange
        case .probing:
            return .teal
        }
    }
}
