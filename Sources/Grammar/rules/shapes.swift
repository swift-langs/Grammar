public extension Grammar {
    /// `keyword header { member member … }`: a word and its members between a pair.
    ///
    ///     static let entry = Grammar.Block("entry") {
    ///         id
    ///         date
    ///     }
    struct Block: Definition {
        public enum Order: Sendable {
            /// Any of the members, any number of times.
            case any
            /// Any of the members, any number of times, with a newline or a separator between them.
            case statements(separators: [String] = [";"])
            /// The members once each, as written.
            case declared
        }

        public let rule: Rule

        /// `keyword` is the block's name unless given.
        public init(
            _ name: String,
            keyword: String? = nil,
            enclosure: Enclosure = .braces,
            order: Order = .any,
            visibility: Visibility = .named,
            role: String? = nil,
            @Builder _ members: @escaping @Sendable () -> [Fragment],
            @Builder header: @escaping @Sendable () -> [Fragment] = { [] }
        ) {
            rule = Rule(name, visibility: visibility, role: role, making: {
                let members = members()
                let body: [Fragment]
                switch order {
                case .any: body = members.isEmpty ? [] : [Fragment.choice(members).many()]
                case .statements(let separators):
                    body = members.isEmpty ? [] : [Fragment.choice(members).statements(separators: separators)]
                case .declared: body = members
                }
                return .sequence(
                    [Grammar.literal(keyword ?? name)] + header()
                        + [Grammar.literal(enclosure.open)] + body + [Grammar.literal(enclosure.close)]
                )
            })
        }
    }

    /// One or more items with a separator, also allowed after the last: `a, b, c,`.
    ///
    /// The list refers to itself for what follows a separator, so a longer list is nested in the
    /// tree. `item (sep item)* sep?` would not do: the native parser takes the last separator as the
    /// start of another item and reports the missing one.
    struct List: Definition {
        public let rule: Rule

        public init(
            _ name: String,
            of item: some Composable,
            separator: String = ",",
            visibility: Visibility = .named,
            role: String? = nil
        ) {
            rule = Rule(name, visibility: visibility, role: role, making: {
                let rest = Fragment(.optional(.symbol(.production(name))))
                return .sequence([
                    item.fragment,
                    Fragment.sequence([Grammar.literal(separator), rest]).optional()
                ])
            })
        }
    }
}
