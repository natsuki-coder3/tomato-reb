import Foundation
import XCTest
@testable import TomatoAPI

final class FireDecodingDiagnosticTests: XCTestCase {
    private struct Envelope: Decodable { let data: Series }
    private struct Series: Decodable { let episodes: [Episode] }
    private struct Episode: Decodable { let id: String; let number: Double }

    func testMissingEpisodeFieldReportsSafePath() {
        let json = #"{"data":{"episodes":[{"id":"private-id"}]}}"#
        do {
            _ = try JSONDecoder().decode(Envelope.self, from: Data(json.utf8))
            XCTFail("Expected missing number")
        } catch {
            XCTAssertEqual(FireDecodingDiagnostic.summary(for: error),
                           "DecodingError (keyNotFound): data.episodes.[*].number")
        }
    }

    func testUnknownKeysAndDebugDescriptionAreNeverExposed() {
        struct Key: CodingKey {
            let stringValue: String
            let intValue: Int? = nil
            init?(stringValue: String) { self.stringValue = stringValue }
            init?(intValue: Int) { return nil }
        }
        let key = Key(stringValue: "secret-token")!
        let context = DecodingError.Context(codingPath: [key], debugDescription: "secret-url")
        let summary = FireDecodingDiagnostic.summary(for: DecodingError.dataCorrupted(context))
        XCTAssertEqual(summary, "DecodingError (dataCorrupted): [redacted]")
        XCTAssertFalse(summary?.contains("secret") ?? true)
    }

    func testNonDecodingErrorsRemainAvailableToCaller() {
        XCTAssertNil(FireDecodingDiagnostic.summary(for: URLError(.timedOut)))
    }
}
