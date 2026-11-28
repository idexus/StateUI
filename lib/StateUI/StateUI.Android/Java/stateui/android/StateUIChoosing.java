// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.graphics.Typeface;

/** A Picker as Android shows it - a dropdown spinner, or a radio group of its values - written alike. */
interface StateUIChoosing {
    /**
     * The options - null where they stay - the title shown while nothing is selected, and, where `writesSelection`,
     * the selected index, -1 for none.
     */
    void setOptions(String[] options, String title, int selectedIndex, boolean writesSelection);

    /**
     * The words' size in points - 0 for the theme's - and their unit, their color - 0 for the theme's - their face,
     * their font features - null for none - and where they stand.
     */
    void setLook(float size, int unit, int color, Typeface face, String features, int alignment);
}
