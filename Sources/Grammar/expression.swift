public extension Grammar {
    indirect enum Expression: Sendable, Codable, Equatable {
        case blank
        case literal(String)
        case pattern(String)
        case symbol(Symbol)
        case sequence([Expression])
        case choice([Expression])
        case optional(Expression)
        case repeat0(Expression)
        case repeat1(Expression)
        case field(String, Expression)
        case precedence(Int, Associativity, Expression)
        /// Any number of statements, each with one of `separators` or a newline before the next.
        /// Nothing is needed after the last, and a separator is allowed there.
        case statements(Expression, separators: [String])

        /// Statements as a plain repetition, where a separator is optional and a newline means
        /// nothing: what a generator can say, and the same texts and symbols. Others are themselves.
        public var plain: Expression {
            guard case .statements(let statement, let separators) = self else { return self }
            let literals = separators.map(Expression.literal)
            return .repeat0(.sequence([
                statement,
                .optional(literals.count == 1 ? literals[0] : .choice(literals)),
            ]))
        }
    }
}
