package local.ygopro;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import androidx.test.core.app.ActivityScenario;
import androidx.test.ext.junit.runners.AndroidJUnit4;

import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;

import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

/**
 * Opens the real duel page in the phone's web view (on the CI's Android emulator) and waits
 * until the rules engine (WebAssembly) has dealt the cards. Each of the three apps runs it.
 */
@RunWith(AndroidJUnit4.class)
public class GamePageTest {
    private static String js(ActivityScenario<GameActivity> scenario, String code) throws InterruptedException {
        CountDownLatch done = new CountDownLatch(1);
        AtomicReference<String> result = new AtomicReference<>();
        scenario.onActivity(a -> a.web.evaluateJavascript(code, v -> {
            result.set(v);
            done.countDown();
        }));
        assertTrue("the page answered: " + code, done.await(20, TimeUnit.SECONDS));
        return result.get();
    }

    @Test
    public void theDuelStartsInsideTheApp() throws Exception {
        try (ActivityScenario<GameActivity> scenario = ActivityScenario.launch(GameActivity.class)) {
            AtomicReference<GameActivity> activity = new AtomicReference<>();
            scenario.onActivity(activity::set);
            GameActivity a = activity.get();
            assertTrue("the page says it is ready; page errors: " + a.errors, a.ready.await(300, TimeUnit.SECONDS));
            JSONObject r = new JSONObject(a.readyMessage);
            assertTrue("rules engine running: " + r + ", page errors: " + a.errors, r.optBoolean("rules"));
            assertTrue("cards loaded: " + r, r.optInt("cards") > 0);
            assertTrue("the decks are on the table: " + r, r.optInt("placed") > 0);

            // Each app shows only its own button.
            String vrHidden = js(scenario, "document.getElementById('enter-vr').hidden");
            assertEquals("VR button only in the VR app", String.valueOf(!BuildConfig.APP.equals("vr")), vrHidden);
            if (!BuildConfig.APP.equals("ar")) {
                assertEquals("no camera button", "true", js(scenario, "document.getElementById('enter-ar').hidden"));
            }

            if (BuildConfig.APP.equals("vr")) {
                js(scenario, "document.getElementById('enter-vr').click()");
                Thread.sleep(1500);
                assertEquals("the screen is split for the headset", "true", js(scenario, "document.body.classList.contains('phone-vr')"));
                js(scenario, "window.dispatchEvent(Object.assign(new Event('deviceorientation'), { alpha: 20, beta: 0, gamma: -90 }))");
                Thread.sleep(500);
                assertEquals("Back leaves VR first", "true", js(scenario, "ygoNative.back()"));
                assertEquals("false", js(scenario, "document.body.classList.contains('phone-vr')"));
            }
            assertTrue("no script errors: " + a.errors, a.errors.isEmpty());
        }
    }
}
