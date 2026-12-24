import Foundation
import Grammar
import GrammarPrimitives
import Testing

enum PrimitiveTests {
    static func tokens() throws {
        func check(_ terminal: Grammar.Terminal, _ accepted: [String], not rejected: [String]) throws {
            let source: String
            switch terminal.pattern {
            case .regex(let regex): source = regex
            case .literal(let text): source = NSRegularExpression.escapedPattern(for: text)
            case .balanced: throw Failure.unexpected_pattern
            }
            let regex = try NSRegularExpression(pattern: "^(?:\(source))$")
            func whole(_ text: String) -> Bool {
                let range = NSRange(text.startIndex..., in: text)
                return regex.firstMatch(in: text, range: range)?.range == range
            }
            for text in accepted { try Expect.true(whole(text), "\(terminal.name) takes \(text)") }
            for text in rejected { try Expect.false(whole(text), "\(terminal.name) refuses \(text)") }
        }

        try check(.integer(), ["0", "42"], not: ["-1", "007", "1.5", ""])
        try check(.integer(signed: true, leadingZeros: true), ["-1", "007", "-007"], not: ["+1", "-"])
        try check(.decimal(), ["0.5", "12.50"], not: ["1", "1.", ".5", "-0.5"])
        try check(.number(), ["0", "42", "1.5"], not: ["-1", "01", "1."])
        try check(.number(signed: true), ["-1", "-1.5", "3"], not: ["--1"])
        try check(.identifier(), ["a", "_a1", "café"], not: ["1a", "a-b", "a.b"])
        try check(.identifier(allowing: "-/"), ["a-b", "a/b", "a-1"], not: ["-a", "a.b"])
        try check(.identifier(allowing: #"-]^\["#), ["a-b", "a]", "a^", #"a\"#, "a["], not: ["a+", "a."])
        try check(.quoted, [#""""#, #""a \" b""#], not: [#""a"#, #""a" b""#])
        try check(
            .blockQuoted,
            ["\"\"\"a\nb\"\"\"", "\"\"\"a \"b\" c\"\"\""],
            not: ["\"a\"", "\"\"\"a\"\"\" b"]
        )
        try check(.boolean, ["true", "false"], not: ["truest"])
        try check(.null, ["null"], not: ["nullable"])
        try check(.keyword("let"), ["let"], not: ["letter"])
        try check(.lineComment(), ["// a", "//"], not: ["// a\nb", "/ a"])
        try check(.lineComment(prefix: "*"), ["* a"], not: ["a"])
        try check(.blockComment, ["/* a\n * b */", "/***/"], not: ["/* a */ b */", "/* a"])

        try Expect.equal(Grammar.Terminal.keyword("let").name, "let_keyword", "keyword name")
        try Expect.equal(Grammar.Terminal.number("amount").name, "amount", "own name")
    }

    static func shapes() throws {
        let number = Grammar.Terminal.number()
        let operand = Grammar.Expression.symbol(.terminal("number"))
        let sum = Grammar.Infix("sum", of: number, operators: ["+", "-"])
        try Expect.equal(
            try sum.rule.production().expression,
            .sequence([
                operand,
                .repeat0(.sequence([
                    .field("operator", .choice([.literal("+"), .literal("-")])),
                    operand
                ]))
            ]),
            "infix"
        )
        let binding = Grammar.Rule("binding") {
            Grammar.assignment("total", sum.field("value"))
        }.terminated(by: ";")
        try Expect.equal(
            try binding.production().expression,
            .sequence([.literal("total"), .literal("="), .field("value", .symbol(.production("sum"))), .literal(";")]),
            "assignment"
        )
        let language = try Grammar.Language(
            name: "sums",
            start: binding,
            extras: [Grammar.whitespace, Grammar.Terminal.lineComment()],
            highlights: Grammar.Highlight.operators("=", "+", "-") + Grammar.Highlight.delimiters(";")
        )
        try Expect.equal(language.terminals.map(\.name), ["number", "line_comment"], "terminals")
        try Expect.equal(language.highlights.count, 4, "highlights")
        try Expect.equal(
            Grammar.Highlight.enclosures(.braces),
            [.literal("{", role: "punctuation.bracket"), .literal("}", role: "punctuation.bracket")],
            "both ends"
        )
    }

    enum Failure: Swift.Error { case unexpected_pattern }
}
