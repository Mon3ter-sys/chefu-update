import XCTest
@testable import PlateCore

final class PlateValidatorTests: XCTestCase {

    let v = PlateValidator()

    func testValidPlates() {
        XCTAssertEqual(v.check("粤B12345"), .ok)
        XCTAssertEqual(v.check("京A88888"), .ok)
        XCTAssertEqual(v.check("沪AD12345"), .ok)   // 新能源 8 位
        XCTAssertTrue(v.isValid("川A1234X"))
    }

    func testBadProvince() {
        XCTAssertEqual(v.check("甲A12345"), .badProvince)
        XCTAssertEqual(v.check("AB12345"), .badProvince)
    }

    func testBadCharset() {
        XCTAssertEqual(v.check("粤BI2345"), .badCharset)   // 含 I
        XCTAssertEqual(v.check("粤BO2345"), .badCharset)   // 含 O
        XCTAssertEqual(v.check("粤B12-45"), .badCharset)
    }

    func testBadLength() {
        XCTAssertEqual(v.check("粤B123"), .badLength)
        XCTAssertEqual(v.check(""), .badLength)
    }

    func testConfidence() {
        XCTAssertEqual(v.confidence(yesVotes: 8, totalVotes: 10), 0.8, accuracy: 0.0001)
        XCTAssertEqual(v.confidence(yesVotes: 0, totalVotes: 0), 0.0, accuracy: 0.0001)
    }

    func testNormalize() {
        // O/I 被归一化为 0/1
        XCTAssertEqual(v.normalize("粤BOI234"), "粤B01234")
    }
}