import AppKit

enum AvatarCropGeometry {
    static let minScale: CGFloat = 0.8
    static let maxScale: CGFloat = 2.4

    static func clampedScale(_ scale: CGFloat) -> CGFloat {
        min(max(scale, minScale), maxScale)
    }

    static func sourceRect(imageSize: CGSize, scale: CGFloat, offset: CGPoint) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGRect(origin: .zero, size: imageSize)
        }

        let zoom = clampedScale(scale)
        let squareSide = max(1, min(imageSize.width, imageSize.height) / zoom)
        let horizontalTravel = max(0, (imageSize.width - squareSide) / 2)
        let verticalTravel = max(0, (imageSize.height - squareSide) / 2)
        let clampedOffset = CGPoint(
            x: min(max(offset.x, -1), 1),
            y: min(max(offset.y, -1), 1)
        )

        let originX = imageSize.width / 2 - squareSide / 2 + horizontalTravel * clampedOffset.x
        let originY = imageSize.height / 2 - squareSide / 2 + verticalTravel * clampedOffset.y

        return CGRect(
            x: min(max(originX, 0), imageSize.width - squareSide),
            y: min(max(originY, 0), imageSize.height - squareSide),
            width: squareSide,
            height: squareSide
        )
    }

    static func draw(image: NSImage, scale: CGFloat, offset: CGPoint, in rect: CGRect, respectFlipped: Bool) {
        let sourceRect = sourceRect(imageSize: image.size, scale: scale, offset: offset)
        image.draw(
            in: rect,
            from: sourceRect,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: respectFlipped,
            hints: [.interpolation: NSImageInterpolation.high]
        )
    }
}

enum CharacterDisplayMode: String, CaseIterable {
    case video
    case avatar

    var title: String {
        switch self {
        case .video: return AppStrings.tr("原版角色", "Original")
        case .avatar: return AppStrings.tr("头像火柴人", "Avatar")
        }
    }
}

enum AvatarDemoStyle: String, CaseIterable {
    case bobble
    case march
    case noodle

    var title: String {
        switch self {
        case .bobble: return "Bobble"
        case .march: return AppStrings.tr("March", "March")
        case .noodle: return AppStrings.tr("Noodle", "Noodle")
        }
    }
}

final class AvatarCharacterView: NSView {
    var accentColor: NSColor = .systemOrange { didSet { needsDisplay = true } }
    var headImage: NSImage? { didSet { needsDisplay = true } }
    var headScale: CGFloat = 1.0 { didSet { needsDisplay = true } }
    var headOffset: CGPoint = .zero { didSet { needsDisplay = true } }
    var isFacingRight = true { didSet { needsDisplay = true } }
    var walkPhase: CGFloat = 0 { didSet { needsDisplay = true } }
    var idlePhase: CGFloat = 0 { didSet { needsDisplay = true } }
    var isWalking = false { didSet { needsDisplay = true } }
    var style: AvatarDemoStyle = .bobble { didSet { needsDisplay = true } }

    override var isFlipped: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }

        let rect = bounds.insetBy(dx: bounds.width * 0.1, dy: bounds.height * 0.06)
        let direction: CGFloat = isFacingRight ? 1 : -1
        let stride = sin(walkPhase * .pi * 2)
        let bounce = sin(walkPhase * .pi * 4)
        let idle = sin(idlePhase * .pi * 2)

        let headSize = min(rect.width * 0.66, rect.height * 0.5)
        let torsoTop = CGPoint(x: rect.midX + direction * headSway(stride: stride, idle: idle),
                               y: rect.maxY - headSize - rect.height * 0.06 + headLift(bounce: bounce, idle: idle))
        let torsoBottom = CGPoint(x: rect.midX + direction * hipShift(stride: stride),
                                  y: rect.minY + rect.height * 0.28)
        let armReach = rect.width * 0.13
        let legReach = rect.width * 0.16

        let strokeColor = accentColor.withAlphaComponent(0.92)
        let shadowColor = NSColor.black.withAlphaComponent(0.12)

        func stroke(_ path: NSBezierPath, width: CGFloat) {
            shadowColor.setStroke()
            path.lineWidth = width + 2
            path.stroke()
            strokeColor.setStroke()
            path.lineWidth = width
            path.stroke()
        }

        let bodyPath = NSBezierPath()
        bodyPath.move(to: torsoTop)
        bodyPath.line(to: torsoBottom)
        stroke(bodyPath, width: bodyWidth)

        let shoulder = CGPoint(x: torsoTop.x, y: torsoTop.y - rect.height * 0.04)
        let leftArm = CGPoint(x: shoulder.x - armReach, y: shoulder.y - armDrop(stride: stride, side: -1))
        let rightArm = CGPoint(x: shoulder.x + armReach, y: shoulder.y - armDrop(stride: stride, side: 1))
        stroke(limbPath(from: shoulder, to: leftArm, bend: armBend(stride: stride, side: -1), direction: direction), width: limbWidth)
        stroke(limbPath(from: shoulder, to: rightArm, bend: armBend(stride: stride, side: 1), direction: direction), width: limbWidth)

        let leftFoot = CGPoint(x: torsoBottom.x - legReach, y: rect.minY + legLift(stride: stride, side: -1))
        let rightFoot = CGPoint(x: torsoBottom.x + legReach, y: rect.minY + legLift(stride: stride, side: 1))
        stroke(limbPath(from: torsoBottom, to: leftFoot, bend: legBend(stride: stride, side: -1), direction: direction), width: limbWidth)
        stroke(limbPath(from: torsoBottom, to: rightFoot, bend: legBend(stride: stride, side: 1), direction: direction), width: limbWidth)

        let headRect = CGRect(
            x: torsoTop.x - headSize / 2,
            y: torsoTop.y,
            width: headSize,
            height: headSize
        )
        drawHead(in: headRect)
    }

    private var bodyWidth: CGFloat {
        let scale = strokeScale
        switch style {
        case .bobble: return 7 * scale
        case .march: return 8 * scale
        case .noodle: return 6 * scale
        }
    }

    private var limbWidth: CGFloat {
        let scale = strokeScale
        switch style {
        case .bobble: return 5 * scale
        case .march: return 6 * scale
        case .noodle: return 4 * scale
        }
    }

    private var motionScale: CGFloat {
        let shortestSide = min(bounds.width, bounds.height)
        return min(max(shortestSide / 140, 0.68), 1.0)
    }

    private var strokeScale: CGFloat {
        max(motionScale, 0.72)
    }

    private func headSway(stride: CGFloat, idle: CGFloat) -> CGFloat {
        let scale = motionScale
        switch style {
        case .bobble: return (stride * 8 + idle * 2) * scale
        case .march: return (stride * 4) * scale
        case .noodle: return (stride * 12 + idle * 3) * scale
        }
    }

    private func headLift(bounce: CGFloat, idle: CGFloat) -> CGFloat {
        let scale = motionScale
        switch style {
        case .bobble: return (bounce * 8 + idle * 2) * scale
        case .march: return (bounce * 4) * scale
        case .noodle: return (bounce * 6 + idle * 3) * scale
        }
    }

    private func hipShift(stride: CGFloat) -> CGFloat {
        let scale = motionScale
        switch style {
        case .bobble: return stride * 4 * scale
        case .march: return stride * 2 * scale
        case .noodle: return stride * 5 * scale
        }
    }

    private func armDrop(stride: CGFloat, side: CGFloat) -> CGFloat {
        let swing = stride * side
        let scale = motionScale
        switch style {
        case .bobble: return (18 + swing * 10) * scale
        case .march: return (14 + swing * 18) * scale
        case .noodle: return (22 + swing * 14) * scale
        }
    }

    private func legLift(stride: CGFloat, side: CGFloat) -> CGFloat {
        let swing = stride * side
        let scale = motionScale
        switch style {
        case .bobble: return (8 + abs(swing) * 18) * scale
        case .march: return (6 + abs(swing) * 22) * scale
        case .noodle: return (4 + abs(swing) * 14) * scale
        }
    }

    private func armBend(stride: CGFloat, side: CGFloat) -> CGFloat {
        let swing = stride * side
        let scale = motionScale
        switch style {
        case .bobble: return swing * 10 * scale
        case .march: return swing * 6 * scale
        case .noodle: return swing * 18 * scale
        }
    }

    private func legBend(stride: CGFloat, side: CGFloat) -> CGFloat {
        let swing = stride * side
        let scale = motionScale
        switch style {
        case .bobble: return swing * 12 * scale
        case .march: return swing * 8 * scale
        case .noodle: return swing * 20 * scale
        }
    }

    private func limbPath(from start: CGPoint, to end: CGPoint, bend: CGFloat, direction: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        let mid = CGPoint(
            x: (start.x + end.x) / 2 + bend * direction,
            y: (start.y + end.y) / 2 + abs(bend) * 0.15
        )
        path.move(to: start)
        path.curve(to: end, controlPoint1: mid, controlPoint2: mid)
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        return path
    }

    private func drawHead(in rect: CGRect) {
        let clippingPath = NSBezierPath(ovalIn: rect)
        clippingPath.addClip()

        if let image = headImage {
            drawAspectFill(image: image, in: rect)
        } else {
            accentColor.withAlphaComponent(0.25).setFill()
            NSBezierPath(ovalIn: rect).fill()
            let initials = NSAttributedString(
                string: "🙂",
                attributes: [
                    .font: NSFont.systemFont(ofSize: rect.width * 0.42),
                    .foregroundColor: accentColor.withAlphaComponent(0.85)
                ]
            )
            let size = initials.size()
            initials.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2 - 2))
        }

        NSColor.white.withAlphaComponent(0.85).setStroke()
        let ring = NSBezierPath(ovalIn: rect.insetBy(dx: 1.5, dy: 1.5))
        ring.lineWidth = 3
        ring.stroke()
    }

    private func drawAspectFill(image: NSImage, in rect: CGRect) {
        guard image.size.width > 0, image.size.height > 0 else {
            image.draw(in: rect)
            return
        }
        AvatarCropGeometry.draw(image: image, scale: headScale, offset: headOffset, in: rect, respectFlipped: false)
    }
}
