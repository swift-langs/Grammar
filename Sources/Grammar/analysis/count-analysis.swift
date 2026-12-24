enum CountAnalysis {
    static func check(_ production: Grammar.Production) throws {
        var seen: Set<Grammar.Count.Member> = []
        for count in production.counts {
            func reject(_ reason: String) -> Grammar.Error {
                .invalid_count("\(production.name).\(count.member.name): \(reason)")
            }
            guard seen.insert(count.member).inserted else { throw reject("counted twice") }
            guard !count.label.isEmpty else { throw reject("empty label") }
            guard count.minimum >= 0, count.maximum.map({ $0 >= max(count.minimum, 1) }) ?? true else {
                throw reject("impossible limits")
            }
            guard production.expression.holds(count.member) else { throw reject("not in this production") }
        }
    }
}

extension Grammar.Expression {
    /// Whether the member occurs anywhere in this expression, not looking into other productions.
    func holds(_ member: Grammar.Count.Member) -> Bool {
        switch self {
        case .symbol(let symbol):
            return member == .symbol(symbol)
        case .field(let name, let child):
            return member == .field(name) || child.holds(member)
        case .sequence(let children), .choice(let children):
            return children.contains { $0.holds(member) }
        case .optional(let child), .repeat0(let child), .repeat1(let child), .precedence(_, _, let child):
            return child.holds(member)
        case .statements(let child, _):
            return child.holds(member)
        case .blank, .literal, .pattern:
            return false
        }
    }

    /// The one member that stands for this expression: it occurs exactly once whenever the
    /// expression matches. A field goes before a symbol. `nil` when there is none, or a choice.
    var identity: Grammar.Count.Member? {
        let certain = certainMembers
        let fields = certain.filter { if case .field = $0 { true } else { false } }
        if !fields.isEmpty { return fields.count == 1 ? fields.first : nil }
        return certain.count == 1 ? certain.first : nil
    }

    private var certainMembers: Set<Grammar.Count.Member> {
        switch self {
        case .symbol(let symbol):
            return [.symbol(symbol)]
        case .field(let name, let child):
            // `(a b).field("x")` puts the field on every child, so only a single one is certain.
            return child.isSingle ? [.field(name)] : []
        case .sequence(let children):
            var found: Set<Grammar.Count.Member> = []
            for (index, child) in children.enumerated() {
                for member in child.certainMembers
                where !children.enumerated().contains(where: { $0.offset != index && $0.element.holds(member) }) {
                    found.insert(member)
                }
            }
            return found
        case .choice(let children):
            guard let first = children.first else { return [] }
            return children.dropFirst().reduce(first.certainMembers) { $0.intersection($1.certainMembers) }
        case .precedence(_, _, let child):
            return child.certainMembers
        case .blank, .literal, .pattern, .optional, .repeat0, .repeat1, .statements:
            return []
        }
    }

    /// Whether this always gives one node.
    private var isSingle: Bool {
        switch self {
        case .literal, .pattern, .symbol: true
        case .field(_, let child), .precedence(_, _, let child): child.isSingle
        case .choice(let children): children.allSatisfy(\.isSingle)
        case .sequence(let children): children.count == 1 && children[0].isSingle
        case .blank, .optional, .repeat0, .repeat1, .statements: false
        }
    }
}
