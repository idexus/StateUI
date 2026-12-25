// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android.test;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;

/**
 * Runs the host's tests on the UI thread of the test APK's own process,
 * as {@code am instrument -w} asks, and hands back their report.
 */
public final class StateUITestRunner extends Instrumentation {
    /** The part of the suite asked for: the tests whose "Case.test" name holds it; empty for every test. */
    private String filter = "";

    /** The runner at work, which a test asks what only an instrumentation may do. */
    private static StateUITestRunner running;

    /** When the finger a test puts on a card came down. */
    private static long cardDown;

    @Override
    public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        running = this;
        if (arguments != null && arguments.getString("filter") != null) filter = arguments.getString("filter");
        start();
    }

    @Override
    public void onStart() {
        super.onStart();

        // The window the pages stand in, started as an application's activity is, before the tests take the thread.
        Intent window = new Intent(getTargetContext(), TestActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        final Activity activity = startActivitySync(window);

        // The suite runs one item in each message of the UI thread - a test, or a part of a long family - so no
        // message runs long, as a platform that ends an application whose UI thread stops answering requires.
        final String[][] items = new String[1][];
        runOnMainSync(() -> {
            System.loadLibrary("StateUIAndroidTests");
            items[0] = begin(getTargetContext(), activity, filter);
        });
        for (String item : items[0]) runOnMainSync(() -> run(item));
        final String[] report = new String[1];
        runOnMainSync(() -> report[0] = end());
        activity.finish();

        Bundle results = new Bundle();
        results.putString(REPORT_KEY_STREAMRESULT, report[0] + "\n");
        finish(Activity.RESULT_OK, results);
    }

    /**
     * Takes the window into touch mode or out of it, as a finger or a hardware key does; the window hears it through
     * its input channel, among the UI thread's messages.
     */
    public static void touchMode(boolean inTouch) {
        running.setInTouchMode(inTouch);
    }

    private static native String[] begin(Context context, Activity window, String filter);

    private static native void run(String item);

    private static native String end();

    /** Presses the middle of a card as a finger does, or moves off it a little and lets go. */
    public static void touchCard(android.view.View card, boolean down) {
        int[] origin = new int[2];
        card.getLocationOnScreen(origin);
        float x = origin[0] + card.getWidth() / 2f;
        float y = origin[1] + card.getHeight() / 2f;
        if (down) cardDown = android.os.SystemClock.uptimeMillis();
        long began = cardDown;

        new Thread(() -> {
            var automation = running.getUiAutomation(
                android.app.UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES);
            int[] actions = down
                ? new int[] { android.view.MotionEvent.ACTION_DOWN }
                : new int[] { android.view.MotionEvent.ACTION_MOVE,
                              android.view.MotionEvent.ACTION_UP };

            for (int action : actions) {
                var event = android.view.MotionEvent.obtain(
                    began, android.os.SystemClock.uptimeMillis(),
                    action, x + (down ? 0 : 12), y, 0);
                event.setSource(android.view.InputDevice.SOURCE_TOUCHSCREEN);
                try {
                    automation.injectInputEvent(event, true);
                } finally {
                    event.recycle();
                }
            }
        }).start();
    }
}
