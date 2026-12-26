// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android.test;

import android.graphics.Bitmap;
import android.graphics.drawable.BitmapDrawable;
import android.graphics.drawable.Drawable;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Adapter;
import android.widget.CompoundButton;
import android.widget.Spinner;
import android.widget.TextView;

/** A picker's options and its choice, read and made as a test asks - a spinner's, a radio group's, a bar of tabs' alike. */
public final class TestPicker {
    private TestPicker() {}

    /** The spinner's rows' words, the title's first. */
    public static String[] rows(Spinner picker) {
        Adapter adapter = picker.getAdapter();
        String[] rows = new String[adapter.getCount()];
        for (int row = 0; row < rows.length; row++) rows[row] = String.valueOf(adapter.getItem(row));
        return rows;
    }

    /** Chooses the row `row` as the user's tap on it in the open list does. */
    public static void choose(Spinner picker, int row) {
        picker.setSelection(row);
    }

    /** How the option at `place` shows: a spinner's as its closed field shows it once chosen, any other as it stands. */
    private static TextView face(ViewGroup picker, int place) {
        return picker instanceof Spinner
                ? (TextView) ((Spinner) picker).getAdapter().getView(place + 1, null, picker)
                : (TextView) picker.getChildAt(place);
    }

    private static int count(ViewGroup picker) {
        return picker instanceof Spinner ? ((Spinner) picker).getAdapter().getCount() - 1 : picker.getChildCount();
    }

    /** The words each option shows, in order; empty for one showing none. */
    public static String[] shown(ViewGroup picker) {
        String[] words = new String[count(picker)];
        for (int place = 0; place < words.length; place++) words[place] = face(picker, place).getText().toString();
        return words;
    }

    /** The words TalkBack reads each option by, in order. */
    public static String[] names(ViewGroup picker) {
        String[] words = shown(picker);
        for (int place = 0; place < words.length; place++) {
            CharSequence said = face(picker, place).getContentDescription();
            if (said != null) words[place] = said.toString();
        }
        return words;
    }

    /** Whether the option at `place` shows a picture - `picture`, the very pixels of it, or any where it is null. */
    public static boolean shows(ViewGroup picker, int place, Bitmap picture) {
        TextView face = face(picker, place);
        // A row no window laid out yet knows its start and its end, and not which side each is.
        for (Drawable[] sides : new Drawable[][] {face.getCompoundDrawablesRelative(), face.getCompoundDrawables()}) {
            for (Drawable drawn : sides) {
                if (drawn instanceof BitmapDrawable
                        && (picture == null || ((BitmapDrawable) drawn).getBitmap().sameAs(picture))) return true;
            }
        }
        return false;
    }

    /** The side of its words the picture of the option at `place` stands on, as StateUI's IconSide numbers it; -1 for none. */
    public static int side(ViewGroup picker, int place) {
        TextView face = face(picker, place);
        Drawable[] sides = face.getCompoundDrawablesRelative();
        for (int side = 0; side < sides.length; side++) {
            if (sides[side] instanceof BitmapDrawable && face.length() > 0) return side;
        }
        return -1;
    }

    /**
     * How many pixels wider the option at `place` stands than its picture beside its words, or the wider of the two over one
     * another: none where the two stand together. The closed field's is the option it shows.
     */
    public static int spare(ViewGroup picker, int place) {
        TextView face = (TextView) (picker instanceof Spinner ? ((Spinner) picker).getSelectedView() : picker.getChildAt(place));
        Drawable[] sides = face.getCompoundDrawablesRelative();
        int words = (int) Math.ceil(android.text.Layout.getDesiredWidth(face.getText(), face.getPaint()));
        for (Drawable over : new Drawable[] {sides[1], sides[3]}) {
            if (over != null) words = Math.max(words, over.getIntrinsicWidth());
        }
        return face.getWidth() - face.getCompoundPaddingLeft() - face.getCompoundPaddingRight() - words;
    }

    /** How many letters the closed field cuts of its words, as they are laid out now. */
    public static int cut(Spinner picker) {
        TextView field = (TextView) picker.getSelectedView();
        return field.getLayout() == null ? -1 : field.getLayout().getEllipsisCount(0);
    }

    /** The place of the radio button checked or the tab selected; -1 for none. */
    public static int chosen(ViewGroup group) {
        for (int place = 0; place < group.getChildCount(); place++) {
            View option = group.getChildAt(place);
            if (option instanceof CompoundButton ? ((CompoundButton) option).isChecked() : option.isSelected()) return place;
        }
        return -1;
    }

    /** Taps the option at `place` as the user does. */
    public static void tap(ViewGroup group, int place) {
        group.getChildAt(place).performClick();
    }
}
