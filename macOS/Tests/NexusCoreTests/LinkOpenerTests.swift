@testable import NexusMasterSync
import XCTest

final class LinkOpenerTests: XCTestCase {
    func testAcceptsHttpAndHttps() {
        XCTAssertEqual(LinkOpener.validURL("https://exemplo.com/a?b=1")?.absoluteString, "https://exemplo.com/a?b=1")
        XCTAssertNotNil(LinkOpener.validURL("http://exemplo.com"))
        XCTAssertNotNil(LinkOpener.validURL("HTTPS://Exemplo.com"))
        XCTAssertNotNil(LinkOpener.validURL("  https://exemplo.com \n"))
    }

    func testRejectsOtherSchemesAndJunk() {
        let bad: [String?] = ["javascript:alert(1)", "file:///etc/passwd", "intent://x#Intent;end", "ftp://x.com",
                              "https://", "https:///caminho", "exemplo.com", "", nil]
        for text in bad {
            XCTAssertNil(LinkOpener.validURL(text), text ?? "nil")
        }
    }

    func testRejectsTooLong() {
        XCTAssertNil(LinkOpener.validURL("https://x.com/" + String(repeating: "a", count: 2040)))
        XCTAssertNotNil(LinkOpener.validURL("https://x.com/" + String(repeating: "a", count: 2000)))
    }

    func testAcceptsLinksBrowsersShareRaw() {
        XCTAssertNotNil(LinkOpener.validURL("https://loja.com/busca?filter[cor]=azul"))
        XCTAssertNotNil(LinkOpener.validURL("https://site.com/a|b"))
        XCTAssertNotNil(LinkOpener.validURL("https://my_srv.example.com/"))
        XCTAssertNotNil(LinkOpener.validURL("https://pt.wikipedia.org/wiki/Merc%C3%BArio_(planeta)"))
    }
}
