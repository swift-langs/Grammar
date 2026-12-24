import Foundation
import Grammar
import GrammarPrimitives
import GrammarTreeSitter
import Testing

enum StatementTests {
    private static let number = Grammar.Terminal.number()

    private static func block(_ order: Grammar.Block.Order) throws -> Grammar.Language {
        let set = Grammar.Rule("set") { "set"; number }
        return try .init(name: "statements", start: Grammar.Block("body", order: order) { set.once() })
    }

    static func shape() throws {
        let set = Grammar.Expression.symbol(.production("set"))
        let one = try block(.statements())
        try Expect.equal(
            one.production(named: "body")?.expression,
            .sequence([.literal("body"), .literal("{"), .statements(set, separators: [";"]), .literal("}")]),
            "a block of statements"
        )
        try Expect.equal(one.production(named: "body")?.counts.count, 1, "members can be counted")
        try Expect.equal(try one.analyze().unreachable, [], "statements are reached")

        try Expect.equal(
            Grammar.Expression.statements(set, separators: [";", ","]).plain,
            .repeat0(.sequence([set, .optional(.choice([.literal(";"), .literal(",")]))])),
            "the plain form"
        )
        let plain = try Grammar.Language(name: "statements", start: Grammar.Rule("body") {
            "body"
            Grammar.braces {
                Grammar.Group { Grammar.Rule("set") { "set"; number }; Grammar.literal(";").optional() }.many()
            }
        })
        try Expect.equal(
            try GrammarTreeSitter.emit(one).grammarJSON,
            try GrammarTreeSitter.emit(plain).grammarJSON,
            "Tree-sitter gets an optional separator"
        )
        _ = try one.addingHighlights(Grammar.Highlight.delimiters(";"))

        let data = try JSONEncoder().encode(one)
        try Expect.equal(try JSONDecoder().decode(Grammar.Language.self, from: data), one, "round trip")
    }

    static func refused() throws {
        func rejects(_ label: String, _ body: @escaping @Sendable () -> Grammar.Fragment) throws {
            guard case .failure = Result(catching: {
                try Grammar.Language(name: "broken", start: Grammar.Rule("start") { body() }).analyze()
            }) else { throw RuleTests.Failure.accepted(label) }
        }
        try rejects("a statement of nothing") { number.optional().statements() }
        try rejects("no separators") { number.statements(separators: []) }
        try rejects("an empty separator") { number.statements(separators: [""]) }
    }
}
