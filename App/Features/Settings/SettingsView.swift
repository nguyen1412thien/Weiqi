import SwiftUI

struct SettingsView: View {
    @Bindable private var soundManager = SoundManager.shared
    @AppStorage("weiqi.app.language") private var appLanguage: String = "en"

    var body: some View {
        Form {
            Section("General") {
                Picker("App Language", selection: $appLanguage) {
                    Text("English").tag("en")
                    Text("Tiếng Việt").tag("vi")
                }
            }

            Section("Sound") {
                Toggle("Enable Sound Effects", isOn: Binding(
                    get: { !soundManager.isMuted },
                    set: { soundManager.isMuted = !$0 }
                ))

                LabeledContent("Stone Sound") {
                    HStack(spacing: 8) {
                        Picker("Stone Sound", selection: $soundManager.selectedStoneSound) {
                            ForEach(StoneSoundOption.allCases) { option in
                                Text(option.displayName).tag(option)
                            }
                        }
                        .labelsHidden()
                        .fixedSize()
                        .onChange(of: soundManager.selectedStoneSound) { _, newValue in
                            soundManager.previewStoneSound(newValue)
                        }

                        Button("Preview") {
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
