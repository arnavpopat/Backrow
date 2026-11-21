import Foundation

/// Everything you might want to change before shipping lives here.
enum AppConfig {
    static let appName = "Backrow"

    /// Your deployed server, for example "https://backrow-api.vercel.app" (no trailing slash).
    /// Leave empty for demo mode: the app shows built-in sample packs and needs no server.
    static let apiBaseURL = ""

    /// Optional. If you set APP_KEY on the server, put the same value here.
    /// It only stops casual abuse; anyone can pull it out of the app binary.
    static let appKey = ""

    /// App Store subscription product ids. They must match App Store Connect and Products.storekit.
    static let weeklyProductID = "com.backrow.pro.weekly"
    static let yearlyProductID = "com.backrow.pro.yearly"
    static var productIDs: [String] { [weeklyProductID, yearlyProductID] }

    /// Study packs a free user can make in total. Opening saved packs, flashcards and quizzes stays free.
    static let freePacks = 3

    /// Ask questions a free user can try in total. Pro is unlimited (the server still caps a day).
    static let freeQuestions = 5

    /// Upload limits. The server (Vercel) rejects bodies over 4.5 MB, and base64 adds a third.
    static let maxUploadBytes = 3_200_000
    static let maxPDFPages = 60
    /// Text kept from a PDF or a transcript, about two hours of speech.
    static let maxTextCharacters = 150_000
    /// Longest recording, so a forgotten recording doesn't fill the phone.
    static let maxRecordingSeconds: TimeInterval = 3 * 3600

    /// Apple's standard EULA. Replace with your own terms if you have them.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    /// Set before App Store submission: Apple requires a privacy policy link on the paywall.
    static let privacyURL: URL? = nil
}
