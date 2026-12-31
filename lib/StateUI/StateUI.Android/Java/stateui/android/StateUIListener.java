// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.text.Editable;
import android.text.InputType;
import android.text.TextWatcher;
import android.view.ContextMenu;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewTreeObserver;
import android.view.inputmethod.BaseInputConnection;
import android.view.inputmethod.EditorInfo;
import android.widget.CompoundButton;
import android.widget.SeekBar;
import android.widget.TextView;

/** What the user does to one view, forwarded to the Swift view by its number. */
final class StateUIListener implements View.OnClickListener, View.OnLongClickListener,
        CompoundButton.OnCheckedChangeListener,
        SeekBar.OnSeekBarChangeListener, TextWatcher, TextView.OnEditorActionListener,
        View.OnScrollChangeListener, View.OnTouchListener, View.OnHoverListener, View.OnCreateContextMenuListener,
        View.OnFocusChangeListener, View.OnGenericMotionListener,
        ViewTreeObserver.OnGlobalLayoutListener, ViewTreeObserver.OnScrollChangedListener,
        ViewTreeObserver.OnGlobalFocusChangeListener {
    private final long view;

    /** Whether a finger holds the view, as its touches last said. */
    private boolean holding;

    /** Where across the view the finger that may click it went down, in pixels; -1 for none. */
    private float downX = -1;

    /** Where on the screen the finger holding the view went down, in pixels. */
    private float heldX, heldY;

    /** The gestures the view's element listens for; none before it first listens for one. */
    private StateUIGestures gestures;

    /** The view whose touches the listener sees before its parts get them; none where it sees what they leave. */
    private View seenBefore;

    StateUIListener(long view) {
        this.view = view;
    }

    @Override
    public void onClick(View clicked) {
        StateUIHost.clicked(view);
    }

    /** Where across the view the finger clicking it went down, in pixels, taken once; -1 for a click with none. */
    float takeDownX() {
        float x = downX;
        downX = -1;
        return x;
    }

    /** Where on the screen the finger holding the view went down, in pixels; no number while none holds it. */
    float heldX() { return holding ? heldX : Float.NaN; }
    float heldY() { return holding ? heldY : Float.NaN; }

    /** A long press the view took is no tap of the gestures' counting. */
    @Override
    public boolean onLongClick(View pressed) {
        boolean taken = StateUIHost.longClicked(view);
        if (taken && gestures != null) gestures.longPressed();
        return taken;
    }

    @Override
    public void onCheckedChanged(CompoundButton button, boolean on) {
        StateUIHost.toggled(view, on);
    }

    @Override
    public void onProgressChanged(SeekBar bar, int progress, boolean fromUser) {
        // Only the user's move: a progress the program sets - which some devices animate, telling it later - is not.
        if (fromUser) StateUIHost.moved(view, progress);
    }

    @Override
    public void onStartTrackingTouch(SeekBar bar) {
        StateUIHost.dragStarted(view);
    }

    @Override
    public void onStopTrackingTouch(SeekBar bar) {
        StateUIHost.dragCompleted(view);
    }

    @Override
    public void beforeTextChanged(CharSequence text, int start, int count, int after) {}

    @Override
    public void onTextChanged(CharSequence text, int start, int before, int count) {}

    @Override
    public void afterTextChanged(Editable text) {
        StateUIHost.textChanged(view, text.toString(), BaseInputConnection.getComposingSpanStart(text) != -1);
    }

    /**
     * Once per Return: the keyboard's action, or a hardware key as it is let go - its release then reaches no field
     * the submission put the focus on. An editor's hardware Return starts a new line. The keyboard's Next is
     * StateUI's: the submission hands the keyboard on to the field its page reads next, and the toolkit's own
     * search for one does not run after it.
     */
    @Override
    public boolean onEditorAction(TextView field, int action, KeyEvent event) {
        if (event == null) {
            StateUIHost.submitted(view);
            return action == EditorInfo.IME_ACTION_NEXT;
        }
        if ((field.getInputType() & InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0) return false;
        if (event.getAction() == KeyEvent.ACTION_UP) StateUIHost.submitted(view);
        return true;
    }

    @Override
    public void onScrollChange(View scroller, int x, int y, int oldX, int oldY) {
        StateUIHost.scrolled(view);
    }

    /** What `touched`'s element listens for; see `StateUIGestures.configure`. A hand over a layout hears the wheel. */
    void setGestures(
            View touched, float density, boolean countsTaps, boolean presses, boolean pressIsClick, boolean drags,
            boolean pinch, boolean pointer, boolean hand, boolean rotation) {
        if (gestures == null) gestures = new StateUIGestures(touched, view, density);
        gestures.configure(countsTaps, presses, pressIsClick, drags, pinch, pointer, hand, rotation);
        touched.setOnGenericMotionListener(hand ? this : null);
    }

    /** Says the listener sees `whole`'s touches before its parts get them; null where it sees those they leave. */
    void seesBefore(View whole) {
        seenBefore = whole;
    }

    /** Whether a gesture under way takes the rest of the touch from the view's own handling. */
    boolean takesTouch() {
        return gestures != null && gestures.taking();
    }

    /** Whether the view's element listens for a gesture, so a touch nothing else takes stays the view's. */
    boolean wantsTouch() {
        return gestures != null && gestures.wanted();
    }

    /**
     * Says when a finger takes hold of the view and when it lets go, and follows the gestures its element
     * listens for; the view handles the touch itself unless a gesture takes it.
     */
    @Override
    public boolean onTouch(View touched, MotionEvent event) {
        // A touch seen before the parts comes again from a part carrying the listener: that one is the part's own.
        if (seenBefore != null && touched != seenBefore) return false;
        int action = event.getActionMasked();
        boolean ends = action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL;
        if (action == MotionEvent.ACTION_DOWN) {
            downX = event.getX();
            heldX = event.getRawX();
            heldY = event.getRawY();
        }
        if (action == MotionEvent.ACTION_CANCEL) downX = -1;
        if (holding == ends) {
            holding = !ends;
            StateUIHost.held(view, holding);
        }
        return gestures != null && gestures.onTouch(event);
    }

    @Override
    public boolean onHover(View hovered, MotionEvent event) {
        return gestures != null && gestures.onHover(event);
    }

    @Override
    public boolean onGenericMotion(View moved, MotionEvent event) {
        return gestures != null && gestures.onGenericMotion(event);
    }

    @Override
    public void onCreateContextMenu(ContextMenu menu, View asked, ContextMenu.ContextMenuInfo information) {
        StateUIHost.opensMenu(view, menu);
    }

    @Override
    public void onFocusChange(View focused, boolean hasFocus) {
        StateUIHost.focusChanged(view, hasFocus);
    }

    @Override
    public void onGlobalFocusChanged(View before, View after) {
        StateUIHost.focusMoved();
    }

    @Override
    public void onGlobalLayout() {
        StateUIHost.laidOut();
    }

    @Override
    public void onScrollChanged() {
        StateUIHost.laidOut();
    }
}
