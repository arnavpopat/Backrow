import SwiftUI

/// "Me": totals, study level, plan, and app info.
struct SettingsView: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var purchases: PurchaseManager
    @State private var confirmReset = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }

    private var hoursRecorded: String {
        let seconds = library.packs.reduce(0) { $0 + $1.duration }
        let hours = seconds / 3600
        return hours >= 10 ? String(Int(hours.rounded())) : String(format: "%.1f", hours)
    }

    private var cardsKnown: Int {
        library.packs.reduce(0) { $0 + $1.known.count }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    ScreenHeader(meta: "\(AppConfig.appName) · v\(version)", title: "Me")
                        .padding(.bottom, Theme.Space.s)

                    totalsCard
                    levelCard
                    planCard

                    VStack(alignment: .leading, spacing: 14) {
                        CardTitle("Notes")
                        SettingsRow(label: "Server",
                                    value: APIClient.shared.isDemoMode ? "Demo mode, built-in sample packs" : "Connected")
                        SettingsRow(label: "Transcripts", value: "Made by Apple speech recognition, on device where supported. Recordings stay on your phone.")
                        Text("Notes are written by AI from an automatic transcript and can contain mistakes, especially names and numbers. Check anything you rely on against the recording.")
                            .font(.fineText)
                            .foregroundStyle(Theme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()

                    VStack(alignment: .leading, spacing: 14) {
                        CardTitle("About")
                        Text("Ask before recording a class; some schools and lecturers don't allow it.")
                            .font(.fineText)
                            .foregroundStyle(Theme.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Link(destination: AppConfig.termsURL) { SettingsLinkRow(label: "Terms of use") }
                        if let privacy = AppConfig.privacyURL {
                            Link(destination: privacy) { SettingsLinkRow(label: "Privacy policy") }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .cardStyle()

                    VStack(alignment: .leading, spacing: 8) {
                        Button { confirmReset = true } label: {
                            Text("Reset demo")
                                .font(.bodyStrong)
                                .foregroundStyle(Theme.danger)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(Capsule().fill(Theme.surface))
                                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        Text("Deletes every pack and recording and the free counts, and shows onboarding again. With simulated purchases it also cancels the test subscription.")
                            .font(.fineText)
                            .foregroundStyle(Theme.inkSecondary)
                            .padding(.horizontal, 8)
                    }
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.s)
                .padding(.bottom, Theme.tabBarClearance)
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Reset the demo?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) {
                    purchases.resetTestPurchase()
                    library.reset()
                    app.resetOnboarding()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every pack and recording will be deleted.")
            }
        }
    }

    private var totalsCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                CardTitle("This semester")
                Spacer()
                MetaLabel("All time")
            }
            MetricText(value: hoursRecorded, unit: "hours recorded", size: 56)
            HStack(spacing: Theme.Space.xxl) {
                SettingsRow(label: "Packs", value: "\(library.packs.count)")
                SettingsRow(label: "Courses", value: "\(library.courses.count)")
                SettingsRow(label: "Cards known", value: "\(cardsKnown)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var levelCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            CardTitle("Level")
            Picker("Level", selection: $app.level) {
                ForEach(StudyLevel.allCases) { level in
                    Text(level == .grad ? "Grad" : level.title).tag(level)
                }
            }
            .pickerStyle(.segmented)
            Text(app.level.detail + ". Applies to new packs.")
                .font(.fineText)
                .foregroundStyle(Theme.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                CardTitle("Plan")
                Spacer()
                HStack(spacing: 6) {
                    StatusDot(color: purchases.isPro ? Theme.ok : Theme.inkTertiary)
                    MetaLabel(purchases.isPro ? "Pro" : "Free")
                }
            }
            if purchases.isPro {
                Text("Unlimited lectures, PDFs and questions.")
                    .font(.bodyText)
                    .foregroundStyle(Theme.ink)
            } else {
                Text("\(library.freePacksLeft) of \(AppConfig.freePacks) free packs left, and \(library.freeQuestionsLeft) of \(AppConfig.freeQuestions) free questions.")
                    .font(.bodyText)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Button("See Pro") { app.isPaywallPresented = true }
                    .buttonStyle(PrimaryButtonStyle(icon: "arrow.up.right"))
            }
            if purchases.isTestMode {
                MetaLabel("Simulated purchases · nothing is charged", color: Theme.inkTertiary)
            }
            Button("Restore purchases") {
                Task { await purchases.restore() }
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .alert("Something went wrong", isPresented: Binding(
            get: { purchases.errorMessage != nil && !app.isPaywallPresented },
            set: { if !$0 { purchases.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(purchases.errorMessage ?? "")
        }
    }
}

private struct SettingsRow: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            MetaLabel(label)
            Text(value)
                .font(.bodyText)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SettingsLinkRow: View {
    let label: String

    var body: some View {
        HStack {
            Text(label)
                .font(.bodyText)
                .foregroundStyle(Theme.ink)
            Spacer()
            ArrowBadge()
        }
    }
}
