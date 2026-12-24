public extension Grammar {
    /// How often a member may occur directly in a production. It is checked when the production has
    /// been read and changes nothing about what is recognized, so a generator may ignore it.
    struct Count: Sendable, Codable, Equatable {
        /// What is counted among the direct children of the node.
        public enum Member: Sendable, Codable, Equatable, Hashable {
            case field(String)
            /// Also when the symbol stands in a field.
            case symbol(Symbol)

            public var name: String {
                switch self {
                case .field(let name): name
                case .symbol(let symbol): symbol.name
                }
            }
        }

        public let member: Member
        /// What an error calls the member: "entry needs id".
        public let label: String
        public let minimum: Int
        /// `nil` for no limit.
        public let maximum: Int?

        public init(_ member: Member, label: String? = nil, minimum: Int = 0, maximum: Int? = nil) {
            self.member = member
            self.label = label ?? member.name
            self.minimum = minimum
            self.maximum = maximum
        }
    }
}
