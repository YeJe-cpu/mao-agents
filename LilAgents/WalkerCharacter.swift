import AVFoundation
import AppKit
import UniformTypeIdentifiers

enum CharacterSize: String, CaseIterable {
    case large, medium, small
    var height: CGFloat {
        switch self {
        case .large: return 200
        case .medium: return 150
        case .small: return 100
        }
    }
    var displayName: String {
        switch self {
        case .large: return AppStrings.tr("大", "Large")
        case .medium: return AppStrings.tr("中", "Medium")
        case .small: return AppStrings.tr("小", "Small")
        }
    }
}

class WalkerCharacter {
    let videoName: String
    let name: String
    private let quoteMaxWidth: CGFloat = 448
    var provider: AgentProvider {
        get {
            let raw = UserDefaults.standard.string(forKey: "\(name)Provider") ?? "claude"
            return AgentProvider(rawValue: raw) ?? .claude
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "\(name)Provider")
        }
    }
    var size: CharacterSize {
        get {
            let raw = UserDefaults.standard.string(forKey: "\(name)Size") ?? "big"
            return CharacterSize(rawValue: raw) ?? .large
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "\(name)Size")
            updateDimensions()
        }
    }
    var displayMode: CharacterDisplayMode {
        get {
            let raw = UserDefaults.standard.string(forKey: "\(name)DisplayMode") ?? CharacterDisplayMode.video.rawValue
            return CharacterDisplayMode(rawValue: raw) ?? .video
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "\(name)DisplayMode")
            refreshDisplayMode()
        }
    }
    var avatarStyle: AvatarDemoStyle {
        get {
            let raw = UserDefaults.standard.string(forKey: "\(name)AvatarStyle") ?? AvatarDemoStyle.bobble.rawValue
            return AvatarDemoStyle(rawValue: raw) ?? .bobble
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "\(name)AvatarStyle")
            avatarView?.style = newValue
        }
    }
    var avatarImagePath: String? {
        get {
            UserDefaults.standard.string(forKey: "\(name)AvatarImagePath")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "\(name)AvatarImagePath")
            avatarView?.headImage = loadAvatarImage()
            refreshDisplayMode()
        }
    }
    var avatarScale: CGFloat {
        get {
            let value = UserDefaults.standard.double(forKey: "\(name)AvatarScale")
            return value == 0 ? 1.0 : CGFloat(value)
        }
        set {
            let clamped = min(max(newValue, 0.8), 2.4)
            UserDefaults.standard.set(Double(clamped), forKey: "\(name)AvatarScale")
            avatarView?.headScale = clamped
            refreshDisplayMode()
        }
    }
    var avatarOffsetX: CGFloat {
        get {
            CGFloat(UserDefaults.standard.double(forKey: "\(name)AvatarOffsetX"))
        }
        set {
            let clamped = min(max(newValue, -1), 1)
            UserDefaults.standard.set(Double(clamped), forKey: "\(name)AvatarOffsetX")
            let currentY = avatarView?.headOffset.y ?? avatarOffsetY
            avatarView?.headOffset = CGPoint(x: clamped, y: currentY)
            refreshDisplayMode()
        }
    }
    var avatarOffsetY: CGFloat {
        get {
            CGFloat(UserDefaults.standard.double(forKey: "\(name)AvatarOffsetY"))
        }
        set {
            let clamped = min(max(newValue, -1), 1)
            UserDefaults.standard.set(Double(clamped), forKey: "\(name)AvatarOffsetY")
            let currentX = avatarView?.headOffset.x ?? avatarOffsetX
            avatarView?.headOffset = CGPoint(x: currentX, y: clamped)
            refreshDisplayMode()
        }
    }
    var window: NSWindow!
    var playerLayer: AVPlayerLayer!
    var queuePlayer: AVQueuePlayer!
    var looper: AVPlayerLooper!
    weak var hostView: CharacterContentView?
    var avatarView: AvatarCharacterView?

    let videoWidth: CGFloat = 1080
    let videoHeight: CGFloat = 1920
    private(set) var displayHeight: CGFloat = 200
    var displayWidth: CGFloat { displayHeight * (videoWidth / videoHeight) }

    // Walk timing (per-character, from frame analysis)
    let videoDuration: CFTimeInterval = 10.0
    var accelStart: CFTimeInterval = 3.0
    var fullSpeedStart: CFTimeInterval = 3.75
    var decelStart: CFTimeInterval = 7.5
    var walkStop: CFTimeInterval = 8.25
    var walkAmountRange: ClosedRange<CGFloat> = 0.25...0.5
    var yOffset: CGFloat = 0
    var flipXOffset: CGFloat = 0
    var characterColor: NSColor = .gray

    // Walk state
    var playCount = 0
    var walkStartTime: CFTimeInterval = 0
    var positionProgress: CGFloat = 0.0
    var isWalking = false
    var isPaused = true
    var pauseEndTime: CFTimeInterval = 0
    var goingRight = true
    var walkStartPos: CGFloat = 0.0
    var walkEndPos: CGFloat = 0.0
    var currentTravelDistance: CGFloat = 500.0
    // Walk endpoints stored in pixels for consistent speed across screen switches
    var walkStartPixel: CGFloat = 0.0
    var walkEndPixel: CGFloat = 0.0

    // Onboarding
    var isOnboarding = false

    // Popover state
    var isIdleForPopover = false
    var popoverWindow: NSWindow?
    var terminalView: TerminalView?
    var session: (any AgentSession)?
    var clickOutsideMonitor: Any?
    var escapeKeyMonitor: Any?
    var quoteClickOutsideMonitor: Any?
    var currentStreamingText = ""
    weak var controller: LilAgentsController?
    var themeOverride: PopoverTheme?
    var isAgentBusy: Bool { session?.isBusy ?? false }
    var thinkingBubbleWindow: NSWindow?
    var quoteBubbleWindow: NSWindow?
    private var currentQuote: QuoteEntry?
    private var quoteBodyScrollView: NSScrollView?
    private var quoteBodyTextView: NSTextView?
    private var quoteSourceLabel: NSTextField?
    private var quoteAnotherButton: NSButton?
    private var quoteCloseButton: NSButton?
    private(set) var isManuallyVisible = true
    private(set) var isDragging = false
    private var environmentHiddenAt: CFTimeInterval?
    private var wasPopoverVisibleBeforeEnvironmentHide = false
    private var wasBubbleVisibleBeforeEnvironmentHide = false
    private var quoteBubbleVisibleBeforeEnvironmentHide = false
    private var quoteBubbleCreatedAt: CFTimeInterval = 0
    private var quoteBubbleMouseActiveAt: CFTimeInterval = 0
    private var lastObservedMouseLocation: NSPoint = .zero
    private var quoteBubbleDismissTask: DispatchWorkItem?

    init(videoName: String, name: String) {
        self.videoName = videoName
        self.name = name
        self.displayHeight = size.height
    }

    // MARK: - Setup

    func updateDimensions() {
        displayHeight = size.height
        let newWidth = displayWidth
        let newHeight = displayHeight
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let window = self.window else { return }
            let oldFrame = window.frame
            let newFrame = CGRect(x: oldFrame.origin.x, y: oldFrame.origin.y, width: newWidth, height: newHeight)
            
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            window.setFrame(newFrame, display: true)
            self.playerLayer.frame = CGRect(x: 0, y: 0, width: newWidth, height: newHeight)
            self.avatarView?.frame = CGRect(x: 0, y: 0, width: newWidth, height: newHeight)
            if let hostView = window.contentView {
                hostView.frame = CGRect(x: 0, y: 0, width: newWidth, height: newHeight)
            }
            CATransaction.commit()
            
            self.updateFlip()
            self.updateQuoteBubblePosition()
        }
    }

    func setup() {
        guard let videoURL = Bundle.main.url(forResource: videoName, withExtension: "mov") else {
            print("Video \(videoName) not found")
            return
        }

        let asset = AVAsset(url: videoURL)
        queuePlayer = AVQueuePlayer()
        looper = AVPlayerLooper(player: queuePlayer, templateItem: AVPlayerItem(asset: asset))

        playerLayer = AVPlayerLayer(player: queuePlayer)
        playerLayer.videoGravity = .resizeAspect
        playerLayer.backgroundColor = NSColor.clear.cgColor
        playerLayer.frame = CGRect(x: 0, y: 0, width: displayWidth, height: displayHeight)

        let screen = NSScreen.main!
        let dockTopY = screen.visibleFrame.origin.y
        let bottomPadding = displayHeight * 0.15
        let y = dockTopY - bottomPadding + yOffset

        let contentRect = CGRect(x: 0, y: y, width: displayWidth, height: displayHeight)
        window = NSWindow(
            contentRect: contentRect,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .statusBar
        window.ignoresMouseEvents = false
        window.collectionBehavior = [.moveToActiveSpace, .stationary]

        let hostView = CharacterContentView(frame: CGRect(x: 0, y: 0, width: displayWidth, height: displayHeight))
        hostView.character = self
        hostView.wantsLayer = true
        hostView.layer?.backgroundColor = NSColor.clear.cgColor
        hostView.layer?.addSublayer(playerLayer)
        self.hostView = hostView

        let avatarView = AvatarCharacterView(frame: hostView.bounds)
        avatarView.autoresizingMask = [.width, .height]
        avatarView.accentColor = characterColor
        avatarView.style = avatarStyle
        avatarView.headImage = loadAvatarImage()
        avatarView.headScale = avatarScale
        avatarView.headOffset = CGPoint(x: avatarOffsetX, y: avatarOffsetY)
        avatarView.isHidden = true
        hostView.addSubview(avatarView)
        self.avatarView = avatarView

        window.contentView = hostView
        window.orderFrontRegardless()
        refreshDisplayMode()
    }

    // MARK: - Visibility

    func setManuallyVisible(_ visible: Bool) {
        isManuallyVisible = visible
        if visible {
            if environmentHiddenAt == nil {
                window.orderFrontRegardless()
            }
        } else {
            queuePlayer.pause()
            window.orderOut(nil)
            popoverWindow?.orderOut(nil)
            thinkingBubbleWindow?.orderOut(nil)
        }
    }

    func hideForEnvironment() {
        guard environmentHiddenAt == nil else { return }

        environmentHiddenAt = CACurrentMediaTime()
        wasPopoverVisibleBeforeEnvironmentHide = popoverWindow?.isVisible ?? false
        wasBubbleVisibleBeforeEnvironmentHide = thinkingBubbleWindow?.isVisible ?? false
        quoteBubbleVisibleBeforeEnvironmentHide = quoteBubbleWindow?.isVisible ?? false

        queuePlayer.pause()
        window.orderOut(nil)
        popoverWindow?.orderOut(nil)
        thinkingBubbleWindow?.orderOut(nil)
        quoteBubbleWindow?.orderOut(nil)
    }

    func showForEnvironmentIfNeeded() {
        guard let hiddenAt = environmentHiddenAt else { return }

        let hiddenDuration = CACurrentMediaTime() - hiddenAt
        environmentHiddenAt = nil
        walkStartTime += hiddenDuration
        pauseEndTime += hiddenDuration
        completionBubbleExpiry += hiddenDuration
        lastPhraseUpdate += hiddenDuration

        guard isManuallyVisible else { return }

        window.orderFrontRegardless()
        if isWalking {
            queuePlayer.play()
        }

        if isIdleForPopover && wasPopoverVisibleBeforeEnvironmentHide {
            updatePopoverPosition()
            popoverWindow?.orderFrontRegardless()
            popoverWindow?.makeKey()
            if let terminal = terminalView {
                popoverWindow?.makeFirstResponder(terminal.inputField)
            }
        }

        if wasBubbleVisibleBeforeEnvironmentHide {
            updateThinkingBubble()
        }
        if quoteBubbleVisibleBeforeEnvironmentHide {
            updateQuoteBubblePosition()
            quoteBubbleWindow?.orderFrontRegardless()
        }
    }

    // MARK: - Click Handling & Popover

    func prepareForPotentialDrag() {
        quoteBubbleMouseActiveAt = CACurrentMediaTime()
    }

    func beginDrag() {
        isDragging = true
        isWalking = false
        isPaused = true
        queuePlayer.pause()
        hideBubble()
    }

    func updateDrag(with windowPoint: NSPoint) {
        guard isDragging, let controller else { return }
        let screenPoint = window.convertPoint(toScreen: windowPoint)
        let metrics = controller.currentDockMetrics
        guard metrics.dockWidth > 0 else { return }
        let centeredX = screenPoint.x - displayWidth / 2
        let progress = (centeredX - metrics.dockX - currentFlipCompensation) / max(metrics.dockWidth - displayWidth, 1)
        positionProgress = min(max(progress, 0), 1)
        pauseEndTime = CACurrentMediaTime() + 2.0
        controller.snapCharactersToDock()
    }

    func endDrag() {
        guard isDragging else { return }
        isDragging = false
        pauseEndTime = CACurrentMediaTime() + 2.5
    }

    func handleClick() {
        if isOnboarding {
            closeOnboarding()
        }
        showNextQuote()
    }

    private func openOnboardingPopover() {
        showingCompletion = false
        hideBubble()

        isIdleForPopover = true
        isWalking = false
        isPaused = true
        queuePlayer.pause()
        queuePlayer.seek(to: .zero)

        if popoverWindow == nil {
            createPopoverWindow()
        }

        // Show static welcome message instead of Claude terminal
        terminalView?.inputField.isEditable = false
        terminalView?.inputField.placeholderString = ""
        let welcome = """
        hey! we're bruce and jazz — your lil dock agents.

        click either of us to open a Claude AI chat. we'll walk around while you work and let you know when Claude's thinking.

        check the menu bar icon (top right) for themes, sounds, and more options.

        click anywhere outside to dismiss, then click us again to start chatting.
        """
        terminalView?.appendStreamingText(welcome)
        terminalView?.endStreaming()

        updatePopoverPosition()
        popoverWindow?.orderFrontRegardless()

        // Set up click-outside to dismiss and complete onboarding
        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            self?.closeOnboarding()
        }
        escapeKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { self?.closeOnboarding(); return nil }
            return event
        }
    }

    private func closeOnboarding() {
        if let monitor = clickOutsideMonitor { NSEvent.removeMonitor(monitor); clickOutsideMonitor = nil }
        if let monitor = escapeKeyMonitor { NSEvent.removeMonitor(monitor); escapeKeyMonitor = nil }
        popoverWindow?.orderOut(nil)
        popoverWindow = nil
        terminalView = nil
        isIdleForPopover = false
        isOnboarding = false
        isPaused = true
        pauseEndTime = CACurrentMediaTime() + Double.random(in: 1.0...3.0)
        queuePlayer.seek(to: .zero)
        controller?.completeOnboarding()
    }

    func openPopover() {
        // Close any other open popover
        if let siblings = controller?.characters {
            for sibling in siblings where sibling !== self && sibling.isIdleForPopover {
                sibling.closePopover()
            }
        }

        isIdleForPopover = true
        isWalking = false
        isPaused = true
        queuePlayer.pause()
        queuePlayer.seek(to: .zero)

        // Always clear any bubble (thinking or completion) when popover opens
        showingCompletion = false
        hideBubble()

        if session == nil {
            let newSession = provider.createSession()
            session = newSession
            wireSession(newSession)
            newSession.start()
        }

        if popoverWindow == nil {
            createPopoverWindow()
        }

        if let terminal = terminalView, let session = session, !session.history.isEmpty {
            terminal.replayHistory(session.history)
        }

        updatePopoverPosition()
        popoverWindow?.orderFrontRegardless()
        popoverWindow?.makeKey()

        if let terminal = terminalView {
            popoverWindow?.makeFirstResponder(terminal.inputField)
        }

        // Remove old monitors before adding new ones
        removeEventMonitors()

        clickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self = self, let popover = self.popoverWindow else { return }
            let popoverFrame = popover.frame
            let charFrame = self.window.frame
            if !popoverFrame.contains(NSEvent.mouseLocation) && !charFrame.contains(NSEvent.mouseLocation) {
                self.closePopover()
            }
        }

        escapeKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.closePopover()
                return nil
            }
            return event
        }
    }

    func closePopover() {
        guard isIdleForPopover else { return }

        popoverWindow?.orderOut(nil)
        removeEventMonitors()

        isIdleForPopover = false

        // If still waiting for a response, show thinking bubble immediately
        // If completion came while popover was open, show completion bubble
        if showingCompletion {
            // Reset expiry so user gets the full 3s from now
            completionBubbleExpiry = CACurrentMediaTime() + 3.0
            showBubble(text: currentPhrase, isCompletion: true)
        } else if isAgentBusy {
            // Force a fresh phrase pick and show immediately
            currentPhrase = ""
            lastPhraseUpdate = 0
            updateThinkingPhrase()
            showBubble(text: currentPhrase, isCompletion: false)
        }

        let delay = Double.random(in: 2.0...5.0)
        pauseEndTime = CACurrentMediaTime() + delay
    }

    private func removeEventMonitors() {
        if let monitor = clickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            clickOutsideMonitor = nil
        }
        if let monitor = escapeKeyMonitor {
            NSEvent.removeMonitor(monitor)
            escapeKeyMonitor = nil
        }
    }

    var resolvedTheme: PopoverTheme {
        (themeOverride ?? PopoverTheme.current).withCharacterColor(characterColor).withCustomFont()
    }

    func createPopoverWindow() {
        let t = resolvedTheme
        let popoverWidth: CGFloat = 420
        let popoverHeight: CGFloat = 310

        let win = KeyableWindow(
            contentRect: CGRect(x: 0, y: 0, width: popoverWidth, height: popoverHeight),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 10)
        win.collectionBehavior = [.moveToActiveSpace, .stationary]
        let brightness = t.popoverBg.redComponent * 0.299 + t.popoverBg.greenComponent * 0.587 + t.popoverBg.blueComponent * 0.114
        win.appearance = NSAppearance(named: brightness < 0.5 ? .darkAqua : .aqua)

        let container = NSView(frame: NSRect(x: 0, y: 0, width: popoverWidth, height: popoverHeight))
        container.wantsLayer = true
        container.layer?.backgroundColor = t.popoverBg.cgColor
        container.layer?.cornerRadius = t.popoverCornerRadius
        container.layer?.masksToBounds = true
        container.layer?.borderWidth = t.popoverBorderWidth
        container.layer?.borderColor = t.popoverBorder.cgColor
        container.autoresizingMask = [.width, .height]

        let titleBar = NSView(frame: NSRect(x: 0, y: popoverHeight - 28, width: popoverWidth, height: 28))
        titleBar.wantsLayer = true
        titleBar.layer?.backgroundColor = t.titleBarBg.cgColor
        container.addSubview(titleBar)

        let titleLabel = NSTextField(labelWithString: t.titleString(for: provider))
        titleLabel.font = t.titleFont
        titleLabel.textColor = t.titleText
        titleLabel.sizeToFit()
        titleLabel.frame.origin = NSPoint(x: 12, y: 6)
        titleBar.addSubview(titleLabel)

        let arrowBtn = NSButton(frame: NSRect(x: titleLabel.frame.maxX + 2, y: 5, width: 16, height: 16))
        arrowBtn.image = NSImage(systemSymbolName: "chevron.down", accessibilityDescription: "Switch provider")
        arrowBtn.imageScaling = .scaleProportionallyDown
        arrowBtn.bezelStyle = .inline
        arrowBtn.isBordered = false
        arrowBtn.contentTintColor = t.titleText.withAlphaComponent(0.75)
        arrowBtn.target = self
        arrowBtn.action = #selector(showProviderMenu(_:))
        titleBar.addSubview(arrowBtn)

        // Make the title label clickable too
        let clickArea = NSButton(frame: NSRect(x: 0, y: 0, width: arrowBtn.frame.maxX + 4, height: 28))
        clickArea.isTransparent = true
        clickArea.target = self
        clickArea.action = #selector(showProviderMenu(_:))
        titleBar.addSubview(clickArea)

        let refreshBtn = NSButton(frame: NSRect(x: popoverWidth - 48, y: 5, width: 16, height: 16))
        refreshBtn.image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: "Refresh")
        refreshBtn.imageScaling = .scaleProportionallyDown
        refreshBtn.bezelStyle = .inline
        refreshBtn.isBordered = false
        refreshBtn.contentTintColor = t.titleText.withAlphaComponent(0.75)
        refreshBtn.target = self
        refreshBtn.action = #selector(refreshSessionFromButton)
        titleBar.addSubview(refreshBtn)

        let copyBtn = NSButton(frame: NSRect(x: popoverWidth - 28, y: 5, width: 16, height: 16))
        copyBtn.image = NSImage(systemSymbolName: "square.on.square", accessibilityDescription: "Copy")
        copyBtn.imageScaling = .scaleProportionallyDown
        copyBtn.bezelStyle = .inline
        copyBtn.isBordered = false
        copyBtn.contentTintColor = t.titleText.withAlphaComponent(0.75)
        copyBtn.target = self
        copyBtn.action = #selector(copyLastResponseFromButton)
        titleBar.addSubview(copyBtn)

        let sep = NSView(frame: NSRect(x: 0, y: popoverHeight - 29, width: popoverWidth, height: 1))
        sep.wantsLayer = true
        sep.layer?.backgroundColor = t.separatorColor.cgColor
        container.addSubview(sep)

        let terminal = TerminalView(frame: NSRect(x: 0, y: 0, width: popoverWidth, height: popoverHeight - 29))
        terminal.characterColor = characterColor
        terminal.themeOverride = themeOverride
        terminal.provider = provider
        terminal.autoresizingMask = [.width, .height]
        terminal.onSendMessage = { [weak self] message in
            self?.session?.send(message: message)
        }
        terminal.onClearRequested = { [weak self] in
            self?.resetSession()
        }
        container.addSubview(terminal)

        win.contentView = container
        popoverWindow = win
        terminalView = terminal
    }

    func resetSession() {
        session?.terminate()
        session = nil
        currentStreamingText = ""
        showingCompletion = false
        currentPhrase = ""
        completionBubbleExpiry = 0
        hideBubble()
        terminalView?.resetState()
        terminalView?.showSessionMessage()
        let newSession = provider.createSession()
        session = newSession
        wireSession(newSession)
        newSession.start()
    }

    func openTerminalFromMenu() {
        if isOnboarding {
            closeOnboarding()
        }
        openPopover()
    }

    private func wireSession(_ session: any AgentSession) {
        session.onText = { [weak self] text in
            self?.currentStreamingText += text
            self?.terminalView?.appendStreamingText(text)
        }

        session.onTurnComplete = { [weak self] in
            self?.terminalView?.endStreaming()
            self?.playCompletionSound()
            self?.showCompletionBubble()
        }

        session.onError = { [weak self] text in
            self?.terminalView?.appendError(text)
        }

        session.onToolUse = { [weak self] toolName, input in
            guard let self = self else { return }
            let summary = self.formatToolInput(input)
            self.terminalView?.appendToolUse(toolName: toolName, summary: summary)
        }

        session.onToolResult = { [weak self] summary, isError in
            self?.terminalView?.appendToolResult(summary: summary, isError: isError)
        }

        session.onProcessExit = { [weak self] in
            guard let self = self else { return }
            self.terminalView?.endStreaming()
            self.terminalView?.appendError("\(self.provider.displayName) session ended.")
        }

        session.onSessionReady = { }
    }

    @objc func showProviderMenu(_ sender: Any) {
        let menu = NSMenu()
        let menuFont = NSFont.systemFont(ofSize: 12, weight: .regular)
        for p in AgentProvider.allCases {
            let item = NSMenuItem(title: p.displayName, action: #selector(providerMenuItemSelected(_:)), keyEquivalent: "")
            item.target = self
            item.attributedTitle = NSAttributedString(string: p.displayName, attributes: [.font: menuFont])
            item.representedObject = p.rawValue
            if p == provider {
                item.state = .on
            }
            if !p.isAvailable {
                item.isEnabled = false
            }
            menu.addItem(item)
        }
        // Show menu below the title bar area
        if let titleBar = popoverWindow?.contentView?.subviews.first(where: { $0.frame.origin.y > 0 && $0.frame.height == 28 }) {
            menu.popUp(positioning: nil, at: NSPoint(x: 10, y: 0), in: titleBar)
        }
    }

    @objc func providerMenuItemSelected(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let newProvider = AgentProvider(rawValue: raw),
              newProvider != provider else { return }
        provider = newProvider
        // Terminate existing session and rebuild popover for new provider
        session?.terminate()
        session = nil
        popoverWindow?.orderOut(nil)
        popoverWindow = nil
        terminalView = nil
        thinkingBubbleWindow?.orderOut(nil)
        thinkingBubbleWindow = nil
        openPopover()
    }

    @objc func copyLastResponseFromButton() {
        terminalView?.handleSlashCommandPublic("/copy")
    }

    @objc func refreshSessionFromButton() {
        guard !isOnboarding else { return }
        resetSession()
    }

    private func formatToolInput(_ input: [String: Any]) -> String {
        if let cmd = input["command"] as? String { return cmd }
        if let path = input["file_path"] as? String { return path }
        if let pattern = input["pattern"] as? String { return pattern }
        return input.keys.sorted().prefix(3).joined(separator: ", ")
    }

    func updatePopoverPosition() {
        guard let popover = popoverWindow, isIdleForPopover else { return }
        guard let screen = NSScreen.main else { return }

        let charFrame = window.frame
        let popoverSize = popover.frame.size
        var x = charFrame.midX - popoverSize.width / 2
        let y = charFrame.maxY - 15

        let screenFrame = screen.frame
        x = max(screenFrame.minX + 4, min(x, screenFrame.maxX - popoverSize.width - 4))
        let clampedY = min(y, screenFrame.maxY - popoverSize.height - 4)

        popover.setFrameOrigin(NSPoint(x: x, y: clampedY))
    }

    func chooseAvatarImage(completion: ((Bool) -> Void)? = nil) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image]
        panel.prompt = AppStrings.tr("选择头像", "Choose")
        panel.canChooseFiles = true
        NSApp.activate(ignoringOtherApps: true)
        panel.level = .modalPanel
        let response = panel.runModal()
        guard response == .OK, let url = panel.url else {
            completion?(false)
            return
        }
        avatarImagePath = url.path
        displayMode = .avatar
        completion?(true)
    }

    func resetAvatarImage() {
        avatarImagePath = nil
        avatarScale = 1.0
        avatarOffsetX = 0
        avatarOffsetY = 0
    }

    func adjustAvatarScale(by delta: CGFloat) {
        avatarScale += delta
    }

    func updateAvatarCrop(scale: CGFloat, offset: CGPoint) {
        avatarScale = scale
        avatarOffsetX = offset.x
        avatarOffsetY = offset.y
        displayMode = .avatar
        refreshDisplayMode()
    }

    func refreshDisplayMode() {
        let usingAvatar = displayMode == .avatar
        playerLayer?.isHidden = usingAvatar
        avatarView?.isHidden = !usingAvatar
        avatarView?.style = avatarStyle
        avatarView?.accentColor = characterColor
        avatarView?.headImage = loadAvatarImage()
        avatarView?.headScale = avatarScale
        avatarView?.headOffset = CGPoint(x: avatarOffsetX, y: avatarOffsetY)
    }

    func loadAvatarImage() -> NSImage? {
        guard let avatarImagePath else { return nil }
        return NSImage(contentsOfFile: avatarImagePath)
    }

    // MARK: - Thinking Bubble

    private static let thinkingPhrases = [
        "hmm...", "thinking...", "one sec...", "ok hold on",
        "let me check", "working on it", "almost...", "bear with me",
        "on it!", "gimme a sec", "brb", "processing...",
        "hang tight", "just a moment", "figuring it out",
        "crunching...", "reading...", "looking...",
        "cooking...", "vibing...", "digging in",
        "connecting dots", "give me a sec",
        "don't rush me", "calculating...", "assembling\u{2026}"
    ]

    private static let completionPhrases = [
        "done!", "all set!", "ready!", "here you go", "got it!",
        "finished!", "ta-da!", "voila!",
        "boom!", "there ya go!", "check it out!"
    ]

    private var lastPhraseUpdate: CFTimeInterval = 0
    var currentPhrase = ""
    var completionBubbleExpiry: CFTimeInterval = 0
    var showingCompletion = false

    private static let bubbleH: CGFloat = 26
    private var phraseAnimating = false

    func updateThinkingBubble() {
        let now = CACurrentMediaTime()

        if showingCompletion {
            if now >= completionBubbleExpiry {
                showingCompletion = false
                hideBubble()
                return
            }
            if isIdleForPopover {
                completionBubbleExpiry += 1.0 / 60.0
                hideBubble()
            } else {
                showBubble(text: currentPhrase, isCompletion: true)
            }
            return
        }

        if isAgentBusy && !isIdleForPopover {
            let oldPhrase = currentPhrase
            updateThinkingPhrase()
            if currentPhrase != oldPhrase && !oldPhrase.isEmpty && !phraseAnimating {
                animatePhraseChange(to: currentPhrase, isCompletion: false)
            } else if !phraseAnimating {
                showBubble(text: currentPhrase, isCompletion: false)
            }
        } else if !showingCompletion {
            hideBubble()
        }
    }

    private func hideBubble() {
        if thinkingBubbleWindow?.isVisible ?? false {
            thinkingBubbleWindow?.orderOut(nil)
        }
    }

    func showNextQuote() {
        let quote = QuoteLibrary.shared.nextQuote(excluding: currentQuote?.text)
        guard !quote.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        currentQuote = quote
        showQuoteBubble(quote)
    }

    @objc func drawAnotherQuoteFromButton() {
        showNextQuote()
    }

    @objc func closeQuoteBubbleFromButton() {
        closeQuoteBubble()
    }

    private func closeQuoteBubble() {
        quoteBubbleDismissTask?.cancel()
        quoteBubbleWindow?.orderOut(nil)
        removeQuoteBubbleMonitor()
    }

    private func showQuoteBubble(_ quote: QuoteEntry) {
        if quoteBubbleWindow == nil {
            createQuoteBubbleWindow()
        }
        let theme = resolvedTheme
        let contentWidth = quoteMaxWidth + 12
        let horizontalPadding: CGFloat = 20
        let topPadding: CGFloat = 20
        let buttonGap: CGFloat = 16
        let buttonHeight: CGFloat = 30
        let bottomPadding: CGFloat = 18

        let bodyFont = NSFont.systemFont(ofSize: 16, weight: .semibold)
        let maxBodyHeight: CGFloat
        if let screen = window.screen ?? NSScreen.main {
            maxBodyHeight = min(max(screen.visibleFrame.height * 0.46, 280), 520)
        } else {
            maxBodyHeight = 420
        }
        let naturalBodyHeight = measuredHeight(for: quote.text, width: contentWidth, font: bodyFont)
        let bodyHeight = min(max(naturalBodyHeight, 60), maxBodyHeight)
        let needsScroll = naturalBodyHeight > maxBodyHeight
        let width = contentWidth + horizontalPadding * 2
        let height = topPadding + bodyHeight + buttonGap + buttonHeight + bottomPadding

        if let quoteBubbleWindow {
            quoteBubbleWindow.setContentSize(NSSize(width: width, height: height))
        }

        if let container = quoteBubbleWindow?.contentView {
            container.frame = NSRect(x: 0, y: 0, width: width, height: height)
            container.layer?.backgroundColor = theme.popoverBg.withAlphaComponent(0.98).cgColor
            container.layer?.cornerRadius = 18
            container.layer?.borderWidth = 1.5
            container.layer?.borderColor = theme.popoverBorder.cgColor

            let contentBottomY = bottomPadding + buttonHeight + buttonGap
            if let bodyScrollView = quoteBodyScrollView, let bodyTextView = quoteBodyTextView {
                bodyScrollView.frame = NSRect(x: horizontalPadding, y: contentBottomY, width: contentWidth, height: bodyHeight)
                bodyScrollView.hasVerticalScroller = needsScroll
                bodyScrollView.verticalScroller?.alphaValue = needsScroll ? 1 : 0
                bodyTextView.minSize = NSSize(width: contentWidth, height: bodyHeight)
                bodyTextView.maxSize = NSSize(width: contentWidth, height: max(naturalBodyHeight, bodyHeight))
                bodyTextView.frame = NSRect(x: 0, y: 0, width: contentWidth, height: max(naturalBodyHeight, bodyHeight))
                bodyTextView.textContainer?.containerSize = NSSize(width: contentWidth, height: .greatestFiniteMagnitude)
                bodyTextView.textContainer?.size = NSSize(width: contentWidth, height: .greatestFiniteMagnitude)
                bodyTextView.font = bodyFont
                bodyTextView.textColor = theme.textPrimary
                bodyTextView.string = quote.text
                if let textContainer = bodyTextView.textContainer {
                    bodyTextView.layoutManager?.ensureLayout(for: textContainer)
                }
                bodyScrollView.contentView.scroll(to: .zero)
                bodyScrollView.reflectScrolledClipView(bodyScrollView.contentView)
            }
            if let sourceLabel = quoteSourceLabel {
                sourceLabel.isHidden = true
                sourceLabel.stringValue = ""
            }
            if let anotherButton = quoteAnotherButton {
                anotherButton.frame = NSRect(x: horizontalPadding, y: bottomPadding, width: 96, height: buttonHeight)
            }
            if let closeButton = quoteCloseButton {
                closeButton.frame = NSRect(x: width - horizontalPadding - 68, y: bottomPadding, width: 68, height: buttonHeight)
            }
        }

        quoteBubbleCreatedAt = CACurrentMediaTime()
        quoteBubbleMouseActiveAt = quoteBubbleCreatedAt
        playQuoteSound()
        scheduleQuoteBubbleDismiss()
        updateQuoteBubblePosition()
        quoteBubbleWindow?.orderFrontRegardless()
        installQuoteBubbleMonitor()
    }

    private func createQuoteBubbleWindow() {
        let theme = resolvedTheme
        let win = KeyableWindow(
            contentRect: NSRect(x: 0, y: 0, width: 456, height: 260),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 8)
        win.collectionBehavior = [.moveToActiveSpace, .stationary]

        let container = NSView(frame: win.frame)
        container.wantsLayer = true
        container.layer?.backgroundColor = theme.popoverBg.withAlphaComponent(0.98).cgColor
        container.layer?.cornerRadius = 18
        container.layer?.borderWidth = 1.5
        container.layer?.borderColor = theme.popoverBorder.cgColor

        let bodyTextView = NSTextView(frame: .zero)
        bodyTextView.drawsBackground = false
        bodyTextView.isEditable = false
        bodyTextView.isSelectable = true
        bodyTextView.isRichText = false
        bodyTextView.allowsUndo = false
        bodyTextView.isVerticallyResizable = true
        bodyTextView.isHorizontallyResizable = false
        bodyTextView.textContainerInset = NSSize(width: 0, height: 0)
        bodyTextView.textContainer?.lineBreakMode = .byCharWrapping
        bodyTextView.textContainer?.widthTracksTextView = true
        bodyTextView.textContainer?.containerSize = NSSize(width: quoteMaxWidth + 12, height: .greatestFiniteMagnitude)

        let bodyScrollView = NSScrollView(frame: .zero)
        bodyScrollView.drawsBackground = false
        bodyScrollView.hasVerticalScroller = false
        bodyScrollView.hasHorizontalScroller = false
        bodyScrollView.autohidesScrollers = true
        bodyScrollView.borderType = .noBorder
        bodyScrollView.documentView = bodyTextView
        container.addSubview(bodyScrollView)
        quoteBodyTextView = bodyTextView
        quoteBodyScrollView = bodyScrollView

        let sourceLabel = NSTextField(wrappingLabelWithString: "")
        sourceLabel.lineBreakMode = .byTruncatingTail
        sourceLabel.maximumNumberOfLines = 2
        sourceLabel.alignment = .left
        container.addSubview(sourceLabel)
        quoteSourceLabel = sourceLabel

        let anotherButton = NSButton(title: "再抽一条", target: self, action: #selector(drawAnotherQuoteFromButton))
        anotherButton.bezelStyle = .rounded
        anotherButton.contentTintColor = theme.accentColor
        container.addSubview(anotherButton)
        quoteAnotherButton = anotherButton

        let closeButton = NSButton(title: "关闭", target: self, action: #selector(closeQuoteBubbleFromButton))
        closeButton.bezelStyle = .inline
        closeButton.contentTintColor = theme.textDim
        container.addSubview(closeButton)
        quoteCloseButton = closeButton

        win.contentView = container
        quoteBubbleWindow = win
    }

    private func measuredHeight(for text: String, width: CGFloat, font: NSFont) -> CGFloat {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = .byCharWrapping
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [
                .font: font,
                .paragraphStyle: paragraphStyle
            ]
        )
        return ceil(rect.height) + 10
    }

    private func updateQuoteBubblePosition() {
        guard let quoteBubbleWindow, quoteBubbleWindow.isVisible || currentQuote != nil else { return }
        let bubbleSize = quoteBubbleWindow.frame.size
        let charFrame = window.frame
        var x = charFrame.midX - bubbleSize.width / 2
        let y = charFrame.maxY + 8
        if let screen = window.screen ?? NSScreen.main {
            x = max(screen.frame.minX + 6, min(x, screen.frame.maxX - bubbleSize.width - 6))
            let finalY = min(y, screen.frame.maxY - bubbleSize.height - 6)
            quoteBubbleWindow.setFrameOrigin(NSPoint(x: x, y: finalY))
        } else {
            quoteBubbleWindow.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    private func scheduleQuoteBubbleDismiss() {
        quoteBubbleDismissTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.quoteBubbleWindow?.animator().alphaValue = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
                self?.quoteBubbleWindow?.alphaValue = 1
                self?.closeQuoteBubble()
            }
        }
        quoteBubbleDismissTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 12.0, execute: task)
    }

    private func updateQuoteBubble(mouseLocation: NSPoint, now: CFTimeInterval) {
        guard let quoteBubbleWindow, quoteBubbleWindow.isVisible else { return }
        updateQuoteBubblePosition()

        if mouseLocation != lastObservedMouseLocation {
            lastObservedMouseLocation = mouseLocation
            if quoteBubbleWindow.frame.insetBy(dx: -24, dy: -24).contains(mouseLocation) ||
                window.frame.insetBy(dx: -24, dy: -24).contains(mouseLocation) {
                quoteBubbleMouseActiveAt = now
            }
        }

        guard now - quoteBubbleCreatedAt >= 12 else { return }
        let awayFromBubble = !quoteBubbleWindow.frame.insetBy(dx: -32, dy: -28).contains(mouseLocation)
        let awayFromCharacter = !window.frame.insetBy(dx: -24, dy: -24).contains(mouseLocation)
        if awayFromBubble && awayFromCharacter && now - quoteBubbleMouseActiveAt > 4 {
            closeQuoteBubble()
        }
    }

    private func installQuoteBubbleMonitor() {
        removeQuoteBubbleMonitor()
        quoteClickOutsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self,
                  let bubble = self.quoteBubbleWindow,
                  bubble.isVisible else { return }
            let mouseLocation = NSEvent.mouseLocation
            let insideBubble = bubble.frame.contains(mouseLocation)
            let insideCharacter = self.window.frame.contains(mouseLocation)
            if !insideBubble && !insideCharacter {
                self.closeQuoteBubble()
            }
        }
    }

    private func removeQuoteBubbleMonitor() {
        if let monitor = quoteClickOutsideMonitor {
            NSEvent.removeMonitor(monitor)
            quoteClickOutsideMonitor = nil
        }
    }

    private func animatePhraseChange(to newText: String, isCompletion: Bool) {
        guard let win = thinkingBubbleWindow, win.isVisible,
              let label = win.contentView?.viewWithTag(100) as? NSTextField else {
            showBubble(text: newText, isCompletion: isCompletion)
            return
        }
        phraseAnimating = true

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            ctx.allowsImplicitAnimation = true
            label.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            self?.showBubble(text: newText, isCompletion: isCompletion)
            label.alphaValue = 0.0
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.25
                ctx.allowsImplicitAnimation = true
                label.animator().alphaValue = 1.0
            }, completionHandler: {
                self?.phraseAnimating = false
            })
        })
    }

    func showBubble(text: String, isCompletion: Bool) {
        let t = resolvedTheme
        if thinkingBubbleWindow == nil {
            createThinkingBubble()
        }

        let h = Self.bubbleH
        let padding: CGFloat = 16
        let font = t.bubbleFont
        let textSize = (text as NSString).size(withAttributes: [.font: font])
        let bubbleW = max(ceil(textSize.width) + padding * 2, 48)

        let charFrame = window.frame
        let x = charFrame.midX - bubbleW / 2
        let y = charFrame.origin.y + charFrame.height * 0.88
        thinkingBubbleWindow?.setFrame(CGRect(x: x, y: y, width: bubbleW, height: h), display: false)

        let borderColor = isCompletion ? t.bubbleCompletionBorder.cgColor : t.bubbleBorder.cgColor
        let textColor = isCompletion ? t.bubbleCompletionText : t.bubbleText

        if let container = thinkingBubbleWindow?.contentView {
            container.frame = NSRect(x: 0, y: 0, width: bubbleW, height: h)
            container.layer?.backgroundColor = t.bubbleBg.cgColor
            container.layer?.cornerRadius = t.bubbleCornerRadius
            container.layer?.borderColor = borderColor
            if let label = container.viewWithTag(100) as? NSTextField {
                label.font = font
                let lineH = ceil(textSize.height)
                let labelY = round((h - lineH) / 2) - 1
                label.frame = NSRect(x: 0, y: labelY, width: bubbleW, height: lineH + 2)
                label.stringValue = text
                label.textColor = textColor
            }
        }

        if !(thinkingBubbleWindow?.isVisible ?? false) {
            thinkingBubbleWindow?.alphaValue = 1.0
            thinkingBubbleWindow?.orderFrontRegardless()
        }
    }

    private func updateThinkingPhrase() {
        let now = CACurrentMediaTime()
        if currentPhrase.isEmpty || now - lastPhraseUpdate > Double.random(in: 3.0...5.0) {
            var next = Self.thinkingPhrases.randomElement() ?? "..."
            while next == currentPhrase && Self.thinkingPhrases.count > 1 {
                next = Self.thinkingPhrases.randomElement() ?? "..."
            }
            currentPhrase = next
            lastPhraseUpdate = now
        }
    }

    func showCompletionBubble() {
        currentPhrase = Self.completionPhrases.randomElement() ?? "done!"
        showingCompletion = true
        completionBubbleExpiry = CACurrentMediaTime() + 3.0
        lastPhraseUpdate = 0
        phraseAnimating = false
        if !isIdleForPopover {
            showBubble(text: currentPhrase, isCompletion: true)
        }
    }

    private func createThinkingBubble() {
        let t = resolvedTheme
        let w: CGFloat = 80
        let h = Self.bubbleH
        let win = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: w, height: h),
            styleMask: .borderless, backing: .buffered, defer: false
        )
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 5)
        win.ignoresMouseEvents = true
        win.collectionBehavior = [.moveToActiveSpace, .stationary]

        let container = NSView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        container.wantsLayer = true
        container.layer?.backgroundColor = t.bubbleBg.cgColor
        container.layer?.cornerRadius = t.bubbleCornerRadius
        container.layer?.borderWidth = 1
        container.layer?.borderColor = t.bubbleBorder.cgColor

        let font = t.bubbleFont
        let lineH = ceil(("Xg" as NSString).size(withAttributes: [.font: font]).height)
        let labelY = round((h - lineH) / 2) - 1

        let label = NSTextField(labelWithString: "")
        label.font = font
        label.textColor = t.bubbleText
        label.alignment = .center
        label.drawsBackground = false
        label.isBordered = false
        label.isEditable = false
        label.frame = NSRect(x: 0, y: labelY, width: w, height: lineH + 2)
        label.tag = 100
        container.addSubview(label)

        win.contentView = container
        thinkingBubbleWindow = win
    }

    // MARK: - Completion Sound

    static var soundsEnabled = true

    private static let notificationSound: (name: String, ext: String) = ("kalimba-quote", "mp3")

    func playCompletionSound() {
        guard Self.soundsEnabled else { return }
        let soundResource = Self.notificationSound
        if let url = Bundle.main.url(forResource: soundResource.name, withExtension: soundResource.ext, subdirectory: "Sounds"),
           let sound = NSSound(contentsOf: url, byReference: true) {
            sound.play()
        }
    }

    func playQuoteSound() {
        playCompletionSound()
    }

    // MARK: - Walking

    func startWalk() {
        isPaused = false
        isWalking = true
        playCount = 0
        walkStartTime = CACurrentMediaTime()

        if positionProgress > 0.85 {
            goingRight = false
        } else if positionProgress < 0.15 {
            goingRight = true
        } else {
            goingRight = Bool.random()
        }

        walkStartPos = positionProgress
        // Walk a fixed pixel distance (~200-325px) regardless of screen width.
        let referenceWidth: CGFloat = 500.0
        let walkPixels = CGFloat.random(in: walkAmountRange) * referenceWidth
        let walkAmount = currentTravelDistance > 0 ? walkPixels / currentTravelDistance : 0.3
        if goingRight {
            walkEndPos = min(walkStartPos + walkAmount, 1.0)
        } else {
            walkEndPos = max(walkStartPos - walkAmount, 0.0)
        }
        // Store pixel positions so walk speed stays consistent if screen changes mid-walk
        walkStartPixel = walkStartPos * currentTravelDistance
        walkEndPixel = walkEndPos * currentTravelDistance

        let minSeparation: CGFloat = 0.12
        if let siblings = controller?.characters {
            for sibling in siblings where sibling !== self {
                let sibPos = sibling.positionProgress
                if abs(walkEndPos - sibPos) < minSeparation {
                    if goingRight {
                        walkEndPos = max(walkStartPos, sibPos - minSeparation)
                    } else {
                        walkEndPos = min(walkStartPos, sibPos + minSeparation)
                    }
                }
            }
        }

        updateFlip()
        queuePlayer.seek(to: .zero)
        queuePlayer.play()
    }

    func enterPause() {
        isWalking = false
        isPaused = true
        queuePlayer.pause()
        queuePlayer.seek(to: .zero)
        let delay = Double.random(in: 5.0...12.0)
        pauseEndTime = CACurrentMediaTime() + delay
    }

    func updateFlip() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if goingRight {
            playerLayer.transform = CATransform3DIdentity
        } else {
            playerLayer.transform = CATransform3DMakeScale(-1, 1, 1)
        }
        playerLayer.frame = CGRect(x: 0, y: 0, width: displayWidth, height: displayHeight)
        CATransaction.commit()
        avatarView?.isFacingRight = goingRight
    }

    var currentFlipCompensation: CGFloat {
        goingRight ? 0 : flipXOffset
    }

    func movementPosition(at videoTime: CFTimeInterval) -> CGFloat {
        let dIn = fullSpeedStart - accelStart
        let dLin = decelStart - fullSpeedStart
        let dOut = walkStop - decelStart
        let v = 1.0 / (dIn / 2.0 + dLin + dOut / 2.0)

        if videoTime <= accelStart {
            return 0.0
        } else if videoTime <= fullSpeedStart {
            let t = videoTime - accelStart
            return CGFloat(v * t * t / (2.0 * dIn))
        } else if videoTime <= decelStart {
            let easeInDist = v * dIn / 2.0
            let t = videoTime - fullSpeedStart
            return CGFloat(easeInDist + v * t)
        } else if videoTime <= walkStop {
            let easeInDist = v * dIn / 2.0
            let linearDist = v * dLin
            let t = videoTime - decelStart
            return CGFloat(easeInDist + linearDist + v * (t - t * t / (2.0 * dOut)))
        } else {
            return 1.0
        }
    }

    // MARK: - Frame Update

    func update(dockX: CGFloat, dockWidth: CGFloat, dockTopY: CGFloat, mouseLocation: NSPoint, now: CFTimeInterval) {
        currentTravelDistance = max(dockWidth - displayWidth, 0)
        if isDragging {
            snapToCurrentPosition(dockX: dockX, dockTopY: dockTopY, dockWidth: dockWidth, now: now)
            updateThinkingBubble()
            updateQuoteBubble(mouseLocation: mouseLocation, now: now)
            return
        }
        if isIdleForPopover {
            snapToCurrentPosition(dockX: dockX, dockTopY: dockTopY, dockWidth: dockWidth, now: now)
            updatePopoverPosition()
            updateThinkingBubble()
            updateQuoteBubble(mouseLocation: mouseLocation, now: now)
            return
        }

        if isPaused {
            if now >= pauseEndTime {
                startWalk()
            } else {
                snapToCurrentPosition(dockX: dockX, dockTopY: dockTopY, dockWidth: dockWidth, now: now)
                updateQuoteBubble(mouseLocation: mouseLocation, now: now)
                return
            }
        }

        if isWalking {
            let elapsed = now - walkStartTime
            let videoTime = min(elapsed, videoDuration)
            let travelDistance = currentTravelDistance

            // Interpolate in pixel space for consistent speed across screen changes
            let walkNorm = elapsed >= videoDuration ? 1.0 : movementPosition(at: videoTime)
            let currentPixel = walkStartPixel + (walkEndPixel - walkStartPixel) * walkNorm

            // Convert pixel position back to progress for the current screen
            if travelDistance > 0 {
                positionProgress = min(max(currentPixel / travelDistance, 0), 1)
            }

            if elapsed >= videoDuration {
                walkEndPos = positionProgress
                enterPause()
                return
            }

            snapToCurrentPosition(dockX: dockX, dockTopY: dockTopY, dockWidth: dockWidth, now: now)
            avatarView?.walkPhase = CGFloat(videoTime / max(videoDuration, 0.001))
            avatarView?.idlePhase = CGFloat(now.truncatingRemainder(dividingBy: 2.4) / 2.4)
            avatarView?.isWalking = true
        }

        updateThinkingBubble()
        updateQuoteBubble(mouseLocation: mouseLocation, now: now)
    }

    func snapToCurrentPosition(dockX: CGFloat, dockTopY: CGFloat, dockWidth: CGFloat, now: CFTimeInterval) {
        let travelDistance = max(dockWidth - displayWidth, 0)
        let x = resolvedCharacterX(dockX: dockX, travelDistance: travelDistance)
        let bottomPadding = displayHeight * 0.15
        let y = dockTopY - bottomPadding + yOffset
        window.setFrameOrigin(NSPoint(x: x, y: y))
        avatarView?.walkPhase = CGFloat(now.truncatingRemainder(dividingBy: 1.6) / 1.6)
        avatarView?.idlePhase = CGFloat(now.truncatingRemainder(dividingBy: 2.4) / 2.4)
        if !isWalking {
            avatarView?.isWalking = false
        }
    }

    private func resolvedCharacterX(dockX: CGFloat, travelDistance: CGFloat) -> CGFloat {
        let baseX = dockX + travelDistance * positionProgress + currentFlipCompensation
        let minX = dockX
        let maxX = dockX + travelDistance
        return min(max(baseX, minX), maxX)
    }
}
