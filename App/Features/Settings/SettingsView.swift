import SwiftUI

struct SettingsView: View {
    @Bindable private var soundManager = SoundManager.shared
    @AppStorage("weiqi.app.language") private var appLanguage: String = "en"

    var body: some View {
        Form {
            Section(AppL10n.t("General", "Chung", lang: appLanguage)) {
                Picker(AppL10n.t("App Language", "Ngôn ngữ ứng dụng", lang: appLanguage), selection: $appLanguage) {
                    Text("English").tag("en")
                    Text("Tiếng Việt").tag("vi")
                }
            }

            Section(AppL10n.t("Sound", "Âm thanh", lang: appLanguage)) {
                Toggle(AppL10n.t("Enable Sound Effects", "Bật hiệu ứng âm thanh", lang: appLanguage), isOn: Binding(
                    get: { !soundManager.isMuted },
                    set: { soundManager.isMuted = !$0 }
                ))

                LabeledContent(AppL10n.t("Stone Sound", "Âm thanh đặt quân", lang: appLanguage)) {
                    HStack(spacing: 8) {
                        Picker(AppL10n.t("Stone Sound", "Âm thanh đặt quân", lang: appLanguage), selection: $soundManager.selectedStoneSound) {
                            ForEach(StoneSoundOption.allCases) { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .onChange(of: soundManager.selectedStoneSound) { _, newValue in
                            soundManager.previewStoneSound(newValue)
                        }

                        Button(AppL10n.t("Preview", "Nghe thử", lang: appLanguage)) {
                            soundManager.previewStoneSound(soundManager.selectedStoneSound)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize()
    }
}
