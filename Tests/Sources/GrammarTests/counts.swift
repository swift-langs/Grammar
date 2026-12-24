import Foundation
import Grammar
import GrammarPrimitives
import GrammarTreeSitter
import Testing

enum CountTests {
    private static let number = Grammar.Terminal.number()
    private static let word = Grammar.Terminal.identifier()
    private static let day = Grammar.Rule("day") { "day"; number }
    private static let line = Grammar.Rule("line") { "line"; number }

    private static func language(counted: Bool) throws -> Grammar.Language {
        let id = Grammar.assignment("id", number.field("id"))
        let sort = Grammar.Group { "sort"; Grammar.Either { word; number }.field("sort") }
        let entry = Grammar.Block("entry") {
            if counted {
                id.once()
                day.once("date")
                sort.atMostOnce()
                line.atLeastOnce()
            } else {
                id
                day
                sort
                line
            }
        }
        return try .init(name: "counts", start: Grammar.Rule("file") { entry.many() })
    }

    static func kept() throws {
        let counted = try language(counted: true)
        let plain = try language(counted: false)
        try Expect.equal(counted.production(named: "entry")?.counts, [
            .init(.field("id"), minimum: 1, maximum: 1),
            .init(.symbol(.production("day")), label: "date", minimum: 1, maximum: 1),
            .init(.field("sort"), maximum: 1),
            .init(.symbol(.production("line")), minimum: 1),
        ], "counts of the block")
        try Expect.equal(counted.production(named: "file")?.counts, [], "not of the rule around it")
        try Expect.equal(counted.productions.map(\.expression), plain.productions.map(\.expression), "the same syntax")
        try Expect.equal(
            try GrammarTreeSitter.emit(counted).grammarJSON,
            try GrammarTreeSitter.emit(plain).grammarJSON,
            "the same Tree-sitter output"
        )

        let data = try JSONEncoder().encode(counted)
        try Expect.equal(try JSONDecoder().decode(Grammar.Language.self, from: data), counted, "round trip")
        let old = #"{"name":"a","expression":{"blank":{}},"visibility":"named"}"#
        try Expect.equal(
            try JSONDecoder().decode(Grammar.Production.self, from: Data(old.utf8)).counts, [], "written without counts"
        )
    }

    static func refused() throws {
        func rejects(_ label: String, @Grammar.Builder _ body: @escaping @Sendable () -> [Grammar.Fragment]) throws {
            do {
                _ = try Grammar.Language(name: "broken", start: Grammar.Rule("start", body))
                throw RuleTests.Failure.accepted(label)
            } catch Grammar.Error.invalid_count {}
        }
        try rejects("two fields") { Grammar.Group { number.field("a"); word.field("b") }.once() }
        try rejects("only a literal") { Grammar.literal("a").once() }
        try rejects("a repeated field") { Grammar.Group { "a"; number.field("a").many() }.once() }
        try rejects("a field in one alternative") { Grammar.Either { number.field("a"); "b" }.once() }
        try rejects("a field on several parts") { Grammar.Group { number; number }.field("a").once() }
        try rejects("counted twice") { number.field("a").once(); number.field("a").atMostOnce() }

        do {
            _ = try Grammar.Language(name: "broken", start: "start", productions: [
                .init(name: "start", expression: .literal("a"), counts: [.init(.field("missing"), maximum: 1)])
            ])
            throw RuleTests.Failure.accepted("a member the production doesn't have")
        } catch Grammar.Error.invalid_count {}
    }
}
