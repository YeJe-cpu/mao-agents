import AppKit

final class AvatarEditorWindowController: NSWindowController {
    private weak var character: WalkerCharacter?
    private let previewView = AvatarCropPreviewView()
    private let hintLabel = NSTextField(labelWithString: "")
    private let zoomSlider = NSSlider(value: 1.0, minValue: 0.8, maxValue: 2.4, target: nil, action: nil)
    private let zoomValueLabel = NSTextField(labelWithString: "")
    private let applyButton = NSButton(title: "", target: nil, action: nil)
    private let resetButton = NSButton(title: "", target: nil, action: nil)
    private let cancelButton = NSButton(title: "", target: nil, action: nil)

    private var workingScale: CGFloat = 1.0 {
        didSet { syncPreview() }
    }
    private var workingOffset: CGPoint = .zero {
        didSet { syncPreview() }
    }

    convenience init(character: WalkerCharacter) {
        let window = KeyableWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 520),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        self.init(window: window)
        self.character = character
        shouldCascadeWindows = true
        shouldCloseDocument = false
        window.isReleasedWhenClosed = false
        setupUI()
        loadState()
    }

    override func showWindow(_ sender: Any?) {
        loadState()
        super.showWindow(sender)
        NSApp.activate(ignoringOtherApps: true)
        window?.orderFrontRegardless()
    }

    private func setupUI() {
        guard let window else { return }
        window.title = AppStrings.tr("编辑头像", "Edit Avatar")

        let root = NSView(frame: window.contentView!.bounds)
        root.autoresizingMask = [.width, .height]
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        window.contentView = root

        let title = NSTextField(labelWithString: AppStrings.tr("调整圆形头像取景", "Adjust Circular Avatar Crop"))
        title.font = .systemFont(ofSize: 16, weight: .semibold)
        title.frame = NSRect(x: 24, y: 480, width: 260, height: 22)
        root.addSubview(title)

        hintLabel.stringValue = AppStrings.tr("拖拽图片调整位置，用滑杆调整脸部大小。", "Drag to reposition the image, then use the slider to adjust face size.")
        hintLabel.font = .systemFont(ofSize: 12)
        hintLabel.textColor = .secondaryLabelColor
        hintLabel.frame = NSRect(x: 24, y: 454, width: 420, height: 18)
        root.addSubview(hintLabel)

        previewView.frame = NSRect(x: 24, y: 120, width: 360, height: 320)
        previewView.autoresizingMask = [.maxXMargin]
        root.addSubview(previewView)

        let zoomTitle = NSTextField(labelWithString: AppStrings.tr("缩放", "Zoom"))
        zoomTitle.font = .systemFont(ofSize: 13, weight: .medium)
        zoomTitle.frame = NSRect(x: 410, y: 355, width: 80, height: 20)
        root.addSubview(zoomTitle)

        zoomSlider.frame = NSRect(x: 410, y: 325, width: 120, height: 24)
        zoomSlider.target = self
        zoomSlider.action = #selector(sliderChanged(_:))
        root.addSubview(zoomSlider)

        zoomValueLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        zoomValueLabel.textColor = .secondaryLabelColor
        zoomValueLabel.alignment = .right
        zoomValueLabel.frame = NSRect(x: 410, y: 300, width: 120, height: 18)
        root.addSubview(zoomValueLabel)

        let tips = NSTextField(wrappingLabelWithString: AppStrings.tr("建议把脸部放在圆框主体位置。应用后，火柴人会直接使用这个取景。", "Place the face inside the main circle area. After applying, the stick figure will use this exact crop."))
        tips.font = .systemFont(ofSize: 12)
        tips.textColor = .secondaryLabelColor
        tips.frame = NSRect(x: 410, y: 200, width: 120, height: 80)
        root.addSubview(tips)

        resetButton.title = AppStrings.tr("重新居中", "Recenter")
        resetButton.target = self
        resetButton.action = #selector(resetCrop)
        resetButton.bezelStyle = .rounded
        resetButton.frame = NSRect(x: 24, y: 28, width: 92, height: 32)
        root.addSubview(resetButton)

        cancelButton.title = AppStrings.tr("取消", "Cancel")
        cancelButton.target = self
        cancelButton.action = #selector(cancelEditing)
        cancelButton.bezelStyle = .rounded
        cancelButton.frame = NSRect(x: 366, y: 28, width: 72, height: 32)
        root.addSubview(cancelButton)

        applyButton.title = AppStrings.tr("应用", "Apply")
        applyButton.target = self
        applyButton.action = #selector(applyChanges)
        applyButton.bezelStyle = .rounded
        applyButton.frame = NSRect(x: 452, y: 28, width: 78, height: 32)
        root.addSubview(applyButton)
    }

    private func loadState() {
        guard let character else { return }
        previewView.image = character.loadAvatarImage()
        previewView.scale = character.avatarScale
        previewView.offset = CGPoint(x: character.avatarOffsetX, y: character.avatarOffsetY)
        previewView.onTransformChanged = { [weak self] scale, offset in
            self?.workingScale = scale
            self?.workingOffset = offset
        }
        workingScale = character.avatarScale
        workingOffset = CGPoint(x: character.avatarOffsetX, y: character.avatarOffsetY)
        zoomSlider.doubleValue = Double(workingScale)
        syncPreview()
    }

    private func syncPreview() {
        previewView.scale = workingScale
        previewView.offset = workingOffset
        zoomSlider.doubleValue = Double(workingScale)
        zoomValueLabel.stringValue = String(format: "%.0f%%", workingScale * 100)
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        workingScale = CGFloat(sender.doubleValue)
    }

    @objc private func resetCrop() {
        workingScale = 1.0
        workingOffset = .zero
    }

    @objc private func cancelEditing() {
        close()
    }

    @objc private func applyChanges() {
        character?.updateAvatarCrop(scale: workingScale, offset: workingOffset)
        close()
    }
}

final class AvatarCropPreviewView: NSView {
    var image: NSImage? { didSet { needsDisplay = true } }
    var scale: CGFloat = 1.0 { didSet { needsDisplay = true } }
    var offset: CGPoint = .zero { didSet { needsDisplay = true } }
    var onTransformChanged: ((CGFloat, CGPoint) -> Void)?

    private var dragOrigin: NSPoint = .zero
    private var dragStartOffset: CGPoint = .zero

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        NSColor.clear.setFill()
        dirtyRect.fill()

        let card = bounds.insetBy(dx: 8, dy: 8)
        let cardPath = NSBezierPath(roundedRect: card, xRadius: 20, yRadius: 20)
        NSColor.controlBackgroundColor.setFill()
        cardPath.fill()

        let circleRect = card.insetBy(dx: 28, dy: 18)
        let diameter = min(circleRect.width, circleRect.height)
        let cropRect = CGRect(
            x: circleRect.midX - diameter / 2,
            y: circleRect.midY - diameter / 2,
            width: diameter,
            height: diameter
        )

        NSColor.black.withAlphaComponent(0.06).setFill()
        NSBezierPath(ovalIn: cropRect.insetBy(dx: -6, dy: -6)).fill()

        let clip = NSBezierPath(ovalIn: cropRect)
        clip.addClip()

        if let image {
            drawAspectFill(image: image, in: cropRect)
        } else {
            NSColor.quaternaryLabelColor.setFill()
            NSBezierPath(ovalIn: cropRect).fill()
            let emoji = NSAttributedString(
                string: "🙂",
                attributes: [
                    .font: NSFont.systemFont(ofSize: cropRect.width * 0.28)
                ]
            )
            let size = emoji.size()
            emoji.draw(at: CGPoint(x: cropRect.midX - size.width / 2, y: cropRect.midY - size.height / 2))
        }

        NSGraphicsContext.current?.cgContext.resetClip()

        let border = NSBezierPath(ovalIn: cropRect)
        NSColor.white.setStroke()
        border.lineWidth = 4
        border.stroke()

        let helper = NSBezierPath()
        helper.move(to: CGPoint(x: cropRect.midX, y: cropRect.minY + 18))
        helper.line(to: CGPoint(x: cropRect.midX, y: cropRect.maxY - 18))
        helper.move(to: CGPoint(x: cropRect.minX + 18, y: cropRect.midY))
        helper.line(to: CGPoint(x: cropRect.maxX - 18, y: cropRect.midY))
        NSColor.white.withAlphaComponent(0.35).setStroke()
        helper.lineWidth = 1
        helper.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        dragOrigin = convert(event.locationInWindow, from: nil)
        dragStartOffset = offset
    }

    override func mouseDragged(with event: NSEvent) {
        guard let image else { return }
        let location = convert(event.locationInWindow, from: nil)
        let deltaX = location.x - dragOrigin.x
        let deltaY = location.y - dragOrigin.y

        let cropRect = circularCropRect()
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return }

        let fillScale = max(cropRect.width / imageSize.width, cropRect.height / imageSize.height) * scale
        let drawSize = CGSize(width: imageSize.width * fillScale, height: imageSize.height * fillScale)
        let maxOffsetX = max(1, (drawSize.width - cropRect.width) / 2)
        let maxOffsetY = max(1, (drawSize.height - cropRect.height) / 2)

        let normalizedX = dragStartOffset.x + deltaX / maxOffsetX
        let normalizedY = dragStartOffset.y - deltaY / maxOffsetY
        offset = CGPoint(x: min(max(normalizedX, -1), 1), y: min(max(normalizedY, -1), 1))
        onTransformChanged?(scale, offset)
    }

    private func circularCropRect() -> CGRect {
        let card = bounds.insetBy(dx: 8, dy: 8)
        let circleRect = card.insetBy(dx: 28, dy: 18)
        let diameter = min(circleRect.width, circleRect.height)
        return CGRect(
            x: circleRect.midX - diameter / 2,
            y: circleRect.midY - diameter / 2,
            width: diameter,
            height: diameter
        )
    }

    private func drawAspectFill(image: NSImage, in rect: CGRect) {
        AvatarCropGeometry.draw(image: image, scale: scale, offset: offset, in: rect, respectFlipped: true)
    }
}
