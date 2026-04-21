import AppKit

struct QuoteEntry: Codable, Hashable {
    var text: String
    var source: String?
    var author: String?
    var enabled: Bool?
}

enum QuoteImportResult {
    case success(replaced: Int, total: Int)
    case empty
}

final class QuoteLibrary {
    static let shared = QuoteLibrary()
    private enum LibraryMode: String {
        case builtIn
        case custom
    }

    private static let defaultFallbackQuotes: [QuoteEntry] = [
        QuoteEntry(text: "路还长，但你已经没有停在原地了。", source: "Mao Agents 示例", author: nil, enabled: true),
        QuoteEntry(text: "先把今天过明白，再去想伟大的事情。", source: "Mao Agents 示例", author: nil, enabled: true),
        QuoteEntry(text: "情绪可以起伏，动作不要归零。", source: "Mao Agents 示例", author: nil, enabled: true),
        QuoteEntry(text: "只要还在推进，慢一点也不是失败。", source: "Mao Agents 示例", author: nil, enabled: true),
        QuoteEntry(text: "你现在需要的，不一定是答案，可能只是再往前一步。", source: "Mao Agents 示例", author: nil, enabled: true),
    ]

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    private(set) var quotes: [QuoteEntry] = []
    private var recentTexts: [String] = []
    private let recentWindow = 12
    private let libraryModeKey = "LilMaoAgentQuoteLibraryMode"

    private init() {
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        reload()
    }

    var folderURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("LilMaoAgent", isDirectory: true)
    }

    var fileURL: URL {
        folderURL.appendingPathComponent("quotes.json")
    }

    private var libraryMode: LibraryMode {
        get {
            let raw = UserDefaults.standard.string(forKey: libraryModeKey) ?? LibraryMode.builtIn.rawValue
            return LibraryMode(rawValue: raw) ?? .builtIn
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: libraryModeKey)
        }
    }

    @discardableResult
    func reload() -> Bool {
        do {
            if libraryMode == .custom, FileManager.default.fileExists(atPath: fileURL.path) {
                let data = try Data(contentsOf: fileURL)
                quotes = try decoder.decode([QuoteEntry].self, from: data)
                    .map(Self.cleanedEntry)
                    .filter { !$0.text.isEmpty && ($0.enabled ?? true) }
            } else {
                quotes = Self.defaultQuotesForCurrentLanguage()
            }
            return true
        } catch {
            NSLog("QuoteLibrary reload failed: \(error.localizedDescription)")
            quotes = Self.defaultQuotesForCurrentLanguage()
            return false
        }
    }

    func nextQuote(excluding current: String? = nil) -> QuoteEntry {
        let enabledQuotes = quotes.isEmpty ? Self.defaultQuotesForCurrentLanguage() : quotes
        var candidates = enabledQuotes.filter { entry in
            !entry.text.isEmpty &&
            entry.text != current &&
            !recentTexts.contains(entry.text)
        }

        if candidates.isEmpty {
            candidates = enabledQuotes.filter { !$0.text.isEmpty && $0.text != current }
        }
        if candidates.isEmpty {
            candidates = enabledQuotes.filter { !$0.text.isEmpty }
        }

        let selected = candidates.randomElement() ?? Self.defaultQuotesForCurrentLanguage().first ?? Self.defaultFallbackQuotes[0]
        remember(selected.text)
        return selected
    }

    func openQuotesFile() {
        do {
            try ensureFolderExists()
            if libraryMode == .builtIn || !FileManager.default.fileExists(atPath: fileURL.path) {
                try save(Self.defaultQuotesForCurrentLanguage())
            }
        } catch {
            NSLog("QuoteLibrary openQuotesFile bootstrap failed: \(error.localizedDescription)")
        }
        NSWorkspace.shared.open(fileURL)
    }

    func openQuotesFolder() {
        NSWorkspace.shared.open(folderURL)
    }

    func resetToBuiltInQuotes() {
        libraryMode = .builtIn
        do {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
        } catch {
            NSLog("QuoteLibrary resetToBuiltInQuotes failed: \(error.localizedDescription)")
        }
        recentTexts.removeAll()
        _ = reload()
    }

    @discardableResult
    func importPlainText(_ rawText: String) throws -> QuoteImportResult {
        let parsedEntries = Self.parseImportedText(rawText)
        guard !parsedEntries.isEmpty else { return .empty }

        try ensureFolderExists()
        try save(parsedEntries)
        libraryMode = .custom
        quotes = parsedEntries
        recentTexts.removeAll()
        return .success(replaced: parsedEntries.count, total: parsedEntries.count)
    }

    private func remember(_ text: String) {
        recentTexts.removeAll { $0 == text }
        recentTexts.insert(text, at: 0)
        if recentTexts.count > recentWindow {
            recentTexts = Array(recentTexts.prefix(recentWindow))
        }
    }

    private func save(_ entries: [QuoteEntry]) throws {
        let data = try encoder.encode(entries)
        try data.write(to: fileURL, options: .atomic)
    }

    private func ensureFolderExists() throws {
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }

    private static func cleanedEntry(_ entry: QuoteEntry) -> QuoteEntry {
        var cleaned = entry
        cleaned.text = cleaned.text.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned.source = cleaned.source?.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned.author = cleaned.author?.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned
    }

    static func parseImportedText(_ rawText: String) -> [QuoteEntry] {
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\t", with: " ")

        let lines = normalized
            .components(separatedBy: .newlines)
            .map(Self.normalizeImportLine)

        var entries: [QuoteEntry] = []
        var currentTextLines: [String] = []
        var currentSourceLines: [String] = []

        func flushCurrent() {
            let text = cleanImportedChunk(currentTextLines.joined(separator: " "))
            let source = cleanImportedChunk(currentSourceLines.joined(separator: " "))
            defer {
                currentTextLines.removeAll()
                currentSourceLines.removeAll()
            }
            guard isLikelyQuoteText(text) else { return }
            entries.append(
                QuoteEntry(
                    text: text,
                    source: source.isEmpty ? nil : source,
                    author: nil,
                    enabled: true
                )
            )
        }

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)

            if line.isEmpty {
                flushCurrent()
                continue
            }

            if shouldIgnoreImportLine(line) {
                continue
            }

            let cleanedNumberedLine = stripLeadingNumbering(in: line)
            let normalizedLine = cleanedNumberedLine.isEmpty ? line : cleanedNumberedLine

            if isSourceLine(normalizedLine), currentTextLines.isEmpty {
                continue
            }

            if isSourceLine(normalizedLine), !currentTextLines.isEmpty {
                currentSourceLines.append(normalizedLine)
                continue
            }

            if isLikelyNewQuoteBoundary(line), !currentTextLines.isEmpty {
                flushCurrent()
            }

            currentTextLines.append(normalizedLine)
        }

        flushCurrent()

        var seen = Set<String>()
        return entries
            .map { entry in
                var cleaned = entry
                cleaned.text = cleanImportedChunk(cleaned.text)
                cleaned.source = cleanImportedChunk(cleaned.source ?? "")
                if cleaned.source?.isEmpty == true {
                    cleaned.source = nil
                }
                return cleaned
            }
            .filter {
                isLikelyQuoteText($0.text) &&
                !isSourceLine($0.text) &&
                !shouldIgnoreImportLine($0.text) &&
                seen.insert($0.text).inserted
            }
    }

    private static func cleanImportedChunk(_ text: String) -> String {
        let trimCharacters = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,;:!?，。！？；：、()[]{}<>“”\"'"))
        return text
            .replacingOccurrences(of: "•", with: " ")
            .replacingOccurrences(of: "·", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .replacingOccurrences(of: "—— ", with: "——")
            .replacingOccurrences(of: "——  ", with: "——")
            .trimmingCharacters(in: trimCharacters)
    }

    private static func normalizeImportLine(_ line: String) -> String {
        line
            .replacingOccurrences(of: "\u{3000}", with: " ")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stripLeadingNumbering(in text: String) -> String {
        let patterns = [
            #"^\s*(?:NO\.?|No\.?)\s*\d+\s*[-—:：.]?\s*"#,
            #"^\s*\d{1,4}\s*[、.．)\]]\s*"#,
            #"^\s*[（(]?\d{1,4}[）)]\s*"#,
            #"^\s*[零一二三四五六七八九十百千]+\s*[、.．)\]]\s*"#
        ]

        var result = text
        for pattern in patterns {
            result = result.replacingOccurrences(
                of: pattern,
                with: "",
                options: .regularExpression
            )
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isLikelyNewQuoteBoundary(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.range(of: #"^\s*(?:NO\.?|No\.?)\s*\d+"#, options: .regularExpression) != nil {
            return true
        }
        if trimmed.range(of: #"^\s*\d{1,4}\s*[、.．)\]]"#, options: .regularExpression) != nil {
            return true
        }
        if trimmed.range(of: #"^\s*[（(]?\d{1,4}[）)]"#, options: .regularExpression) != nil {
            return true
        }
        return false
    }

    private static func isSourceLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if trimmed.hasPrefix("——") || trimmed.hasPrefix("—") {
            return true
        }
        if trimmed.contains("《") && trimmed.contains("》") {
            return true
        }
        let sourcePatterns = [
            #"^《[^》]+》\s*第?[0-9一二三四五六七八九十百千]+[卷册篇章页]"#,
            #"^[^《]{0,4}[^》]{0,12}》\s*第?[0-9一二三四五六七八九十百千]+[卷册篇章页]"#,
            #"^(?:毛泽东选集|毛泽东文集|纳瓦尔宝典)\s*第?[0-9一二三四五六七八九十百千]+[卷册篇章页]"#,
            #"^(?:来源|出处)\s*[:：]"#
        ]
        if sourcePatterns.contains(where: { trimmed.range(of: $0, options: .regularExpression) != nil }) {
            return true
        }
        let sourceKeywords = ["第", "卷", "册", "篇", "章", "页", "选集", "文集", "宝典", "出处", "来源"]
        if sourceKeywords.contains(where: { trimmed.contains($0) }) && trimmed.count <= 40 {
            return true
        }
        return false
    }

    private static func shouldIgnoreImportLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }

        let exactNoise = Set([
            "知乎", "关注", "推荐", "热榜", "专栏", "关于作者", "回答", "文章", "关注者",
            "登录/注册", "立即登录/注册", "收藏于", "创作声明", "添加评论", "分享", "申请转载",
            "赞同", "喜欢", "换一换", "切换模式", "登录即可查看",
            "毛选", "纳瓦尔", "## 毛选", "## 纳瓦尔"
        ])
        if exactNoise.contains(trimmed) {
            return true
        }

        let noisePatterns = [
            #"^\d+\s*人赞同了该文章$"#,
            #"^\d+\s*条评论$"#,
            #"^\d+\s*$"#,
            #"^首发于"#,
            #"^收录于"#,
            #"^创作声明"#,
            #"^大家都在搜"#,
            #"^登录即可查看"#,
            #"^立即登录/注册"#,
            #"^收藏于"#,
            #"^作者"#,
            #"^关于作者"#,
            #"^回答$"#,
            #"^文章$"#,
            #"^关注者$"#,
            #"^##\s*.+$"#,
            #"^《.+》\d+个金句$"#,
            #"^《.+》经典语录$"#,
            #"^《.+》\s*100条经典语录整理$"#,
            #"^\s*NO\.?\d+.*\[.+\].*$"#,
            #"^[A-Za-z]+\s*[:：]\s*.+$"#
        ]
        if noisePatterns.contains(where: { trimmed.range(of: $0, options: .regularExpression) != nil }) {
            return true
        }

        return false
    }

    private static func defaultQuotesForCurrentLanguage() -> [QuoteEntry] {
        let languageCode = AppStrings.effectiveLanguageCode
        let fileName = languageCode == "zh" ? "default-quotes-zh" : "default-quotes-en"
        let preferredSection = languageCode == "zh" ? "毛选" : "Mao"
        return loadBundledQuotes(named: fileName, preferredSection: preferredSection) ?? defaultFallbackQuotes
    }

    private static func loadBundledQuotes(named fileName: String, preferredSection: String?) -> [QuoteEntry]? {
        let candidateURLs: [URL?] = [
            Bundle.main.url(forResource: fileName, withExtension: "txt", subdirectory: "QuotePacks"),
            Bundle.main.url(forResource: fileName, withExtension: "txt"),
        ]

        for url in candidateURLs.compactMap({ $0 }) {
            guard let data = try? Data(contentsOf: url),
                  let rawText = String(data: data, encoding: .utf8) else {
                continue
            }
            let selectedText = selectBuiltInSection(named: preferredSection, from: rawText) ?? rawText
            let parsed = parseImportedText(selectedText)
                .map(cleanedEntry)
                .filter { !$0.text.isEmpty && ($0.enabled ?? true) }
            if !parsed.isEmpty {
                return parsed
            }
        }

        return nil
    }

    private static func selectBuiltInSection(named preferredSection: String?, from rawText: String) -> String? {
        guard let preferredSection else { return nil }

        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: .newlines)
        var capturing = false
        var collected: [String] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("## ") {
                let sectionTitle = trimmed.replacingOccurrences(of: "## ", with: "")
                if sectionTitle == preferredSection {
                    capturing = true
                    continue
                }
                if capturing {
                    break
                }
            }

            if capturing {
                collected.append(line)
            }
        }

        let result = collected.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    private static func isLikelyQuoteText(_ text: String) -> Bool {
        let trimmed = cleanImportedChunk(text)
        guard !trimmed.isEmpty else { return false }
        if shouldIgnoreImportLine(trimmed) || isSourceLine(trimmed) {
            return false
        }

        let metadataPatterns = [
            #"^《[^》]+》\s*第?[0-9一二三四五六七八九十百千]+[卷册篇章页]"#,
            #"^[^《]{0,4}[^》]{0,12}》\s*第?[0-9一二三四五六七八九十百千]+[卷册篇章页]"#,
            #"^(?:毛泽东选集|毛泽东文集|纳瓦尔宝典)\s*第?[0-9一二三四五六七八九十百千]+[卷册篇章页]"#,
            #"^(?:来源|出处)\s*[:：]"#
        ]
        if metadataPatterns.contains(where: { trimmed.range(of: $0, options: .regularExpression) != nil }) {
            return false
        }

        let contentScalars = trimmed.unicodeScalars.filter {
            CharacterSet.letters.union(.decimalDigits).contains($0)
        }
        return !contentScalars.isEmpty
    }
}
