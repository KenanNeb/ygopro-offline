import ARKit
import UIKit
import WebKit

/// The duel page on top and, in the AR app, ARKit's camera view behind it. The page asks for
/// the camera with "start"; from then on every ARKit frame sends the page where the phone is,
/// its lens, the level spot in the middle of the screen and where the table's anchor is
/// (FrameMessage). The game and VR apps are the same screen without the camera.
final class GameViewController: UIViewController, WKScriptMessageHandler, WKUIDelegate, ARSessionDelegate {
    private let app = PhoneApp.current
    private let sceneView = ARSCNView()
    private var webView: WKWebView!
    private let files = WebFiles.bundled
    private var tableAnchor: UUID?
    private var running = false

    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        switch app {
        case .game: return .allButUpsideDown
        case .vr: return .landscape
        case .ar: return .portrait
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        sceneView.frame = view.bounds
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.isHidden = true
        sceneView.automaticallyUpdatesLighting = false
        sceneView.session.delegate = self
        view.addSubview(sceneView)

        webView = GamePage.makeWebView(files: files, messages: self, app: app, arAvailable: app == .ar && ARWorldTrackingConfiguration.isSupported)
        webView.uiDelegate = self
        webView.frame = view.bounds
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(webView)
        webView.load(URLRequest(url: WebFiles.startURL))
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch type {
        case "start":
            startCamera()
        case "stop":
            stopCamera()
        case "place":
            let numbers = (body["m"] as? [NSNumber])?.map { $0.floatValue } ?? []
            if let m = FrameMessage.matrix(numbers) { placeTable(at: m) }
        default:
            break
        }
    }

    /// The VR app turns the view with the phone's motion sensor; the page asks for it from a tap.
    func webView(_ webView: WKWebView, requestDeviceOrientationAndMotionPermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(app == .vr ? .grant : .deny)
    }

    private func startCamera() {
        guard app == .ar, ARWorldTrackingConfiguration.isSupported else { return }
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        sceneView.isHidden = false
        sceneView.session.run(config, options: [.resetTracking, .removeExistingAnchors])
        tableAnchor = nil
        running = true
    }

    private func stopCamera() {
        running = false
        tableAnchor = nil
        sceneView.session.pause()
        sceneView.isHidden = true
    }

    private func placeTable(at transform: simd_float4x4) {
        let session = sceneView.session
        if let id = tableAnchor, let old = session.currentFrame?.anchors.first(where: { $0.identifier == id }) {
            session.remove(anchor: old)
        }
        let anchor = ARAnchor(name: "table", transform: transform)
        tableAnchor = anchor.identifier
        session.add(anchor: anchor)
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard running else { return }
        let size = webView.bounds.size
        guard size.width > 0, size.height > 0 else { return }
        let camera = frame.camera.viewMatrix(for: .portrait).inverse
        let projection = frame.camera.projectionMatrix(for: .portrait, viewportSize: size, zNear: 0.01, zFar: 50)
        var hit: simd_float4x4?
        let center = CGPoint(x: sceneView.bounds.midX, y: sceneView.bounds.midY)
        if let query = sceneView.raycastQuery(from: center, allowing: .estimatedPlane, alignment: .horizontal) {
            hit = session.raycast(query).first?.worldTransform
        }
        let anchor = tableAnchor.flatMap { id in frame.anchors.first(where: { $0.identifier == id })?.transform }
        let message = FrameMessage.json(camera: camera, projection: projection, hit: hit, anchor: anchor, tracking: Self.tracking(frame.camera.trackingState))
        webView.evaluateJavaScript("window.ygoNative && ygoNative.frame(\(message))", completionHandler: nil)
    }

    static func tracking(_ state: ARCamera.TrackingState) -> String {
        switch state {
        case .normal: return "normal"
        case .limited: return "limited"
        case .notAvailable: return "off"
        }
    }
}
