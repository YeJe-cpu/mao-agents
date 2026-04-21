import AppKit

final class QuoteImportWindowController: NSWindowController {
    private let textView = NSTextView()
    private let statusLabel = NSTextField(labelWithString: AppStrings.tr("把一段文字粘贴进来，我会按标点和空行做基础切分。", "Paste text here. I will split it by punctuation and blank lines."))
    private var titleLabel: NSTextField?
    private var importButton: NSButton?
    private var closeButton: NSButton?

    convenience init() {
        let window = KeyableWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        self.init(window: window)
        shouldCascadeWindows = true
        shouldCloseDocument = false
        window.isReleasedWhenClosed = false
        window.title = AppStrings.tr("导入金句", "Import Quotes")
        setupUI()
    }

    private func setupUI() {
        guard let window else { return }
        let root = NSView(frame: window.contentView!.bounds)
        root.autoresizingMask = [.width, .height]
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        window.contentView = root

        let title = NSTextField(labelWithString: AppStrings.tr("粘贴原始文本", "Paste Raw Text"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 20, y: 378, width: 200, height: 22)
        root.addSubview(title)
        titleLabel = title

        statusLabel.font = .systemFont(ofSize: 12)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.frame = NSRect(x: 20, y: 340, width: 470, height: 30)
        statusLabel.maximumNumberOfLines = 2
        statusLabel.lineBreakMode = .byWordWrapping
        root.addSubview(statusLabel)

        let scrollView = NSScrollView(frame: NSRect(x: 20, y: 70, width: 480, height: 270))
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        scrollView.autoresizingMask = [.width, .height]

        let contentSize = scrollView.contentSize
        textView.frame = NSRect(origin: .zero, size: contentSize)
        textView.isRichText = false
        textView.font = .systemFont(ofSize: 13)
        textView.backgroundColor = .textBackgroundColor
        textView.textColor = .labelColor
        textView.insertionPointColor = .labelColor
        textView.selectedTextAttributes = [
            .foregroundColor: NSColor.labelColor,
            .backgroundColor: NSColor.selectedTextBackgroundColor
        ]
        textView.typingAttributes = [
            .font: NSFont.systemFont(ofSize: 13),
            .foregroundColor: NSColor.labelColor
        ]
        textView.importsGraphics = false
        textView.drawsBackground = true
        textView.isHorizontallyResizable = false
        textView.usesAdaptiveColorMappingForDarkAppearance = true
        textView.minSize = NSSize(width: 0, height: contentSize.height)
        textView.maxSize = NSSize(width: contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.alignment = .left
        scrollView.documentView = textView
        root.addSubview(scrollView)

        let importButton = NSButton(title: AppStrings.tr("替换并刷新", "Replace and Refresh"), target: self, action: #selector(importQuotes))
        importButton.bezelStyle = .rounded
        importButton.frame = NSRect(x: 392, y: 22, width: 108, height: 32)
        root.addSubview(importButton)
        self.importButton = importButton

        let closeButton = NSButton(title: AppStrings.tr("关闭", "Close"), target: self, action: #selector(closePanel))
        closeButton.bezelStyle = .rounded
        closeButton.frame = NSRect(x: 308, y: 22, width: 72, height: 32)
        root.addSubview(closeButton)
        self.closeButton = closeButton
    }

    override func showWindow(_ sender: Any?) {
        refreshStrings()
        super.showWindow(sender)
        window?.makeFirstResponder(textView)
    }

    private func refreshStrings() {
        window?.title = AppStrings.tr("导入金句", "Import Quotes")
        titleLabel?.stringValue = AppStrings.tr("粘贴原始文本", "Paste Raw Text")
        importButton?.title = AppStrings.tr("替换并刷新", "Replace and Refresh")
        closeButton?.title = AppStrings.tr("关闭", "Close")
        if statusLabel.stringValue.isEmpty ||
            statusLabel.stringValue == "把一段文字粘贴进来，我会按标点和空行做基础切分。" ||
            statusLabel.stringValue == "Paste text here. I will split it by punctuation and blank lines." {
            statusLabel.stringValue = AppStrings.tr(
                "支持粘贴整理帖、网页正文或大段文本。我会尽量清洗序号、空行和常见来源行。",
                "Paste curated posts, webpage body text, or long-form text. I will try to clean numbering, blank lines, and common source lines."
            )
        }
    }

    @objc private func importQuotes() {
        do {
            switch try QuoteLibrary.shared.importPlainText(textView.string) {
            case .empty:
                statusLabel.stringValue = AppStrings.tr("没有识别到可导入的句子。", "No importable quotes were found.")
            case let .success(replaced, total):
                statusLabel.stringValue = AppStrings.tr(
                    "已全量替换为 \(replaced) 条，当前金句库共 \(total) 条。",
                    "Replaced the library with \(replaced) quotes. Library now has \(total) entries."
                )
            }
        } catch {
            statusLabel.stringValue = AppStrings.tr("导入失败：\(error.localizedDescription)", "Import failed: \(error.localizedDescription)")
        }
    }

    @objc private func closePanel() {
        close()
    }
}
