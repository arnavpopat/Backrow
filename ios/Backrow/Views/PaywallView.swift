import SwiftUI

/// Soft paywall for Backrow Pro. Shown once after onboarding, when the free packs or free
/// questions run out, and from the plan card. "Not now" always closes it.
struct PaywallView: View {
    @EnvironmentObject private var purchases: PurchaseManager
    @State private var selectedPlanID = AppConfig.weeklyProductID
    let onClose: () -> Void

    private var selectedPlan: PlanOption? {
        purchases.plans.first { $0.id == selectedPlanID } ?? purchases.plans.first
    }

    private struct Row: Hashable {
        let label: String
        let free: String
        let pro: String
    }

    private let rows: [Row] = [
        Row(label: "Lectures and PDFs", free: "\(AppConfig.freePacks) in total", pro: "Unlimited"),
        Row(label: "Ask the lecture", free: "\(AppConfig.freeQuestions) questions", pro: "Unlimited"),
        Row(label: "Recording length", free: "Up to 3 h", pro: "Up to 3 h"),
        Row(label: "Flashcards and quizzes", free: "Included", pro: "Included"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                MetaLabel("Backrow Pro")
                Spacer()
                Button("Not now", action: onClose)
                    .font(.smallStrong)
                    .foregroundStyle(Theme.inkSecondary)
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.top, Theme.Space.l)

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    hero
                    comparison

                    if purchases.plans.isEmpty {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding()
                    } else {
                        VStack(spacing: 10) {
                            ForEach(purchases.plans) { plan in
                                PlanRow(plan: plan, isSelected: plan.id == selectedPlan?.id) {
                                    selectedPlanID = plan.id
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.vertical, Theme.Space.l)
            }

            VStack(spacing: 12) {
                Button {
                    guard let plan = selectedPlan else { return }
                    Task { await purchases.buy(plan) }
                } label: {
                    if purchases.isWorking {
                        ProgressView().tint(Theme.onHero)
                    } else {
                        Text(selectedPlan?.hasTrial == true ? "Start free trial" : "Continue")
                    }
                }
                .buttonStyle(PrimaryButtonStyle(icon: "arrow.right", status: selectedPlan.map(statusText)))
                .disabled(selectedPlan == nil || purchases.isWorking)

                if let plan = selectedPlan {
                    Text(plan.hasTrial ? "\(plan.detail). Cancel anytime in Settings." : plan.detail)
                        .font(.fineText)
                        .foregroundStyle(Theme.inkSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }

                footer

                if purchases.isTestMode {
                    HStack(spacing: 6) {
                        StatusDot(color: Theme.accent)
                        MetaLabel("Test mode · nothing is charged")
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, Theme.Space.l)
        }
        .screenBackground()
        .alert("Something went wrong", isPresented: Binding(
            get: { purchases.errorMessage != nil },
            set: { if !$0 { purchases.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(purchases.errorMessage ?? "")
        }
    }

    private func statusText(_ plan: PlanOption) -> String {
        plan.hasTrial ? "Free trial" : "\(plan.price) \(plan.period)"
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                CardTitle("Pro", color: Theme.onHero)
                Spacer()
                MetaLabel("Lectures · PDFs · slides", color: Theme.onHeroSecondary)
            }
            Text("Every lecture, written up")
                .font(.heroTitle)
                .foregroundStyle(Theme.onHero)
                .fixedSize(horizontal: false, vertical: true)
            Text("Record every class this semester and get notes, a mind map, flashcards and a quiz for each, plus unlimited questions.")
                .font(.smallText)
                .foregroundStyle(Theme.onHeroSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroCardStyle()
    }

    private var comparison: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                MetaLabel("Free").frame(width: 112, alignment: .leading)
                MetaLabel("Pro", color: Theme.ink).frame(width: 80, alignment: .leading)
            }
            .padding(.bottom, 10)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 {
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(row.label)
                        .font(.smallText)
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    Text(row.free)
                        .font(.smallText)
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 112, alignment: .leading)
                    Text(row.pro)
                        .font(.smallStrong)
                        .foregroundStyle(Theme.ink)
                        .frame(width: 80, alignment: .leading)
                }
                .padding(.vertical, 12)
            }
        }
        .cardStyle()
    }

    private var footer: some View {
        HStack(spacing: 20) {
            Button("Restore") {
                Task { await purchases.restore() }
            }
            Link("Terms", destination: AppConfig.termsURL)
            if let privacy = AppConfig.privacyURL {
                Link("Privacy", destination: privacy)
            }
        }
        .font(.smallText)
        .foregroundStyle(Theme.inkSecondary)
        .frame(maxWidth: .infinity)
    }
}

private struct PlanRow: View {
    let plan: PlanOption
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .strokeBorder(isSelected ? Theme.ink : Theme.hairline, lineWidth: 1.5)
                    if isSelected {
                        Circle().fill(Theme.ink).padding(5)
                    }
                }
                .frame(width: 22, height: 22)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(plan.title)
                            .font(.bodyStrong)
                            .foregroundStyle(Theme.ink)
                        if let badge = plan.badge {
                            MetaLabel(badge, color: Theme.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Theme.accent.opacity(0.1)))
                        }
                    }
                    Text(plan.detail)
                        .font(.fineText)
                        .foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(plan.price)
                        .font(.geist(22, .light, relativeTo: .title3))
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                    MetaLabel(plan.period)
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .strokeBorder(isSelected ? Theme.ink : Theme.hairline, lineWidth: isSelected ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
