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

final class PhoneAppTests: XCTestCase {
    func testThePageHearsWhichAppItIsIn() {
        XCTAssertEqual(GamePage.info(app: .game, arAvailable: false), "window.ygoNativeInfo = { app: \"game\", ar: false };")
        XCTAssertEqual(GamePage.info(app: .ar, arAvailable: true), "window.ygoNativeInfo = { app: \"ar\", ar: true };")
        XCTAssertEqual(PhoneApp.current, .ar, "the tests run inside the AR app")
    }
}

/// Opens the real duel page in WebKit, the browser engine of every iPhone, and waits until the
/// rules engine (WebAssembly) has dealt the cards: once as each of the three apps.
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

    private func evaluate(_ web: WKWebView, _ script: String) -> Any? {
        let done = expectation(description: script)
        var value: Any?
        web.evaluateJavaScript(script) { v, _ in
            value = v
            done.fulfill()
        }
        wait(for: [done], timeout: 20)
        return value
    }

    // Asks the page until the answer is true, for up to `seconds`. While the page is still loading
    // (the card list, the rules engine) it may not answer a question at once; that is no failure.
    private func waitFor(_ web: WKWebView, _ condition: String, seconds: Double) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            let done = XCTestExpectation(description: condition)
            var value: Any?
            web.evaluateJavaScript(condition) { v, _ in
                value = v
                done.fulfill()
            }
            _ = XCTWaiter().wait(for: [done], timeout: max(1, min(20, end.timeIntervalSinceNow)))
            if value as? Bool == true { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        return false
    }

    private func press(_ web: WKWebView, _ action: String) {
        let found = evaluate(web, "(() => { const b = document.querySelector('#menu [data-action=\"\(action)\"]'); if (b) b.click(); return !!b; })()") as? Bool
        XCTAssertEqual(found, true, "a button \(action)")
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
    }

    private func openDuel(as app: PhoneApp) throws {
        ready = expectation(description: "the page says it is ready (\(app))")
        result = [:]
        errors = []
        let web = GamePage.makeWebView(files: WebFiles.bundled, messages: self, app: app, arAvailable: false)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let screen = UIViewController()
        window.rootViewController = screen
        web.frame = window.bounds
        screen.view.addSubview(web)
        window.makeKeyAndVisible()
        web.load(URLRequest(url: WebFiles.startURL))
        // The app opens on the menu; story mode, the deck editor and the character editor draw,
        // and a duel against the computer starts from it.
        XCTAssertTrue(waitFor(web, "document.body.dataset.menu === 'ready'", seconds: 180), "\(app): the menu opens; page errors: \(errors)")
        // Vs, story, deck editor and character; the VR app also has the arenas,
        // and the VR and AR apps the choice between 3D monsters and cards only.
        XCTAssertEqual(evaluate(web, "document.querySelectorAll('#menu .menu-main button').length") as? Int, app == .vr ? 6 : app == .ar ? 5 : 4, "\(app): the menu's buttons")
        press(web, "story")
        XCTAssertEqual(evaluate(web, "document.querySelectorAll('#menu .chapters button').length") as? Int, 6, "\(app): six chapters")
        press(web, "back")
        press(web, "editor")
        XCTAssertTrue(waitFor(web, "document.querySelectorAll('#menu .card-row').length > 0", seconds: 30), "\(app): the deck editor lists cards")
        press(web, "back")
        press(web, "character")
        XCTAssertEqual(evaluate(web, "document.querySelector('#menu .avatar-preview') !== null") as? Bool, true, "\(app): the character editor")
        press(web, "back")
        if app == .vr {
            // The arenas: every picture is in the app, and the one picked is kept.
            press(web, "arena")
            XCTAssertTrue(waitFor(web, "(i => i.length === 5 && i.every(x => x.complete && x.naturalWidth > 0))([...document.querySelectorAll('#menu .arenas img')])", seconds: 30), "\(app): the arenas' pictures")
            press(web, "arena-volcano")
            XCTAssertEqual(evaluate(web, "localStorage.getItem('ygo-arena')") as? String, "volcano")
            press(web, "back")
        }
        if app != .game {
            press(web, "monsters")
            XCTAssertTrue(waitFor(web, "(i => i.length === 2 && i.every(x => x.complete && x.naturalWidth > 0))([...document.querySelectorAll('#menu .arenas img')])", seconds: 30), "\(app): the monster choice's pictures")
            press(web, "monsters-cards")
            XCTAssertEqual(evaluate(web, "localStorage.getItem('ygo-monsters')") as? String, "cards")
            press(web, "monsters-3d")
            XCTAssertEqual(evaluate(web, "localStorage.getItem('ygo-monsters')") as? String, "3d")
            press(web, "back")
        }
        XCTAssertEqual(evaluate(web, "(() => { localStorage.setItem('ygo-test', '1'); return localStorage.getItem('ygo-test'); })()") as? String, "1", "\(app): the page keeps its saves")
        press(web, "vs")
        press(web, "start")
        wait(for: [ready!], timeout: 180)
        XCTAssertEqual(result["rules"] as? Bool, true, "\(app): rules engine running; page errors: \(errors), result: \(result)")
        XCTAssertGreaterThan(result["cards"] as? Int ?? 0, 0)
        XCTAssertGreaterThan(result["placed"] as? Int ?? 0, 0, "the decks are on the table")
        XCTAssertEqual(evaluate(web, "document.getElementById('enter-vr').hidden") as? Bool, app != .vr, "\(app): VR button only in the VR app")
        XCTAssertEqual(evaluate(web, "document.getElementById('enter-ar').hidden") as? Bool, true, "\(app): no camera without AR")
        XCTAssertTrue(errors.isEmpty, "\(app): page errors \(errors)")
        window.isHidden = true
    }

    func testTheDuelStartsInTheGameApp() throws { try openDuel(as: .game) }
    func testTheDuelStartsInTheVRApp() throws { try openDuel(as: .vr) }
    func testTheDuelStartsInTheARApp() throws { try openDuel(as: .ar) }
}
