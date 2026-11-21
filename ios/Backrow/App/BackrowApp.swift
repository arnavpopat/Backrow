import SwiftUI

@main
struct BackrowApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var library = Library()
    @StateObject private var purchases = PurchaseManager()

    init() {
        AppAppearance.apply()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(library)
                .environmentObject(purchases)
                .tint(Theme.ink)
                .font(.bodyText)
                .preferredColorScheme(.light)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var purchases: PurchaseManager

    var body: some View {
        ZStack {
            if app.hasOnboarded {
                MainTabView()
                    // Kept on a different view from the recorder cover, so the two never compete.
                    .fullScreenCover(item: $app.activeRequest) { request in
                        ProcessingView(request: request)
                            .environmentObject(app)
                            .environmentObject(library)
                            .environmentObject(purchases)
                    }
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: app.hasOnboarded)
        .task {
            await purchases.start(userID: app.userID)
        }
        // Soft paywall: offered once after onboarding, then only at the free limit,
        // on Ask, or from the plan card. "Not now" always works.
        .sheet(isPresented: $app.isPaywallPresented) {
            PaywallView(onClose: { app.isPaywallPresented = false })
                .environmentObject(purchases)
        }
        .fullScreenCover(isPresented: $app.isRecording) {
            RecordView()
                .environmentObject(app)
                .environmentObject(library)
                .environmentObject(purchases)
        }
        .onChange(of: purchases.isPro) { _, isPro in
            if isPro { app.isPaywallPresented = false }
        }
    }
}

enum AppTab: Hashable, CaseIterable {
    case library, me

    var title: String {
        switch self {
        case .library: return "Library"
        case .me: return "Me"
        }
    }

    var symbol: String {
        switch self {
        case .library: return "square.stack"
        case .me: return "person"
        }
    }
}

/// Tabs keep their own state (TabView), but the system bar is hidden and a floating pill bar sits on top.
struct MainTabView: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        TabView(selection: $app.selectedTab) {
            LibraryView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.library)
            SettingsView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.me)
        }
        .overlay(alignment: .bottom) {
            if !app.isTabBarHidden {
                FloatingTabBar(selection: $app.selectedTab)
                    .padding(.horizontal, 88)
                    .padding(.bottom, 4)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: app.isTabBarHidden)
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }
}

/// Floating pill. The selected tab is a dark capsule with icon and label; the rest are thin icons.
struct FloatingTabBar: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let isSelected = tab == selection
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { selection = tab }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 16, weight: .light))
                        if isSelected {
                            Text(tab.title)
                                .font(.smallStrong)
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                    .foregroundStyle(isSelected ? Theme.onHero : Theme.inkSecondary)
                    .padding(.horizontal, isSelected ? 16 : 0)
                    .frame(maxWidth: isSelected ? nil : .infinity)
                    .frame(height: 44)
                    .background(Capsule().fill(isSelected ? Theme.ink : Color.clear))
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(5)
        .background(Capsule().fill(Theme.surface))
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

/// Shared check before making a pack: free users past their free packs see the paywall instead.
@MainActor
enum UsageGate {
    static func allowsNewPack(app: AppState, library: Library, purchases: PurchaseManager) -> Bool {
        if purchases.isPro || library.freePacksLeft > 0 { return true }
        app.isPaywallPresented = true
        return false
    }

    /// "2 free packs left", or "Pro" for subscribers.
    static func status(library: Library, purchases: PurchaseManager) -> String {
        if purchases.isPro { return "Pro" }
        let left = library.freePacksLeft
        switch left {
        case 0: return "No free packs left"
        case 1: return "1 free pack left"
        default: return "\(left) free packs left"
        }
    }
}
