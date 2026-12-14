import Foundation

/// A deliberately limited diagnostic for the public detail and playback schemas.
/// Never include decoder debug descriptions, response bodies, or arbitrary JSON keys.
enum FireDecodingDiagnostic {
    private static let allowedKeys: Set<String> = [
        "data", "episodes", "id", "season", "number", "title",
        "streams", "audio", "url", "is_offline"
    ]

    static func summary(for error: Error) -> String? {
        guard let error = error as? DecodingError else { return nil }
        let kind: String
        let path: [CodingKey]
        switch error {
        case let .keyNotFound(key, context):
            kind = "keyNotFound"
            path = context.codingPath + [key]
        case let .valueNotFound(_, context):
            kind = "valueNotFound"
            path = context.codingPath
        case let .typeMismatch(_, context):
            kind = "typeMismatch"
            path = context.codingPath
        case let .dataCorrupted(context):
            kind = "dataCorrupted"
            path = context.codingPath
        @unknown default:
            return "DecodingError (unknown)"
        }
        let components = path.prefix(32).map { key -> String in
            if key.intValue != nil { return "[*]" }
            return allowedKeys.contains(key.stringValue) ? key.stringValue : "[redacted]"
        }
        let location = components.isEmpty ? "<root>" : components.joined(separator: ".")
        return "DecodingError (\(kind)): \(location)"
    }
}
