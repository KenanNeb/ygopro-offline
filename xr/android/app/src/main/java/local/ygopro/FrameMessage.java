package local.ygopro;

/**
 * The per-frame message to the page (see xr/src/native.js): matrices as 16 numbers, column by
 * column, which is how both ARCore (Pose.toMatrix, Camera.getProjectionMatrix) and three.js
 * store them.
 */
final class FrameMessage {
    private FrameMessage() {}

    static boolean isMatrix(float[] m) {
        if (m == null || m.length != 16) return false;
        for (float v : m) if (!Float.isFinite(v)) return false;
        return true;
    }

    static String json(float[] m) {
        if (m == null || m.length != 16) return "null";
        StringBuilder b = new StringBuilder("[");
        for (int i = 0; i < 16; i++) {
            if (i > 0) b.append(',');
            b.append(Float.isFinite(m[i]) ? Float.toString(m[i]) : "0");
        }
        return b.append(']').toString();
    }

    static String json(float[] camera, float[] projection, float[] hit, float[] anchor, String tracking) {
        return "{\"c\":" + json(camera) + ",\"p\":" + json(projection) + ",\"h\":" + json(hit)
            + ",\"a\":" + json(anchor) + ",\"t\":\"" + tracking + "\"}";
    }

    /** The rotation of a 4x4 (column by column) as a quaternion x, y, z, w. */
    static float[] quaternion(float[] m) {
        // Rows and columns of the rotation part: r(row, col) = m[col * 4 + row].
        float r00 = m[0], r10 = m[1], r20 = m[2];
        float r01 = m[4], r11 = m[5], r21 = m[6];
        float r02 = m[8], r12 = m[9], r22 = m[10];
        float trace = r00 + r11 + r22;
        float x, y, z, w;
        if (trace > 0) {
            float s = (float) Math.sqrt(trace + 1.0) * 2;
            w = 0.25f * s;
            x = (r21 - r12) / s;
            y = (r02 - r20) / s;
            z = (r10 - r01) / s;
        } else if (r00 > r11 && r00 > r22) {
            float s = (float) Math.sqrt(1.0 + r00 - r11 - r22) * 2;
            w = (r21 - r12) / s;
            x = 0.25f * s;
            y = (r01 + r10) / s;
            z = (r02 + r20) / s;
        } else if (r11 > r22) {
            float s = (float) Math.sqrt(1.0 + r11 - r00 - r22) * 2;
            w = (r02 - r20) / s;
            x = (r01 + r10) / s;
            y = 0.25f * s;
            z = (r12 + r21) / s;
        } else {
            float s = (float) Math.sqrt(1.0 + r22 - r00 - r11) * 2;
            w = (r10 - r01) / s;
            x = (r02 + r20) / s;
            y = (r12 + r21) / s;
            z = 0.25f * s;
        }
        float n = (float) Math.sqrt(x * x + y * y + z * z + w * w);
        return new float[] { x / n, y / n, z / n, w / n };
    }

    static String tracking(boolean tracking, boolean paused) {
        return tracking ? "normal" : paused ? "limited" : "off";
    }
}
