// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.app.Activity;
import android.graphics.Bitmap;
import android.view.Menu;
import android.view.View;
import android.widget.FrameLayout;

/** The Swift host: every method is registered by the head's JNI_OnLoad. */
final class StateUIHost {
    /** The application's phases, as StateUI numbers them. */
    // Swift: SessionPhase
    static final int ACTIVE = 0, INACTIVE = 1, BACKGROUND = 2;

    private StateUIHost() {}

    /** Starts the host in the activity's root, at the display's density. */
    static native void start(Activity activity, FrameLayout root, float density);

    /** The display turned or resized, or the theme changed. */
    static native void configured();

    /** What stands over the activity's root on each edge, in pixels: the system's bars and a cutout, the keyboard. */
    static native void insets(int left, int top, int right, int bottom, int keyboard);

    /** The user asked to go back; whether the host went. */
    static native boolean back();

    /** The activity's lifecycle moved the application's phase - or only on its way to being made again. */
    static native void phase(int phase, boolean beingMadeAgain);

    /** A frame of the display began at {@code time}, in nanoseconds of the monotonic clock. */
    static native void frame(long time);

    /** A button was clicked. */
    static native void clicked(long view);

    /** A view was held down long: whether the view took the long press. */
    static native boolean longClicked(long view);

    /** A screen reader performed one of a view's actions, by its words: whether the view took it. */
    static native boolean accessibilityActed(long view, String action);

    /** A screen reader asked for a split button's menu by its arrow's action: whether the button opened it. */
    static native boolean arrowAsked(long view);

    /** A screen reader stepped a view up or down: whether the view took the step. */
    static native boolean accessibilityStepped(long view, boolean up);

    static native boolean dividerAdjusted(long view, double value);

    /** A tab was selected, by its place among the tabs. */
    static native void tabSelected(long view, int tab);

    /** One of a view's menu items was chosen - a bar's action, a context menu's item - by its place among them. */
    static native void menuChose(long view, int item);

    /** A key pressed that no view took: whether a shortcut a button or an item states took it. */
    static native boolean keyPressed(int code, int character, int meta);

    /** A key going down or up, before any view has it: whether a view taking it took it, its going up with it. */
    static native boolean keyTaken(boolean down, int code, int character, int meta);

    /** The user asks for a view's context menu - a long press, a secondary click - for Swift to write into `menu`. */
    static native void opensMenu(long view, Menu menu);

    /** A switch was turned on or off. */
    static native void toggled(long view, boolean on);

    /** A slider's thumb moved to {@code progress}. */
    static native void moved(long view, int progress);

    /** The user took a slider's thumb. */
    static native void dragStarted(long view);

    /** The user let go of a slider's thumb. */
    static native void dragCompleted(long view);

    /**
     * What a field bounded to {@code bound} characters holds of {@code text} - the host layer's count of characters,
     * not of UTF-16 units; null where it holds them as typed, or {@code composing} while an input method composes some.
     */
    static native String heldWords(String text, int bound, boolean composing);

    /** A field's words changed; {@code text} is all of them, {@code composing} while an input method composes some. */
    static native void textChanged(long view, String text, boolean composing);

    /**
     * A field's selection moved to the UTF-16 units from {@code start} to {@code end}; {@code composing} while an
     * input method composes some of its words.
     */
    static native void selectionChanged(long view, int start, int end, boolean composing);

    /** The user submitted a field. */
    static native void submitted(long view);

    /** A scroller moved. */
    static native void scrolled(long view);

    /** The user pulled a view to refresh it: whether its spinner stays. */
    static native boolean refreshPulled(long view);

    /** A finger took hold of a view, or let go of it. */
    static native void held(long view, boolean holding);

    /** The user opened a view's list, calendar or clock. */
    static native void opened(long view);

    /** A view's list, calendar, clock or popover closed. */
    static native void closed(long view);

    /** The user chose a day - year, month, day - or a time - hour, minute, 0 - in a date or time field. */
    static native void fieldChose(long view, int first, int second, int third);

    /** The user chose a picker's option at `index`. */
    static native void chose(long view, int index);

    /**
     * The act waiting under `ticket` was answered: a dialog accepted or not, and the words chosen or typed;
     * a script's value as JSON.
     */
    static native void answered(long ticket, boolean accepted, String words);

    /** The choice of actions waiting under `ticket` was answered: the place of the action the user chose. */
    static native void actionChosen(long ticket, int place);

    /** The document picker under `ticket` closed: the documents chosen, by address and name, or why it failed. */
    static native void filesChosen(long ticket, String[] addresses, String[] names, String failure);

    /** The document read under `ticket`: its bytes, or why they could not be read. */
    static native void fileRead(long ticket, byte[] bytes, String failure);

    /** A request was answered - its status, its headers as names and values in turn, its body - or failed, why. */
    static native void requestAnswered(long ticket, int status, String[] headers, byte[] body, String failure);

    /** The picture read under `ticket` beside the UI thread: its bitmap, or null where none was read. */
    static native void pictureRead(long ticket, Bitmap bitmap);

    /** A drag between views told the view: `StateUIDrags`'s kind, and the words a drop carried. */
    static native void dragHeard(long view, int kind, String words);

    /** A private value dragged: its phase (StateUIDrags), where it stands in pixels of the window. */
    static native void partDragged(long view, int phase, float x, float y);

    /** Documents another application dragged here were let go over the view, by their addresses and names. */
    static native void filesDragged(long view, String[] addresses, String[] names);

    /** What was launched under `ticket` was taken by an application, or not. */
    static native void launched(long ticket, boolean taken);

    /**
     * What the user did to a view, as `StateUIGestures` numbers its kind: a tap, `phase` the milliseconds since the
     * view's gestures were made and the point of the screen it hit - the Swift host counts its run; a pinch's phase,
     * its scale since the last and where it is centered; a button's press, its phase, where it is in the view and
     * whether a finger pressed (`z`); the pointer entering or leaving, and moving or releasing where it is in the view
     * - every place in points.
     */
    static native void gestured(long view, int kind, int phase, float x, float y, float z);

    /**
     * A press on a view - down, moved, let go or taken away - at a point of the screen in points, and at the same
     * point of the view; whether it is a drag now, by the host layer's rule, which then takes the rest of the touch.
     */
    static native boolean pressed(long view, int phase, float x, float y, float inViewX, float inViewY);

    /**
     * A finger on a layout a hand moves - down, moved, let go or taken away - where it stands on the screen and in
     * the view, in points, the last lifting at the hand's velocity; whether the layout has the hand, by the host
     * layer's rule, which then takes the rest of the touch.
     */
    static native boolean finger(
        long view, int phase, int finger, float x, float y, float inViewX, float inViewY, float velocityX, float velocityY);

    /**
     * Two fingers over a layout that turns with them - begun, moved, lifted or taken away - where each stands in the
     * view, in points.
     */
    static native void fingers(long view, int phase, float firstX, float firstY, float secondX, float secondY);

    /**
     * A wheel's notches over a layout, across and down - as many as Android's scroll axes count, a part of one for a
     * fine wheel; whether the layout took them.
     */
    static native boolean notched(long view, float x, float y);

    /** A view took the keyboard's focus, or lost it. */
    static native void focusChanged(long view, boolean focused);

    /** The focus moved somewhere in the window. */
    static native void focusMoved();

    /** The zone, the clock, the battery, the network or an accessibility setting changed: the host reads them again. */
    static native void environmentChanged();

    /** The activity is finishing - the user left it, or it finished itself: its window is going. */
    static native void destroying();

    /** The system asked the application to open a link - its head's intent filter's scheme: its address. */
    static native void linkOpened(String address);

    /** A web view's navigation started, and where it is going. */
    static native void webNavigating(long view, String address);

    /** A web view's navigation ended: how, as StateUI numbers it, and where it went. */
    static native void webNavigated(long view, int result, String address);

    /** Whether a web view has a page behind it and ahead of it, as its history now stands. */
    static native void webHistory(long view, boolean back, boolean forward);

    /** A web view's web process died, and the view was made again, blank. */
    static native void webProcessGone(long view);

    /** An ItemsView's recycler needs a new cell - an item's, 0, or a header's or a footer's, 1 - which it answers. */
    static native View itemCell(long view, int kind);

    /** An ItemsView's recycler bound a cell, by its number, to the entry of an identity. */
    static native void itemHeld(long view, long cell, String identity);

    /** A cell of an ItemsView came on screen showing the entry of an identity. */
    static native void itemShown(long view, long cell, String identity);

    /** An ItemsView's recycler let a cell go into its pool. */
    static native void itemLetGo(long view, long cell);

    /** The user took control of the collection's scroll position. */
    static native void itemsUserScrolled(long view);

    /** An ItemsView rests laid out after the program's scroll; whether it holds the item scrolled to still. */
    static native boolean itemsAtRest(long view);

    /** The entries in an ItemsView's view, once a scroll or a layout is over. */
    static native void itemsShowing(long view, String[] identities);

    /** How far an item of an ItemsView moves, in pixels, to stand where an alignment says in the room given. */
    static native int itemsDistance(long view, int alignment, int start, int end, int boxStart, int boxEnd);

    /** The window's views were laid out or scrolled: what stands where may have moved. */
    static native void laidOut();

    /**
     * The window is about to be drawn: what reads a frame says where it stands, by the host layer; whether anything
     * was laid out to say.
     */
    static native boolean reportLaidOut();

    /** A layout is measured; its width in the high half, its height in the low one. */
    static native long measure(long view, int widthSpec, int heightSpec);

    /** A layout places its children. */
    static native void arrange(long view, int width, int height);
}
