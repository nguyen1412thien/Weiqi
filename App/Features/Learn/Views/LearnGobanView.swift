import SwiftUI

struct LearnGobanView: View {
    @Bindable var store: LearnSessionStore
    @State private var hoveredPoint: BoardPoint?

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let boardSize = store.selectedLesson.boardSize
            let margin = max(28, (side / CGFloat(boardSize + 1)) * 0.82)
            let gridSpan = max(1, side - margin * 2)
            let step = gridSpan / CGFloat(max(1, boardSize - 1))
            let origin = CGPoint(x: margin, y: margin)

            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.87, green: 0.72, blue: 0.48),
                        Color(red: 0.79, green: 0.62, blue: 0.38)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color(red: 0.45, green: 0.32, blue: 0.16).opacity(0.45), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)

                Canvas { context, _ in
                    drawGrid(in: &context, origin: origin, gridSpan: gridSpan, step: step, boardSize: boardSize)
                    drawStarPoints(in: &context, origin: origin, step: step, boardSize: boardSize)
                    drawCoordinates(in: &context, origin: origin, gridSpan: gridSpan, step: step, boardSize: boardSize)

                    // Territory / highlight underlays
                    for marker in store.activeMarkers {
                        switch marker.kind {
                        case .territoryBlack, .territoryWhite, .highlight:
                            drawMarker(marker, in: &context, origin: origin, step: step)
                        default:
                            break
                        }
                    }

                    // Hover preview
                    if let hovered = hoveredPoint, store.stones[hovered] == nil, store.canLocalPlayerMove {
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

                    // Stones
                    for (point, color) in store.stones {
                        drawStone(
                            in: &context,
                            at: point,
                            color: color,
                            origin: origin,
                            step: step,
                            isLastMove: store.lastMovePoint == point,
                            isPreview: false
                        )
                    }

                    // Foreground markers (circle, triangle, cross, libertyDot, label)
                    for marker in store.activeMarkers {
                        switch marker.kind {
                        case .territoryBlack, .territoryWhite, .highlight:
                            break
                        default:
                            drawMarker(marker, in: &context, origin: origin, step: step)
                        }
                    }

                    // Hint ring
                    if let hint = store.hintPoint {
                        let center = CGPoint(x: origin.x + CGFloat(hint.col) * step, y: origin.y + CGFloat(hint.row) * step)
                        let radius = step * 0.44
                        let ring = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                        context.fill(ring, with: .color(Color.accentColor.opacity(0.22)))
                        context.stroke(ring, with: .color(Color.accentColor), lineWidth: 2.5)
                    }
                }
            }
            .frame(width: side, height: side)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoveredPoint = nearestPoint(to: location, in: geometry.size, side: side, origin: origin, step: step, boardSize: boardSize)
                case .ended:
                    hoveredPoint = nil
                }
            }
            .onTapGesture { location in
                if let point = nearestPoint(to: location, in: geometry.size, side: side, origin: origin, step: step, boardSize: boardSize) {
                    store.playMove(at: point)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func nearestPoint(
        to location: CGPoint,
        in containerSize: CGSize,
        side: CGFloat,
        origin: CGPoint,
        step: CGFloat,
        boardSize: Int
    ) -> BoardPoint? {
        let boardOffsetX = (containerSize.width - side) / 2
        let boardOffsetY = (containerSize.height - side) / 2
        let localX = location.x - boardOffsetX - origin.x
        let localY = location.y - boardOffsetY - origin.y

        let col = Int((localX / step).rounded())
        let row = Int((localY / step).rounded())

        guard row >= 0, row < boardSize, col >= 0, col < boardSize else { return nil }
        let dx = localX - CGFloat(col) * step
        let dy = localY - CGFloat(row) * step
        guard hypot(dx, dy) <= step * 0.48 else { return nil }
        return BoardPoint(row: row, col: col)
    }

    private func drawGrid(in context: inout GraphicsContext, origin: CGPoint, gridSpan: CGFloat, step: CGFloat, boardSize: Int) {
        let lineColor = Color.black.opacity(0.68)
        for idx in 0..<boardSize {
            let offset = CGFloat(idx) * step
            var hPath = Path()
            hPath.move(to: CGPoint(x: origin.x, y: origin.y + offset))
            hPath.addLine(to: CGPoint(x: origin.x + gridSpan, y: origin.y + offset))
            context.stroke(hPath, with: .color(lineColor), lineWidth: 1)

            var vPath = Path()
            vPath.move(to: CGPoint(x: origin.x + offset, y: origin.y))
            vPath.addLine(to: CGPoint(x: origin.x + offset, y: origin.y + gridSpan))
            context.stroke(vPath, with: .color(lineColor), lineWidth: 1)
        }
    }

    private func drawStarPoints(in context: inout GraphicsContext, origin: CGPoint, step: CGFloat, boardSize: Int) {
        let points: [BoardPoint] = switch boardSize {
        case 5: [BoardPoint(row: 2, col: 2)]
        case 7: [BoardPoint(row: 3, col: 3)]
        case 9: BoardSize.nine.starPoints
        default: []
        }

        let radius: CGFloat = 3.2
        for pt in points {
            let cx = origin.x + CGFloat(pt.col) * step
            let cy = origin.y + CGFloat(pt.row) * step
            let circle = Path(ellipseIn: CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2))
            context.fill(circle, with: .color(Color.black.opacity(0.8)))
        }
    }

    private func drawCoordinates(in context: inout GraphicsContext, origin: CGPoint, gridSpan: CGFloat, step: CGFloat, boardSize: Int) {
        let labelColor = Color.black.opacity(0.6)
        let font = Font.system(size: 10, weight: .semibold, design: .rounded)
        let offset = max(14, step * 0.56)

        for idx in 0..<boardSize {
            let colText = Text(BoardPoint.columnLabel(for: idx)).font(font).foregroundColor(labelColor)
            let x = origin.x + CGFloat(idx) * step
            context.draw(colText, at: CGPoint(x: x, y: origin.y - offset))
            context.draw(colText, at: CGPoint(x: x, y: origin.y + gridSpan + offset))

            let rowText = Text("\(boardSize - idx)").font(font).foregroundColor(labelColor)
            let y = origin.y + CGFloat(idx) * step
            context.draw(rowText, at: CGPoint(x: origin.x - offset, y: y))
            context.draw(rowText, at: CGPoint(x: origin.x + gridSpan + offset, y: y))
        }
    }

    private func drawStone(
        in context: inout GraphicsContext,
        at point: BoardPoint,
        color: StoneColor,
        origin: CGPoint,
        step: CGFloat,
        isLastMove: Bool,
        isPreview: Bool
    ) {
        let center = CGPoint(x: origin.x + CGFloat(point.col) * step, y: origin.y + CGFloat(point.row) * step)
        let radius = step * 0.45
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        let circle = Path(ellipseIn: rect)

        context.drawLayer { layer in
            if isPreview {
                layer.opacity = 0.42
            } else {
                layer.addFilter(.shadow(color: .black.opacity(0.32), radius: 2.5, x: 0, y: 1.5))
            }

            let gradient: Gradient = color == .black
                ? Gradient(colors: [Color(white: 0.28), Color(white: 0.06)])
                : Gradient(colors: [Color(white: 0.99), Color(white: 0.84)])

            layer.fill(
                circle,
                with: .radialGradient(
                    gradient,
                    center: CGPoint(x: center.x - radius * 0.28, y: center.y - radius * 0.28),
                    startRadius: radius * 0.08,
                    endRadius: radius * 1.1
                )
            )
            layer.stroke(circle, with: .color(color == .black ? .black.opacity(0.8) : .black.opacity(0.22)), lineWidth: 0.8)
        }

        if isLastMove && !isPreview {
            let markerRadius = radius * 0.32
            let marker = Path(ellipseIn: CGRect(x: center.x - markerRadius, y: center.y - markerRadius, width: markerRadius * 2, height: markerRadius * 2))
            context.stroke(marker, with: .color(color == .black ? .white.opacity(0.85) : .black.opacity(0.75)), lineWidth: 1.6)
        }
    }

    private func drawMarker(_ marker: BoardMarker, in context: inout GraphicsContext, origin: CGPoint, step: CGFloat) {
        let center = CGPoint(x: origin.x + CGFloat(marker.point.col) * step, y: origin.y + CGFloat(marker.point.row) * step)
        let onStone = store.stones[marker.point]
        let strokeColor: Color = switch onStone {
        case .black: .white
        case .white: .black
        case nil: Color(red: 0.12, green: 0.35, blue: 0.72)
        }

        switch marker.kind {
        case .circle:
            let r = step * 0.24
            let path = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            context.stroke(path, with: .color(strokeColor), lineWidth: 2)

        case .triangle:
            let r = step * 0.26
            var path = Path()
            path.move(to: CGPoint(x: center.x, y: center.y - r))
            path.addLine(to: CGPoint(x: center.x + r * 0.866, y: center.y + r * 0.5))
            path.addLine(to: CGPoint(x: center.x - r * 0.866, y: center.y + r * 0.5))
            path.closeSubpath()
            context.stroke(path, with: .color(strokeColor), lineWidth: 2)

        case .cross:
            let r = step * 0.2
            var path = Path()
            path.move(to: CGPoint(x: center.x - r, y: center.y - r))
            path.addLine(to: CGPoint(x: center.x + r, y: center.y + r))
            path.move(to: CGPoint(x: center.x + r, y: center.y - r))
            path.addLine(to: CGPoint(x: center.x - r, y: center.y + r))
            context.stroke(path, with: .color(Color.red.opacity(0.85)), lineWidth: 2.2)

        case .libertyDot:
            let r = step * 0.13
            let path = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            context.fill(path, with: .color(Color.green.opacity(0.85)))

        case .label(let text):
            let resolved = Text(text).font(.system(size: step * 0.32, weight: .bold, design: .rounded)).foregroundColor(strokeColor)
            context.draw(resolved, at: center)

        case .territoryBlack:
            let r = step * 0.22
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(rect), with: .color(Color.black.opacity(0.65)))

        case .territoryWhite:
            let r = step * 0.22
            let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
            context.fill(Path(rect), with: .color(Color.white.opacity(0.85)))
            context.stroke(Path(rect), with: .color(Color.black.opacity(0.45)), lineWidth: 1)

        case .highlight:
            let r = step * 0.38
            let path = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            context.fill(path, with: .color(Color.accentColor.opacity(0.24)))
            context.stroke(path, with: .color(Color.accentColor.opacity(0.8)), lineWidth: 2)
        }
    }
}
