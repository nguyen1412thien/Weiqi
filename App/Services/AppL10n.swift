import Foundation

enum AppL10n {
    static func isVI(_ code: String) -> Bool {
        code == "vi"
    }

    static func t(_ en: String, _ vi: String, lang: String) -> String {
        lang == "vi" ? vi : en
    }
}
