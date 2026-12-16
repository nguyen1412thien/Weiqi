import SwiftUI

struct OGSChallengeOptionsForm: View {
    @Binding var options: OGSChallengeOptions

    private let handicapChoices: [(label: String, value: Int)] = [
        ("None (0)", 0),
        ("Automatic", -1),
        ("2 Stones", 2),
        ("3 Stones", 3),
        ("4 Stones", 4),
        ("5 Stones", 5),
        ("6 Stones", 6),
        ("7 Stones", 7),
        ("8 Stones", 8),
        ("9 Stones", 9)
    ]

    private let komiChoices: [(label: String, value: Double?)] = [
        ("Automatic", nil),
        ("0.5", 0.5),
        ("6.5", 6.5),
        ("7.5", 7.5)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Game Name")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                TextField("Match Name", text: $options.name)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Board Size")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Picker("Board Size", selection: $options.boardSize) {
                        ForEach(BoardSize.allCases) { size in
                            Text(size.label).tag(size)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Color")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Picker("Color", selection: $options.challengerColor) {
                        ForEach(OGSChallengerColor.allCases) { color in
                            Text(color.displayName).tag(color)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Time Control")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Picker("Speed", selection: $options.speed) {
                        ForEach(OGSSpeedPreset.allCases) { preset in
                            Text("\(preset.rawValue) (\(preset.subtitle))").tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Ruleset")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Picker("Ruleset", selection: $options.ruleset) {
                        ForEach(OGSRuleset.allCases) { rule in
                            Text(rule.displayName).tag(rule)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Handicap")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Picker("Handicap", selection: $options.handicap) {
                        ForEach(handicapChoices, id: \.value) { item in
                            Text(item.label).tag(item.value)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Komi")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Picker("Komi", selection: $options.komi) {
                        ForEach(komiChoices, id: \.label) { item in
                            Text(item.label).tag(item.value)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            HStack(spacing: 24) {
                Toggle("Ranked Match", isOn: $options.ranked)
                Toggle("Private Game", isOn: $options.isPrivate)
            }
            .font(.callout)
            .padding(.top, 2)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }
}
