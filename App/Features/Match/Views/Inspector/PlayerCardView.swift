import SwiftUI

struct PlayerCardView: View {
    let color: StoneColor
    let name: String
    let subtitle: String
    let captures: Int
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(
                    RadialGradient(
                        colors: color == .black
                            ? [Color(white: 0.34), Color(white: 0.08)]
                            : [Color.white, Color(white: 0.85)],
                        center: .topLeading,
                        startRadius: 1,
                        endRadius: 20
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.black.opacity(color == .white ? 0.2 : 0.4), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.2), radius: 2, x: 0, y: 1)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if isActive {
                        Text("Turn")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(.quaternary, in: Capsule())
                    }
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 0) {
                Text("\(captures)")
                    .font(.title3.weight(.semibold).monospacedDigit())
                Text("captures")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isActive ? Color.primary.opacity(0.08) : Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isActive ? Color.primary.opacity(0.18) : Color.clear, lineWidth: 1)
        )
        .opacity(isActive ? 1.0 : 0.82)
    }
}
