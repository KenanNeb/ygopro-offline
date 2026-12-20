import Foundation
import WebKit

/// Serves the game's web files from the app bundle at app://localhost/..., so ES modules,
/// fetch() and WebAssembly work as they do from a web server (file:// URLs block them).
final class WebFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "app"
    static let startURL = URL(string: "app://localhost/index.html")!

    let root: URL

    init(root: URL) {
        self.root = root.standardizedFileURL
    }

    /// The bundle's copy of the web build (xr/dist, copied to xr/ios/web before building).
    static var bundled: WebFiles {
        WebFiles(root: Bundle.main.resourceURL!.appendingPathComponent("web", isDirectory: true))
    }

    static func mimeType(for path: String) -> String {
        switch (path as NSString).pathExtension.lowercased() {
        case "html": return "text/html; charset=utf-8"
        case "js", "mjs": return "text/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json", "webmanifest": return "application/json"
        case "wasm": return "application/wasm"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "svg": return "image/svg+xml"
        case "conf", "txt": return "text/plain; charset=utf-8"
        default: return "application/octet-stream"
        }
    }

    /// The file a request asks for, or nil when it is missing or outside the web folder.
    func file(for url: URL) -> URL? {
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        let file = root.appendingPathComponent(String(path.drop(while: { $0 == "/" }))).standardizedFileURL
        guard file.path.hasPrefix(root.path + "/") else { return nil }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: file.path, isDirectory: &isDirectory), !isDirectory.boolValue else { return nil }
        return file
    }

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        guard let file = file(for: url), let data = try? Data(contentsOf: file, options: .mappedIfSafe) else {
            let response = HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/plain"])!
            task.didReceive(response)
            task.didReceive(Data())
            task.didFinish()
            return
        }
        let headers = [
            "Content-Type": Self.mimeType(for: file.path),
            "Content-Length": String(data.count),
            "Access-Control-Allow-Origin": "*",
            "Cache-Control": "no-cache",
        ]
        task.didReceive(HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// Which of the three apps this build is: YGOApp in its Info.plist (see project.yml).
enum PhoneApp: String {
    case game, vr, ar

    static var current: PhoneApp {
        PhoneApp(rawValue: Bundle.main.object(forInfoDictionaryKey: "YGOApp") as? String ?? "") ?? .ar
    }
}

/// Builds the web view the duel page runs in: see-through, with the app's message channel and
/// a note telling the page which app it is in and whether this phone can do AR.
enum GamePage {
    static let channel = "ygoNative"

    static func info(app: PhoneApp, arAvailable: Bool) -> String {
        "window.ygoNativeInfo = { app: \"\(app.rawValue)\", ar: \(arAvailable ? "true" : "false") };"
    }

    static func makeWebView(files: WebFiles, messages: WKScriptMessageHandler, app: PhoneApp = .current, arAvailable: Bool) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(files, forURLScheme: WebFiles.scheme)
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let content = WKUserContentController()
        content.add(WeakMessages(messages), name: channel)
        let script = GamePage.info(app: app, arAvailable: arAvailable)
        content.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController = content
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.bounces = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) { view.isInspectable = true }
        return view
    }
}

/// WKUserContentController keeps its handlers alive; this keeps the screen from living forever.
final class WeakMessages: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?

    init(_ target: WKScriptMessageHandler) {
        self.target = target
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
