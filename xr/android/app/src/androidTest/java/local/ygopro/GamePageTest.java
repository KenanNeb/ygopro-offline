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
 * Opens the real duel page in the phone's web view (on the CI's Android emulator): the menu
 * opens, story mode, the deck editor and the character editor draw, and a duel against the
 * computer starts from the menu, with the rules engine (WebAssembly) dealing the cards. Each of
 * the three apps runs it.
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

    // Asks the page until the answer is "true", for up to `seconds`.
    private static boolean waitFor(ActivityScenario<GameActivity> scenario, String condition, int seconds) throws InterruptedException {
        long end = System.currentTimeMillis() + seconds * 1000L;
        while (System.currentTimeMillis() < end) {
            if ("true".equals(js(scenario, condition))) return true;
            Thread.sleep(500);
        }
        return false;
    }

    private static void press(ActivityScenario<GameActivity> scenario, String action) throws InterruptedException {
        assertEquals("a button " + action, "true",
                js(scenario, "(() => { const b = document.querySelector('#menu [data-action=\"" + action + "\"]'); if (b) b.click(); return !!b; })()"));
        Thread.sleep(400);
    }

    @Test
    public void theDuelStartsInsideTheApp() throws Exception {
        try (ActivityScenario<GameActivity> scenario = ActivityScenario.launch(GameActivity.class)) {
            AtomicReference<GameActivity> activity = new AtomicReference<>();
            scenario.onActivity(activity::set);
            GameActivity a = activity.get();
            assertTrue("the menu opens; page errors: " + a.errors, waitFor(scenario, "document.body.dataset.menu === 'ready'", 300));
            // Vs, story, deck editor and character; the VR app also has the arenas,
            // and the VR and AR apps the choice between 3D monsters and cards only.
            boolean vr = BuildConfig.APP.equals("vr");
            boolean ar = BuildConfig.APP.equals("ar");
            assertEquals("the menu's buttons", vr ? "6" : ar ? "5" : "4", js(scenario, "document.querySelectorAll('#menu .menu-main button').length"));

            // Story mode: six chapters, the first one open.
            press(scenario, "story");
            assertEquals("6", js(scenario, "document.querySelectorAll('#menu .chapters button').length"));
            press(scenario, "chapter-1");
            assertEquals("the first chapter's page", "true", js(scenario, "document.querySelector('#menu [data-action=start]') !== null"));
            press(scenario, "back");
            press(scenario, "back");
            // The deck editor finds cards in the whole card list.
            press(scenario, "editor");
            assertTrue("cards are listed", waitFor(scenario, "document.querySelectorAll('#menu .card-row').length > 0", 30));
            press(scenario, "back");
            // The character editor.
            press(scenario, "character");
            assertEquals("true", js(scenario, "document.querySelector('#menu .avatar-preview') !== null"));
            press(scenario, "back");
            if (vr) {
                // The arenas: every picture is in the app, and the one picked is kept.
                press(scenario, "arena");
                assertTrue("the arenas' pictures", waitFor(scenario, "(i => i.length === 5 && i.every(x => x.complete && x.naturalWidth > 0))([...document.querySelectorAll('#menu .arenas img')])", 30));
                press(scenario, "arena-volcano");
                assertEquals("true", js(scenario, "localStorage.getItem('ygo-arena') === 'volcano'"));
                press(scenario, "back");
            }
            if (vr || ar) {
                press(scenario, "monsters");
                assertTrue("the monster choice's pictures", waitFor(scenario, "(i => i.length === 2 && i.every(x => x.complete && x.naturalWidth > 0))([...document.querySelectorAll('#menu .arenas img')])", 30));
                press(scenario, "monsters-cards");
                assertEquals("true", js(scenario, "localStorage.getItem('ygo-monsters') === 'cards'"));
                press(scenario, "monsters-3d");
                assertEquals("true", js(scenario, "localStorage.getItem('ygo-monsters') === '3d'"));
                press(scenario, "back");
            }
            // A duel against the computer.
            press(scenario, "vs");
            press(scenario, "start");
            assertTrue("the page says the duel is ready; page errors: " + a.errors, a.ready.await(300, TimeUnit.SECONDS));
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

            if (vr) {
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
