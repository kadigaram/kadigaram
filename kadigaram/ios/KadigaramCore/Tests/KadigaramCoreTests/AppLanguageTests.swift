import Testing
@testable import KadigaramCore

struct AppLanguageTests {
    @Test func offersEnglishTamilAndSanskrit() {
        #expect(AppLanguage.available == [.english, .tamil, .sanskrit])
    }

    @Test func keepsASavedLanguageThatIsOffered() {
        #expect(AppLanguage.availableLanguage(from: "ta") == .tamil)
        #expect(AppLanguage.availableLanguage(from: "sa") == .sanskrit)
    }

    @Test func fallsBackToEnglishForOtherLanguages() {
        // Someone who picked Telugu in an earlier build gets English, not an untranslated screen.
        #expect(AppLanguage.availableLanguage(from: "te") == .english)
        #expect(AppLanguage.availableLanguage(from: "xx") == .english)
        #expect(AppLanguage.availableLanguage(from: nil) == .english)
    }
}
