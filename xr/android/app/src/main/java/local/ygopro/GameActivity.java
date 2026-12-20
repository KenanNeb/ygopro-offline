package local.ygopro;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.ConsoleMessage;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.CountDownLatch;

/**
 * The app's one screen: the duel page (the same web build as the browser version) and, in the
 * AR app, the camera picture behind it. Which of the three apps this is comes from the build
 * (BuildConfig.APP) and the page asks for it with ygoAndroid.info().
 */
public class GameActivity extends Activity {
    private static final String TAG = "YGOPro";

    WebView web;
    private ArSupport ar;
    private volatile boolean arAvailable;
    private volatile boolean framePending;

    // For the app's tests: the page's "ready" message and any script errors.
    public final CountDownLatch ready = new CountDownLatch(1);
    public volatile String readyMessage;
    public final List<String> errors = Collections.synchronizedList(new ArrayList<>());

    @SuppressLint({"SetJavaScriptEnabled", "AddJavascriptInterface"})
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        FrameLayout root = new FrameLayout(this);
        root.setBackgroundColor(Color.BLACK);
        setContentView(root);

        ar = new ArSupport(this, root, this::sendFrame);
        arAvailable = ArSupport.check(this);

        web = new WebView(this);
        web.setBackgroundColor(Color.TRANSPARENT);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setSupportZoom(false);
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
                return WebFiles.serve(getAssets(), request.getUrl());
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
                // The page only moves within the app's own files (a new duel reloads it).
                Uri url = request.getUrl();
                return !WebFiles.HOST.equals(url.getHost());
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onConsoleMessage(ConsoleMessage m) {
                Log.i(TAG, m.message() + " (" + m.sourceId() + ":" + m.lineNumber() + ")");
                return true;
            }
        });
        web.addJavascriptInterface(new Bridge(), "ygoAndroid");
        root.addView(web, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        web.loadUrl(WebFiles.START);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        if (hasFocus) hideSystemBars();
    }

    @SuppressWarnings("deprecation")
    private void hideSystemBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            WindowInsetsController c = getWindow().getInsetsController();
            if (c != null) {
                c.hide(WindowInsets.Type.systemBars());
                c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    // Back first leaves VR or the camera on the page; when there is nothing to leave, it closes.
    @SuppressWarnings("deprecation")
    @Override
    public void onBackPressed() {
        web.evaluateJavascript("window.ygoNative ? ygoNative.back() : false", result -> {
            if (!"true".equals(result)) finish();
        });
    }

    @Override
    protected void onResume() {
        super.onResume();
        web.onResume();
        ar.resume();
    }

    @Override
    protected void onPause() {
        ar.pause();
        web.onPause();
        super.onPause();
    }

    @Override
    protected void onDestroy() {
        ar.destroy();
        web.destroy();
        super.onDestroy();
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(code, permissions, results);
        ar.onPermissionResult(code, results);
    }

    /** One camera frame for the page; skipped while the page has not taken the last one. */
    void sendFrame(String json) {
        if (framePending) return;
        framePending = true;
        runOnUiThread(() -> {
            if (web == null) return;
            web.evaluateJavascript("window.ygoNative && ygoNative.frame(" + json + ")", v -> framePending = false);
        });
    }

    void handle(String text) {
        JSONObject m;
        try {
            m = new JSONObject(text);
        } catch (JSONException e) {
            return;
        }
        switch (m.optString("type")) {
            case "start":
                ar.start();
                break;
            case "stop":
                ar.stop();
                break;
            case "place":
                float[] matrix = matrix(m.optJSONArray("m"));
                if (FrameMessage.isMatrix(matrix)) ar.place(matrix);
                break;
            case "ready":
                readyMessage = text;
                ready.countDown();
                break;
            case "error":
                errors.add(m.optString("message"));
                Log.w(TAG, "page error: " + m.optString("message"));
                break;
            default:
                break;
        }
    }

    static float[] matrix(JSONArray a) {
        if (a == null || a.length() != 16) return null;
        float[] m = new float[16];
        for (int i = 0; i < 16; i++) m[i] = (float) a.optDouble(i, Double.NaN);
        return m;
    }

    /** What the page sees as window.ygoAndroid. Calls arrive on a background thread. */
    final class Bridge {
        @JavascriptInterface
        public String info() {
            return "{\"app\":\"" + BuildConfig.APP + "\",\"ar\":" + arAvailable + "}";
        }

        @JavascriptInterface
        public void postMessage(String json) {
            runOnUiThread(() -> handle(json));
        }
    }
}
