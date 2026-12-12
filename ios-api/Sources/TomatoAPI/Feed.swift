import Foundation

/// Errors describing only the envelope shape needed to identify a feed array.
public enum FeedParseError: Error, Equatable {
    case envelopeNotObject
    case dataNotArray
}

/// A conservative representation of a feed response. Field names and values
/// are retained as received; section schemas and types are not yet verified.
public struct FeedResponse: Equatable {
    public let fields: [String: JSONValue]
    public let sections: [JSONValue]

    public init(json: JSONValue) throws {
        guard case let .object(fields) = json else {
            throw FeedParseError.envelopeNotObject
        }
        guard case let .array(sections)? = fields["data"] else {
            throw FeedParseError.dataNotArray
        }
        self.fields = fields
        self.sections = sections
    }
}
