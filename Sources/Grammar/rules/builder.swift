public extension Grammar {
    /// Collects the parts of a body in order. What they mean together (a sequence, a choice, the
    /// members of a block) is up to what holds the body.
    @resultBuilder
    enum Builder {
        public static func buildExpression(_ part: some Composable) -> [Fragment] { [part.fragment] }
        public static func buildExpression(_ literal: String) -> [Fragment] { [Grammar.literal(literal)] }
        public static func buildBlock(_ parts: [Fragment]...) -> [Fragment] { parts.flatMap { $0 } }
        public static func buildArray(_ parts: [[Fragment]]) -> [Fragment] { parts.flatMap { $0 } }
        public static func buildOptional(_ parts: [Fragment]?) -> [Fragment] { parts ?? [] }
        public static func buildEither(first parts: [Fragment]) -> [Fragment] { parts }
        public static func buildEither(second parts: [Fragment]) -> [Fragment] { parts }
    }

    /// A choice: the first alternative that matches, in this order.
    struct Either: Composable {
        public let fragment: Fragment

        public init(@Builder _ alternatives: () -> [Fragment]) {
            fragment = .choice(alternatives())
        }
    }

    /// Several parts as one, to repeat or make optional: `Group { ","; item }.many()`.
    struct Group: Composable {
        public let fragment: Fragment

        public init(@Builder _ parts: () -> [Fragment]) {
            fragment = .sequence(parts())
        }
    }

    /// The pair around a block.
    struct Enclosure: Sendable, Equatable {
        public let open: String
        public let close: String

        public init(_ open: String, _ close: String) {
            self.open = open
            self.close = close
        }

        public static let braces = Self("{", "}")
        public static let brackets = Self("[", "]")
        public static let parentheses = Self("(", ")")

        func around(_ body: Fragment) -> Fragment {
            .sequence([Grammar.literal(open), body, Grammar.literal(close)])
        }
    }

    static func braces(@Builder _ body: () -> [Fragment]) -> Fragment {
        Enclosure.braces.around(.sequence(body()))
    }

    static func brackets(@Builder _ body: () -> [Fragment]) -> Fragment {
        Enclosure.brackets.around(.sequence(body()))
    }

    static func parentheses(@Builder _ body: () -> [Fragment]) -> Fragment {
        Enclosure.parentheses.around(.sequence(body()))
    }
}
