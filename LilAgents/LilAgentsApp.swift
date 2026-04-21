import SwiftUI
import AppKit

@main
struct LilAgentsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: LilAgentsController?
    var statusItem: NSStatusItem?
    var importWindowController: QuoteImportWindowController?
    var avatarEditorControllers: [Int: AvatarEditorWindowController] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        controller = LilAgentsController()
        controller?.start()
        setupMenuBar()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.characters.forEach { $0.session?.terminate() }
    }

    // MARK: - Menu Bar

    func setupMenuBar() {
        func L(_ zh: String, _ en: String) -> String { AppStrings.tr(zh, en) }
        if let existing = statusItem {
            NSStatusBar.system.removeStatusItem(existing)
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            button.image = NSImage(named: "MenuBarIcon") ?? NSImage(systemSymbolName: "figure.walk", accessibilityDescription: "Mao Agents")
        }

        let menu = NSMenu()

        let char1Item = NSMenuItem(title: "Bruce", action: #selector(toggleChar1), keyEquivalent: "1")
        char1Item.state = .on
        menu.addItem(char1Item)

        let char2Item = NSMenuItem(title: "Jazz", action: #selector(toggleChar2), keyEquivalent: "2")
        char2Item.state = .on
        menu.addItem(char2Item)

        menu.addItem(NSMenuItem.separator())

        let soundItem = NSMenuItem(title: L("音效", "Sounds"), action: #selector(toggleSounds(_:)), keyEquivalent: "")
        soundItem.state = .on
        menu.addItem(soundItem)

        menu.addItem(NSMenuItem.separator())

        let quotesItem = NSMenuItem(title: L("金句", "Quotes"), action: nil, keyEquivalent: "")
        let quotesMenu = NSMenu()
        let showRandomQuoteItem = NSMenuItem(title: L("随机来一句", "Show Random Quote"), action: #selector(showRandomQuote), keyEquivalent: "r")
        showRandomQuoteItem.target = self
        quotesMenu.addItem(showRandomQuoteItem)
        let importQuoteItem = NSMenuItem(title: L("导入纯文本\u{2026}", "Import Plain Text\u{2026}"), action: #selector(openQuoteImporter), keyEquivalent: "i")
        importQuoteItem.target = self
        quotesMenu.addItem(importQuoteItem)
        let reloadQuoteItem = NSMenuItem(title: L("重新加载金句", "Reload Quotes"), action: #selector(reloadQuotes), keyEquivalent: "")
        reloadQuoteItem.target = self
        quotesMenu.addItem(reloadQuoteItem)
        let resetBuiltInItem = NSMenuItem(title: L("恢复内置金句", "Restore Built-In Quotes"), action: #selector(resetToBuiltInQuotes), keyEquivalent: "")
        resetBuiltInItem.target = self
        quotesMenu.addItem(resetBuiltInItem)
        quotesMenu.addItem(NSMenuItem.separator())
        let autoQuotesToggle = NSMenuItem(title: L("定时弹金句", "Auto Quotes"), action: #selector(toggleAutoQuotes(_:)), keyEquivalent: "")
        autoQuotesToggle.target = self
        autoQuotesToggle.state = AutoQuoteSettings.enabled ? .on : .off
        quotesMenu.addItem(autoQuotesToggle)
        let intervalItem = NSMenuItem(title: L("设置间隔（当前 \(Int(AutoQuoteSettings.intervalMinutes)) 分钟）\u{2026}", "Set Interval (Now \(Int(AutoQuoteSettings.intervalMinutes)) min)\u{2026}"), action: #selector(configureAutoQuoteInterval), keyEquivalent: "")
        intervalItem.target = self
        quotesMenu.addItem(intervalItem)
        quotesMenu.addItem(NSMenuItem.separator())
        let openQuotesFileItem = NSMenuItem(title: L("打开金句文件", "Open Quotes File"), action: #selector(openQuotesFile), keyEquivalent: "")
        openQuotesFileItem.target = self
        quotesMenu.addItem(openQuotesFileItem)
        let openQuotesFolderItem = NSMenuItem(title: L("打开金句目录", "Open Quotes Folder"), action: #selector(openQuotesFolder), keyEquivalent: "")
        openQuotesFolderItem.target = self
        quotesMenu.addItem(openQuotesFolderItem)
        quotesItem.submenu = quotesMenu
        menu.addItem(quotesItem)

        let charactersItem = NSMenuItem(title: L("角色", "Characters"), action: nil, keyEquivalent: "")
        let charactersMenu = NSMenu()
        appendCharacterMenu(title: "Bruce", characterIndex: 0, to: charactersMenu)
        appendCharacterMenu(title: "Jazz", characterIndex: 1, to: charactersMenu)
        charactersMenu.addItem(NSMenuItem.separator())
        let sizeItem = NSMenuItem(title: L("整体尺寸", "Global Size"), action: nil, keyEquivalent: "")
        let sizeMenu = NSMenu()
        let currentSize = controller?.characters.first?.size ?? .large
        for (i, size) in CharacterSize.allCases.enumerated() {
            let item = NSMenuItem(title: size.displayName, action: #selector(switchCharacterSize(_:)), keyEquivalent: "")
            item.tag = i
            item.state = size == currentSize ? .on : .off
            sizeMenu.addItem(item)
        }
        sizeItem.submenu = sizeMenu
        charactersMenu.addItem(sizeItem)
        charactersItem.submenu = charactersMenu
        menu.addItem(charactersItem)

        let terminalItem = NSMenuItem(title: L("AI 终端", "AI Terminal"), action: nil, keyEquivalent: "")
        let terminalMenu = NSMenu()
        let bruceTerminal = NSMenuItem(title: L("打开 Bruce 终端", "Open Bruce Terminal"), action: #selector(openTerminalFromMenu(_:)), keyEquivalent: "")
        bruceTerminal.tag = 0
        bruceTerminal.target = self
        terminalMenu.addItem(bruceTerminal)
        let jazzTerminal = NSMenuItem(title: L("打开 Jazz 终端", "Open Jazz Terminal"), action: #selector(openTerminalFromMenu(_:)), keyEquivalent: "")
        jazzTerminal.tag = 1
        jazzTerminal.target = self
        terminalMenu.addItem(jazzTerminal)
        terminalMenu.addItem(NSMenuItem.separator())
        let providerItem = NSMenuItem(title: L("模型提供方", "Provider"), action: nil, keyEquivalent: "")
        let providerMenu = NSMenu()
        let currentProvider = controller?.characters.first?.provider ?? .claude
        for (i, provider) in AgentProvider.allCases.enumerated() {
            let item = NSMenuItem(title: provider.displayName, action: #selector(switchProvider(_:)), keyEquivalent: "")
            item.tag = i
            item.state = provider == currentProvider ? .on : .off
            if !provider.isAvailable {
                item.isEnabled = false
            }
            providerMenu.addItem(item)
        }
        providerMenu.addItem(NSMenuItem.separator())
        let gatewayItem = NSMenuItem(title: L("高级设置\u{2026}", "Advanced Settings\u{2026}"), action: #selector(openGatewaySettings), keyEquivalent: "")
        gatewayItem.tag = -1
        providerMenu.addItem(gatewayItem)
        providerItem.submenu = providerMenu
        terminalMenu.addItem(providerItem)
        terminalItem.submenu = terminalMenu
        menu.addItem(terminalItem)

        let languageItem = NSMenuItem(title: L("语言", "Language"), action: nil, keyEquivalent: "")
        let languageMenu = NSMenu()
        for language in AppLanguage.allCases {
            let item = NSMenuItem(title: language.title, action: #selector(changeLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = language.rawValue
            item.state = AppStrings.currentLanguage == language ? .on : .off
            languageMenu.addItem(item)
        }
        languageItem.submenu = languageMenu
        menu.addItem(languageItem)

        let preferencesItem = NSMenuItem(title: L("更多设置", "More Settings"), action: nil, keyEquivalent: "")
        let preferencesMenu = NSMenu()
        let themeItem = NSMenuItem(title: L("气泡风格", "Bubble Style"), action: nil, keyEquivalent: "")
        let themeMenu = NSMenu()
        for (i, theme) in PopoverTheme.allThemes.enumerated() {
            let item = NSMenuItem(title: theme.name, action: #selector(switchTheme(_:)), keyEquivalent: "")
            item.tag = i
            item.state = theme.name == PopoverTheme.current.name ? .on : .off
            themeMenu.addItem(item)
        }
        themeItem.submenu = themeMenu
        preferencesMenu.addItem(themeItem)

        let displayItem = NSMenuItem(title: L("显示器", "Display"), action: nil, keyEquivalent: "")
        let displayMenu = NSMenu()
        displayMenu.delegate = self
        let autoItem = NSMenuItem(title: L("自动（主屏）", "Auto (Main Display)"), action: #selector(switchDisplay(_:)), keyEquivalent: "")
        autoItem.tag = -1
        autoItem.state = .on
        displayMenu.addItem(autoItem)
        displayMenu.addItem(NSMenuItem.separator())
        for (i, screen) in NSScreen.screens.enumerated() {
            let name = screen.localizedName
            let item = NSMenuItem(title: name, action: #selector(switchDisplay(_:)), keyEquivalent: "")
            item.tag = i
            item.state = .off
            displayMenu.addItem(item)
        }
        displayItem.submenu = displayMenu
        preferencesMenu.addItem(displayItem)
        preferencesItem.submenu = preferencesMenu
        menu.addItem(preferencesItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: L("退出", "Quit"), action: #selector(quitApp), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    private func appendCharacterMenu(title: String, characterIndex: Int, to parent: NSMenu) {
        func L(_ zh: String, _ en: String) -> String { AppStrings.tr(zh, en) }
        let rootItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu()

        let modeItem = NSMenuItem(title: L("模式", "Mode"), action: nil, keyEquivalent: "")
        let modeMenu = NSMenu()
        for mode in CharacterDisplayMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(switchCharacterMode(_:)), keyEquivalent: "")
            item.representedObject = "\(characterIndex)|\(mode.rawValue)"
            item.target = self
            if controller?.characters[safe: characterIndex]?.displayMode == mode {
                item.state = .on
            }
            modeMenu.addItem(item)
        }
        modeItem.submenu = modeMenu
        submenu.addItem(modeItem)

        let imageItem = NSMenuItem(title: L("选择头像图片\u{2026}", "Choose Avatar Image\u{2026}"), action: #selector(chooseAvatarImage(_:)), keyEquivalent: "")
        imageItem.tag = characterIndex
        imageItem.target = self
        submenu.addItem(imageItem)

        let resetItem = NSMenuItem(title: L("重置为默认 Emoji", "Reset to Default Emoji"), action: #selector(resetAvatarImage(_:)), keyEquivalent: "")
        resetItem.tag = characterIndex
        resetItem.target = self
        submenu.addItem(resetItem)

        rootItem.submenu = submenu
        parent.addItem(rootItem)
    }

    // MARK: - Menu Actions

    @objc func switchTheme(_ sender: NSMenuItem) {
        let idx = sender.tag
        guard idx < PopoverTheme.allThemes.count else { return }
        PopoverTheme.current = PopoverTheme.allThemes[idx]

        if let themeMenu = sender.menu {
            for item in themeMenu.items {
                item.state = item.tag == idx ? .on : .off
            }
        }

        controller?.characters.forEach { char in
            let wasOpen = char.isIdleForPopover
            if wasOpen { char.popoverWindow?.orderOut(nil) }
            char.popoverWindow = nil
            char.terminalView = nil
            char.thinkingBubbleWindow = nil
            char.quoteBubbleWindow?.orderOut(nil)
            char.quoteBubbleWindow = nil
            if wasOpen {
                char.createPopoverWindow()
                if let session = char.session, !session.history.isEmpty {
                    char.terminalView?.replayHistory(session.history)
                }
                char.updatePopoverPosition()
                char.popoverWindow?.orderFrontRegardless()
                char.popoverWindow?.makeKey()
                if let terminal = char.terminalView {
                    char.popoverWindow?.makeFirstResponder(terminal.inputField)
                }
            }
        }
    }

    @objc func switchProvider(_ sender: NSMenuItem) {
        let idx = sender.tag
        let allProviders = AgentProvider.allCases
        guard idx < allProviders.count else { return }
        let newProvider = allProviders[idx]

        controller?.characters.forEach { char in
            if char.provider == newProvider { return }
            char.provider = newProvider
            char.session?.terminate()
            char.session = nil
            char.popoverWindow?.orderOut(nil)
            char.popoverWindow = nil
            char.terminalView = nil
            char.thinkingBubbleWindow?.orderOut(nil)
            char.thinkingBubbleWindow = nil
        }

        if let providerMenu = sender.menu {
            for item in providerMenu.items {
                item.state = item.tag == idx ? .on : .off
            }
        }
    }

    @objc func switchCharacterSize(_ sender: NSMenuItem) {
        let idx = sender.tag
        let allSizes = CharacterSize.allCases
        guard idx < allSizes.count else { return }
        let newSize = allSizes[idx]

        controller?.characters.forEach { $0.size = newSize }

        if let sizeMenu = sender.menu {
            for item in sizeMenu.items {
                item.state = item.tag == idx ? .on : .off
            }
        }
    }

    @objc func switchDisplay(_ sender: NSMenuItem) {
        let idx = sender.tag
        controller?.pinnedScreenIndex = idx

        if let displayMenu = sender.menu {
            for item in displayMenu.items {
                item.state = item.tag == idx ? .on : .off
            }
        }
    }

    @objc func toggleChar1(_ sender: NSMenuItem) {
        guard let chars = controller?.characters, chars.count > 0 else { return }
        let char = chars[0]
        if char.isManuallyVisible {
            char.setManuallyVisible(false)
            sender.state = .off
        } else {
            char.setManuallyVisible(true)
            sender.state = .on
        }
    }

    @objc func toggleChar2(_ sender: NSMenuItem) {
        guard let chars = controller?.characters, chars.count > 1 else { return }
        let char = chars[1]
        if char.isManuallyVisible {
            char.setManuallyVisible(false)
            sender.state = .off
        } else {
            char.setManuallyVisible(true)
            sender.state = .on
        }
    }

    @objc func toggleSounds(_ sender: NSMenuItem) {
        WalkerCharacter.soundsEnabled.toggle()
        sender.state = WalkerCharacter.soundsEnabled ? .on : .off
    }

    @objc func openGatewaySettings() {
        OpenClawSession.showSettingsPanel { [weak self] in
            // If OpenClaw is the active provider, reconnect with new settings
            guard AgentProvider.current == .openclaw else { return }
            self?.controller?.characters.forEach { char in
                char.session?.terminate()
                char.session = nil
            }
        }
    }

    @objc func showRandomQuote() {
        visibleCharacterForQuote()?.showNextQuote()
    }

    @objc func openQuoteImporter() {
        if importWindowController == nil {
            importWindowController = QuoteImportWindowController()
        }
        importWindowController?.showWindow(nil)
        importWindowController?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func reloadQuotes() {
        _ = QuoteLibrary.shared.reload()
        visibleCharacterForQuote()?.showNextQuote()
    }

    @objc func resetToBuiltInQuotes() {
        QuoteLibrary.shared.resetToBuiltInQuotes()
        visibleCharacterForQuote()?.showNextQuote()
    }

    @objc func toggleAutoQuotes(_ sender: NSMenuItem) {
        AutoQuoteSettings.enabled.toggle()
        sender.state = AutoQuoteSettings.enabled ? .on : .off
        controller?.rescheduleAutoQuotes()
    }

    @objc func configureAutoQuoteInterval() {
        let alert = NSAlert()
        alert.messageText = AppStrings.tr("设置金句弹出间隔", "Set Quote Interval")
        alert.informativeText = AppStrings.tr("请输入分钟数。", "Enter the interval in minutes.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 120, height: 24))
        field.stringValue = String(Int(AutoQuoteSettings.intervalMinutes))
        alert.accessoryView = field
        alert.addButton(withTitle: AppStrings.tr("保存", "Save"))
        alert.addButton(withTitle: AppStrings.tr("取消", "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn,
              let minutes = Double(field.stringValue),
              minutes >= 1 else { return }
        AutoQuoteSettings.intervalMinutes = minutes
        controller?.rescheduleAutoQuotes()
        setupMenuBar()
    }

    @objc func openQuotesFile() {
        QuoteLibrary.shared.openQuotesFile()
    }

    @objc func openQuotesFolder() {
        QuoteLibrary.shared.openQuotesFolder()
    }

    @objc func switchCharacterMode(_ sender: NSMenuItem) {
        guard let payload = sender.representedObject as? String else { return }
        let parts = payload.split(separator: "|").map(String.init)
        guard parts.count == 2,
              let index = Int(parts[0]),
              let mode = CharacterDisplayMode(rawValue: parts[1]),
              let character = controller?.characters[safe: index] else { return }
        character.displayMode = mode
        sender.menu?.items.forEach { $0.state = ($0.representedObject as? String == payload) ? .on : .off }
    }

    @objc func chooseAvatarImage(_ sender: NSMenuItem) {
        controller?.characters[safe: sender.tag]?.chooseAvatarImage { [weak self] didChoose in
            guard didChoose else { return }
            self?.openAvatarEditor(for: sender.tag)
        }
    }

    @objc func resetAvatarImage(_ sender: NSMenuItem) {
        controller?.characters[safe: sender.tag]?.resetAvatarImage()
    }

    @objc func openTerminalFromMenu(_ sender: NSMenuItem) {
        controller?.characters[safe: sender.tag]?.openTerminalFromMenu()
    }

    @objc func changeLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let language = AppLanguage(rawValue: raw) else { return }
        AppStrings.currentLanguage = language
        _ = QuoteLibrary.shared.reload()
        setupMenuBar()
    }

    @objc func quitApp() {
        NSApp.terminate(nil)
    }

    private func visibleCharacterForQuote() -> WalkerCharacter? {
        let eligible = controller?.characters.filter {
            $0.window?.isVisible == true && $0.isManuallyVisible && !$0.isDragging
        } ?? []
        if eligible.count <= 1 {
            return eligible.first
        }
        return eligible.randomElement()
    }

    private func openAvatarEditor(for index: Int) {
        guard let character = controller?.characters[safe: index] else { return }
        if character.loadAvatarImage() == nil {
            character.chooseAvatarImage { [weak self] didChoose in
                guard didChoose else { return }
                self?.openAvatarEditor(for: index)
            }
            return
        }

        let editor = avatarEditorControllers[index] ?? AvatarEditorWindowController(character: character)
        avatarEditorControllers[index] = editor
        editor.showWindow(nil)
        editor.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension AppDelegate: NSMenuDelegate {}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
