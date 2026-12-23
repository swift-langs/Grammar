import Grammar

public extension Grammar {
    /// `key = value`.
    static func assignment(
        _ key: some Composable,
        _ value: some Composable,
        sign: String = "="
    ) -> Group {
        Group { key; sign; value }
    }

    static func assignment(
        _ key: String,
        _ value: some Composable,
        sign: String = "="
    ) -> Group {
        Group { key; sign; value }
    }

    /// One level of operators: `operand (operator operand)*`, the operator in the field `operator`.
    ///
    /// The native parser has no precedence, so a language has one of these per level, each with the
    /// tighter one as its operand:
    ///
    ///     static let sum = Grammar.Infix("sum", of: product, operators: ["+", "-"])
    ///     static let product = Grammar.Infix("product", of: primary, operators: ["*", "/"])
    ///
    /// The operands are siblings in the tree; the reader folds them to the left or the right.
    struct Infix: Definition {
        public let rule: Rule

        public init(_ name: String, of operand: some Composable, operators: [String]) {
            rule = Rule(name) {
                operand
                Group {
                    Either { for text in operators { text } }.field("operator")
                    operand
                }.many()
            }
        }
    }
}

public extension Grammar.Highlight {
    /// Each of these literals as an operator.
    static func operators(_ literals: String...) -> [Self] {
        literals.map { .literal($0, role: "operator") }
    }

    /// Each of these literals as a separator or terminator.
    static func delimiters(_ literals: String...) -> [Self] {
        literals.map { .literal($0, role: "punctuation.delimiter") }
    }

    /// Both ends of each pair.
    static func enclosures(_ pairs: Grammar.Enclosure...) -> [Self] {
        pairs.flatMap { pair in
            [pair.open, pair.close].map { .literal($0, role: "punctuation.bracket") }
        }
    }
}
