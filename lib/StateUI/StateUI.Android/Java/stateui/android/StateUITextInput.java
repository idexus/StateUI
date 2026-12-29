// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.content.Context;
import android.view.KeyEvent;
import android.view.DragEvent;
import android.view.inputmethod.BaseInputConnection;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputConnection;
import android.view.inputmethod.InputConnectionWrapper;
import android.widget.EditText;

/**
 * A TextField or a TextEditor: the platform's own field, which takes every drag but that of a tab or a header its
 * surface carries - that one lands where its surface shows it would - and tells the Swift view of its number where
 * its selection moved.
 */
final class StateUITextInput extends EditText {
    /** The number of the Swift view; 0 while the platform's own constructor still runs. */
    private final long view;

    StateUITextInput(Context context, long view) {
        super(context);
        this.view = view;
    }

    // A soft keyboard can consume Escape before the activity sees it.
    @Override
    public boolean onKeyPreIme(int code, KeyEvent event) {
        if (code == KeyEvent.KEYCODE_ESCAPE && getParent() instanceof StateUIBar && event.hasNoModifiers()
                && BaseInputConnection.getComposingSpanStart(getText()) == -1
                && StateUIHost.keyTaken(event.getAction() == KeyEvent.ACTION_DOWN, code, 0, event.getMetaState()))
            return true;
        return super.onKeyPreIme(code, event);
    }

    /** The platform says the selection moved, by the user's hand, by typing or by the program. */
    @Override
    protected void onSelectionChanged(int start, int end) {
        super.onSelectionChanged(start, end);
        if (view != 0) {
            StateUIHost.selectionChanged(view, start, end, BaseInputConnection.getComposingSpanStart(getText()) != -1);
        }
    }

    /**
     * The input method's connection, which tells the Swift view the words as a composition ends: committed as it
     * stood, it changes no words the platform reports, and the field's bound and the caret after it are applied and
     * told then. Finishing where nothing was composed tells nothing.
     */
    @Override
    public InputConnection onCreateInputConnection(EditorInfo info) {
        InputConnection connection = super.onCreateInputConnection(info);
        if (connection == null) return null;
        return new InputConnectionWrapper(connection, true) {
            @Override
            public boolean finishComposingText() {
                boolean composing = BaseInputConnection.getComposingSpanStart(StateUITextInput.this.getText()) != -1;
                boolean finished = super.finishComposingText();
                if (view != 0 && composing) {
                    StateUIHost.textChanged(view, StateUITextInput.this.getText().toString(), false);
                }
                return finished;
            }
        };
    }

    @Override
    public boolean onDragEvent(DragEvent event) {
        if (event.getAction() == DragEvent.ACTION_DRAG_STARTED && StateUIDrags.carriesPart(event.getClipDescription())) {
            return false;
        }
        return super.onDragEvent(event);
    }
}
