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

    /** When the finger a test puts on a view came down, and where it stands, in pixels of the screen. */
    private static long cardDown;
    private static float fingerX, fingerY;

    private static boolean liftedFromOutside;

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

    /** A finger's step on a view: down at a share of its width and height, moved a little on, or let go where it stands. */
    public static void touch(android.view.View view, int action, float across, float down) {
        int[] origin = new int[2];
        view.getLocationOnScreen(origin);
        if (action == android.view.MotionEvent.ACTION_DOWN) {
            cardDown = android.os.SystemClock.uptimeMillis();
            fingerX = origin[0] + view.getWidth() * across;
            fingerY = origin[1] + view.getHeight() * down;
        } else if (action == android.view.MotionEvent.ACTION_MOVE) {
            fingerX += 12;
        }
        final long began = cardDown;
        final float x = fingerX, y = fingerY;
        new Thread(() -> {
            android.view.MotionEvent event = android.view.MotionEvent.obtain(
                began, android.os.SystemClock.uptimeMillis(), action, x, y, 0);
            event.setSource(android.view.InputDevice.SOURCE_TOUCHSCREEN);
            try {
                running.getUiAutomation(android.app.UiAutomation.FLAG_DONT_SUPPRESS_ACCESSIBILITY_SERVICES)
                    .injectInputEvent(event, true);
            } finally {
                event.recycle();
            }
        }).start();
    }

    /**
     * Has a long press of `view` drag what another application would: a text document by its address, or words that are
     * none. No drag of the host's own, it names no source.
     */
    public static void liftsFromOutside(android.view.View view, boolean document) {
        liftedFromOutside = false;
        view.setOnLongClickListener(source -> {
            String[] text = { android.content.ClipDescription.MIMETYPE_TEXT_PLAIN };
            android.content.ClipData clip = document
                ? new android.content.ClipData("draft.txt", text, new android.content.ClipData.Item(
                    android.net.Uri.parse("content://stateui.test/documents/draft.txt")))
                : android.content.ClipData.newPlainText("Empty", "");
            liftedFromOutside = source.startDragAndDrop(clip, new android.view.View.DragShadowBuilder(source), null, 0);
            return true;
        });
    }

    /** Whether the drag from outside is under way. */
    public static boolean liftedFromOutside() {
        return liftedFromOutside;
    }
}
