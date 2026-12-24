import Grammar
import GrammarTreeSitter
import Testing

/// A small language in rules, and the same one written out as productions.
private enum Notes {
    static let number = Grammar.Terminal("number", .regex("[0-9]+"), role: "number")
    static let identifier = Grammar.Terminal("identifier", .regex("[a-z_]+"))
    static let comment = Grammar.Terminal("comment", .regex("//[^\\n]*"), role: "comment")

    static let file = Grammar.Rule("file") { note.many() }
    static let note = Grammar.Block("note") {
        idField
        tags
        binding
        group
    }
    static let idField = Grammar.Rule("id_field") {
        "id"
        "="
        number.field("value")
    }
    static let tags = Grammar.Rule("tags") {
        "tags"
        Grammar.brackets { tagList.optional() }
    }
    static let tagList = Grammar.List("tag_list", of: identifier)
    static let binding = Grammar.Rule("binding") {
        Grammar.Either { "let"; "var" }.field("mutability")
        identifier.field("name", role: "variable")
        "="
        Grammar.Either { number; identifier }.separated(by: "+").field("value")
    }.terminated(by: ";")
    // Holds itself.
    static let group: Grammar.Block = .init("group") {
        binding
        group
    } header: {
        identifier.field("name").optional()
    }

    static func language() throws -> Grammar.Language {
        try .init(
            name: "notes",
            start: file,
            terminals: [number, identifier],
            extras: [Grammar.pattern("\\s+"), comment],
            word: identifier
        )
    }

    static func written() throws -> Grammar.Language {
        func p(_ name: String) -> Grammar.Expression { .symbol(.production(name)) }
        func t(_ name: String) -> Grammar.Expression { .symbol(.terminal(name)) }
        let value = Grammar.Expression.choice([t("number"), t("identifier")])
        return try .init(
            name: "notes",
            start: "file",
            productions: [
                .init(name: "file", expression: .repeat0(p("note"))),
                .init(name: "note", expression: .sequence([
                    .literal("note"), .literal("{"),
                    .repeat0(.choice([p("id_field"), p("tags"), p("binding"), p("group")])),
                    .literal("}")
                ])),
                .init(name: "id_field", expression: .sequence([
                    .literal("id"), .literal("="), .field("value", t("number"))
                ])),
                .init(name: "tags", expression: .sequence([
                    .literal("tags"), .literal("["), .optional(p("tag_list")), .literal("]")
                ])),
                .init(name: "tag_list", expression: .sequence([
                    t("identifier"), .optional(.sequence([.literal(","), .optional(p("tag_list"))]))
                ])),
                .init(name: "binding", expression: .sequence([
                    .field("mutability", .choice([.literal("let"), .literal("var")])),
                    .field("name", t("identifier")),
                    .literal("="),
                    .field("value", .sequence([value, .repeat0(.sequence([.literal("+"), value]))])),
                    .literal(";")
                ])),
                .init(name: "group", expression: .sequence([
                    .literal("group"), .optional(.field("name", t("identifier"))), .literal("{"),
                    .repeat0(.choice([p("binding"), p("group")])), .literal("}")
                ])),
            ],
            terminals: [number, identifier, comment],
            extras: [.pattern("\\s+"), t("comment")],
            word: "identifier",
            highlights: [.field(production: "binding", name: "name", role: "variable")]
        )
    }
}

/// A rule made anew at every use, and one that refers to itself.
private struct Kit: Sendable {
    let word: Grammar.Terminal

    var value: Grammar.Rule {
        Grammar.Rule("value") {
            Grammar.Either { word; list }
        }
    }

    var list: Grammar.Rule {
        Grammar.Rule("list") {
            Grammar.brackets { value.many() }
        }
    }
}

enum RuleTests {
    static func fromRules() throws {
        let rules = try Notes.language()
        let written = try Notes.written()
        try Expect.equal(rules.productions.map(\.name), written.productions.map(\.name), "order reached")
        for production in written.productions {
            try Expect.equal(rules.production(named: production.name), production, production.name)
        }
        try Expect.equal(rules, written, "the whole language")
        try Expect.equal(
            try GrammarTreeSitter.emit(rules).grammarJSON,
            try GrammarTreeSitter.emit(written).grammarJSON,
            "Tree-sitter output"
        )
    }

    static func shapes() throws {
        let item = Grammar.Terminal("item", .regex("[a-z]+"))
        func expression(_ block: Grammar.Block) throws -> Grammar.Expression { try block.rule.production().expression }
        let symbol = Grammar.Expression.symbol(.terminal("item"))

        try Expect.equal(
            try expression(.init("point", keyword: "at", enclosure: .parentheses, order: .declared) { item; ","; item }),
            .sequence([.literal("at"), .literal("("), symbol, .literal(","), symbol, .literal(")")]),
            "keyword, enclosure and declared order"
        )
        try Expect.equal(
            try expression(.init("one") { item }),
            .sequence([.literal("one"), .literal("{"), .repeat0(symbol), .literal("}")]),
            "a single member is not a choice"
        )
        try Expect.equal(
            try expression(.init("empty") {}),
            .sequence([.literal("empty"), .literal("{"), .literal("}")]),
            "no members"
        )
        let mixed = Grammar.Rule("mixed") {
            Grammar.Expression.literal("raw")
            Grammar.Group { ","; item }.some()
            for word in ["a", "b"] { word }
        }
        try Expect.equal(
            try mixed.production().expression,
            .sequence([
                .literal("raw"), .repeat1(.sequence([.literal(","), symbol])), .literal("a"), .literal("b")
            ]),
            "plain expressions, groups and loops"
        )
        try Expect.equal(try Grammar.Rule("nothing") {}.production().expression, .blank, "an empty body")
    }

    static func names() throws {
        let kit = Kit(word: .init("word", .regex("[a-z]+")))
        let language = try Grammar.Language(name: "kit", start: kit.value)
        try Expect.equal(language.productions.map(\.name), ["value", "list"], "equal declarations are one rule")

        func rejects(_ name: String, _ label: String, _ make: () throws -> Grammar.Language) throws {
            do {
                _ = try make()
                throw Failure.accepted(label)
            } catch let error as Grammar.Error {
                try Expect.equal(error, .duplicate_symbol(name), label)
            }
        }
        try rejects("same", "two rules, one name") {
            let first = Grammar.Rule("same") { "a" }
            let second = Grammar.Rule("same") { "b" }
            return try .init(name: "broken", start: Grammar.Rule("start") { first; second })
        }
        try rejects("inner", "different below two equal rules") {
            func outer(_ text: String) -> Grammar.Rule {
                let inner = Grammar.Rule("inner") { Grammar.literal(text) }
                return Grammar.Rule("outer") { inner }
            }
            let first = outer("a")
            let second = outer("b")
            return try .init(name: "broken", start: Grammar.Rule("start") { first; second })
        }
        try rejects("word", "two terminals, one name") {
            let other = Grammar.Terminal("word", .regex("[0-9]+"))
            return try .init(name: "broken", start: Grammar.Rule("start") { kit.word; other })
        }
        try rejects("word", "listed twice") {
            try .init(name: "broken", start: kit.value, terminals: [kit.word, kit.word])
        }
        let unused = Grammar.Terminal("unused", .regex("[0-9]+"))
        try Expect.equal(
            try Grammar.Language(name: "kit", start: kit.value, terminals: [unused]).terminals.map(\.name),
            ["unused", "word"],
            "listed first, used after"
        )
    }

    enum Failure: Swift.Error { case accepted(String) }
}
