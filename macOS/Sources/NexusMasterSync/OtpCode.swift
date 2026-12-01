import Foundation

/// Finds a verification code (the number from a login SMS or e-mail) in a notification's text.
/// The Android app uses the same rule, so a code it spots while the phone is locked is the one the Mac would spot.
enum OtpCode {
    private static let context =
        #"\b(?:codigos? de (?:verificacao|autenticacao|confirmacao de (?:login|acesso)|seguranca|acesso|login)|(?:verification|security|authentication|login|one[- ]time) code|confirmacao de login,\s*codigo|token de (?:seguranca|acesso|autenticacao)|senha (?:temporaria|de acesso)|one[- ]time pass(?:word|code)|otp)\b"#
    private static let number =
        #"(?<![\p{L}0-9.,])([0-9]{3,4}[ -][0-9]{3,4}|[0-9]{4,8})(?![\p{L}0-9%]|[.,][0-9]|[-/][0-9])"#
    private static let patterns = [
        #"\b(?:seu codigo e|your code is)\s*[:=]?\s*"# + number +
            #"(?!\s+(?:d[ao] (?:pedido|compra|entrega)|de (?:rastreio|desconto)|for (?:your |the )?(?:order|purchase|delivery))\b)"#,
        context + #"\s*(?:(?:e|is)\b\s*)?[:=]?\s*"# + number,
        number + #"\s+(?:(?:e|is)\s+(?:(?:o|a|seu|sua|your)\s+)*|como\s+(?:(?:seu|sua)\s+)?)"# + context,
        #"^\s*(?:codigo|code|pin|otp)\s*[:=]\s*"# + number + #"\s*[.!]?\s*$"#
    ].map { try! NSRegularExpression(pattern: $0) }

    /// Only accept a number explicitly presented as a verification code.
    static func find(in text: String) -> String? {
        let source = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased() as NSString
        let range = NSRange(location: 0, length: source.length)
        // Two distinct codes in one notification are ambiguous. A repeated copy of the same code is fine.
        let matches = Set(patterns.flatMap { pattern in
            pattern.matches(in: source as String, range: range).map {
                source.substring(with: $0.range(at: 1)).filter(\.isNumber)
            }
        })
        return matches.count == 1 ? matches.first : nil
    }

    static func isValid(_ code: String) -> Bool {
        (4...8).contains(code.count) && code.allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// 482913 → "482 913": easier to read in the pop-up.
    static func display(_ code: String) -> String {
        guard code.count == 6 || code.count == 8 else { return code }
        let middle = code.index(code.startIndex, offsetBy: code.count / 2)
        return code[..<middle] + " " + code[middle...]
    }

    /// An old notice (the phone was offline, or a refresh re-sent it) must not copy a stale code.
    static func isFresh(_ date: Date?, now: Date = .now) -> Bool {
        guard let date else { return true }
        return now.timeIntervalSince(date) <= 180
    }

    /// Remembers which notice and code were already handled, so a refresh of the list never copies twice.
    struct Tracker {
        private var seen: [String] = []
        private let limit: Int

        init(limit: Int = 200) { self.limit = limit }

        var count: Int { seen.count }

        mutating func shouldHandle(id: String, code: String) -> Bool {
            let key = id + "|" + code
            guard !seen.contains(key) else { return false }
            seen.append(key)
            if seen.count > limit { seen.removeFirst(seen.count - limit) }
            return true
        }
    }
}
