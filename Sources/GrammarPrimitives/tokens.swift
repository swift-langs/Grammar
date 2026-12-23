import Grammar

/// Tokens many languages write the same way. They say what may be written, not what it means:
/// whether `007` is an amount is for the reader. Each has the usual name and highlight role; the
/// name is the node's name in the tree.
public extension Grammar.Terminal {
    // MARK: Numbers

    /// `0`, `42`. A sign belongs to the number only where the language has no arithmetic: with
    /// `signed`, `n-1` reads as `n` and `-1`.
    static func integer(
        _ name: String = "integer",
        signed: Bool = false,
        leadingZeros: Bool = false
    ) -> Self {
        .init(name, .regex(whole(signed, leadingZeros)), role: "number")
    }

    /// `1.5`: always with a point and digits on both sides.
    static func decimal(
        _ name: String = "decimal",
        signed: Bool = false,
        leadingZeros: Bool = false
    ) -> Self {
        .init(name, .regex(whole(signed, leadingZeros) + #"\.[0-9]+"#), role: "number")
    }

    /// An integer or a decimal: `42`, `1.5`.
    static func number(
        _ name: String = "number",
        signed: Bool = false,
        leadingZeros: Bool = false
    ) -> Self {
        .init(name, .regex(whole(signed, leadingZeros) + #"(\.[0-9]+)?"#), role: "number")
    }

    private static func whole(_ signed: Bool, _ leadingZeros: Bool) -> String {
        (signed ? "-?" : "") + (leadingZeros ? "[0-9]+" : "(0|[1-9][0-9]*)")
    }

    // MARK: Words

    /// A letter or `_`, then letters, digits, `_` and the characters in `allowing`: `"-"` for
    /// `kebab-case`.
    static func identifier(
        _ name: String = "identifier",
        allowing extra: String = "",
        role: String? = nil
    ) -> Self {
        // A dash between two characters would be a range, so it goes last.
        let others = extra.filter { $0 != "-" }.map { #"\[]^&"#.contains($0) ? "\\\($0)" : String($0) }
        let dash = extra.contains("-") ? "-" : ""
        return .init(name, .regex(#"[\p{L}_][\p{L}\p{N}_"# + others.joined() + dash + "]*"), role: role)
    }

    /// A reserved word, named `let_keyword`. It wins over an identifier of the same length; give the
    /// language its identifier as `word`, so that `letter` stays one word.
    static func keyword(_ word: String) -> Self {
        .init("\(word)_keyword", .literal(word), priority: 1, role: "keyword")
    }

    // MARK: Text and constants

    /// `"text"`, with `\` before any character.
    static let quoted = Self("quoted", .regex(#""([^"\\]|\\.)*""#), role: "string")

    /// `"""text"""`: may span lines and hold one or two quotes in a row.
    static let blockQuoted = Self(
        "block_quoted",
        .regex(#""""([^"\\]|\\.|""?([^"\\]|\\.))*""""#),
        role: "string"
    )

    static let boolean = Self("boolean", .regex("true|false"), priority: 1, role: "boolean")
    static let null = Self("null", .literal("null"), priority: 1, role: "constant.builtin")

    // MARK: Comments

    /// From `prefix` to the end of the line.
    static func lineComment(_ name: String = "line_comment", prefix: String = "//") -> Self {
        let start = prefix.map { #"\^$.|?*+()[]{}"#.contains($0) ? "\\\($0)" : String($0) }.joined()
        return .init(name, .regex(start + #"[^\r\n]*"#), role: "comment")
    }

    /// `/* text */`, not nested.
    static let blockComment = Self(
        "block_comment",
        .regex(#"/\*([^*]|\*+[^*/])*\*+/"#),
        role: "comment"
    )
}

public extension Grammar {
    /// Spaces, tabs and line ends, for a language's `extras`.
    static let whitespace = pattern(#"[ \t\r\n]+"#)
}
