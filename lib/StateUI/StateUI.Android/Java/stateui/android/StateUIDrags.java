// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

package stateui.android;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipDescription;
import android.content.Context;
import android.content.ContextWrapper;
import android.graphics.Point;
import android.net.Uri;
import android.view.DragAndDropPermissions;
import android.view.DragEvent;
import android.view.View;
import java.lang.ref.WeakReference;
import java.util.ArrayList;
import java.util.function.Consumer;

/**
 * A view's drags, as Android's own drag and drop: a long press starts a drag carrying the view's words as plain text,
 * its shadow the view; a view that takes drops hears a drag of plain text - or of another application's documents -
 * come, stay, go and be let go. One drag listener a view tells the host each, by the view's number, and one of the
 * window the end of a drag that began in it; the leave to read a document dropped lasts while the application runs.
 */
final class StateUIDrags {
    private StateUIDrags() {}

    // Swift: AndroidDragEvent
    static final int STARTED = 0, ENDED = 1, OVER = 2, LEFT = 3, DROPPED = 4;

    /** How far a part's drag has come: begun, moved, let go where its local surface took it, cancelled. */
    static final class Part {
        // Swift: AndroidPartDrag
        static final int BEGAN = 0, MOVED = 1, ENDED = 2, CANCELLED = 3;
    }

    /** What a part's drag carries: its kind alone, which no other view takes. */
    static final String PART = "application/x-stateui-local-value";

    /** The part whose drag is under way: its view's number, 0 for none, and its view. */
    private static long carried = 0;
    private static WeakReference<View> carriedView = new WeakReference<>(null);

    /** Where the part was let go on its surface, in pixels of the window; no number before. */
    private static float droppedX = Float.NaN, droppedY = Float.NaN;

    /** The leave to read the documents dropped, kept while the application runs. */
    private static final ArrayList<DragAndDropPermissions> granted = new ArrayList<>();

    /** The view takes words dropped where `takesWords`, documents where `takesFiles`, a part of its own where `localTarget`. */
    static void take(View view, long number, boolean takesWords, boolean takesFiles, boolean localTarget) {
        view.setOnDragListener(!takesWords && !takesFiles && !localTarget ? null
            : (target, event) -> {
                // A private value is no text and no document: its surface alone takes it.
                if (carriesPart(event.getClipDescription())) return localTarget && localDrop(target, event);
                return heard(target, number, takesWords, takesFiles, event);
            });
    }

    /**
     * Starts a drag of the view, `ended` told whether a view took what it carries. The window hears that end: Android
     * tells none to a view taken off it meanwhile, its page covered or its parent another, nor to a disabled one.
     */
    private static boolean start(View view, long number, ClipData clip, View.DragShadowBuilder shadow, Consumer<Boolean> ended) {
        // Refused, another being under way, it leaves that one its listener. Android tells the beginning in a message of its own.
        if (!view.startDragAndDrop(clip, shadow, number, 0)) return false;
        view.getRootView().setOnDragListener((target, event) -> {
            if (event.getAction() == DragEvent.ACTION_DRAG_ENDED) {
                target.setOnDragListener(null);
                ended.accept(event.getResult());
            }
            return event.getAction() == DragEvent.ACTION_DRAG_STARTED;
        });
        return true;
    }

    /**
     * Starts the drag of a private value, a finger held at (heldX, heldY) of the screen - no numbers for a press no finger
     * made, assistive technology's, which holds the view's middle - its shadow the view held there, carrying its kind
     * alone: whether it started. The view may have moved under the finger since. Its way goes to the host as pixels of the window.
     */
    static boolean startPart(View view, long number, float heldX, float heldY) {
        int[] corner = new int[2];
        view.getLocationOnScreen(corner);
        boolean held = !Float.isNaN(heldX) && !Float.isNaN(heldY);
        float x = held ? heldX - corner[0] : view.getWidth() / 2f, y = held ? heldY - corner[1] : view.getHeight() / 2f;
        ClipData kind = new ClipData("StateUI", new String[] { PART }, new ClipData.Item(""));
        View.DragShadowBuilder shadow = new View.DragShadowBuilder(view) {
            @Override public void onProvideShadowMetrics(Point size, Point touch) {
                super.onProvideShadowMetrics(size, touch);
                // Android refuses a shadow held before its own corner.
                touch.set(Math.max(0, Math.round(x)), Math.max(0, Math.round(y)));
            }
        };
        // Taken by its surface, the drag ends; let go anywhere else, or taken away, it is cancelled.
        if (!start(view, number, kind, shadow, taken -> {
            carried = 0;
            StateUIHost.partDragged(number, taken ? Part.ENDED : Part.CANCELLED, droppedX, droppedY);
        })) return false;
        carried = number;
        carriedView = new WeakReference<>(view);
        droppedX = droppedY = Float.NaN;
        int[] at = new int[2];
        view.getLocationInWindow(at);
        StateUIHost.partDragged(number, Part.BEGAN, at[0] + x, at[1] + y);
        return true;
    }

    /** The view, a local drop surface, takes a part of its own dragged over it, telling the part where it stands. */
    private static boolean localDrop(View surface, DragEvent event) {
        View part = carriedView.get();
        boolean mine = carried != 0 && part != null && within(part, surface);
        switch (event.getAction()) {
            case DragEvent.ACTION_DRAG_STARTED:
                return mine && carriesPart(event.getClipDescription());
            case DragEvent.ACTION_DRAG_LOCATION:
            case DragEvent.ACTION_DROP: {
                if (!mine) return false;
                int[] at = new int[2];
                surface.getLocationInWindow(at);
                float x = at[0] + event.getX(), y = at[1] + event.getY();
                // Let go, the part ends there: a move told now would propose anew what was never shown.
                if (event.getAction() == DragEvent.ACTION_DROP) {
                    droppedX = x;
                    droppedY = y;
                } else {
                    StateUIHost.partDragged(carried, Part.MOVED, x, y);
                }
                return true;
            }
            default:
                return mine;
        }
    }

    /** Whether `part` stands within `surface`. */
    private static boolean within(View part, View surface) {
        for (Object node = part; node instanceof View; node = ((View) node).getParent()) {
            if (node == surface) return true;
        }
        return false;
    }

    /** Starts the view's drag, carrying `words`, its shadow the view: whether it started. */
    static boolean start(View view, long number, String words) {
        ClipData carried = ClipData.newPlainText("StateUI", words);
        return start(view, number, carried, new View.DragShadowBuilder(view),
            taken -> StateUIHost.dragHeard(number, ENDED, null));
    }

    /** Whether a drag carries a part of a surface, which only a local drop surface takes. */
    static boolean carriesPart(ClipDescription carried) {
        return carried != null && carried.hasMimeType(PART);
    }

    /** Whether a drag holds documents: anything but plain text or a part. */
    private static boolean documents(ClipDescription carried) {
        if (carried == null || carriesPart(carried)) return false;
        for (int index = 0; index < carried.getMimeTypeCount(); index++) {
            if (!ClipDescription.MIMETYPE_TEXT_PLAIN.equals(carried.getMimeType(index))) return true;
        }
        return false;
    }

    /** Whether a clip holds a document by its address: a text document says plain text as its kind. */
    private static boolean holdsDocument(ClipData clip) {
        for (int index = 0; index < clip.getItemCount(); index++) {
            if (clip.getItemAt(index).getUri() != null) return true;
        }
        return false;
    }

    private static boolean heard(View view, long number, boolean takesWords, boolean takesFiles, DragEvent event) {
        boolean takes = takesWords || takesFiles;
        switch (event.getAction()) {
            case DragEvent.ACTION_DRAG_STARTED: {
                // The view takes a drag of plain text where it takes words, and of documents where it takes files.
                ClipDescription carried = event.getClipDescription();
                return (takesWords && carried != null && carried.hasMimeType(ClipDescription.MIMETYPE_TEXT_PLAIN))
                    || (takesFiles && documents(carried));
            }
            case DragEvent.ACTION_DRAG_ENTERED:
            case DragEvent.ACTION_DRAG_LOCATION:
                if (takes) StateUIHost.dragHeard(number, OVER, null);
                return true;
            case DragEvent.ACTION_DRAG_EXITED:
                if (takes) StateUIHost.dragHeard(number, LEFT, null);
                return true;
            case DragEvent.ACTION_DROP: {
                if (!takes) return false;
                ClipData carried = event.getClipData();
                if (takesFiles && carried != null && holdsDocument(carried)) {
                    dropped(view, number, carried, event);
                    return true;
                }
                CharSequence words = carried != null && carried.getItemCount() > 0 ? carried.getItemAt(0).getText() : null;
                // What holds no words is none: a text document let go on a view that takes words alone.
                if (!takesWords || words == null) {
                    StateUIHost.dragHeard(number, LEFT, null);
                    return false;
                }
                StateUIHost.dragHeard(number, DROPPED, words.toString());
                return true;
            }
            case DragEvent.ACTION_DRAG_ENDED:
                return true;
            default:
                return false;
        }
    }

    /** The documents a drop holds, told by their addresses and names once the leave to read them is asked for. */
    private static void dropped(View view, long number, ClipData carried, DragEvent event) {
        Activity activity = activity(view.getContext());
        if (activity != null) {
            DragAndDropPermissions permissions = activity.requestDragAndDropPermissions(event);
            if (permissions != null) granted.add(permissions);
        }
        ArrayList<String> addresses = new ArrayList<>();
        ArrayList<String> names = new ArrayList<>();
        for (int index = 0; index < carried.getItemCount(); index++) {
            Uri document = carried.getItemAt(index).getUri();
            if (document == null) continue;
            addresses.add(document.toString());
            names.add(StateUIFiles.name(view.getContext().getContentResolver(), document));
        }
        StateUIHost.filesDragged(number, addresses.toArray(new String[0]), names.toArray(new String[0]));
    }

    private static Activity activity(Context context) {
        while (context instanceof ContextWrapper && !(context instanceof Activity)) {
            context = ((ContextWrapper) context).getBaseContext();
        }
        return context instanceof Activity ? (Activity) context : null;
    }
}
