// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.graphics.Rect;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import androidx.recyclerview.widget.DefaultItemAnimator;
import androidx.recyclerview.widget.GridLayoutManager;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.LinearSmoothScroller;
import androidx.core.view.accessibility.AccessibilityNodeInfoCompat.CollectionInfoCompat;
import androidx.recyclerview.widget.RecyclerView;
import java.util.ArrayDeque;
import java.util.Arrays;
import java.util.HashMap;
import java.util.HashSet;

/**
 * An ItemsView: AndroidX's recycler over the list's identities. It asks the Swift view for each cell it makes, tells
 * it which entry a cell shows, when a cell comes on screen and when one is let go of, and which items are in view.
 * What the Swift view says - the entries and their changes, how they stand, the selection, a scroll - it applies once
 * the recycler is neither laying out nor scrolling, in the order said.
 */
final class StateUIItemsView extends RecyclerView {
    /** An entry's kind: an item, or a header or a footer. */
    // Swift: AndroidItemKind
    static final int ITEM = 0, EDGE = 1;

    /** How the entries stand: down, across, or in columns. */
    // Swift: AndroidItemsLayoutKind
    static final int LIST = 0, ROW = 1, GRID = 2;

    /** How many items the user may select, as StateUI numbers it. */
    // Swift: SelectionMode
    static final int NONE = 0, SINGLE = 1, MULTIPLE = 2;

    /** Where an item scrolled to stands, as StateUI numbers it. */
    // Swift: ScrollAlignment
    private static final int START = 0, CENTER = 1, END = 2, NEAREST = 3;

    private final long view;
    private final Adapter adapter = new Adapter();
    private final DefaultItemAnimator animator = new DefaultItemAnimator();

    private String[] identities = new String[0];
    private int[] kinds = new int[0];
    private final HashMap<String, Integer> positions = new HashMap<>();

    /** Each entry's columns in a grid, and the room it keeps around it - leading, top, trailing, bottom - in pixels. */
    private int[] spans = new int[0];
    private int[] insets = new int[0];

    private int layoutKind = LIST;
    private final HashSet<String> selected = new HashSet<>();
    private int mode;
    private boolean tappable;

    /** What waits for the recycler to finish laying out or scrolling, and whether a turn is asked to run it. */
    private final ArrayDeque<Runnable> waiting = new ArrayDeque<>();
    private boolean draining;

    private boolean reporting;

    /** What stands an item where it was asked, once the recycler has laid it out. */
    private Runnable settling;

    /** Whether the next layout lays out a room past the list's own each way, for an item about to be glided to. */
    private boolean reaching;

    /** Whether the Swift view holds an item the program scrolled to, which it stands again each time the list rests. */
    private boolean watching;

    StateUIItemsView(Context context, long view) {
        super(context);
        this.view = view;
        animator.setSupportsChangeAnimations(false);
        setItemAnimator(null);
        // The pool keeps every cell it is given: a cell dropped would leave its Swift view behind.
        getRecycledViewPool().setMaxRecycledViews(ITEM, Integer.MAX_VALUE);
        getRecycledViewPool().setMaxRecycledViews(EDGE, Integer.MAX_VALUE);
        setLayoutManager(new Line(context, VERTICAL));
        addItemDecoration(new Spacing());
        setAdapter(adapter);
        addOnScrollListener(new OnScrollListener() {
            @Override
            public void onScrollStateChanged(RecyclerView recycler, int state) {
                if (state == SCROLL_STATE_DRAGGING) {
                    watching = false;
                    StateUIHost.itemsUserScrolled(view);
                }
                if (state == SCROLL_STATE_IDLE) rested();
            }

            @Override
            public void onScrolled(RecyclerView recycler, int dx, int dy) {
                reportLater();
            }
        });
    }

    @Override
    public boolean onGenericMotionEvent(MotionEvent event) {
        if (event.getActionMasked() == MotionEvent.ACTION_SCROLL) StateUIHost.itemsUserScrolled(view);
        return super.onGenericMotionEvent(event);
    }

    /** As wide as it is offered and as tall as it is given: its room is what its layout gives, never its items. */
    @Override
    protected void onMeasure(int widthSpec, int heightSpec) {
        int width = MeasureSpec.getMode(widthSpec) == MeasureSpec.UNSPECIFIED ? 0 : MeasureSpec.getSize(widthSpec);
        int height = MeasureSpec.getMode(heightSpec) == MeasureSpec.EXACTLY ? MeasureSpec.getSize(heightSpec) : 0;
        super.onMeasure(
                MeasureSpec.makeMeasureSpec(width, MeasureSpec.EXACTLY),
                MeasureSpec.makeMeasureSpec(height, MeasureSpec.EXACTLY));
    }

    /**
     * Cuts its cells off at its own edges, as a list does, where every StateUI layout draws its children past its.
     * Design: docs/design/platforms/android/items.md#cut-at-its-edges
     */
    @Override
    protected void onSizeChanged(int width, int height, int oldWidth, int oldHeight) {
        super.onSizeChanged(width, height, oldWidth, oldHeight);
        setClipBounds(new Rect(0, 0, width, height));
    }

    @Override
    protected void onLayout(boolean changed, int left, int top, int right, int bottom) {
        super.onLayout(changed, left, top, right, bottom);
        Runnable settle = settling;
        settling = null;
        if (settle != null) settle.run();
        rested();
    }

    /**
     * Tells the Swift view the list rests laid out while it holds an item the program scrolled to: it stands the item
     * again from the cells measured, until the host layer lets it go.
     */
    private void rested() {
        if (!watching || settling != null || reaching || getScrollState() != SCROLL_STATE_IDLE) return;
        LayoutManager manager = getLayoutManager();
        if (manager == null || manager.isSmoothScrolling()) return;
        watching = StateUIHost.itemsAtRest(view);
    }

    /** Stands the laid-out item of `identity` where `alignment` says, now: the program's scroll, stood again. */
    void standItem(String identity, int alignment) {
        change(() -> {
            Integer position = positions.get(identity);
            if (position != null && getLayoutManager() != null) settle(position, alignment);
        });
    }

    /**
     * Stands the entry of `identity` where `alignment` says in a room that turned: an entry laid out no more there - a
     * grid's in another row - is brought first, unless one is on its way already.
     */
    void standAgain(String identity, int alignment) {
        change(() -> {
            Integer position = positions.get(identity);
            LayoutManager manager = getLayoutManager();
            if (position == null || manager == null) return;
            watching = true;
            if (manager.findViewByPosition(position) != null) settle(position, alignment);
            else if (settling == null && getScrollState() == SCROLL_STATE_IDLE) bring(identity, alignment, false);
            rested();
        });
    }

    // What the Swift view says.

    /**
     * The entries, their kinds, columns and room, and the changes from the ones before - runs of removed positions,
     * last first, then runs of inserted ones, first first, each a start and a count - animated or not.
     */
    void setEntries(String[] identities, int[] kinds, int[] spans, int[] insets, int[] removed, int[] inserted,
            boolean animated) {
        change(() -> {
            this.identities = identities;
            this.kinds = kinds;
            this.spans = spans;
            this.insets = insets;
            positions.clear();
            for (int position = 0; position < identities.length; position++) positions.put(identities[position], position);

            setItemAnimator(animated ? animator : null);
            for (int run = 0; run + 1 < removed.length; run += 2) adapter.notifyItemRangeRemoved(removed[run], removed[run + 1]);
            for (int run = 0; run + 1 < inserted.length; run += 2) adapter.notifyItemRangeInserted(inserted[run], inserted[run + 1]);
            reportLater();
        });
    }

    /** How the entries stand - `layoutKind`, in `columns` for a grid - with each one's columns and room. */
    void setPlacement(int layoutKind, int columns, int[] spans, int[] insets) {
        change(() -> {
            this.spans = spans;
            this.insets = insets;
            if (layoutKind != this.layoutKind) {
                this.layoutKind = layoutKind;
                setLayoutManager(manager(layoutKind, columns));
                return;
            }
            LayoutManager manager = getLayoutManager();
            if (manager instanceof GridLayoutManager && ((GridLayoutManager) manager).getSpanCount() != columns) {
                ((GridLayoutManager) manager).setSpanCount(columns);
            }
            // The recycler keeps each laid cell's room until told otherwise, its columns turned or not.
            invalidateItemDecorations();
        });
    }

    /** The items selected, how many the user may select, and whether a tap on an item does anything. */
    void setSelection(String[] selected, int mode, boolean tappable) {
        change(() -> {
            this.selected.clear();
            this.selected.addAll(Arrays.asList(selected));
            this.mode = mode;
            this.tappable = tappable;
            for (int index = 0; index < getChildCount(); index++) {
                Cell cell = (Cell) getChildViewHolder(getChildAt(index));
                show(cell);
            }
        });
    }

    /** Scrolls until the item of `identity` stands where `alignment` says, gliding there or not. */
    void scrollToItem(String identity, int alignment, boolean animated) {
        change(() -> {
            watching = true;
            bring(identity, alignment, animated);
            rested();
        });
    }

    /** Brings the item of `identity` where `alignment` says, gliding there or not. */
    private void bring(String identity, int alignment, boolean animated) {
        Integer position = positions.get(identity);
        LinearLayoutManager manager = (LinearLayoutManager) getLayoutManager();
        if (position == null || manager == null) return;
        // A newer request supersedes all an earlier one left under way: its glide, its jump waiting for the layout,
        // and the stand it queued after it.
        if (settling != null || reaching) {
            settling = null;
            manager.scrollToPositionWithOffset(RecyclerView.NO_POSITION, LinearLayoutManager.INVALID_OFFSET);
        }
        if (manager.isSmoothScrolling()) stopScroll();
        reaching = false;
        // A list not laid out yet has nowhere to glide from: it stands the item once it is. An item not laid out
        // - come a moment ago past the end - is laid out first, a room beyond the list's own, and glides there.
        if (animated && isLaidOut() && getChildCount() > 0) {
            if (!hasPendingAdapterUpdates() && manager.findViewByPosition(position) != null) {
                glide(position, alignment);
                return;
            }
            // Farther than a screen, the list jumps to a screen short of the item and glides the rest: the smooth
            // scroller crosses a row a frame, so a glide all the way would take seconds.
            int first = manager.findFirstVisibleItemPosition();
            int last = manager.findLastVisibleItemPosition();
            int screen = Math.max(1, last - first + 1);
            if (first >= 0 && position > last + screen) manager.scrollToPositionWithOffset(position - screen, 0);
            else if (first >= 0 && position < first - screen) manager.scrollToPositionWithOffset(position + screen, 0);
            reaching = true;
            settling = () -> {
                reaching = false;
                // Its item may stand at another position by now: the entries changed meanwhile.
                Integer now = positions.get(identity);
                if (now != null) glide(now, alignment);
            };
            requestLayout();
            return;
        }
        if (manager.findViewByPosition(position) != null) {
            settle(position, alignment);
            return;
        }
        // Far off, the item is brought to the start first, and stood where it was asked once it is laid out.
        int first = manager.findFirstVisibleItemPosition();
        int standing = alignment == NEAREST ? (position < first ? START : END) : alignment;
        jump(identity, position, standing);
    }

    /** Brings `position`, far off, where the item of `identity` stands, and stands it where asked once it is laid out. */
    private void jump(String identity, int position, int standing) {
        ((LinearLayoutManager) getLayoutManager()).scrollToPositionWithOffset(position, 0);
        settling = () -> {
            Integer now = positions.get(identity);
            if (now == null) return;
            if (now == position) {
                settle(now, standing);
                return;
            }
            // The entries changed meanwhile and it stands elsewhere: it is brought anew, in a layout after this one.
            jump(identity, now, standing);
            post(this::requestLayout);
        };
    }

    /**
     * Glides until the item at `position` stands where `alignment` says: by the recycler's own glide over a distance where
     * it is laid out, else flying there by a smooth scroller that stands it as it comes.
     */
    private void glide(int position, int alignment) {
        LinearLayoutManager manager = (LinearLayoutManager) getLayoutManager();
        View shown = manager == null ? null : manager.findViewByPosition(position);
        if (shown != null) {
            int dt = layoutKind == ROW
                    ? distance(shown.getLeft(), shown.getRight(), getPaddingLeft(), getWidth() - getPaddingRight(), alignment)
                    : distance(shown.getTop(), shown.getBottom(), getPaddingTop(), getHeight() - getPaddingBottom(), alignment);
            if (dt != 0) smoothScrollBy(layoutKind == ROW ? -dt : 0, layoutKind == ROW ? 0 : -dt);
            return;
        }
        if (manager == null) return;
        LinearSmoothScroller scroller = new LinearSmoothScroller(getContext()) {
            @Override
            public int calculateDtToFit(int viewStart, int viewEnd, int boxStart, int boxEnd, int snap) {
                return distance(viewStart, viewEnd, boxStart, boxEnd, alignment);
            }
        };
        scroller.setTargetPosition(position);
        manager.startSmoothScroll(scroller);
    }

    /** The list left the tree, drawn on or not: nothing waits, and it stands still - no row more would be filled. */
    void standStill() {
        waiting.clear();
        settling = null;
        reaching = false;
        watching = false;
        stopScroll();
    }

    /** The list is drawn no more: the recycler lets every cell go. */
    void release() {
        setAdapter(null);
    }

    /** Scrolls by `pixels` along the list, as far as it goes: a test's scroll. */
    void scrollAlong(int pixels) {
        if (layoutKind == ROW) scrollBy(pixels, 0); else scrollBy(0, pixels);
    }

    /** How far along the list stands now, in pixels. */
    int scrolled() {
        return layoutKind == ROW ? computeHorizontalScrollOffset() : computeVerticalScrollOffset();
    }

    /**
     * Pads the list by what it keeps clear, in pixels, its items standing where they stood counted from the padding's
     * edge - at its start, its first item clear of the padding. A list laid out again holds its first item where it
     * stands, so a new padding alone would leave that item under what the padding keeps clear.
     */
    void pad(int left, int top, int right, int bottom) {
        LayoutManager manager = getLayoutManager();
        View first = getChildCount() == 0 ? null : getChildAt(0);
        int position = first == null ? NO_POSITION : getChildAdapterPosition(first);
        // An item on its way in stands by the padding it finds: another place asked for would take its own away.
        if (settling != null || !(manager instanceof LinearLayoutManager) || position == NO_POSITION) {
            setPadding(left, top, right, bottom);
            return;
        }
        int along = layoutKind == ROW ? manager.getDecoratedLeft(first) - getPaddingLeft()
                : manager.getDecoratedTop(first) - getPaddingTop();
        setPadding(left, top, right, bottom);
        ((LinearLayoutManager) manager).scrollToPositionWithOffset(position, along);
    }

    /**
     * How far along the list stands at its farthest, in pixels, its last item clear of its padding: exact while the
     * last item is laid out, the recycler's estimate from the items it measured before.
     */
    int reach() {
        LayoutManager manager = getLayoutManager();
        int count = manager == null ? 0 : manager.getItemCount();
        View last = count == 0 ? null : manager.findViewByPosition(count - 1);
        if (last != null) {
            int beyond = layoutKind == ROW
                    ? manager.getDecoratedRight(last) - (getWidth() - getPaddingRight())
                    : manager.getDecoratedBottom(last) - (getHeight() - getPaddingBottom());
            return scrolled() + Math.max(0, beyond);
        }
        return layoutKind == ROW
                ? Math.max(0, computeHorizontalScrollRange() - computeHorizontalScrollExtent())
                : Math.max(0, computeVerticalScrollRange() - computeVerticalScrollExtent());
    }

    /** The items the cells on screen show selected, in the order they show. */
    String[] selected() {
        HashSet<String> shown = new HashSet<>();
        for (int index = 0; index < getChildCount(); index++) {
            View child = getChildAt(index);
            Cell cell = (Cell) getChildViewHolder(child);
            if (child.isActivated() && cell.identity != null) shown.add(cell.identity);
        }
        return Arrays.stream(identities).filter(shown::contains).toArray(String[]::new);
    }

    /** How many items the user may select, as the cells tell assistive technology. */
    int mode() {
        return mode;
    }

    /** That number as Android's collections tell assistive technology: none, one, or many. */
    private int selectionModeForAccessibility() {
        switch (mode) {
            case 1: return CollectionInfoCompat.SELECTION_MODE_SINGLE;
            case 2: return CollectionInfoCompat.SELECTION_MODE_MULTIPLE;
            default: return CollectionInfoCompat.SELECTION_MODE_NONE;
        }
    }

    /** A room past the list's own each way, while an item about to be glided to is laid out. */
    private void reach(int[] extraLayoutSpace) {
        if (!reaching) return;
        int room = layoutKind == ROW ? getWidth() : getHeight();
        extraLayoutSpace[0] = Math.max(extraLayoutSpace[0], room);
        extraLayoutSpace[1] = Math.max(extraLayoutSpace[1], room);
    }

    /** A line of items, Android's own, telling assistive technology how many the user may select. */
    private final class Line extends LinearLayoutManager {
        Line(Context context, int orientation) {
            super(context, orientation, false);
        }

        @Override
        public int getSelectionModeForAccessibility(Recycler recycler, State state) {
            return selectionModeForAccessibility();
        }

        @Override
        protected void calculateExtraLayoutSpace(State state, int[] extraLayoutSpace) {
            super.calculateExtraLayoutSpace(state, extraLayoutSpace);
            reach(extraLayoutSpace);
        }
    }

    /** A grid of items, Android's own, telling assistive technology how many the user may select. */
    private final class Lattice extends GridLayoutManager {
        Lattice(Context context, int columns) {
            super(context, columns);
        }

        @Override
        public int getSelectionModeForAccessibility(Recycler recycler, State state) {
            return selectionModeForAccessibility();
        }

        @Override
        protected void calculateExtraLayoutSpace(State state, int[] extraLayoutSpace) {
            super.calculateExtraLayoutSpace(state, extraLayoutSpace);
            reach(extraLayoutSpace);
        }
    }

    /** The cell showing the entry of `identity`, where one does. */
    View cellShowing(String identity) {
        Integer position = positions.get(identity);
        return position == null ? null : getLayoutManager().findViewByPosition(position);
    }

    // What the recycler does.

    /** Runs `change` now, or once the recycler stops laying out and scrolling, after every change waiting before it. */
    private void change(Runnable change) {
        if (waiting.isEmpty() && !isComputingLayout()) {
            change.run();
            return;
        }
        waiting.add(change);
        if (draining) return;
        draining = true;
        post(this::drain);
    }

    private void drain() {
        if (isComputingLayout()) {
            post(this::drain);
            return;
        }
        draining = false;
        while (!waiting.isEmpty()) waiting.poll().run();
    }

    private LayoutManager manager(int layoutKind, int columns) {
        if (layoutKind != GRID) {
            return new Line(getContext(), layoutKind == ROW ? HORIZONTAL : VERTICAL);
        }
        GridLayoutManager grid = new Lattice(getContext(), Math.max(columns, 1));
        grid.setSpanSizeLookup(new GridLayoutManager.SpanSizeLookup() {
            @Override
            public int getSpanSize(int position) {
                int columns = grid.getSpanCount();
                return position < spans.length ? Math.max(1, Math.min(spans[position], columns)) : 1;
            }
        });
        return grid;
    }

    /** Stands the item at `position`, laid out, where `alignment` says. */
    private void settle(int position, int alignment) {
        View shown = getLayoutManager().findViewByPosition(position);
        if (shown == null) return;
        boolean across = layoutKind == ROW;
        int dt = across
                ? distance(shown.getLeft(), shown.getRight(), getPaddingLeft(), getWidth() - getPaddingRight(), alignment)
                : distance(shown.getTop(), shown.getBottom(), getPaddingTop(), getHeight() - getPaddingBottom(), alignment);
        if (dt != 0) scrollAlong(-dt);
    }

    /** How far the item from `start` to `end` moves to stand where `alignment` says in the room from `boxStart` to `boxEnd`. */
    private int distance(int start, int end, int boxStart, int boxEnd, int alignment) {
        if (layoutKind == ROW && getLayoutDirection() == LAYOUT_DIRECTION_RTL) {
            int width = getWidth();
            return -StateUIHost.itemsDistance(view, alignment, width - end, width - start, width - boxEnd, width - boxStart);
        }
        return StateUIHost.itemsDistance(view, alignment, start, end, boxStart, boxEnd);
    }

    /** Tells the Swift view the items in view, once the scroll or the layout under way is over. */
    private void reportLater() {
        if (reporting) return;
        reporting = true;
        post(this::report);
    }

    private void report() {
        reporting = false;
        LinearLayoutManager manager = (LinearLayoutManager) getLayoutManager();
        if (manager == null) return;
        int first = manager.findFirstVisibleItemPosition();
        int last = manager.findLastVisibleItemPosition();
        if (first == NO_POSITION || last < first || last >= identities.length) return;
        StateUIHost.itemsShowing(view, Arrays.copyOfRange(identities, first, last + 1));
        // Items still moving to their places stand elsewhere than where they rest: told again once they do.
        ItemAnimator moving = getItemAnimator();
        if (moving != null && moving.isRunning()) moving.isRunning(this::reportLater);
    }

    /** Shows a cell's entry selected or not, and whether a tap on it does anything. */
    private void show(Cell cell) {
        if (!(cell.itemView instanceof StateUIItemCell) || cell.getItemViewType() != ITEM) return;
        ((StateUIItemCell) cell.itemView).showSelected(
                cell.identity != null && selected.contains(cell.identity), mode == MULTIPLE);
        cell.itemView.setClickable(tappable);
    }

    /** A cell as wide as the list, or as tall as the row, and as long as its entry asks. */
    private void fit(View cell) {
        int width = layoutKind == ROW ? ViewGroup.LayoutParams.WRAP_CONTENT : ViewGroup.LayoutParams.MATCH_PARENT;
        int height = layoutKind == ROW ? ViewGroup.LayoutParams.MATCH_PARENT : ViewGroup.LayoutParams.WRAP_CONTENT;
        ViewGroup.LayoutParams params = cell.getLayoutParams();
        if (params == null) {
            cell.setLayoutParams(new LayoutParams(width, height));
        } else if (params.width != width || params.height != height) {
            params.width = width;
            params.height = height;
            cell.setLayoutParams(params);
        }
    }

    private static final class Cell extends ViewHolder {
        final long number;
        String identity;

        Cell(View view) {
            super(view);
            number = ((StateUIViewGroup) view).number();
        }
    }

    private final class Adapter extends RecyclerView.Adapter<Cell> {
        @Override
        public int getItemCount() {
            return identities.length;
        }

        @Override
        public int getItemViewType(int position) {
            return kinds[position];
        }

        @Override
        public Cell onCreateViewHolder(ViewGroup parent, int kind) {
            return new Cell(StateUIHost.itemCell(view, kind));
        }

        @Override
        public void onBindViewHolder(Cell cell, int position) {
            cell.identity = identities[position];
            fit(cell.itemView);
            show(cell);
            StateUIHost.itemHeld(view, cell.number, cell.identity);
        }

        @Override
        public void onViewAttachedToWindow(Cell cell) {
            if (cell.identity != null) StateUIHost.itemShown(view, cell.number, cell.identity);
        }

        @Override
        public void onViewRecycled(Cell cell) {
            cell.identity = null;
            StateUIHost.itemLetGo(view, cell.number);
        }

        /** A cell with a view still moving is let go of all the same: it stays the Swift view's to reuse. */
        @Override
        public boolean onFailedToRecycleView(Cell cell) {
            return true;
        }
    }

    /** The room each entry keeps around it, its leading side at the start of the reading direction. */
    private final class Spacing extends ItemDecoration {
        @Override
        public void getItemOffsets(Rect room, View child, RecyclerView parent, State state) {
            int position = parent.getChildAdapterPosition(child);
            if (position == NO_POSITION || 4 * position + 3 >= insets.length) {
                room.setEmpty();
                return;
            }
            int leading = insets[4 * position];
            int trailing = insets[4 * position + 2];
            boolean rtl = getLayoutDirection() == LAYOUT_DIRECTION_RTL;
            room.set(rtl ? trailing : leading, insets[4 * position + 1], rtl ? leading : trailing, insets[4 * position + 3]);
        }
    }
}
