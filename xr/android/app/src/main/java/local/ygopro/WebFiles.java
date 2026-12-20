package local.ygopro;

import android.content.res.AssetManager;
import android.net.Uri;
import android.webkit.WebResourceResponse;

import java.io.IOException;
import java.io.InputStream;
import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/**
 * Serves the game's web files from the app's assets (assets/web/...) at
 * https://appassets.androidplatform.net/..., so ES modules, fetch() and WebAssembly work as they
 * do from a web server (file:// pages block them). That host is reserved for apps' own files and
 * never goes to the internet.
 */
final class WebFiles {
    static final String HOST = "appassets.androidplatform.net";
    static final String START = "https://" + HOST + "/index.html";
    static final String FOLDER = "web";

    private WebFiles() {}

    static String mimeType(String path) {
        int dot = path.lastIndexOf('.');
        String ext = dot < 0 ? "" : path.substring(dot + 1).toLowerCase(Locale.ROOT);
        switch (ext) {
            case "html": return "text/html";
            case "js": case "mjs": return "text/javascript";
            case "css": return "text/css";
            case "json": case "webmanifest": return "application/json";
            case "wasm": return "application/wasm";
            case "png": return "image/png";
            case "jpg": case "jpeg": return "image/jpeg";
            case "svg": return "image/svg+xml";
            case "conf": case "txt": return "text/plain";
            default: return "application/octet-stream";
        }
    }

    static boolean isText(String mime) {
        return mime.startsWith("text/") || mime.equals("application/json") || mime.equals("image/svg+xml");
    }

    /** The asset a page path asks for ("web/..."), or null when it would leave the web folder. */
    static String assetPath(String urlPath) {
        String path = urlPath == null ? "" : urlPath;
        while (path.startsWith("/")) path = path.substring(1);
        if (path.isEmpty()) path = "index.html";
        if (path.endsWith("/")) return null;
        for (String part : path.split("/")) {
            if (part.isEmpty() || part.equals(".") || part.equals("..") || part.contains("\\")) return null;
        }
        return FOLDER + "/" + path;
    }

    /** The answer for a request to the app's own host, or null for any other address. */
    static WebResourceResponse serve(AssetManager assets, Uri url) {
        if (url == null || !"https".equals(url.getScheme()) || !HOST.equals(url.getHost())) return null;
        Map<String, String> headers = new HashMap<>();
        headers.put("Access-Control-Allow-Origin", "*");
        headers.put("Cache-Control", "no-cache");
        String asset = assetPath(url.getPath());
        InputStream in = null;
        if (asset != null) {
            try {
                in = assets.open(asset, AssetManager.ACCESS_STREAMING);
            } catch (IOException missing) {
                in = null;
            }
        }
        if (in == null) {
            return new WebResourceResponse("text/plain", "utf-8", 404, "Not Found", headers, new java.io.ByteArrayInputStream(new byte[0]));
        }
        String mime = mimeType(asset);
        return new WebResourceResponse(mime, isText(mime) ? "utf-8" : null, 200, "OK", headers, in);
    }
}
