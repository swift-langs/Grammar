public extension Grammar {
    /// Anything that can stand in a rule's body: a rule, a terminal, a block, a combination of them,
    /// or a plain `Expression`. A string in a body is a literal.
    protocol Composable: Sendable {
        var fragment: Fragment { get }
    }

    /// An expression with the definitions it refers to, so that a language can be collected from its
    /// start rule.
    struct Fragment: Composable {
        public let expression: Expression
        public let rules: [Rule]
        public let terminals: [Terminal]
        /// Fields that are highlighted wherever this fragment ends up.
        public let roles: [FieldRole]
        /// How often parts may occur in the rule this fragment ends up in.
        public let counts: [Counted]

        public struct FieldRole: Sendable, Equatable {
            public let field: String
            public let role: String
        }

        public init(
            _ expression: Expression,
            rules: [Rule] = [],
            terminals: [Terminal] = [],
            roles: [FieldRole] = [],
            counts: [Counted] = []
        ) {
            self.expression = expression
            self.rules = rules
            self.terminals = terminals
            self.roles = roles
            self.counts = counts
        }

        public var fragment: Fragment { self }

        /// The same definitions around another expression.
        func with(_ expression: Expression) -> Self {
            Self(expression, rules: rules, terminals: terminals, roles: roles, counts: counts)
        }

        /// One after the other. A sequence inside a sequence is written out; nothing is `blank`.
        static func sequence(_ parts: [Fragment]) -> Self {
            let members = parts.flatMap { part -> [Expression] in
                if case .sequence(let children) = part.expression { return children }
                return [part.expression]
            }
            return combined(parts, members.count == 1 ? members[0] : members.isEmpty ? .blank : .sequence(members))
        }

        /// The first that matches. One alternative stands for itself.
        static func choice(_ parts: [Fragment]) -> Self {
            let members = parts.map(\.expression)
            return combined(parts, members.count == 1 ? members[0] : .choice(members))
        }

        private static func combined(_ parts: [Fragment], _ expression: Expression) -> Self {
            Self(
                expression,
                rules: parts.flatMap(\.rules),
                terminals: parts.flatMap(\.terminals),
                roles: parts.flatMap(\.roles),
                counts: parts.flatMap(\.counts)
            )
        }
    }

    static func literal(_ text: String) -> Fragment { Fragment(.literal(text)) }

    /// An inline regular expression. A `Terminal` gives it a name.
    static func pattern(_ regex: String) -> Fragment { Fragment(.pattern(regex)) }
}

extension Grammar.Expression: Grammar.Composable {
    /// A symbol written this way is not collected: its definition has to be reached through a rule.
    public var fragment: Grammar.Fragment { .init(self) }
}

extension Grammar.Terminal: Grammar.Composable {
    public var fragment: Grammar.Fragment {
        .init(.symbol(.terminal(name)), terminals: [self])
    }

    public init(_ name: String, _ pattern: Grammar.Pattern, priority: Int = 0, role: String? = nil) {
        self.init(name: name, pattern: pattern, lexicalPriority: priority, role: role)
    }
}

public extension Grammar.Composable {
    func optional() -> Grammar.Fragment { fragment.with(.optional(fragment.expression)) }

    /// Zero or more.
    func many() -> Grammar.Fragment { fragment.with(.repeat0(fragment.expression)) }

    /// One or more.
    func some() -> Grammar.Fragment { fragment.with(.repeat1(fragment.expression)) }

    /// Zero or more, each on a line of its own or with a separator before the next:
    /// `{ a = 1; b = 2 }`. The native parser requires that; Tree-sitter accepts the separator and
    /// doesn't miss it.
    func statements(separators: [String] = [";"]) -> Grammar.Fragment {
        fragment.with(.statements(fragment.expression, separators: separators))
    }

    /// Names this part in the parsed tree; `role` highlights it.
    func field(_ name: String, role: String? = nil) -> Grammar.Fragment {
        let own = fragment
        return .init(
            .field(name, own.expression),
            rules: own.rules,
            terminals: own.terminals,
            roles: own.roles + (role.map { [.init(field: name, role: $0)] } ?? []),
            counts: own.counts
        )
    }

    /// One or more with `separator` between them, not after the last. `Grammar.List` allows that.
    func separated(by separator: String) -> Grammar.Fragment {
        let rest = Grammar.Fragment.sequence([Grammar.literal(separator), fragment])
        return .sequence([fragment, rest.many()])
    }

    func terminated(by terminator: String) -> Grammar.Fragment {
        .sequence([fragment, Grammar.literal(terminator)])
    }
}
