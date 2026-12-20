package local.ygopro;

import android.app.Activity;
import android.content.Context;
import android.widget.FrameLayout;

/** The game and VR apps have no camera: every call does nothing (the AR app's is in src/ar). */
final class ArSupport {
    interface Frames {
        void send(String json);
    }

    ArSupport(Activity activity, FrameLayout root, Frames frames) {}

    static boolean available(Context context) {
        return false;
    }

    void start() {}

    void stop() {}

    void place(float[] matrix) {}

    void resume() {}

    void pause() {}

    void destroy() {}

    void onPermissionResult(int code, int[] results) {}
}
