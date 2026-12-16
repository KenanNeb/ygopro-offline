import simd
import WebKit
import XCTest
@testable import YGOProXR

final class WebFilesTests: XCTestCase {
    func testTypesTheBrowserNeeds() {
        XCTAssertEqual(WebFiles.mimeType(for: "core/ocgcore.wasm"), "application/wasm")
        XCTAssertTrue(WebFiles.mimeType(for: "core/ocgcore.mjs").hasPrefix("text/javascript"))
        XCTAssertTrue(WebFiles.mimeType(for: "index.html").hasPrefix("text/html"))
        XCTAssertEqual(WebFiles.mimeType(for: "data/game.json"), "application/json")
    }

    func testServesOnlyFilesInsideTheWebFolder() throws {
        let files = WebFiles.bundled
        XCTAssertNotNil(files.file(for: WebFiles.startURL), "the web build is in the app")
        XCTAssertNotNil(files.file(for: URL(string: "app://localhost/")!), "the root opens index.html")
        XCTAssertNotNil(files.file(for: URL(string: "app://localhost/data/game.json")!))
        XCTAssertNotNil(files.file(for: URL(string: "app://localhost/core/ocgcore.wasm")!), "the rules engine is in the app")
        XCTAssertNil(files.file(for: URL(string: "app://localhost/missing.js")!))
        XCTAssertNil(files.file(for: URL(string: "app://localhost/../Info.plist")!))
        XCTAssertNil(files.file(for: URL(string: "app://localhost/data")!), "folders are not files")
    }
}

final class FrameMessageTests: XCTestCase {
    func testMatricesGoColumnByColumn() {
        var m = matrix_identity_float4x4
        m.columns.3 = SIMD4(1, 2, 3, 1)
        XCTAssertEqual(FrameMessage.numbers(m), [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 2, 3, 1])
        XCTAssertEqual(FrameMessage.matrix(FrameMessage.numbers(m)), m)
        XCTAssertNil(FrameMessage.matrix([1, 2, 3]))
        XCTAssertNil(FrameMessage.matrix(Array(repeating: .nan, count: 16)))
    }

    func testTheMessageIsAScriptValue() throws {
        var bad = matrix_identity_float4x4
        bad.columns.0.x = .infinity
        let json = FrameMessage.json(camera: matrix_identity_float4x4, projection: bad, hit: nil, anchor: matrix_identity_float4x4, tracking: "normal")
        let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        XCTAssertEqual((parsed["c"] as? [Double])?.count, 16)
        XCTAssertEqual((parsed["p"] as? [Double])?.first, 0, "a number the page cannot read becomes 0")
        XCTAssertTrue(parsed["h"] is NSNull)
        XCTAssertEqual(parsed["t"] as? String, "normal")
    }
}

/// Opens the real duel page in WebKit, the browser engine of every iPhone, and waits until the
/// rules engine (WebAssembly) has dealt the cards.
final class GamePageTests: XCTestCase, WKScriptMessageHandler {
    private var ready: XCTestExpectation?
    private var result: [String: Any] = [:]
    private var errors: [String] = []

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        if type == "error" { errors.append(String(describing: body["message"] ?? "")) }
        if type == "ready" {
            result = body
            ready?.fulfill()
        }
    }

    func testTheDuelStartsInsideTheApp() throws {
        ready = expectation(description: "the page says it is ready")
        let web = GamePage.makeWebView(files: WebFiles.bundled, messages: self, arAvailable: false)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let screen = UIViewController()
        window.rootViewController = screen
        web.frame = window.bounds
        screen.view.addSubview(web)
        window.makeKeyAndVisible()
        web.load(URLRequest(url: WebFiles.startURL))
        wait(for: [ready!], timeout: 180)
        XCTAssertEqual(result["rules"] as? Bool, true, "rules engine running; page errors: \(errors), result: \(result)")
        XCTAssertGreaterThan(result["cards"] as? Int ?? 0, 0)
        XCTAssertGreaterThan(result["placed"] as? Int ?? 0, 0, "the decks are on the table")
        window.isHidden = true
    }
}
