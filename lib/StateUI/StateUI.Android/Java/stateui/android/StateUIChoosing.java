// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.graphics.Bitmap;
import android.graphics.Typeface;

/** Choices as Android shows them - a dropdown spinner, a radio group, a bar of tabs - written alike. */
interface StateUIChoosing {
    /**
     * The options - null where they stay - each its words, those of them it shows, its picture, null for none, and the
     * side of the words that stands on: 0 before them, 1 after, 2 over, 3 under; the title shown while nothing is
     * selected; and, where `writesSelection`, the selected index, -1 for none.
     */
    void setOptions(
            String[] options, String[] shown, Bitmap[] pictures, int[] sides, String title, int selectedIndex,
            boolean writesSelection);

    /**
     * The words' size in points - 0 for the theme's - and their unit, their color - 0 for the theme's - their face,
     * their font features - null for none - and where they stand.
     */
    void setLook(float size, int unit, int color, Typeface face, String features, int alignment);
}
