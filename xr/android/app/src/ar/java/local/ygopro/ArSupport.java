package local.ygopro;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.pm.PackageManager;
import android.opengl.GLES11Ext;
import android.opengl.GLES20;
import android.opengl.GLSurfaceView;
import android.util.Log;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.Toast;

import com.google.ar.core.Anchor;
import com.google.ar.core.ArCoreApk;
import com.google.ar.core.Camera;
import com.google.ar.core.Config;
import com.google.ar.core.Coordinates2d;
import com.google.ar.core.Frame;
import com.google.ar.core.HitResult;
import com.google.ar.core.Plane;
import com.google.ar.core.Pose;
import com.google.ar.core.Session;
import com.google.ar.core.Trackable;
import com.google.ar.core.TrackingState;

import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;

import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

/**
 * The AR app's camera: ARCore finds level surfaces, the camera picture is drawn behind the
 * see-through page, and every frame the page hears where the phone is, its lens, the level
 * spot in the middle of the screen and where the table's anchor is (FrameMessage, native.js).
 * Works like the iPhone app's ARKit view (xr/ios/YGOProXR/GameViewController.swift).
 */
final class ArSupport implements GLSurfaceView.Renderer {
    interface Frames {
        void send(String json);
    }

    private static final String TAG = "YGOPro AR";
    private static final int CAMERA_REQUEST = 7;

    private final Activity activity;
    private final Frames frames;
    private final GLSurfaceView view;
    private final Background background = new Background();

    private Session session;
    private boolean wanted;          // the page asked for the camera
    private boolean installAsked;    // "Google Play Services for AR" was offered once
    private volatile boolean running;
    private volatile float[] toPlace;
    private Anchor anchor;
    private int width, height;
    private volatile boolean geometryChanged = true;

    ArSupport(Activity activity, FrameLayout root, Frames frames) {
        this.activity = activity;
        this.frames = frames;
        view = new GLSurfaceView(activity);
        view.setPreserveEGLContextOnPause(true);
        view.setEGLContextClientVersion(2);
        view.setEGLConfigChooser(8, 8, 8, 8, 16, 0);
        view.setRenderer(this);
        view.setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);
        view.setVisibility(View.GONE);
        root.addView(view, 0, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
    }

    /** Whether this phone can run ARCore (or can get it from Google Play). Main thread only. */
    static boolean check(Context context) {
        try {
            ArCoreApk.Availability a = ArCoreApk.getInstance().checkAvailability(context);
            return a.isSupported() || a == ArCoreApk.Availability.UNKNOWN_CHECKING || a == ArCoreApk.Availability.UNKNOWN_TIMED_OUT;
        } catch (Throwable e) {
            Log.w(TAG, "ARCore check", e);
            return false;
        }
    }

    void start() {
        wanted = true;
        if (activity.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            activity.requestPermissions(new String[] { Manifest.permission.CAMERA }, CAMERA_REQUEST);
            return;
        }
        open();
    }

    void onPermissionResult(int code, int[] results) {
        if (code != CAMERA_REQUEST || !wanted) return;
        if (results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED) open();
        else fail(null);
    }

    private void open() {
        try {
            if (session == null) {
                ArCoreApk.InstallStatus status = ArCoreApk.getInstance().requestInstall(activity, !installAsked);
                if (status == ArCoreApk.InstallStatus.INSTALL_REQUESTED) {
                    installAsked = true;
                    return; // the app comes back to resume() after the install
                }
                session = new Session(activity);
                Config config = new Config(session);
                config.setPlaneFindingMode(Config.PlaneFindingMode.HORIZONTAL);
                config.setUpdateMode(Config.UpdateMode.LATEST_CAMERA_IMAGE);
                config.setFocusMode(Config.FocusMode.AUTO);
                session.configure(config);
            }
            session.resume();
        } catch (Exception e) {
            fail(e);
            return;
        }
        geometryChanged = true;
        running = true;
        view.setVisibility(View.VISIBLE);
        view.onResume();
    }

    private void fail(Exception e) {
        if (e != null) Log.w(TAG, "AR did not start", e);
        wanted = false;
        Toast.makeText(activity, R.string.ar_failed, Toast.LENGTH_LONG).show();
    }

    void stop() {
        wanted = false;
        running = false;
        toPlace = null;
        if (session != null) session.pause();
        view.onPause();
        view.setVisibility(View.GONE);
        view.queueEvent(this::dropAnchor);
    }

    void place(float[] matrix) {
        toPlace = matrix.clone();
    }

    void resume() {
        if (wanted && activity.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) open();
    }

    void pause() {
        running = false;
        if (session != null) {
            view.onPause();
            session.pause();
        }
    }

    void destroy() {
        running = false;
        if (session != null) {
            session.close();
            session = null;
        }
    }

    private void dropAnchor() {
        if (anchor != null) {
            anchor.detach();
            anchor = null;
        }
    }

    // ---------- drawing (GL thread) ----------

    @Override
    public void onSurfaceCreated(GL10 gl, EGLConfig config) {
        GLES20.glClearColor(0, 0, 0, 1);
        background.create();
        geometryChanged = true;
    }

    @Override
    public void onSurfaceChanged(GL10 gl, int w, int h) {
        GLES20.glViewport(0, 0, w, h);
        width = w;
        height = h;
        geometryChanged = true;
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onDrawFrame(GL10 gl) {
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT | GLES20.GL_DEPTH_BUFFER_BIT);
        Session s = session;
        if (s == null || !running || width == 0) return;
        try {
            if (geometryChanged) {
                s.setDisplayGeometry(activity.getWindowManager().getDefaultDisplay().getRotation(), width, height);
                geometryChanged = false;
            }
            s.setCameraTextureName(background.texture);
            Frame frame = s.update();
            background.draw(frame);
            Camera camera = frame.getCamera();

            float[] m = toPlace;
            if (m != null) {
                toPlace = null;
                dropAnchor();
                anchor = s.createAnchor(new Pose(new float[] { m[12], m[13], m[14] }, FrameMessage.quaternion(m)));
            }

            boolean tracking = camera.getTrackingState() == TrackingState.TRACKING;
            float[] cam = new float[16];
            camera.getDisplayOrientedPose().toMatrix(cam, 0);
            float[] projection = new float[16];
            camera.getProjectionMatrix(projection, 0, 0.01f, 50f);
            float[] hit = tracking ? levelSpot(frame) : null;
            float[] anchored = null;
            if (anchor != null && anchor.getTrackingState() == TrackingState.TRACKING) {
                anchored = new float[16];
                anchor.getPose().toMatrix(anchored, 0);
            }
            String state = FrameMessage.tracking(tracking, camera.getTrackingState() == TrackingState.PAUSED);
            frames.send(FrameMessage.json(cam, projection, hit, anchored, state));
        } catch (Exception e) {
            Log.w(TAG, "frame", e);
        }
    }

    /** Where the middle of the screen meets a level, upward-facing surface ARCore has found. */
    private float[] levelSpot(Frame frame) {
        for (HitResult h : frame.hitTest(width / 2f, height / 2f)) {
            Trackable t = h.getTrackable();
            if (t instanceof Plane) {
                Plane p = (Plane) t;
                if (p.getType() == Plane.Type.HORIZONTAL_UPWARD_FACING && p.isPoseInPolygon(h.getHitPose())) {
                    float[] m = new float[16];
                    h.getHitPose().toMatrix(m, 0);
                    return m;
                }
            }
        }
        return null;
    }

    /** Draws ARCore's camera picture over the whole screen. */
    private static final class Background {
        private static final String VERTEX =
            "attribute vec4 a_Position;\n"
            + "attribute vec2 a_TexCoord;\n"
            + "varying vec2 v_TexCoord;\n"
            + "void main() { gl_Position = a_Position; v_TexCoord = a_TexCoord; }\n";
        private static final String FRAGMENT =
            "#extension GL_OES_EGL_image_external : require\n"
            + "precision mediump float;\n"
            + "varying vec2 v_TexCoord;\n"
            + "uniform samplerExternalOES sTexture;\n"
            + "void main() { gl_FragColor = texture2D(sTexture, v_TexCoord); }\n";
        private static final float[] QUAD = { -1f, -1f, +1f, -1f, -1f, +1f, +1f, +1f };

        int texture = -1;
        private int program, position, texCoord;
        private final FloatBuffer quad = buffer(QUAD.length);
        private final FloatBuffer uv = buffer(QUAD.length);

        private static FloatBuffer buffer(int n) {
            return ByteBuffer.allocateDirect(n * 4).order(ByteOrder.nativeOrder()).asFloatBuffer();
        }

        void create() {
            int[] t = new int[1];
            GLES20.glGenTextures(1, t, 0);
            texture = t[0];
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture);
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE);
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR);
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR);
            quad.clear();
            quad.put(QUAD).position(0);
            program = GLES20.glCreateProgram();
            GLES20.glAttachShader(program, shader(GLES20.GL_VERTEX_SHADER, VERTEX));
            GLES20.glAttachShader(program, shader(GLES20.GL_FRAGMENT_SHADER, FRAGMENT));
            GLES20.glLinkProgram(program);
            position = GLES20.glGetAttribLocation(program, "a_Position");
            texCoord = GLES20.glGetAttribLocation(program, "a_TexCoord");
        }

        private static int shader(int type, String code) {
            int s = GLES20.glCreateShader(type);
            GLES20.glShaderSource(s, code);
            GLES20.glCompileShader(s);
            int[] ok = new int[1];
            GLES20.glGetShaderiv(s, GLES20.GL_COMPILE_STATUS, ok, 0);
            if (ok[0] == 0) Log.w(TAG, "shader: " + GLES20.glGetShaderInfoLog(s));
            return s;
        }

        void draw(Frame frame) {
            if (frame.hasDisplayGeometryChanged()) {
                quad.position(0);
                uv.position(0);
                frame.transformCoordinates2d(Coordinates2d.OPENGL_NORMALIZED_DEVICE_COORDINATES, quad,
                    Coordinates2d.TEXTURE_NORMALIZED, uv);
            }
            if (frame.getTimestamp() == 0) return; // no camera picture yet
            quad.position(0);
            uv.position(0);
            GLES20.glDisable(GLES20.GL_DEPTH_TEST);
            GLES20.glDepthMask(false);
            GLES20.glActiveTexture(GLES20.GL_TEXTURE0);
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texture);
            GLES20.glUseProgram(program);
            GLES20.glVertexAttribPointer(position, 2, GLES20.GL_FLOAT, false, 0, quad);
            GLES20.glVertexAttribPointer(texCoord, 2, GLES20.GL_FLOAT, false, 0, uv);
            GLES20.glEnableVertexAttribArray(position);
            GLES20.glEnableVertexAttribArray(texCoord);
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4);
            GLES20.glDisableVertexAttribArray(position);
            GLES20.glDisableVertexAttribArray(texCoord);
            GLES20.glDepthMask(true);
            GLES20.glEnable(GLES20.GL_DEPTH_TEST);
        }
    }
}
