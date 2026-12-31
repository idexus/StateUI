// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.content.res.ColorStateList;
import android.graphics.Bitmap;
import android.graphics.Typeface;
import android.text.TextUtils;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.AbsListView;
import android.widget.AdapterView;
import android.widget.BaseAdapter;
import android.widget.Spinner;
import android.widget.TextView;

/**
 * A Picker: Android's dropdown spinner. Its first row is the title, which the closed field shows while
 * nothing is selected and the open list leaves out, so a selection is the row after its index.
 */
final class StateUIPicker extends Spinner implements StateUIChoosing, AdapterView.OnItemSelectedListener {
    private final long view;
    private final Rows rows = new Rows();

    private String[] options = new String[0];

    /** What the closed field shows of each option's words, and each one's picture, null for none. */
    private String[] shown = new String[0];
    private Bitmap[] pictures = new Bitmap[0];
    private int[] sides = new int[0];
    private String title = "";

    /**
     * The row the program's selection stands on. Android reports a selection as it measures or lays the spinner
     * out - the row it starts on first, then the program's - so a report of this row is an echo.
     */
    private int selectedRow;

    private boolean open;

    private float textSize;
    private int textUnit = TypedValue.COMPLEX_UNIT_SP;
    private int textColor;
    private Typeface typeface;
    private String fontFeatures;
    private int gravity = Gravity.START | Gravity.CENTER_VERTICAL;

    StateUIPicker(Context context, long view) {
        super(context, Spinner.MODE_DROPDOWN);
        this.view = view;
        setGravity(gravity);
        setAdapter(rows);
        setOnItemSelectedListener(this);
    }

    @Override
    public void setOptions(
            String[] options, String[] shown, Bitmap[] pictures, int[] sides, String title, int selectedIndex,
            boolean writesSelection) {
        if (options != null) {
            this.options = options;
            this.shown = shown;
            this.pictures = pictures;
            this.sides = sides;
        }
        this.title = title;
        rows.notifyDataSetChanged();
        if (!writesSelection) return;

        selectedRow = selectedIndex + 1;
        if (getSelectedItemPosition() != selectedRow) setSelection(selectedRow);
    }

    /**
     * The words' size in points - 0 for the theme's - and their unit, `TypedValue`'s scaled pixels where the user's
     * font scale applies to them and its density-independent ones where not; their color - 0 for the theme's -
     * their face, their font features - null for none - and where they stand.
     */
    @Override
    public void setLook(float size, int unit, int color, Typeface face, String features, int alignment) {
        textSize = size;
        textUnit = unit;
        textColor = color;
        typeface = face;
        fontFeatures = features;
        gravity = alignment | Gravity.CENTER_VERTICAL;
        setGravity(gravity);
        rows.notifyDataSetChanged();
    }

    /** Opens the list for the program; Swift tells whose the opening was. */
    void openList() {
        performClick();
    }

    @Override
    public boolean performClick() {
        boolean handled = super.performClick();
        if (!open) {
            open = true;
            StateUIHost.opened(view);
        }
        return handled;
    }

    /** The list takes the window's focus while it shows; the focus coming back is the list closing. */
    @Override
    public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (focused && open) {
            open = false;
            StateUIHost.closed(view);
        }
    }

    @Override
    public void onItemSelected(AdapterView<?> parent, View row, int position, long id) {
        if (position == selectedRow || position == 0) return;
        selectedRow = position;
        StateUIHost.chose(view, position - 1);
    }

    @Override
    public void onNothingSelected(AdapterView<?> parent) {}

    /** The title, then the options, all of one kind of row as a spinner asks. */
    private final class Rows extends BaseAdapter {
        /** A row's words' colors and an open list's row height, as the theme made them. */
        private ColorStateList madeColors;

        /** The theme's size of a row of each layout, in scaled points, read from the first one made. */
        private final java.util.HashMap<Integer, Float> madeSizes = new java.util.HashMap<>();
        private int madeHeight = ViewGroup.LayoutParams.WRAP_CONTENT;

        @Override
        public int getCount() {
            return options.length + 1;
        }

        @Override
        public Object getItem(int position) {
            return position == 0 ? title : options[position - 1];
        }

        @Override
        public long getItemId(int position) {
            return position;
        }

        @Override
        public View getView(int position, View reuse, ViewGroup parent) {
            TextView field = words(
                    reuse, parent, android.R.layout.simple_spinner_item, position, position == 0 ? title : shown[position - 1],
                    position == 0 ? 0 : sides[position - 1]);
            if (position == 0) field.setTextColor(field.getHintTextColors());
            // As wide as what it shows, which the spinner stands across the field: a picture stays with its words.
            field.getLayoutParams().width = ViewGroup.LayoutParams.WRAP_CONTENT;
            return field;
        }

        /**
         * The title's row is there, and none tall: the open list leaves it out. A list measures a row asking
         * for no height by its words, so the words are held to none.
         */
        @Override
        public View getDropDownView(int position, View reuse, ViewGroup parent) {
            // A list is read: its rows say their words whatever the field shows.
            TextView row = words(
                    reuse, parent, android.R.layout.simple_spinner_dropdown_item, position, (String) getItem(position), 0);
            boolean title = position == 0;
            row.setLayoutParams(new AbsListView.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, title ? ViewGroup.LayoutParams.WRAP_CONTENT : madeHeight));
            row.setMinHeight(0);
            row.setMaxHeight(title ? 0 : Integer.MAX_VALUE);
            return row;
        }

        private TextView words(View reuse, ViewGroup parent, int layout, int position, String shown, int side) {
            TextView row;
            if (reuse instanceof TextView) {
                row = (TextView) reuse;
            } else {
                row = (TextView) LayoutInflater.from(parent.getContext()).inflate(layout, parent, false);
                if (madeColors == null) madeColors = row.getTextColors();
                if (!madeSizes.containsKey(layout)) {
                    float one = TypedValue.applyDimension(
                            TypedValue.COMPLEX_UNIT_SP, 1, row.getResources().getDisplayMetrics());
                    madeSizes.put(layout, row.getTextSize() / one);
                }
                if (layout == android.R.layout.simple_spinner_dropdown_item && row.getLayoutParams() != null) {
                    madeHeight = row.getLayoutParams().height;
                }
            }
            StateUIViews.show(
                    row, (String) getItem(position), shown, position == 0 ? null : pictures[position - 1], side);
            row.setTextSize(textUnit, textSize > 0 ? textSize : madeSizes.get(layout));
            row.setTextColor(textColor != 0 ? ColorStateList.valueOf(textColor) : madeColors);
            row.setTypeface(typeface);
            row.setFontFeatureSettings(fontFeatures);
            row.setGravity(gravity);
            // Android's rows run their words past as a marquee, which squeezes ones that just fit and cuts them measured again.
            row.setEllipsize(TextUtils.TruncateAt.END);
            return row;
        }
    }
}
