// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.os.Build;
import android.os.Bundle;
import android.view.PointerIcon;
import android.view.accessibility.AccessibilityNodeInfo;

/** The native hit area of an adjustable divider, with its range exposed to TalkBack. */
final class StateUISplitDivider extends StateUIViewGroup {
    private final long number;
    private boolean adjustable;
    private boolean vertical;
    private float minimum, maximum, value;

    StateUISplitDivider(Context context, long number) {
        super(context, number);
        this.number = number;
        setDescendantFocusability(FOCUS_BLOCK_DESCENDANTS);
        setClipChildren(true);
    }

    void setRange(boolean shown, boolean verticalLine, boolean adjustable,
                  double minimum, double maximum, double value) {
        boolean cursorChanged = this.adjustable != adjustable || this.vertical != verticalLine;
        this.adjustable = adjustable;
        this.vertical = verticalLine;
        this.minimum = (float)minimum;
        this.maximum = (float)maximum;
        this.value = (float)value;
        setVisibility(shown ? VISIBLE : GONE);
        setFocusableInTouchMode(adjustable);
        setFocusable(adjustable);
        if (cursorChanged) setPointerIcon(adjustable ? PointerIcon.getSystemIcon(getContext(), verticalLine
                ? PointerIcon.TYPE_HORIZONTAL_DOUBLE_ARROW : PointerIcon.TYPE_VERTICAL_DOUBLE_ARROW) : null);
    }

    @Override public void onInitializeAccessibilityNodeInfo(AccessibilityNodeInfo info) {
        super.onInitializeAccessibilityNodeInfo(info);
        if (adjustable) {
            info.setRangeInfo(rangeInfo());
            info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SET_PROGRESS);
        }
    }

    @SuppressWarnings("deprecation")
    private AccessibilityNodeInfo.RangeInfo rangeInfo() {
        if (Build.VERSION.SDK_INT >= 30) return new AccessibilityNodeInfo.RangeInfo(
                AccessibilityNodeInfo.RangeInfo.RANGE_TYPE_FLOAT, minimum, maximum, value);
        return AccessibilityNodeInfo.RangeInfo.obtain(
                AccessibilityNodeInfo.RangeInfo.RANGE_TYPE_FLOAT, minimum, maximum, value);
    }

    @Override public boolean performAccessibilityAction(int action, Bundle arguments) {
        if (action == AccessibilityNodeInfo.AccessibilityAction.ACTION_SET_PROGRESS.getId()) {
            if (!adjustable || arguments == null ||
                    !arguments.containsKey(AccessibilityNodeInfo.ACTION_ARGUMENT_PROGRESS_VALUE)) return false;
            return StateUIHost.dividerAdjusted(number,
                    arguments.getFloat(AccessibilityNodeInfo.ACTION_ARGUMENT_PROGRESS_VALUE));
        }
        return super.performAccessibilityAction(action, arguments);
    }
}
