// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.text.Layout;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

/**
 * A bar of tabs, a tabbed view's along the bottom and a picker's alike: a button each, its picture over its words,
 * the selected one in its own color and said selected by TalkBack. A tap goes to the Swift view by its place.
 */
final class StateUITabs extends LinearLayout implements StateUIChoosing, View.OnClickListener {
    /** The words' size in scaled points unless they are given another. */
    private static final float SIZE = 12;

    private final long view;

    private int selected = -1;

    /** The colors of a tab and of the selected one; 0 for the text's own, a tab's fainter than the selected one's. */
    private int color;
    private int selectedColor;

    private float size;
    private int unit;
    private Typeface face;
    private String features;

    /** `floats` where it stands by itself, over what it covers: on the theme's floating ground, round at its ends. */
    StateUITabs(Context context, long view, boolean floats) {
        super(context);
        this.view = view;
        setOrientation(HORIZONTAL);
        // Standing at the width it asks, it asks for as many of its widest tab as it has: they share it equally.
        setMeasureWithLargestChildEnabled(true);
        if (!floats) return;
        float density = getResources().getDisplayMetrics().density;
        GradientDrawable ground = new GradientDrawable();
        ground.setColor(StateUIViews.themeColors(context, android.R.attr.colorBackgroundFloating));
        ground.setCornerRadius(28 * density);
        setBackground(ground);
        setElevation(3 * density);
    }

    @Override
    public void setOptions(
            String[] options, String[] shown, Bitmap[] pictures, int[] sides, String title, int selectedIndex,
            boolean writesSelection) {
        if (options != null) {
            removeAllViews();
            int room = Math.round(8 * getResources().getDisplayMetrics().density);
            for (int place = 0; place < options.length; place++) {
                TextView tab = new Tab(getContext(), room);
                StateUIViews.show(tab, options[place], shown[place], pictures[place], sides[place]);
                tab.setGravity(Gravity.CENTER);
                tab.setTag(place);
                tab.setEnabled(isEnabled());
                tab.setOnClickListener(this);
                addView(tab, new LayoutParams(0, LayoutParams.MATCH_PARENT, 1));
            }
        }
        if (writesSelection) selected = selectedIndex;
        style();
    }

    @Override
    public void setLook(float size, int unit, int color, Typeface face, String features, int alignment) {
        this.size = size;
        this.unit = unit;
        this.color = color;
        this.face = face;
        this.features = features;
        style();
    }

    /** The bar's color, 0 for none of its own, and the colors of a tab and of the selected one. */
    void setColors(int background, int color, int selectedColor) {
        if (background != 0) setBackgroundColor(background); else setBackground(null);
        this.color = color;
        setSelectedColor(selectedColor);
    }

    void setSelectedColor(int selectedColor) {
        this.selectedColor = selectedColor;
        style();
    }

    /** A tab: a picture before its words or after them stands with them in its middle, where TextView stands one at its edge. */
    private static final class Tab extends TextView {
        private final int room;
        private boolean settling;

        Tab(Context context, int room) {
            super(context);
            this.room = room;
            setPadding(0, room, 0, room);
        }

        @Override
        protected void onMeasure(int width, int height) {
            Drawable[] sides = getCompoundDrawablesRelative();
            int spare = 0;
            if (MeasureSpec.getMode(width) == MeasureSpec.EXACTLY && (sides[0] != null || sides[2] != null)) {
                int content = (int) Math.ceil(Layout.getDesiredWidth(getText(), getPaint()))
                        + getCompoundPaddingLeft() - getPaddingLeft() + getCompoundPaddingRight() - getPaddingRight();
                spare = Math.max(0, (MeasureSpec.getSize(width) - content) / 2);
            }
            if (getPaddingLeft() != spare) {
                settling = true;
                setPadding(spare, room, spare, room);
                settling = false;
            }
            super.onMeasure(width, height);
        }

        /** The padding a measure gives is the measure's own, and asks for no other. */
        @Override
        public void requestLayout() {
            if (!settling) super.requestLayout();
        }
    }

    /** Gives each tab its look, and marks the selected one. */
    private void style() {
        for (int place = 0; place < getChildCount(); place++) {
            TextView tab = (TextView) getChildAt(place);
            boolean marked = place == selected;
            int tint = marked && selectedColor != 0 ? selectedColor : color;
            if (size > 0) tab.setTextSize(unit, size); else tab.setTextSize(TypedValue.COMPLEX_UNIT_SP, SIZE);
            tab.setTypeface(face);
            tab.setFontFeatureSettings(features);
            tab.setTextColor(tint != 0
                    ? ColorStateList.valueOf(tint)
                    : StateUIViews.themeColors(getContext(), android.R.attr.textColorPrimary));
            StateUIViews.tint(tab, tint);
            // The selected one stands out by its color, or, where the two are given one, by the others being fainter.
            boolean told = marked || (color != 0 && selectedColor != 0 && selectedColor != color);
            tab.setAlpha((told ? 1f : 0.6f) * (isEnabled() ? 1f : 0.38f));
            tab.setSelected(marked);
        }
    }

    @Override
    public void setEnabled(boolean enabled) {
        super.setEnabled(enabled);
        for (int place = 0; place < getChildCount(); place++) getChildAt(place).setEnabled(enabled);
        style();
    }

    @Override
    public void onClick(View tab) {
        int place = (Integer) tab.getTag();
        if (place == selected) return;
        selected = place;
        style();
        StateUIHost.chose(view, place);
    }
}
