import CryptoKit
import XCTest

@testable import OperatorSeal

final class OperatorSealTests: XCTestCase {
    func testExampleRecordVerifiesPass() {
        let result = SealedRecord.verify(json: SealedRecord.exampleJSON)

        XCTAssertEqual(result.verdict, .pass)
        XCTAssertEqual(result.notePreview, "Delivered 40 ft of 2-in pipe - Job 114")
        XCTAssertEqual(result.fingerprint, "9b2cab8d")
        XCTAssertFalse(result.hasPhoto)
    }

    func testTamperedPayloadVerifiesFail() {
        let tamperedJSON = SealedRecord.exampleJSON.replacingOccurrences(
            of: "\"payload\":\"R",
            with: "\"payload\":\"S"
        )

        XCTAssertNotEqual(tamperedJSON, SealedRecord.exampleJSON)

        let result = SealedRecord.verify(json: tamperedJSON)
        XCTAssertEqual(result.verdict, .fail)
    }

    func testTamperedSignatureVerifiesFail() {
        let tamperedJSON = SealedRecord.exampleJSON.replacingOccurrences(
            of: "\"signature\":\"a",
            with: "\"signature\":\"b"
        )

        XCTAssertNotEqual(tamperedJSON, SealedRecord.exampleJSON)

        let result = SealedRecord.verify(json: tamperedJSON)
        XCTAssertEqual(result.verdict, .fail)
    }

    func testSealThenVerifyRoundtripVerifiesPass() throws {
        let privateKey = Curve25519.Signing.PrivateKey()
        let record = try SealedRecord(
            payloadText: "Sealed in a unit test - Job 115",
            photoData: nil,
            privateKey: privateKey
        )

        let result = SealedRecord.verify(json: record.canonicalJSON)

        XCTAssertEqual(result.verdict, .pass)
        XCTAssertEqual(result.notePreview, "Sealed in a unit test - Job 115")
        XCTAssertEqual(result.fingerprint, String(record.publicKey.prefix(8)))
        XCTAssertFalse(result.hasPhoto)
    }

    func testSealWithPhotoThenVerifyRoundtripVerifiesPass() throws {
        let privateKey = Curve25519.Signing.PrivateKey()
        let record = try SealedRecord(
            payloadText: "Photo sealed in a unit test",
            photoData: Data([0x00, 0x01, 0x02, 0x03]),
            privateKey: privateKey
        )

        let result = SealedRecord.verify(json: record.canonicalJSON)

        XCTAssertEqual(result.verdict, .pass)
        XCTAssertEqual(result.notePreview, "Photo sealed in a unit test")
        XCTAssertTrue(result.hasPhoto)
        XCTAssertNotNil(record.photoHash)
    }

    func testMalformedRecordIsIndeterminate() {
        let result = SealedRecord.verify(json: "{\"version\":\"1\"}")

        XCTAssertEqual(result.verdict, .indeterminate)
    }
}
