public extension Grammar.Language {
    /// A language from its start rule: every rule it reaches is part of it.
    ///
    /// `terminals` fixes the order the lexer tries them in, which decides between two that match the
    /// same text with the same priority. It may also hold terminals no rule uses, since those still
    /// split the text. Terminals that are used but not listed follow in the order they are reached.
    init(
        name: String,
        start: some Grammar.Definition,
        terminals: [Grammar.Terminal] = [],
        extras: [any Grammar.Composable] = [],
        word: Grammar.Terminal? = nil,
        highlights: [Grammar.Highlight] = []
    ) throws {
        var collected = Collector()
        for terminal in terminals {
            // Listed twice is a mistake; reached again is not.
            guard collected.terminals[terminal.name] == nil else {
                throw Grammar.Error.duplicate_symbol(terminal.name)
            }
            try collected.add(terminal)
        }
        try collected.add(start.rule)
        let extras = extras.map(\.fragment)
        for extra in extras {
            try collected.add(extra)
        }
        if let word {
            try collected.add(word)
        }

        var all = collected.highlights
        for highlight in highlights where !all.contains(highlight) {
            all.append(highlight)
        }
        try self.init(
            name: name,
            start: start.rule.name,
            productions: collected.order.compactMap { collected.productions[$0] },
            terminals: collected.terminalOrder.compactMap { collected.terminals[$0] },
            extras: extras.map(\.expression),
            word: word?.name,
            highlights: all
        )
    }
}

/// Walks from rule to rule. One name may be reached many times, and also be declared more than once
/// as long as every declaration says the same.
private struct Collector {
    private(set) var order: [String] = []
    private(set) var productions: [String: Grammar.Production] = [:]
    private(set) var terminalOrder: [String] = []
    private(set) var terminals: [String: Grammar.Terminal] = [:]
    private(set) var highlights: [Grammar.Highlight] = []
    private var bodies: Set<ObjectIdentifier> = []
    /// Keeps the bodies alive, so that an identity isn't reused by a later one.
    private var kept: [Grammar.Rule.Body] = []

    mutating func add(_ terminal: Grammar.Terminal) throws {
        if let known = terminals[terminal.name] {
            guard known == terminal else {
                throw Grammar.Error.duplicate_symbol(terminal.name)
            }
            return
        }
        terminals[terminal.name] = terminal
        terminalOrder.append(terminal.name)
    }

    mutating func add(_ rule: Grammar.Rule) throws {
        try visit([rule])
    }

    mutating func add(_ fragment: Grammar.Fragment) throws {
        for terminal in fragment.terminals {
            try add(terminal)
        }
        try visit(fragment.rules)
    }

    private mutating func visit(_ rules: [Grammar.Rule]) throws {
        var pending = Array(rules.reversed())
        // Redeclared rules compared in this walk. A rule made anew at every use (a computed property)
        // has a new body each time, so without this a recursive one would never end.
        var compared: Set<String> = []
        while let rule = pending.popLast() {
            guard !bodies.contains(ObjectIdentifier(rule.body)) else { continue }
            let known = productions[rule.name]
            if known != nil, compared.contains(rule.name) { continue }
            bodies.insert(ObjectIdentifier(rule.body))
            kept.append(rule.body)

            let fragment = rule.body.make()
            let production = try rule.production(of: fragment)
            if let known {
                guard known == production else {
                    throw Grammar.Error.duplicate_symbol(rule.name)
                }
                compared.insert(rule.name)
            } else {
                productions[rule.name] = production
                order.append(rule.name)
            }
            for role in fragment.roles {
                let highlight = Grammar.Highlight.field(production: rule.name, name: role.field, role: role.role)
                if !highlights.contains(highlight) { highlights.append(highlight) }
            }
            for terminal in fragment.terminals {
                try add(terminal)
            }
            pending.append(contentsOf: fragment.rules.reversed())
        }
    }
}
