public extension Grammar.Fragment {
    /// A count as written in a body, before it is known whether its part can be counted.
    struct Counted: Sendable, Equatable {
        public let member: Grammar.Count.Member?
        public let label: String?
        public let minimum: Int
        public let maximum: Int?
    }
}

/// How often a part may occur in the rule or block it is written in:
///
///     static let entry = Grammar.Block("entry") {
///         id.once()
///         date.once()
///         Grammar.assignment("sort", identifier.field("sort")).atMostOnce()
///         line
///     }
///
/// The part is counted by its field, or by its rule or terminal if it has no field. A part with
/// several fields, or with none of these, can't be counted: give it a rule or a field of its own.
/// `label` is what an error calls it, when its name isn't what people write.
public extension Grammar.Composable {
    func once(_ label: String? = nil) -> Grammar.Fragment { counted(label, 1, 1) }

    func atMostOnce(_ label: String? = nil) -> Grammar.Fragment { counted(label, 0, 1) }

    func atLeastOnce(_ label: String? = nil) -> Grammar.Fragment { counted(label, 1, nil) }

    private func counted(_ label: String?, _ minimum: Int, _ maximum: Int?) -> Grammar.Fragment {
        let own = fragment
        return .init(
            own.expression,
            rules: own.rules,
            terminals: own.terminals,
            roles: own.roles,
            counts: own.counts + [
                .init(member: own.expression.identity, label: label, minimum: minimum, maximum: maximum)
            ]
        )
    }
}
