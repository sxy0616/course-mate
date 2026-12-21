import Foundation

struct KeywordRetriever: Sendable {
    let maxResults: Int
    let requiredCoverage: Double
    let minimumScore: Double

    init(maxResults: Int = 3, requiredCoverage: Double = 0.6, minimumScore: Double = 6.0) {
        self.maxResults = min(max(maxResults, 1), 3)
        self.requiredCoverage = requiredCoverage
        self.minimumScore = minimumScore
    }

    func retrieve(query: String, from chunks: [TextChunk]) -> [RetrievedChunk] {
        let parsed = Self.parseQuery(query)
        guard !parsed.terms.isEmpty, !chunks.isEmpty else { return [] }

        var results: [RetrievedChunk] = []
        for chunk in chunks {
            guard let breakdown = score(chunk: chunk, query: parsed) else { continue }
            guard breakdown.coverage >= requiredCoverage,
                  breakdown.total >= minimumScore else { continue }
            results.append(RetrievedChunk(chunk: chunk, score: breakdown.total))
        }

        return results
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                if lhs.pageNumber != rhs.pageNumber { return lhs.pageNumber < rhs.pageNumber }
                return lhs.id < rhs.id
            }
            .prefix(maxResults)
            .map { $0 }
    }

    private func score(chunk: TextChunk, query: ParsedQuery) -> ScoreBreakdown? {
        let spacedContent = Self.collapseWhitespace(Self.normalize(chunk.content))
        let compactContent = spacedContent.replacingOccurrences(of: " ", with: "")
        let wordCounts = Self.wordCounts(in: spacedContent)

        var matchedTerms = 0
        var totalOccurrences = 0

        for term in query.terms {
            let occurrences: Int
            switch term.kind {
            case .english:
                occurrences = wordCounts[term.text] ?? 0
            case .chinese:
                occurrences = Self.occurrenceCount(of: term.text, in: compactContent)
            }
            if occurrences > 0 {
                matchedTerms += 1
                totalOccurrences += occurrences
            }
        }

        guard matchedTerms > 0 else { return nil }

        let coverage = Double(matchedTerms) / Double(query.terms.count)
        var total = coverage * 10.0
        total += min(Double(totalOccurrences), 5.0) * 0.2

        var phraseHits = 0
        for phrase in query.englishPhrases where Self.containsPhrase(phrase, in: spacedContent) {
            phraseHits += 1
        }
        total += Double(phraseHits) * 1.5

        return ScoreBreakdown(coverage: coverage, total: total)
    }
}

private extension KeywordRetriever {
    struct ParsedQuery {
        let terms: [QueryTerm]
        let englishPhrases: [String]
    }

    struct QueryTerm: Equatable {
        enum Kind {
            case english
            case chinese
        }

        let text: String
        let kind: Kind
    }

    struct ScoreBreakdown {
        let coverage: Double
        let total: Double
    }

    static let englishStopWords: Set<String> = [
        "a", "an", "the", "is", "are", "was", "were", "be", "been", "being",
        "what", "why", "how", "when", "where", "which", "who", "whom", "whose",
        "of", "to", "in", "on", "at", "for", "and", "or", "but", "with", "without",
        "between", "from", "by", "as", "it", "its", "this", "that", "these", "those",
        "do", "does", "did", "done", "can", "could", "should", "would", "will",
        "please", "explain", "tell", "me", "about", "compare", "comparison",
        "difference", "different", "vs", "versus", "not", "no", "yes",
        "have", "has", "had", "there", "here", "if", "then", "than", "so", "such",
        "into", "over", "under", "after", "before", "during", "while"
    ]

    static let chineseStopWords: [String] = [
        "为什么", "这份资料", "这份", "资料", "是否", "有没有", "有什么", "什么",
        "怎么样", "怎么", "如何", "解释一下", "解释", "讲解", "介绍", "说明",
        "区别", "不同", "联系", "关系", "请问", "帮我", "一下", "可以", "能否",
        "能不能", "这个", "那个", "哪些", "以及", "关于", "问题", "内容", "课程",
        "的", "了", "吗", "呢", "吧", "啊", "和", "与", "及", "把", "被", "这",
        "那", "哪", "个", "我", "你", "它", "他", "们", "在", "是", "有", "会", "对"
    ]

    static func normalize(_ text: String) -> String {
        text.folding(
            options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")
        )
    }

    static func collapseWhitespace(_ normalized: String) -> String {
        normalized
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    static func englishWords(in normalized: String) -> [String] {
        var words: [String] = []
        var current = ""
        for scalar in normalized.unicodeScalars {
            let value = scalar.value
            let isLetter = value >= 97 && value <= 122
            let isDigit = value >= 48 && value <= 57
            if isLetter || isDigit {
                current.unicodeScalars.append(scalar)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            words.append(current)
        }
        return words
    }

    static func wordCounts(in spacedText: String) -> [String: Int] {
        var counts: [String: Int] = [:]
        for word in englishWords(in: spacedText) {
            counts[word, default: 0] += 1
        }
        return counts
    }

    static func chineseTerms(from normalized: String) -> [String] {
        var text = normalized
        for stopWord in chineseStopWords.sorted(by: { $0.count > $1.count }) {
            text = text.replacingOccurrences(of: stopWord, with: "|")
        }

        var segments: [String] = []
        var current = ""
        for character in text {
            if isHan(character) {
                current.append(character)
            } else if !current.isEmpty {
                segments.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            segments.append(current)
        }

        var seen = Set<String>()
        var result: [String] = []
        for segment in segments where segment.count >= 2 {
            if seen.insert(segment).inserted {
                result.append(segment)
            }
        }
        return result
    }

    static func chineseMatchingTerms(from segment: String) -> [String] {
        let characters = Array(segment)
        guard characters.count > 2 else {
            return characters.count >= 2 ? [segment] : []
        }
        var bigrams: [String] = []
        for index in 0..<(characters.count - 1) {
            bigrams.append(String(characters[index...index + 1]))
        }
        return bigrams
    }

    static func isHan(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy { scalar in
            (0x4E00...0x9FFF).contains(scalar.value) || (0x3400...0x4DBF).contains(scalar.value)
        }
    }

    static func parseQuery(_ query: String) -> ParsedQuery {
        let normalized = normalize(query)
        let rawTokens = englishWords(in: normalized)

        var terms: [QueryTerm] = []
        var seen = Set<String>()
        for token in rawTokens where !englishStopWords.contains(token) && token.count >= 2 {
            if seen.insert("en:\(token)").inserted {
                terms.append(QueryTerm(text: token, kind: .english))
            }
        }
        for segment in chineseTerms(from: normalized) {
            for term in chineseMatchingTerms(from: segment) {
                if seen.insert("zh:\(term)").inserted {
                    terms.append(QueryTerm(text: term, kind: .chinese))
                }
            }
        }

        var phrases: [String] = []
        var seenPhrases = Set<String>()
        var previous: String?
        for token in rawTokens {
            let isMeaningful = !englishStopWords.contains(token) && token.count >= 2
            guard isMeaningful else {
                previous = nil
                continue
            }
            if let previous {
                let phrase = "\(previous) \(token)"
                if seenPhrases.insert(phrase).inserted {
                    phrases.append(phrase)
                }
            }
            previous = token
        }

        return ParsedQuery(terms: terms, englishPhrases: phrases)
    }

    static func occurrenceCount(of needle: String, in haystack: String) -> Int {
        guard !needle.isEmpty else { return 0 }
        var count = 0
        var searchStart = haystack.startIndex
        while searchStart < haystack.endIndex,
              let range = haystack.range(of: needle, range: searchStart..<haystack.endIndex) {
            count += 1
            searchStart = range.upperBound
        }
        return count
    }

    static func containsPhrase(_ phrase: String, in spacedContent: String) -> Bool {
        let paddedContent = " \(spacedContent) "
        let paddedPhrase = " \(phrase) "
        return paddedContent.contains(paddedPhrase)
    }
}
