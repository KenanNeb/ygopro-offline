package local.ygopro;

import static org.junit.Assert.assertArrayEquals;
import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNull;
import static org.junit.Assert.assertTrue;

import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;

public class AppFilesTest {
    @Test
    public void typesTheBrowserNeeds() {
        assertEquals("application/wasm", WebFiles.mimeType("web/core/ocgcore.wasm"));
        assertEquals("text/javascript", WebFiles.mimeType("web/core/ocgcore.mjs"));
        assertEquals("text/javascript", WebFiles.mimeType("web/assets/index-1a2b.js"));
        assertEquals("text/html", WebFiles.mimeType("web/index.html"));
        assertEquals("application/json", WebFiles.mimeType("web/data/game.json"));
        assertEquals("image/png", WebFiles.mimeType("web/icons/icon-192.PNG"));
        assertTrue(WebFiles.isText("text/css"));
        assertFalse(WebFiles.isText("application/wasm"));
    }

    @Test
    public void servesOnlyFilesInsideTheWebFolder() {
        assertEquals("web/index.html", WebFiles.assetPath("/"));
        assertEquals("web/index.html", WebFiles.assetPath(""));
        assertEquals("web/index.html", WebFiles.assetPath("/index.html"));
        assertEquals("web/core/ocgcore.wasm", WebFiles.assetPath("/core/ocgcore.wasm"));
        assertNull(WebFiles.assetPath("/../AndroidManifest.xml"));
        assertNull(WebFiles.assetPath("/data/../../x"));
        assertNull(WebFiles.assetPath("/data/"));
        assertNull(WebFiles.assetPath("/data//game.json"));
        assertNull(WebFiles.assetPath("/a\\b"));
    }

    @Test
    public void matricesGoColumnByColumn() throws Exception {
        float[] m = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 2, 3, 1 };
        assertTrue(FrameMessage.isMatrix(m));
        assertFalse(FrameMessage.isMatrix(new float[] { 1, 2, 3 }));
        float[] bad = m.clone();
        bad[0] = Float.POSITIVE_INFINITY;
        assertFalse(FrameMessage.isMatrix(bad));
        JSONObject parsed = new JSONObject(FrameMessage.json(m, bad, null, m, "normal"));
        JSONArray c = parsed.getJSONArray("c");
        assertEquals(16, c.length());
        assertEquals(2.0, c.getDouble(13), 0);
        assertEquals("a number the page cannot read becomes 0", 0.0, parsed.getJSONArray("p").getDouble(0), 0);
        assertTrue(parsed.isNull("h"));
        assertEquals("normal", parsed.getString("t"));
        assertEquals("limited", FrameMessage.tracking(false, true));
        assertEquals("off", FrameMessage.tracking(false, false));
    }

    @Test
    public void quaternionOfARotation() {
        float[] identity = { 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1 };
        assertArrayEquals(new float[] { 0, 0, 0, 1 }, FrameMessage.quaternion(identity), 1e-6f);
        // 90 degrees about y: x axis goes to -z, z axis goes to +x.
        float[] y90 = { 0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 5, 6, 7, 1 };
        float h = (float) Math.sqrt(0.5);
        assertArrayEquals(new float[] { 0, h, 0, h }, FrameMessage.quaternion(y90), 1e-6f);
        // 180 degrees about x (trace below zero).
        float[] x180 = { 1, 0, 0, 0, 0, -1, 0, 0, 0, 0, -1, 0, 0, 0, 0, 1 };
        float[] q = FrameMessage.quaternion(x180);
        assertEquals(1f, Math.abs(q[0]), 1e-6f);
    }

    @Test
    public void placeMessagesBecomeMatrices() throws Exception {
        JSONArray a = new JSONArray("[1,0,0,0,0,1,0,0,0,0,1,0,0.5,0.7,-1,1]");
        float[] m = GameActivity.matrix(a);
        assertEquals(0.7f, m[13], 1e-6f);
        assertNull(GameActivity.matrix(new JSONArray("[1,2]")));
        assertFalse(FrameMessage.isMatrix(GameActivity.matrix(new JSONArray("[1,0,0,0,0,1,0,0,0,0,1,0,\"x\",0,0,1]"))));
    }
}
