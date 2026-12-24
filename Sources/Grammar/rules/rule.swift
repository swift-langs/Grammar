public extension Grammar {
    /// Something that is one named production: a `Rule`, or a shape such as `Block` or `List`.
    protocol Definition: Composable {
        var rule: Rule { get }
    }

    /// A named production, referred to as a Swift value.
    ///
    ///     static let id = Grammar.Rule("id_field") {
    ///         "id"
    ///         "="
    ///         number.field("value")
    ///     }
    ///
    /// The body is evaluated when a language is made, so a rule can refer to itself and to rules
    /// declared later. Rules that refer to each other need a written type:
    /// `static let token: Grammar.Rule = .init("token") { … }`.
    struct Rule: Definition {
        public let name: String
        public let visibility: Visibility
        public let role: String?
        let body: Body

        /// A class for its identity: a rule seen before needs no comparison.
        final class Body: Sendable {
            let make: @Sendable () -> Fragment
            init(_ make: @escaping @Sendable () -> Fragment) { self.make = make }
        }

        public init(
            _ name: String,
            visibility: Visibility = .named,
            role: String? = nil,
            @Builder _ parts: @escaping @Sendable () -> [Fragment]
        ) {
            self.init(name, visibility: visibility, role: role, making: { .sequence(parts()) })
        }

        init(
            _ name: String,
            visibility: Visibility = .named,
            role: String? = nil,
            making make: @escaping @Sendable () -> Fragment
        ) {
            self.name = name
            self.visibility = visibility
            self.role = role
            self.body = Body(make)
        }

        public var rule: Rule { self }

        /// This rule with `terminator` at its end: `Rule("binding") { … }.terminated(by: ";")`.
        public func terminated(by terminator: String) -> Rule {
            let body = body
            return Rule(name, visibility: visibility, role: role, making: {
                .sequence([body.make(), Grammar.literal(terminator)])
            })
        }

        /// The rule in the model, for a language still written as a list of productions.
        /// Throws when a part is counted that can't be.
        public func production() throws -> Production { try production(of: body.make()) }

        func production(of fragment: Fragment) throws -> Production {
            let counts = try fragment.counts.map { count in
                guard let member = count.member else {
                    throw Grammar.Error.invalid_count("\(name): \(count.label ?? "a part") has no single field, rule or terminal")
                }
                return Count(member, label: count.label, minimum: count.minimum, maximum: count.maximum)
            }
            return .init(name: name, expression: fragment.expression, visibility: visibility, role: role, counts: counts)
        }
    }
}

public extension Grammar.Definition {
    var fragment: Grammar.Fragment {
        .init(.symbol(.production(rule.name)), rules: [rule])
    }
}
