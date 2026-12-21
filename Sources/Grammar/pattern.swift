import Foundation

public extension Grammar {
    enum Pattern: Sendable, Codable, Equatable {
        case literal(String)
        case regex(String)
        /// `prefix` (a regular expression), then `open` (one character) after optional whitespace, then everything
        /// up to the `close` that balances it, as one token: `details { text with {braces} }`.
        /// A regular expression can't count, so this is how a free-text block stays one token.
        case balanced(prefix: String, open: String, close: String)

        /// The `balanced` body as a regular expression that allows `depth` levels of nesting,
        /// for engines that only take regular expressions, such as Tree-sitter.
        public func approximated(depth: Int = 3) -> String? {
            guard case .balanced(let prefix, let open, let close) = self else { return nil }
            let o = NSRegularExpression.escapedPattern(for: open)
            let c = NSRegularExpression.escapedPattern(for: close)
            var body = "[^\(o)\(c)]*"
            for _ in 0..<max(depth, 1) {
                body = "([^\(o)\(c)]|\(o)\(body)\(c))*"
            }
            return "(\(prefix))\\s*\(o)\(body)\(c)"
        }
    }
}
