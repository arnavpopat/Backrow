import SwiftUI

/// How much the student already knows. Shared with LEVELS on the server.
enum StudyLevel: String, CaseIterable, Identifiable, Codable {
    case high, college, grad

    var id: String { rawValue }

    var title: String {
        switch self {
        case .high: return "High school"
        case .college: return "College"
        case .grad: return "Grad or professional"
        }
    }

    var detail: String {
        switch self {
        case .high: return "Real terms, explained the first time"
        case .college: return "Proper terminology, no hand-holding"
        case .grad: return "Dense and precise"
        }
    }
}

/// What the student wants turned into a pack. Shown full screen while it's processed.
struct PackRequest: Identifiable {
    let id = UUID()
    var source: PackSource
    /// A recording or imported audio file in Documents/audio.
    var audioFile: String? = nil
    var duration: TimeInterval = 0
    var pdf: PreparedPDF? = nil
    var text: String = ""
    var title: String = ""
}

/// App-wide settings and navigation state, saved between launches.
@MainActor
final class AppState: ObservableObject {
    private var defaults: UserDefaults { .standard }

    private enum Key {
        static let userID = "appUserID"
        static let onboarded = "hasOnboarded"
        static let level = "studyLevel"
        static let introPaywall = "hasSeenIntroPaywall"
    }

    /// Anonymous id for the server's rate limiter. There are no accounts.
    let userID: String

    @Published var hasOnboarded: Bool {
        didSet { defaults.set(hasOnboarded, forKey: Key.onboarded) }
    }

    @Published var level: StudyLevel {
        didSet { defaults.set(level.rawValue, forKey: Key.level) }
    }

    /// The paywall is offered once right after onboarding; after that only at the free limit or on Pro features.
    @Published var hasSeenIntroPaywall: Bool {
        didSet { defaults.set(hasSeenIntroPaywall, forKey: Key.introPaywall) }
    }

    @Published var selectedTab: AppTab = .library
    /// Pushed screens with their own bottom controls (a pack, Ask) hide the floating tab bar.
    @Published var isTabBarHidden = false
    @Published var isRecording = false
    @Published var activeRequest: PackRequest?
    @Published var isPaywallPresented = false
    /// A pack to open after it's made.
    @Published var openPackID: UUID?

    init() {
        let defaults = UserDefaults.standard
        if let saved = defaults.string(forKey: Key.userID) {
            userID = saved
        } else {
            let fresh = UUID().uuidString
            defaults.set(fresh, forKey: Key.userID)
            userID = fresh
        }
        hasOnboarded = defaults.bool(forKey: Key.onboarded)
        level = StudyLevel(rawValue: defaults.string(forKey: Key.level) ?? "") ?? .college
        hasSeenIntroPaywall = defaults.bool(forKey: Key.introPaywall)
    }

    /// Shows onboarding again. Used by "Reset demo" in the Me tab.
    func resetOnboarding() {
        level = .college
        hasSeenIntroPaywall = false
        selectedTab = .library
        openPackID = nil
        hasOnboarded = false
    }
}
