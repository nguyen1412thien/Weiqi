import SwiftUI

struct GobanView: View {
    @Bindable var store: MatchSessionStore
    @State private var hoveredPoint: BoardPoint?
    @State private var animatingPoint: BoardPoint?
    @State private var stoneScale: CGFloat = 1.0

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let boardSize = store.configuration.boardSize.rawValue
            let margin = store.showsCoordinates ? max(28, side * 0.068) : max(18, side * 0.045)
            let gridSpan = max(1, side - margin * 2)
            let step = gridSpan / CGFloat(max(1, boardSize - 1))

            ZStack {
                boardBackground
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(borderStrokeColor, lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)

                Canvas { context, size in
                    let origin = CGPoint(x: margin, y: margin)

                    drawGrid(in: &context, origin: origin, gridSpan: gridSpan, step: step, boardSize: boardSize)
                    drawStarPoints(in: &context, origin: origin, step: step)

                    if store.showsCoordinates {
                        drawCoordinates(in: &context, origin: origin, gridSpan: gridSpan, step: step, boardSize: boardSize)
                    }

                    if let hovered = hoveredPoint, store.stones[hovered] == nil {
                        drawStone(
                            in: &context,
                            at: hovered,
                            color: store.currentTurn,
                            origin: origin,
                            step: step,
                            opacity: 0.38,
                            isLastMove: false
                        )
                    }

                    for (point, color) in store.stones {
                        if point == animatingPoint { continue }
                        let isLast = store.showsLastMoveMarker && point == store.lastMovePoint
                        drawStone(
                            in: &context,
                            at: point,
                            color: color,
                            origin: origin,
                            step: step,
                            opacity: 1.0,
                            isLastMove: isLast
                        )
                    }
                }
                .overlay {
                    if let point = animatingPoint, let color = store.stones[point] {
                        let diameter = step * 0.92
                        let center = CGPoint(
                            x: margin + CGFloat(point.col) * step,
                            y: margin + CGFloat(point.row) * step
                        )
                        AnimatedStoneView(
                            color: color,
                            diameter: diameter,
                            isLastMove: store.showsLastMoveMarker && point == store.lastMovePoint
                        )
                        .scaleEffect(stoneScale)
                        .position(center)
                        .allowsHitTesting(false)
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
        .onChange(of: store.lastMovePoint) { _, newPoint in
            guard let newPoint else {
                animatingPoint = nil
                stoneScale = 1.0
                return
            }
            animatingPoint = newPoint
            stoneScale = 1.24
            withAnimation(.spring(response: 0.22, dampingFraction: 0.58)) {
                stoneScale = 1.0
            }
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

    private func drawStone(
        in context: inout GraphicsContext,
        at point: BoardPoint,
        color: StoneColor,
        origin: CGPoint,
        step: CGFloat,
        opacity: Double,
        isLastMove: Bool
    ) {
        let diameter = step * 0.92
        let radius = diameter / 2
        let center = CGPoint(
            x: origin.x + CGFloat(point.col) * step,
            y: origin.y + CGFloat(point.row) * step
        )
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: diameter, height: diameter)
        let path = Path(ellipseIn: rect)

        var stoneContext = context
        stoneContext.opacity = opacity

        if opacity > 0.9 {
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

private struct AnimatedStoneView: View {
    let color: StoneColor
    let diameter: CGFloat
    let isLastMove: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: color == .black
                            ? [Color(white: 0.32), Color(white: 0.12), Color(white: 0.04)]
                            : [Color.white, Color(white: 0.94), Color(white: 0.84)],
                        center: UnitPoint(x: 0.36, y: 0.36),
                        startRadius: 0,
                        endRadius: diameter * 0.72
                    )
                )
                .overlay {
                    if color == .white {
                        Circle()
                            .strokeBorder(Color.black.opacity(0.18), lineWidth: 0.8)
                    }
                }
                .shadow(color: .black.opacity(0.24), radius: 2, x: 0, y: max(1, diameter * 0.04))

            if isLastMove {
                Circle()
                    .strokeBorder(
                        color == .black ? Color.white.opacity(0.88) : Color.black.opacity(0.75),
                        lineWidth: max(1.4, diameter * 0.06)
                    )
                    .frame(width: diameter * 0.44, height: diameter * 0.44)
            }
        }
        .frame(width: diameter, height: diameter)
    }
}
