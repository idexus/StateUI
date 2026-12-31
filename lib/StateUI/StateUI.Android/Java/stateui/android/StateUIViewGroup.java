// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Matrix;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewParent;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Set;
import java.util.WeakHashMap;

/**
 * A StateUI layout: Android asks it to measure and place, and the Swift host
 * answers. It draws its children past its edges, as every StateUI layout does.
 */
class StateUIViewGroup extends ViewGroup {
    private final long view;

    StateUIViewGroup(Context context, long view) {
        super(context);
        this.view = view;
        setClipChildren(false);
        setClipToPadding(false);
        // It draws its own opacity: Android calls draw even with no box of its own to paint.
        setWillNotDraw(false);
    }

    /** The number the Swift view answers to. */
    final long number() {
        return view;
    }

    /** Whether the layout was measured since it last arranged its children, and the size it arranged them in. */
    private boolean measured = true;
    private int arrangedWidth = -1;
    private int arrangedHeight = -1;

    /** The order the children are drawn and touched in, back to front, by index; null for their own. */
    private int[] drawingOrder;

    @Override
    protected void onMeasure(int widthSpec, int heightSpec) {
        long size = StateUIHost.measure(view, widthSpec, heightSpec);
        setMeasuredDimension((int) (size >>> 32), (int) size);
        measured = true;
    }

    /** A layout moved but not resized, with nothing in it asking to be measured again, leaves its children be. */
    @Override
    protected void onLayout(boolean changed, int left, int top, int right, int bottom) {
        int width = right - left;
        int height = bottom - top;
        if (!measured && width == arrangedWidth && height == arrangedHeight) return;

        measured = false;
        arrangedWidth = width;
        arrangedHeight = height;
        StateUIHost.arrange(view, width, height);
    }

    /** Draws the children, and hands them touches, in `order` - back to front, by index; null for their own order. */
    void setDrawingOrder(int[] order) {
        drawingOrder = order;
        setChildrenDrawingOrderEnabled(order != null);
        invalidate();
    }

    @Override
    protected int getChildDrawingOrder(int childCount, int drawingPosition) {
        int[] order = drawingOrder;
        return order != null && order.length == childCount ? order[drawingPosition] : drawingPosition;
    }

    /** The views that, with everything in them, take no touch: it goes to whatever is behind. */
    private static final Set<View> ignoringInput = Collections.newSetFromMap(new WeakHashMap<>());

    /** Makes `view` and everything in it take no touch, which goes to whatever is behind it, or lets it take them. */
    static void setIgnoresInput(View view, boolean ignores) {
        if (ignores) ignoringInput.add(view); else ignoringInput.remove(view);
    }

    /** Whether the layout's own empty area lets a touch through to whatever is behind it; its children take theirs. */
    private boolean letsInputThrough;

    void setLetsInputThrough(boolean lets) {
        letsInputThrough = lets;
    }

    /** The listener hearing the touches no child takes, where the layout's element listens after its children. */
    private View.OnTouchListener ownListener;

    /** A view the touch under way goes to - a child, or the layout itself as null - and its fingers' ids, as bits. */
    private static final class Target {
        final View child;
        int fingers;

        Target(View child, int fingers) {
            this.child = child;
            this.fingers = fingers;
        }
    }

    /** Where the touch under way goes, in the order its views were first touched. */
    private final ArrayList<Target> targets = new ArrayList<>();

    /** Whether the layout keeps a touch under way nothing in it took, from a parent of Android's own. */
    private boolean keeps;

    private final Matrix inverse = new Matrix();

    /** Where the last point `frontChildUnder` found a child at stands in that child. */
    private final float[] local = new float[2];

    /** The layout's gestures seeing the touches its children get, before they get them, where a hand moves it. */
    private final StateUIWatch watch = new StateUIWatch();

    /**
     * Lets `listener` see the layout's touches and its hovering pointer: before its children get them where a hand
     * moves the layout - a finger on a child answering a tap is the hand's once it moves along - else those no
     * child takes.
     */
    void watch(StateUIListener listener, boolean beforeChildren) {
        watch.watch(beforeChildren ? listener : null);
        listener.seesBefore(beforeChildren ? this : null);
        ownListener = beforeChildren ? null : listener;
        setOnTouchListener(ownListener);
        setOnHoverListener(beforeChildren ? null : listener);
    }

    /**
     * A touch landing on the layout that nothing in it takes stays in it where its parent is a container of
     * Android's own holding another view under it, to which Android would hand it next - a page under an overlay;
     * any other parent hears it untaken, for its own handling.
     */
    @Override
    public boolean dispatchTouchEvent(MotionEvent event) {
        boolean taken = !ignoringInput.contains(this) && watch.touch(this, event, this::reach);
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {
            keeps = !taken && landsAt(event.getX(), event.getY()) && anotherBehind(event.getX(), event.getY());
        }
        return taken || keeps;
    }

    // Our dispatch bypasses ViewGroup's per-touch reset. Let the native parent track interception.
    @Override
    public void requestDisallowInterceptTouchEvent(boolean disallow) {
        ViewParent parent = getParent();
        if (parent != null) parent.requestDisallowInterceptTouchEvent(disallow);
    }

    /** Whether a parent of Android's own holds another view under `x`, `y` of the layout. */
    private boolean anotherBehind(float x, float y) {
        if (!(getParent() instanceof ViewGroup) || getParent() instanceof StateUIViewGroup) return false;
        ViewGroup parent = (ViewGroup) getParent();
        float px = x + getX() - parent.getScrollX();
        float py = y + getY() - parent.getScrollY();
        for (int index = 0; index < parent.getChildCount(); index++) {
            View child = parent.getChildAt(index);
            if (child == this || child.getVisibility() != VISIBLE) continue;
            if (px >= child.getX() && py >= child.getY() && px < child.getX() + child.getWidth()
                    && py < child.getY() + child.getHeight()) return true;
        }
        return false;
    }

    /**
     * Hands each finger to the frontmost child under it alone, and the first to the layout's own handling where
     * that child takes none - never to a child behind it. Each view hears its own fingers only; a finger no child
     * takes joins the view the touch first went to.
     * Design: docs/design/platforms/android/controls.md#gestures
     */
    private boolean reach(MotionEvent event) {
        int action = event.getActionMasked();
        if (action == MotionEvent.ACTION_DOWN) targets.clear();
        Target fresh = null;
        boolean taken = false;
        if (action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_POINTER_DOWN) {
            int index = event.getActionIndex();
            int finger = 1 << event.getPointerId(index);
            View child = frontChildUnder(event.getX(index), event.getY(index));
            Target landed = targetOf(child);
            if (landed != null) {
                landed.fingers |= finger;
            } else {
                fresh = new Target(child, finger);
                taken = child != null && handTo(fresh, event);
                if (!taken && targets.isEmpty()) {
                    fresh = new Target(null, finger);
                    taken = handTo(fresh, event);
                }
                if (taken) {
                    targets.add(fresh);
                } else {
                    fresh = null;
                    if (!targets.isEmpty()) targets.get(0).fingers |= finger;
                }
            }
        }
        for (int each = 0; each < targets.size(); each++) {
            Target target = targets.get(each);
            if (target != fresh) taken |= handTo(target, event);
        }
        if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
            targets.clear();
        } else if (action == MotionEvent.ACTION_POINTER_UP) {
            int finger = 1 << event.getPointerId(event.getActionIndex());
            for (int each = targets.size() - 1; each >= 0; each--) {
                targets.get(each).fingers &= ~finger;
                if (targets.get(each).fingers == 0) targets.remove(each);
            }
        }
        return taken;
    }

    /** The target the touch under way has in `child` - the layout itself for null; null where it has none. */
    private Target targetOf(View child) {
        for (Target target : targets) if (target.child == child) return target;
        return null;
    }

    /** Hands `event` to `target` as its fingers alone see it; whether it takes it. */
    private boolean handTo(Target target, MotionEvent event) {
        int all = 0;
        for (int index = 0; index < event.getPointerCount(); index++) all |= 1 << event.getPointerId(index);
        if ((target.fingers & all) == 0) return false;
        MotionEvent seen = (target.fingers & all) == all ? event : split(event, target.fingers & all);
        boolean taken = target.child != null ? toChild(target.child, seen) : ownTouch(seen);
        if (seen != event) seen.recycle();
        return taken;
    }

    /**
     * `event` as the fingers `fingers` alone see it, its history and where they stand on the screen kept: another
     * finger coming or going is a move of theirs, and one of theirs is the touch's first or last where it is the
     * only one.
     */
    private static MotionEvent split(MotionEvent event, int fingers) {
        int kept = Integer.bitCount(fingers);
        MotionEvent.PointerProperties[] properties = new MotionEvent.PointerProperties[kept];
        MotionEvent.PointerCoords[] coords = new MotionEvent.PointerCoords[kept];
        int[] indices = new int[kept];
        int acting = -1;
        for (int index = 0, at = 0; index < event.getPointerCount(); index++) {
            if ((fingers & (1 << event.getPointerId(index))) == 0) continue;
            properties[at] = new MotionEvent.PointerProperties();
            event.getPointerProperties(index, properties[at]);
            coords[at] = new MotionEvent.PointerCoords();
            if (index == event.getActionIndex()) acting = at;
            indices[at++] = index;
        }
        int action = event.getActionMasked();
        if (action == MotionEvent.ACTION_POINTER_DOWN || action == MotionEvent.ACTION_POINTER_UP) {
            if (acting < 0) action = MotionEvent.ACTION_MOVE;
            else if (kept > 1) action |= acting << MotionEvent.ACTION_POINTER_INDEX_SHIFT;
            else if (action == MotionEvent.ACTION_POINTER_DOWN) action = MotionEvent.ACTION_DOWN;
            else action = MotionEvent.ACTION_UP;
        }
        // A made event's raw points are its points: they are made on the screen, then moved into the layout.
        // Design: docs/design/platforms/android/controls.md#gestures
        float screenX = event.getRawX() - event.getX(), screenY = event.getRawY() - event.getY();
        MotionEvent made = null;
        int history = event.getHistorySize();
        for (int step = 0; step <= history; step++) {
            for (int at = 0; at < kept; at++) {
                if (step < history) event.getHistoricalPointerCoords(indices[at], step, coords[at]);
                else event.getPointerCoords(indices[at], coords[at]);
                coords[at].x += screenX;
                coords[at].y += screenY;
            }
            long time = step < history ? event.getHistoricalEventTime(step) : event.getEventTime();
            if (made == null) {
                made = MotionEvent.obtain(event.getDownTime(), time, action, kept, properties, coords,
                        event.getMetaState(), event.getButtonState(), event.getXPrecision(), event.getYPrecision(),
                        event.getDeviceId(), event.getEdgeFlags(), event.getSource(), event.getFlags());
            } else {
                made.addBatch(time, coords, event.getMetaState());
            }
        }
        made.offsetLocation(-screenX, -screenY);
        return made;
    }

    /** Whether a touch at `x`, `y` of the layout lands on it: on a child that takes it there, or its own area. */
    boolean landsAt(float x, float y) {
        return !ignoringInput.contains(this) && (frontChildUnder(x, y) != null || !letsInputThrough);
    }

    /**
     * The deepest view a touch at `x`, `y` of the layout lands on, by the rule it hands touches by - through Android's
     * own containers in it, a scroller handing the touch to what stands in it or taking it itself; null for none.
     */
    View hit(float x, float y) {
        if (ignoringInput.contains(this)) return null;
        View child = frontChildUnder(x, y);
        if (child == null) return letsInputThrough ? null : this;
        if (child instanceof StateUIViewGroup) return ((StateUIViewGroup) child).hit(local[0], local[1]);
        View deeper = child instanceof ViewGroup ? hitIn(child, local[0], local[1]) : null;
        return deeper != null ? deeper : child;
    }

    /**
     * The deepest view a touch at `x`, `y` of `root` lands on: by the layouts' rule in a layout, front to back
     * through Android's own containers, where a view that is no container takes it; null for none.
     */
    static View hitIn(View root, float x, float y) {
        if (ignoringInput.contains(root)) return null;
        if (root instanceof StateUIViewGroup) return ((StateUIViewGroup) root).hit(x, y);
        if (!(root instanceof ViewGroup)) return root;
        ViewGroup group = (ViewGroup) root;
        Matrix inverse = new Matrix();
        for (int index = group.getChildCount() - 1; index >= 0; index--) {
            View child = group.getChildAt(index);
            if (child.getVisibility() != VISIBLE) continue;
            float[] point = {x + group.getScrollX() - child.getLeft(), y + group.getScrollY() - child.getTop()};
            // A view scaled to nothing is drawn nowhere: its matrix turns no point back.
            if (!child.getMatrix().isIdentity()) {
                if (!child.getMatrix().invert(inverse)) continue;
                inverse.mapPoints(point);
            }
            if (point[0] < 0 || point[1] < 0 || point[0] >= child.getWidth() || point[1] >= child.getHeight()) continue;
            View hit = hitIn(child, point[0], point[1]);
            if (hit != null) return hit;
        }
        return null;
    }

    /** Whether a touch at `x`, `y` of `root` reaches `target` or what stands in it - what a driver reads. */
    static boolean reaches(View root, float x, float y, View target) {
        View each = hitIn(root, x, y);
        while (each != null) {
            if (each == target) return true;
            each = each.getParent() instanceof View ? (View) each.getParent() : null;
        }
        return false;
    }

    /**
     * The child drawn frontmost under `x`, `y` of the layout that a touch there lands on; null for none. A child
     * hidden, clear, scaled to nothing or ignoring input is passed by, and so is a plain view answering no tap - a
     * shade, an edge - which only draws.
     */
    private View frontChildUnder(float x, float y) {
        int count = getChildCount();
        boolean ordered = isChildrenDrawingOrderEnabled();
        float[] point = local;
        for (int position = count - 1; position >= 0; position--) {
            View child = getChildAt(ordered ? getChildDrawingOrder(count, position) : position);
            if (child.getVisibility() != VISIBLE || child.getAlpha() < 0.01f || ignoringInput.contains(child)) continue;
            if (child.getClass() == View.class && !child.isClickable()) continue;
            point[0] = x + getScrollX() - child.getLeft();
            point[1] = y + getScrollY() - child.getTop();
            if (!child.getMatrix().isIdentity()) {
                if (!child.getMatrix().invert(inverse)) continue;
                inverse.mapPoints(point);
            }
            if (point[0] < 0 || point[1] < 0 || point[0] >= child.getWidth() || point[1] >= child.getHeight()) continue;
            if (child instanceof StateUIViewGroup && !((StateUIViewGroup) child).landsAt(point[0], point[1])) continue;
            return child;
        }
        return null;
    }

    /** Hands `event` to `child` in its own coordinates; whether it takes it - none where it is drawn nowhere. */
    private boolean toChild(View child, MotionEvent event) {
        if (!child.getMatrix().isIdentity() && !child.getMatrix().invert(inverse)) return false;
        MotionEvent local = MotionEvent.obtain(event);
        local.offsetLocation(getScrollX() - child.getLeft(), getScrollY() - child.getTop());
        if (!child.getMatrix().isIdentity()) local.transform(inverse);
        boolean taken = child.dispatchTouchEvent(local);
        local.recycle();
        return taken;
    }

    /** The layout's own handling of a touch: its listener, then its own click. */
    private boolean ownTouch(MotionEvent event) {
        if (ownListener != null && isEnabled() && ownListener.onTouch(this, event)) return true;
        return onTouchEvent(event);
    }

    @Override
    public boolean dispatchGenericMotionEvent(MotionEvent event) {
        return watch.hover(this, event, super::dispatchGenericMotionEvent);
    }

    /** A layout that does not scroll lets its children show a press at once. */
    @Override
    public boolean shouldDelayChildPressedState() {
        return false;
    }

    /** The opacity the layout draws itself at, out of 255. */
    private int opacity = 255;

    /**
     * The layout draws its own opacity: Android's layer for a faded view ends at the view's bounds, and would cut
     * what the layout draws past them.
     * Design: docs/design/platforms/android/drawing.md#a-faded-layout
     */
    @Override
    protected boolean onSetAlpha(int alpha) {
        opacity = alpha;
        return true;
    }

    /** Faded, the whole layout as one picture, through a layer as large as what it may draw past its edges. */
    @Override
    public void draw(Canvas canvas) {
        if (opacity >= 255) {
            super.draw(canvas);
            return;
        }
        if (opacity <= 0) return;
        int saved = canvas.saveLayerAlpha(null, opacity);
        super.draw(canvas);
        canvas.restoreToCount(saved);
    }

    /**
     * Holds exactly {@code children}, in order, moving only what moved. A child moved within stays attached, as
     * removing it would take the keyboard from it.
     */
    void setChildren(View[] children) {
        for (int index = getChildCount() - 1; index >= 0; index--) {
            if (!holds(children, getChildAt(index))) removeViewAt(index);
        }

        boolean moved = false;
        for (int index = 0; index < children.length; index++) {
            View child = children[index];
            if (index < getChildCount() && getChildAt(index) == child) continue;

            ViewParent parent = child.getParent();
            if (parent == this) {
                detachViewFromParent(child);
                attachViewToParent(child, index, child.getLayoutParams());
                moved = true;
                continue;
            }
            if (parent instanceof ViewGroup) ((ViewGroup) parent).removeView(child);
            addView(child, index);
        }
        if (moved) {
            requestLayout();
            invalidate();
        }
    }

    private static boolean holds(View[] children, View child) {
        for (View each : children) {
            if (each == child) return true;
        }
        return false;
    }
}
