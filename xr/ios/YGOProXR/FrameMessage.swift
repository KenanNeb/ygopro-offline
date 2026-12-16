import Foundation
import simd

/// The per-frame message to the page (see xr/src/native.js): matrices as 16 numbers, column by
/// column, which is how both simd and three.js store them.
enum FrameMessage {
    static func numbers(_ m: simd_float4x4) -> [Float] {
        let c = [m.columns.0, m.columns.1, m.columns.2, m.columns.3]
        return c.flatMap { [$0.x, $0.y, $0.z, $0.w] }
    }

    static func matrix(_ n: [Float]) -> simd_float4x4? {
        guard n.count == 16, n.allSatisfy({ $0.isFinite }) else { return nil }
        return simd_float4x4(columns: (
            SIMD4(n[0], n[1], n[2], n[3]),
            SIMD4(n[4], n[5], n[6], n[7]),
            SIMD4(n[8], n[9], n[10], n[11]),
            SIMD4(n[12], n[13], n[14], n[15])
        ))
    }

    static func json(_ m: simd_float4x4?) -> String {
        guard let m else { return "null" }
        return "[" + numbers(m).map { $0.isFinite ? String($0) : "0" }.joined(separator: ",") + "]"
    }

    static func json(camera: simd_float4x4, projection: simd_float4x4, hit: simd_float4x4?, anchor: simd_float4x4?, tracking: String) -> String {
        "{\"c\":\(json(camera)),\"p\":\(json(projection)),\"h\":\(json(hit)),\"a\":\(json(anchor)),\"t\":\"\(tracking)\"}"
    }
}
