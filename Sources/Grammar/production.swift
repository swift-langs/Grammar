public extension Grammar {
    enum Visibility: String, Sendable, Codable, Equatable {
        case named
        case hidden
        case inline
    }

    struct Production: Sendable, Codable, Equatable {
        public let name: String
        public let expression: Expression
        public let visibility: Visibility
        public let role: String?
        public let counts: [Count]

        public init(
            name: String,
            expression: Expression,
            visibility: Visibility = .named,
            role: String? = nil,
            counts: [Count] = []
        ) {
            self.name = name
            self.expression = expression
            self.visibility = visibility
            self.role = role
            self.counts = counts
        }

        public init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            try self.init(
                name: values.decode(String.self, forKey: .name),
                expression: values.decode(Expression.self, forKey: .expression),
                visibility: values.decode(Visibility.self, forKey: .visibility),
                role: values.decodeIfPresent(String.self, forKey: .role),
                counts: values.decodeIfPresent([Count].self, forKey: .counts) ?? []
            )
        }
    }
}
