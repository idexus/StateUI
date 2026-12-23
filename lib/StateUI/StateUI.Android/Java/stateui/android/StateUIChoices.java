// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.graphics.Typeface;
import android.util.TypedValue;
import android.view.View;
import android.widget.RadioButton;
import android.widget.RadioGroup;

/**
 * A Picker offered as radio buttons: Android's RadioGroup, a column of them - or, offered as segments, which
 * Android has no control for, the same group in a row while it fits, which Swift decides. A check is told as a
 * selection; the program's own, which Swift writes, Swift drops.
 */
final class StateUIChoices extends RadioGroup implements StateUIChoosing, RadioGroup.OnCheckedChangeListener {
    private final long view;

    /** Each option's button's id, in order. */
    private int[] ids = new int[0];

    /** The words' size in `unit` and their color the host last gave, 0 for the platform's; their face, features. */
    private float size;
    private int unit;
    private int color;
    private Typeface face;
    private String features;

    /** The size and colors of a radio button's words as the platform gives them, read off one made bare. */
    private final float platformSize;
    private final ColorStateList platformColors;

    StateUIChoices(Context context, long view, boolean row) {
        super(context);
        this.view = view;
        setOrientation(row ? HORIZONTAL : VERTICAL);
        setOnCheckedChangeListener(this);
        RadioButton bare = new RadioButton(context);
        platformSize = bare.getTextSize();
        platformColors = bare.getTextColors();
    }

    @Override
    public void setOptions(
            String[] options, String[] shown, Bitmap[] pictures, int[] sides, String title, int selectedIndex,
            boolean writesSelection) {
        if (options != null) {
            removeAllViews();
            ids = new int[options.length];
            for (int index = 0; index < options.length; index++) {
                RadioButton button = new RadioButton(getContext());
                ids[index] = View.generateViewId();
                button.setId(ids[index]);
                // StateUI holds the selection: Android restores none of its own.
                button.setSaveEnabled(false);
                StateUIViews.show(button, options[index], shown[index], pictures[index], sides[index]);
                button.setEnabled(isEnabled());
                style(button);
                addView(button);
            }
        }
        if (!writesSelection) return;
        if (selectedIndex >= 0 && selectedIndex < ids.length) check(ids[selectedIndex]);
        else clearCheck();
    }

    @Override
    public void setLook(float size, int unit, int color, Typeface face, String features, int alignment) {
        this.size = size;
        this.unit = unit;
        this.color = color;
        this.face = face;
        this.features = features;
        for (int index = 0; index < getChildCount(); index++) style((RadioButton) getChildAt(index));
        setGravity(alignment);
    }

    /** Gives `button`'s words the look last given - the platform's size and colors where none is. */
    private void style(RadioButton button) {
        if (size > 0) button.setTextSize(unit, size);
        else button.setTextSize(TypedValue.COMPLEX_UNIT_PX, platformSize);
        if (color != 0) button.setTextColor(color);
        else button.setTextColor(platformColors);
        button.setTypeface(face);
        button.setFontFeatureSettings(features);
    }

    /** A group turned off turns its buttons off: a RadioGroup's own state reaches none of them. */
    @Override
    public void setEnabled(boolean enabled) {
        super.setEnabled(enabled);
        for (int index = 0; index < getChildCount(); index++) getChildAt(index).setEnabled(enabled);
    }

    /** Each option's width standing on its own, in pixels: what a row of them asks. */
    int[] segmentWidths() {
        int[] widths = new int[getChildCount()];
        int unbounded = MeasureSpec.makeMeasureSpec(0, MeasureSpec.UNSPECIFIED);
        for (int index = 0; index < widths.length; index++) {
            View option = getChildAt(index);
            option.measure(unbounded, unbounded);
            widths[index] = option.getMeasuredWidth();
        }
        return widths;
    }

    /** Stands the options in a row, or one above another. */
    void standInARow(boolean row) {
        int orientation = row ? HORIZONTAL : VERTICAL;
        if (getOrientation() != orientation) setOrientation(orientation);
    }

    /** The place of the option checked; -1 for none. */
    int checked() {
        int id = getCheckedRadioButtonId();
        for (int index = 0; index < ids.length; index++) if (ids[index] == id) return index;
        return -1;
    }

    @Override
    public void onCheckedChanged(RadioGroup group, int checkedId) {
        int place = checked();
        if (place >= 0) StateUIHost.chose(view, place);
    }
}
