// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.view.DragEvent;
import android.widget.EditText;

/**
 * A TextField or a TextEditor: the platform's own field, which takes every drag but that of a tab or a header its
 * workspace carries - that one lands where its workspace shows it would.
 */
final class StateUITextInput extends EditText {
    StateUITextInput(Context context) {
        super(context);
    }

    @Override
    public boolean onDragEvent(DragEvent event) {
        if (event.getAction() == DragEvent.ACTION_DRAG_STARTED && StateUIDrags.carriesPart(event.getClipDescription())) {
            return false;
        }
        return super.onDragEvent(event);
    }
}
