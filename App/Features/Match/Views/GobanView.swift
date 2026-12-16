import SwiftUI

struct GobanView: View {
    private struct StoneRemoval: Equatable {
        let id = UUID()
        let stones: [BoardPoint: StoneColor]
        let startedAt = ContinuousClock.now
    }

    @Bindable var store: MatchSessionStore
    var scoreMarks: [BoardPoint: StoneColor] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredPoint: BoardPoint?
    @State private var settledPlacementId: UUID?
    @State private var activeRemoval: StoneRemoval?
    @State private var settledRemovalId: UUID?

    private let placementDuration: Duration = .milliseconds(320)
    private let removalDuration: Duration = .milliseconds(220)

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let boardSize = store.configuration.boardSize.rawValue
            let margin = store.showsCoordinates ? max(28, side * 0.068) : max(18, side * 0.045)
            let gridSpan = max(1, side - margin * 2)
            let step = gridSpan / CGFloat(max(1, boardSize - 1))
            let origin = CGPoint(x: margin, y: margin)
            let displayedStones = store.displayedStones
            let markedPoint = store.showsLastMoveMarker ? store.displayedLastMovePoint : nil
            let placement = store.stonePlacement
            let activePlacement = reduceMotion || placement?.id == settledPlacementId ? nil : placement

            ZStack {
                boardBackground
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(borderStrokeColor, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)

                let currentRemoval = activeRemoval.flatMap { removal in
                    (!reduceMotion && settledRemovalId != removal.id) ? removal : nil
                }

                TimelineView(.animation(paused: activePlacement == nil && currentRemoval == nil)) { _ in
                    let placementScale = activePlacement.map { placement in
                        let progress = min(1, placement.startedAt.duration(to: .now) / placementDuration)
                        let remaining = 1 - progress
                        return 1 + 0.24 * remaining * remaining * cos(progress * .pi * 1.7)
                    } ?? 1.0

                    let removalProgress = currentRemoval.map { removal in
                        min(1, removal.startedAt.duration(to: .now) / removalDuration)
                    } ?? 1.0

                    Canvas { context, _ in
                        drawGrid(in: &context, origin: origin, gridSpan: gridSpan, step: step, boardSize: boardSize)
                        drawStarPoints(in: &context, origin: origin, step: step)

                        if store.showsCoordinates {
                            drawCoordinates(in: &context, origin: origin, gridSpan: gridSpan, step: step, boardSize: boardSize)
                        }

                        if let hovered = hoveredPoint, displayedStones[hovered] == nil, store.canLocalPlayerMove {
                            drawStone(
                                in: &context,
                                at: hovered,
                                color: store.currentTurn,
                                origin: origin,
                                step: step,
                                isLastMove: false,
                                isPreview: true
                            )
                        }

                        if let currentRemoval, removalProgress < 1 {
                            let scale = max(0.25, 1.0 - 0.65 * removalProgress)
                            let opacity = max(0.0, 1.0 - removalProgress)
                            for (point, color) in currentRemoval.stones where displayedStones[point] == nil {
                                drawStone(
                                    in: &context,
                                    at: point,
                                    color: color,
                                    origin: origin,
                                    step: step,
                                    isLastMove: false,
                                    placementScale: scale,
                                    opacityOverride: opacity
                                )
                            }
                        }

                        for (point, color) in displayedStones {
                            drawStone(
                                in: &context,
                                at: point,
                                color: color,
                                origin: origin,
                                step: step,
                                isLastMove: point == markedPoint,
                                placementScale: point == activePlacement?.point ? placementScale : 1.0
                            )
                        }

                        for (point, color) in scoreMarks {
                            let side = step * 0.34
                            let rect = CGRect(
                                x: origin.x + CGFloat(point.col) * step - side / 2,
                                y: origin.y + CGFloat(point.row) * step - side / 2,
                                width: side, height: side
                            )
                            let square = Path(roundedRect: rect, cornerRadius: side * 0.10)
                            context.fill(square, with: .color(color == .black ? .black : .white))
                            context.stroke(square, with: .color(color == .black ? .white.opacity(0.65) : .black.opacity(0.65)), lineWidth: 1)
                        }

                        if let hintPoint = store.coachHintPoint, displayedStones[hintPoint] == nil {
                            let center = CGPoint(x: origin.x + CGFloat(hintPoint.col) * step, y: origin.y + CGFloat(hintPoint.row) * step)
                            let radius = step * 0.42
                            let ring = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                            context.fill(ring, with: .color(Color.white.opacity(0.22)))
                            context.stroke(ring, with: .color(Color.white.opacity(0.95)), lineWidth: 2.5)
                        }
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        hoveredPoint = nearestPoint(to: location, margin: margin, step: step, boardSize: boardSize)
                    case .ended:
                        hoveredPoint = nil
                    }
                }
                .gesture(
                    SpatialTapGesture()
                        .onEnded { value in
                            if let point = nearestPoint(to: value.location, margin: margin, step: step, boardSize: boardSize) {
                                store.placeStone(at: point)
                            }
                        }
                )
            }
            .frame(width: side, height: side)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(20)
        .onChange(of: store.displayedStones) { oldStones, newStones in
            guard !reduceMotion else { return }
            let removed = oldStones.filter { point, _ in newStones[point] == nil }
            if !removed.isEmpty {
                activeRemoval = StoneRemoval(stones: removed)
            }
        }
        .task(id: store.stonePlacement?.id) {
            guard let placement = store.stonePlacement else { return }
            do {
                try await ContinuousClock().sleep(until: placement.startedAt.advanced(by: placementDuration))
            } catch {
                return
            }
            settledPlacementId = placement.id
        }
        .task(id: activeRemoval?.id) {
            guard let removal = activeRemoval else { return }
            do {
                try await ContinuousClock().sleep(until: removal.startedAt.advanced(by: removalDuration))
            } catch {
                return
            }
            settledRemovalId = removal.id
            activeRemoval = nil
        }
        .accessibilityLabel("Go board \(store.configuration.boardSize.label)")
    }

    @ViewBuilder
    private var boardBackground: some View {
        switch store.boardMaterial {
        case .kaya:
            LinearGradient(
                colors: [
                    Color(red: 0xE5 / 255, green: 0xBE / 255, blue: 0x7D / 255),
                    Color(red: 0xD9 / 255, green: 0xAD / 255, blue: 0x64 / 255),
                    Color(red: 0xCF / 255, green: 0xA0 / 255, blue: 0x54 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .minimal:
            LinearGradient(
                colors: [
                    Color(red: 0xEF / 255, green: 0xE7 / 255, blue: 0xD6 / 255),
                    Color(red: 0xE4 / 255, green: 0xD8 / 255, blue: 0xC1 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .slate:
            LinearGradient(
                colors: [
                    Color(red: 0x2B / 255, green: 0x30 / 255, blue: 0x3A / 255),
                    Color(red: 0x1E / 255, green: 0x22 / 255, blue: 0x29 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var borderStrokeColor: Color {
        switch store.boardMaterial {
        case .kaya, .minimal: .black.opacity(0.18)
        case .slate: .white.opacity(0.16)
        }
    }

    private var gridLineColor: Color {
        switch store.boardMaterial {
        case .kaya, .minimal: .black.opacity(0.72)
        case .slate: .white.opacity(0.35)
        }
    }

    private var coordinateColor: Color {
        switch store.boardMaterial {
        case .kaya, .minimal: .black.opacity(0.62)
        case .slate: .white.opacity(0.65)
        }
    }

    private func nearestPoint(to location: CGPoint, margin: CGFloat, step: CGFloat, boardSize: Int) -> BoardPoint? {
        guard step > 0 else { return nil }
        let col = Int(((location.x - margin) / step).rounded())
        let row = Int(((location.y - margin) / step).rounded())
        guard row >= 0, row < boardSize, col >= 0, col < boardSize else { return nil }

        let center = CGPoint(x: margin + CGFloat(col) * step, y: margin + CGFloat(row) * step)
        let distance = hypot(location.x - center.x, location.y - center.y)
        guard distance <= step * 0.48 else { return nil }

        return BoardPoint(row: row, col: col)
    }

    private func drawGrid(in context: inout GraphicsContext, origin: CGPoint, gridSpan: CGFloat, step: CGFloat, boardSize: Int) {
        for index in 0..<boardSize {
            let offset = CGFloat(index) * step
            let isEdge = index == 0 || index == boardSize - 1
            let width: CGFloat = isEdge ? 1.4 : 1.0

            var horizontal = Path()
            horizontal.move(to: CGPoint(x: origin.x, y: origin.y + offset))
            horizontal.addLine(to: CGPoint(x: origin.x + gridSpan, y: origin.y + offset))
            context.stroke(horizontal, with: .color(gridLineColor), lineWidth: width)

            var vertical = Path()
            vertical.move(to: CGPoint(x: origin.x + offset, y: origin.y))
            vertical.addLine(to: CGPoint(x: origin.x + offset, y: origin.y + gridSpan))
            context.stroke(vertical, with: .color(gridLineColor), lineWidth: width)
        }
    }

    private func drawStarPoints(in context: inout GraphicsContext, origin: CGPoint, step: CGFloat) {
        let radius = max(2.6, step * 0.1)
        for point in store.configuration.boardSize.starPoints {
            let center = CGPoint(
                x: origin.x + CGFloat(point.col) * step,
                y: origin.y + CGFloat(point.row) * step
            )
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: rect), with: .color(gridLineColor))
        }
    }

    private func drawCoordinates(in context: inout GraphicsContext, origin: CGPoint, gridSpan: CGFloat, step: CGFloat, boardSize: Int) {
        let fontSize = max(10, min(12, step * 0.28))
        let font = Font.system(size: fontSize, weight: .medium, design: .monospaced)
        let edgeOffset = max(12, origin.x * 0.52)

        for index in 0..<boardSize {
            let colText = Text(BoardPoint.columnLabel(for: index)).font(font).foregroundStyle(coordinateColor)
            let x = origin.x + CGFloat(index) * step
            context.draw(colText, at: CGPoint(x: x, y: origin.y - edgeOffset), anchor: .center)
            context.draw(colText, at: CGPoint(x: x, y: origin.y + gridSpan + edgeOffset), anchor: .center)

            let rowLabel = "\(boardSize - index)"
            let rowText = Text(rowLabel).font(font).foregroundStyle(coordinateColor)
            let y = origin.y + CGFloat(index) * step
            context.draw(rowText, at: CGPoint(x: origin.x - edgeOffset, y: y), anchor: .center)
            context.draw(rowText, at: CGPoint(x: origin.x + gridSpan + edgeOffset, y: y), anchor: .center)
        }
    }

    nonisolated private func drawStone(
        in context: inout GraphicsContext,
        at point: BoardPoint,
        color: StoneColor,
        origin: CGPoint,
        step: CGFloat,
        isLastMove: Bool,
        isPreview: Bool = false,
        placementScale: CGFloat = 1.0,
        opacityOverride: Double? = nil
    ) {
        let diameter = step * 0.92 * placementScale
        let radius = diameter / 2
        let center = CGPoint(
            x: origin.x + CGFloat(point.col) * step,
            y: origin.y + CGFloat(point.row) * step
        )
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: diameter, height: diameter)
        let path = Path(ellipseIn: rect)

        var stoneContext = context
        stoneContext.opacity = opacityOverride ?? (isPreview ? 0.38 : 1.0)

        if !isPreview {
            let shadowRect = rect.offsetBy(dx: 0, dy: max(1, diameter * 0.04))
            stoneContext.fill(Path(ellipseIn: shadowRect), with: .color(.black.opacity(0.24)))
        }

        let highlightCenter = CGPoint(x: center.x - radius * 0.28, y: center.y - radius * 0.28)
        let gradient: Gradient
        switch color {
        case .black:
            gradient = Gradient(colors: [
                Color(white: 0.32),
                Color(white: 0.12),
                Color(white: 0.04)
            ])
        case .white:
            gradient = Gradient(colors: [
                Color.white,
                Color(white: 0.94),
                Color(white: 0.84)
            ])
        }

        stoneContext.fill(
            path,
            with: .radialGradient(
                gradient,
                center: highlightCenter,
                startRadius: 0,
                endRadius: diameter * 0.72
            )
        )

        if color == .white {
            stoneContext.stroke(path, with: .color(.black.opacity(0.18)), lineWidth: 0.8)
        }

        if isLastMove {
            let markerDiameter = diameter * 0.44
            let markerRect = CGRect(
                x: center.x - markerDiameter / 2,
                y: center.y - markerDiameter / 2,
                width: markerDiameter,
                height: markerDiameter
            )
            let markerColor: Color = color == .black ? .white.opacity(0.88) : .black.opacity(0.75)
            stoneContext.stroke(Path(ellipseIn: markerRect), with: .color(markerColor), lineWidth: max(1.4, diameter * 0.06))
        }
    }
}
