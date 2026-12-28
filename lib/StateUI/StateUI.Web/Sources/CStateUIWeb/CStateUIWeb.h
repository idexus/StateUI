// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The JavaScript relay, as Swift imports it: functions the page hands the module (JavaScript/stateui-web.js).
// An element is the number the relay keeps it under; words cross as UTF-8 and their length in bytes.
// Design: docs/design/platforms/web/runtime.md#the-relay
#include <stdint.h>

#define STATEUI_WEB(name) __attribute__((import_module("stateui_web"), import_name(#name)))

/// What the page calls: a listener by its number, and a display frame at its time in milliseconds.
typedef void (*stateui_web_heard)(int32_t listener);
typedef void (*stateui_web_frame)(double time);

/// Hands the page the two functions it calls Swift through.
STATEUI_WEB(start) void stateui_web_start(stateui_web_heard heard, stateui_web_frame frame);

/// Names the keys writing no character that the relay tells by number: each of `words`, ended by a zero byte, the
/// page's name of the key whose number stands at the same place of the `count` `numbers`.
STATEUI_WEB(name_keys) void stateui_web_name_keys(const double *numbers, int32_t count, const char *words, int32_t length);

/// The page's body, where the window stands.
STATEUI_WEB(body) int32_t stateui_web_body(void);

/// Makes an element of `tag` and answers its number; `create_vector` one of SVG's.
STATEUI_WEB(create) int32_t stateui_web_create(const char *tag, int32_t length);
STATEUI_WEB(create_vector) int32_t stateui_web_create_vector(const char *tag, int32_t length);

/// Writes an SVG shape's bounds in its own space - x, y, width and height - into `into`.
STATEUI_WEB(read_shape_bounds) void stateui_web_read_shape_bounds(int32_t element, double *into);

/// Takes the element out of its parent and forgets its number.
STATEUI_WEB(release) void stateui_web_release(int32_t element);

/// Puts `child` in `parent` at `index` among its children, moving it there when it stands elsewhere.
STATEUI_WEB(insert) void stateui_web_insert(int32_t parent, int32_t child, int32_t index);

/// Takes the element out of its parent, keeping its number.
STATEUI_WEB(detach) void stateui_web_detach(int32_t element);

/// Stands the element out of its layout's flow where it is drawn, at the size it is laid out, deaf to input and out
/// of what assistive technology meets.
STATEUI_WEB(stand_out) void stateui_web_stand_out(int32_t element);

/// The element's words.
STATEUI_WEB(set_text) void stateui_web_set_text(int32_t element, const char *text, int32_t length);

/// An attribute; `remove_attribute` takes it away.
STATEUI_WEB(set_attribute) void stateui_web_set_attribute(
    int32_t element, const char *name, int32_t nameLength, const char *value, int32_t valueLength);
STATEUI_WEB(remove_attribute) void stateui_web_remove_attribute(int32_t element, const char *name, int32_t nameLength);

/// A CSS property of the element's own style; an empty value takes it away.
STATEUI_WEB(set_style) void stateui_web_set_style(
    int32_t element, const char *name, int32_t nameLength, const char *value, int32_t valueLength);

/// What a field holds - its `value`, which its attribute is not.
STATEUI_WEB(set_value) void stateui_web_set_value(int32_t element, const char *text, int32_t length);

/// What a field the user types in holds, written as words the user did not type: the field's undo steps go with
/// the words they were taken on, where the browser can drop them.
STATEUI_WEB(set_words) void stateui_web_set_words(int32_t element, const char *text, int32_t length);

/// A property of the element that is true or false - a checkbox's `checked` - and one that is a number - a range's
/// `valueAsNumber`; read back the same way.
STATEUI_WEB(set_flag) void stateui_web_set_flag(int32_t element, const char *name, int32_t length, int32_t on);
STATEUI_WEB(read_flag) int32_t stateui_web_read_flag(int32_t element, const char *name, int32_t length);
STATEUI_WEB(set_number) void stateui_web_set_number(int32_t element, const char *name, int32_t length, double value);
STATEUI_WEB(read_number) double stateui_web_read_number(int32_t element, const char *name, int32_t length);

/// Selects `length` UTF-16 units of a field's words from `start`, its caret there where `length` is 0.
STATEUI_WEB(select) void stateui_web_select(int32_t element, int32_t start, int32_t length);

/// Reads what a field holds into the relay and answers its length; `copy_read` copies it out.
STATEUI_WEB(read_value) int32_t stateui_web_read_value(int32_t element);

/// Copies what the relay read last into `into`, which holds its length.
STATEUI_WEB(copy_read) void stateui_web_copy_read(char *into);

/// Takes off whatever the relay hung for listener `listener` - on the page, on an element or in a web view's own
/// document, one it can no longer reach among them - each wait it set for it, and its record of the listener.
STATEUI_WEB(forget) void stateui_web_forget(int32_t listener);

/// Calls listener `listener` whenever the element hears the DOM event named `event`.
STATEUI_WEB(listen) void stateui_web_listen(int32_t element, const char *event, int32_t length, int32_t listener);

/// Calls listener `listener` whenever the relay hears `kind` - a `WebListenerKind` - on the element.
STATEUI_WEB(hear) void stateui_web_hear(int32_t element, int32_t kind, int32_t listener);

/// Calls listener `listener` whenever the user asks for the element's menu: a right click, or a finger held down `time`
/// milliseconds no farther than `reach` points from where it pressed.
STATEUI_WEB(listen_menu) void stateui_web_listen_menu(int32_t element, double time, double reach, int32_t listener);

/// Calls listener `listener` whenever the user holds the element down - a finger, a pen or the mouse's main button -
/// `time` milliseconds no farther than `fingerReach` points from where a finger pressed, `reach` for the others; the
/// long press's click is taken.
STATEUI_WEB(listen_long_press) void stateui_web_listen_long_press(
    int32_t element, double time, double fingerReach, double reach, int32_t listener);

/// Makes the element's long press wait `time` milliseconds.
STATEUI_WEB(long_press_time) void stateui_web_long_press_time(int32_t element, double time);

/// What the event a listener is hearing carries: 0 how many clicks it counts, 1 and 2 where the pointer is from the
/// listening element's top left corner; 3 the pointer's number, 4 and 5 where it is on the page, 6 its kind - 0 a
/// mouse, 1 a pen, 2 a touch - 7 its button; 8 a wheel's turn down, 9 whether a key made it a pinch, 10 a gesture's
/// scale; 11 and 12 the listening element's size; 13 whether a click on a label passes to its control; 14 and 15 a
/// wheel's turn across and down in pixels; 16 when the event happened, in the page's milliseconds; 17 what a wheel's
/// turn is measured in - 0 pixels, 1 lines, 2 pages - and 18 its turn across as measured.
STATEUI_WEB(event_number) double stateui_web_event_number(int32_t index);
/// The words the event being heard carries in its `detail`, read by `copy_read`: their length.
STATEUI_WEB(event_words) int32_t stateui_web_event_words(void);

/// Calls `listener` - the scroller `root`'s one, the last given - as the element and any other it watches comes
/// near its view - within half its size - or goes away: the event's number 0 is how many came or went, and after
/// it a pair each, the element's number and 1 near or 0 away.
STATEUI_WEB(watch_nearness) void stateui_web_watch_nearness(int32_t element, int32_t root, int32_t listener);

/// Shows the popover element over everything: under the element `anchor`, or beside it for `side` 1, else at (`x`,
/// `y`) in the window - kept in the window whole; `hide_popover` takes it down.
STATEUI_WEB(show_popover) void stateui_web_show_popover(
    int32_t element, int32_t anchor, double x, double y, int32_t side);
STATEUI_WEB(hide_popover) void stateui_web_hide_popover(int32_t element);

/// The `<iframe>` shows `words` as `kind` - a `WebRelay.IFrameSource` - says: an address, or a document at an address
/// of the page's own made for it, read as `read_value` is: its length, then `copy_read`; 0 for an address shown.
STATEUI_WEB(iframe_show) int32_t stateui_web_iframe_show(int32_t element, int32_t kind, const char *words, int32_t length);

/// What the page can know of the frame's document: 1 it is of the page's own site, 2 it can go back, 4 forward.
STATEUI_WEB(iframe_state) int32_t stateui_web_iframe_state(int32_t element);

/// The frame's document's address where it is of the page's site, read in two steps: its length, then `copy_read`.
STATEUI_WEB(iframe_address) int32_t stateui_web_iframe_address(int32_t element);

/// A step of the frame's own - a `WebRelay.IFrameStep`; whether it could take it.
STATEUI_WEB(iframe_step) int32_t stateui_web_iframe_step(int32_t element, int32_t step);

/// Runs the script in the frame's document: its value as JSON, read as `copy_read` reads; -1 where it could not.
STATEUI_WEB(iframe_evaluate) int32_t stateui_web_iframe_evaluate(int32_t element, const char *script, int32_t length);

/// Puts one entry of the page's own on the browser's history; `back_history` goes back over it where it stands on
/// it, 1 where it went; `listen_history` calls `listener` whenever the browser's history moves - its way back, or
/// forward, the fragment staying: a fragment's move is a link (`listen_links`) - until `forget` takes it off.
STATEUI_WEB(push_history) void stateui_web_push_history(void);
STATEUI_WEB(back_history) int32_t stateui_web_back_history(void);
STATEUI_WEB(listen_history) void stateui_web_listen_history(int32_t listener);

/// What the page stands as: 1 its tab shows, 2 it holds the keyboard; `listen_page` calls `changed` once as the
/// page starts and again as either changes, and `leaving` as the browser leaves the page.
STATEUI_WEB(page_state) int32_t stateui_web_page_state(void);
STATEUI_WEB(listen_page) void stateui_web_listen_page(int32_t changed, int32_t leaving);

/// A link into the application: `listen_links` calls `listener` once as the page starts and again as the fragment of
/// its address changes; `page_link` is the address where it carries a fragment, read as `copy_read` reads - none
/// otherwise.
STATEUI_WEB(listen_links) void stateui_web_listen_links(int32_t listener);
STATEUI_WEB(page_link) int32_t stateui_web_page_link(void);

/// `listen_focus` calls `listener` each time the focus comes into an element of the page.
STATEUI_WEB(listen_focus) void stateui_web_listen_focus(int32_t listener);
/// The application's `stateui.json` beside the page, its length answered and its bytes read by `copy_read`.
STATEUI_WEB(application_file) int32_t stateui_web_application_file(void);

/// Calls the act `name` of the application's own scripts - `StateUI.acts` - with the words, and `listener` once its
/// promise settles: the event's number 0 is 1 kept, 0 broken, and `script_words` reads what it gave, or why.
STATEUI_WEB(call_script) void stateui_web_call_script(
    const char *name, int32_t length, const char *words, int32_t wordsLength, int32_t listener);
STATEUI_WEB(script_words) int32_t stateui_web_script_words(void);

/// Calls `listener` each time the application's scripts tell `name` - `StateUI.tell` - the last told first, the
/// words read by `script_words`.
STATEUI_WEB(listen_script) void stateui_web_listen_script(const char *name, int32_t length, int32_t listener);

/// Calls the element's own method `name`, with nothing.
STATEUI_WEB(call_method) void stateui_web_call_method(int32_t element, const char *name, int32_t length);

/// Shows the `<dialog>` element over the page, which takes no input but it until it closes; `close_modal` closes it.
STATEUI_WEB(show_modal) void stateui_web_show_modal(int32_t element);
STATEUI_WEB(close_modal) void stateui_web_close_modal(int32_t element);

/// Scrolls the element into its scrollers' view, standing as `anchor` says: 0 at the start, 1 the middle, 2 the end,
/// 3 the nearest edge.
STATEUI_WEB(scroll_into_view) void stateui_web_scroll_into_view(int32_t element, int32_t alignment);

/// The pointer of the event being heard goes on telling the element, wherever it moves, until it lets go.
STATEUI_WEB(capture_pointer) void stateui_web_capture_pointer(int32_t element);

/// The pointer of the press being heard goes on telling the element until it lets go, unless the press went down
/// on a control inside it, whose press it is.
STATEUI_WEB(capture_press) void stateui_web_capture_press(int32_t element);

/// The event being heard no longer does what the page would do with it: scroll, zoom, select.
STATEUI_WEB(take_event) void stateui_web_take_event(void);

/// Whether the page stands on one of Apple's platforms, whose shortcuts Command takes.
STATEUI_WEB(apple) int32_t stateui_web_apple(void);
STATEUI_WEB(narrow_page) int32_t stateui_web_narrow_page(void);
STATEUI_WEB(after_motion) void stateui_web_after_motion(int32_t element, int32_t listener);
STATEUI_WEB(scrolls_under) int32_t stateui_web_scrolls_under(int32_t element);

/// Calls listener `listener` whenever the element's size changes - one listener an element: a second call takes the
/// first's place.
STATEUI_WEB(observe_size) void stateui_web_observe_size(int32_t element, int32_t listener);
/// 1 where the browser lays the element out - it stands in the page, in no element shown as nothing - else 0.
STATEUI_WEB(is_laid_out) int32_t stateui_web_is_laid_out(int32_t element);
/// 1 where the popover stands in the page closed, else 0.
STATEUI_WEB(is_closed_popover) int32_t stateui_web_is_closed_popover(int32_t element);
/// 1 where the press under way took down the popover, or the one standing by the element, else 0.
STATEUI_WEB(press_closed) int32_t stateui_web_press_closed(int32_t element);
/// Tells the popover's listeners once more, a task later, that it closed.
STATEUI_WEB(tell_closed) void stateui_web_tell_closed(int32_t element);
/// 1 where the style sheet stands the element out of its parent's flow, over its siblings - absolutely - else 0.
STATEUI_WEB(stands_over) int32_t stateui_web_stands_over(int32_t element);
/// 1 where a bar's buttons and title stand over one another or beyond its edges, else 0.
STATEUI_WEB(crowded) int32_t stateui_web_crowded(int32_t element);
/// Moves the element from `dx`, `dy` points off its place to it, as the sidebar slides; nothing where the user asks
/// for less motion.
STATEUI_WEB(slide_from) void stateui_web_slide_from(int32_t element, double dx, double dy);

/// Writes the element's box on the page - x, y, width and height from the page's top left - into `into`.
STATEUI_WEB(read_box) void stateui_web_read_box(int32_t element, double *into);

/// Writes the element's size in its layout, before any transform, into `into`: width, height.
STATEUI_WEB(read_size) void stateui_web_read_size(int32_t element, double *into);

/// Writes the element's own size offered `width` and `height` - each not a number for all its content takes - into
/// `into`: width, height. The element is laid out so for the read alone.
STATEUI_WEB(read_fitting) void stateui_web_read_fitting(int32_t element, double width, double height, double *into);

/// Where each child of `count` pairs `(layout, child)` stands in its layout, before any transform: four numbers a
/// child - from the layout's top left, then its size - and four NaN for one the page lays out nowhere; a pair whose
/// child is its layout reads the layout's own size.
STATEUI_WEB(read_places) void stateui_web_read_places(const int32_t *pairs, int32_t count, double *into);

/// Writes how far the element is scrolled into `into`: across, down.
STATEUI_WEB(read_scroll) void stateui_web_read_scroll(int32_t element, double *into);

/// Scrolls the element to `x` across and `y` down at once.
STATEUI_WEB(scroll_to) void stateui_web_scroll_to(int32_t element, double x, double y);

/// The document's title, which the browser shows on the tab.
STATEUI_WEB(set_title) void stateui_web_set_title(const char *text, int32_t length);

/// The color the page wears under its window, kept in the browser for the page's next start under the system's
/// light or dark; empty for none.
STATEUI_WEB(keep_page_color) void stateui_web_keep_page_color(const char *text, int32_t length);

/// The site's name the page's head gives - its `application-name` - read in two steps: its length in bytes, then
/// `copy_read`; 0 where the head gives none.
STATEUI_WEB(site_name) int32_t stateui_web_site_name(void);

/// Asks for one display frame.
STATEUI_WEB(request_frame) void stateui_web_request_frame(void);

/// Calls Swift once, after `milliseconds`, in place of the call asked for before.
STATEUI_WEB(wake_after) void stateui_web_wake_after(double milliseconds);

/// The page's time, in milliseconds on one monotonic clock.
STATEUI_WEB(now) double stateui_web_now(void);

/// Whether the user's system is in its dark appearance; `listen_appearance` calls `listener` when it turns.
STATEUI_WEB(prefers_dark) int32_t stateui_web_prefers_dark(void);

/// Shows the page in `theme`, a `Theme`.
STATEUI_WEB(use_theme) void stateui_web_use_theme(int32_t theme);
STATEUI_WEB(use_accent_color) void stateui_web_use_accent_color(int32_t argb, int32_t has);

STATEUI_WEB(accent_color) int32_t stateui_web_accent_color(void);

/// The color the page writes words in where none is given, as ARGB.
STATEUI_WEB(words_color) int32_t stateui_web_words_color(void);
STATEUI_WEB(listen_appearance) void stateui_web_listen_appearance(int32_t listener);

/// The user's locale as the browser has it, its words a zero byte apart (`WebEnvironment.locale`), read in two steps:
/// their length, then `copy_read`; `listen_locale` calls `listener` whenever the user's languages change.
STATEUI_WEB(locale_words) int32_t stateui_web_locale_words(void);
STATEUI_WEB(listen_locale) void stateui_web_listen_locale(int32_t listener);

/// Calls `listener` whenever the screen's density turns: as many device pixels to a CSS pixel as before no more.
STATEUI_WEB(listen_density) void stateui_web_listen_density(int32_t listener);

/// The smallest width of the screen in CSS pixels where its user points by touch; 0 where by a mouse or a pen.
STATEUI_WEB(touch_screen) double stateui_web_touch_screen(void);

/// The visible part of the page against the page's own viewport, `part` by part: 0 the viewport's height, 1 the
/// visible part's top in it, 2 its height, 3 its scale; `listen_viewport` calls `listener` as the visible part moves.
STATEUI_WEB(viewport_part) double stateui_web_viewport_part(int32_t part);
STATEUI_WEB(listen_viewport) void stateui_web_listen_viewport(int32_t listener);

/// Has the foot of the page's safe area keep clear of a keyboard `height` CSS pixels tall.
STATEUI_WEB(use_keyboard) void stateui_web_use_keyboard(double height);

/// Whether the user asked for less motion.
STATEUI_WEB(reduces_motion) int32_t stateui_web_reduces_motion(void);

/// Whether the user asked for more contrast; `listen_accessibility` calls `listener` when it, or less motion, turns.
STATEUI_WEB(prefers_more_contrast) int32_t stateui_web_prefers_more_contrast(void);
STATEUI_WEB(listen_accessibility) void stateui_web_listen_accessibility(int32_t listener);

/// Calls `listener` whenever the browser's font size, which words in rems follow, changes.
STATEUI_WEB(listen_text_size) void stateui_web_listen_text_size(int32_t listener);

/// Draws a canvas's drawing on the `<canvas>` element, sized to its room at the screen's own density: `count`
/// numbers of operations (WebCanvasDrawing.swift), and the words they write, each ended by a zero byte.
STATEUI_WEB(draw_canvas) void stateui_web_draw_canvas(
    int32_t element, const double *numbers, int32_t count, const char *words, int32_t length);

/// One file to open, or several, of the extensions `accept` lists (".txt,.md"), any where it lists none; `listener`
/// hears the answer once: event 1 kept, 0 broken, and `file_words` reads each file chosen - its number, then its
/// name - or why it broke.
STATEUI_WEB(open_files) void stateui_web_open_files(
    int32_t several, const char *accept, int32_t length, int32_t listener);

/// A place to save `contents` in, `name` suggested and the kinds offered - each its caption, then its extensions
/// apart by spaces - answered as `open_files` answers: the file saved, none where the user cancelled.
STATEUI_WEB(save_file) void stateui_web_save_file(
    const char *name, int32_t nameLength, const char *kinds, int32_t kindsLength,
    const uint8_t *contents, int32_t length, int32_t listener);

/// Reads the file - whole for a negative `maximum`, else its first `maximum` bytes: `listener` hears event 1 and its
/// length, the bytes read by `copy_read`, or 0 and why.
STATEUI_WEB(read_file) void stateui_web_read_file(int32_t file, int32_t maximum, int32_t listener);

/// What a file's act answered last, read by `copy_read`: its length.
STATEUI_WEB(file_words) int32_t stateui_web_file_words(void);

/// Sends a request with the browser's `fetch` - the headers as names and values a unit separator apart - against the
/// page's address: `listener` hears event 1 and the status, the headers and the body read by `request_words` and
/// `request_body`, or 0 and why, read by `request_words`.
STATEUI_WEB(send_request) void stateui_web_send_request(
    const char *address, int32_t addressLength, const char *method, int32_t methodLength, const char *headers,
    int32_t headersLength, const uint8_t *body, int32_t bodyLength, int32_t listener);

/// Stops the request `listener` waits for, through its `AbortController`: the listener hears event 0 and why.
STATEUI_WEB(cancel_request) void stateui_web_cancel_request(int32_t listener);

/// The answered request's headers, or why none came, read by `copy_read`: its length.
STATEUI_WEB(request_words) int32_t stateui_web_request_words(void);

/// The answered request's body, read by `copy_read`: its length.
STATEUI_WEB(request_body) int32_t stateui_web_request_body(void);

/// Opens the file, or the address, in a window of its own; `listener` hears event 1 where the browser opened one.
STATEUI_WEB(launch_file) void stateui_web_launch_file(int32_t file, int32_t listener);
STATEUI_WEB(launch_address) void stateui_web_launch_address(const char *address, int32_t length, int32_t listener);

/// The element's drags: it carries the words as plain text where `draggable`, takes a drag of plain text where `takes`
/// and of files from the system where `files`; `listener` hears event 0 started, 1 ended, 2 over, 3 left, 4 dropped
/// words, 5 dropped files - the words, or the files as `file_words` says them, read by `drag_words`, their length,
/// then `copy_read`. A value of the application's, `part`, carries its kind alone: event 6 began, 7 moved, 8 let go where its
/// surface took it, 9 cancelled, each with where the pointer stands in the viewport, across and down, as numbers 1 and 2 -
/// an end where it stood last, as it began or over its surface.
STATEUI_WEB(offer_drag) void stateui_web_offer_drag(
    int32_t element, const char *words, int32_t length, int32_t draggable, int32_t takes, int32_t files, int32_t part,
    int32_t listener);
/// The element, a local drop surface, takes a part of its own dragged over it: `offer_drag`'s part, told its way.
STATEUI_WEB(take_parts) void stateui_web_take_parts(int32_t element, int32_t taking);
/// The surface owning the part `element` drags, as the host layer says; 0 for none, which no surface takes.
STATEUI_WEB(part_owner) void stateui_web_part_owner(int32_t element, int32_t owner);
/// The surface's proposal refuses its part where it is dragged now (`refusing`), or takes it: the drop it shows.
STATEUI_WEB(refuse_parts) void stateui_web_refuse_parts(int32_t element, int32_t refusing);
STATEUI_WEB(drag_words) int32_t stateui_web_drag_words(void);

/// The local day and time of day into `into`: year, month, day, hour, minute, second, millisecond.
STATEUI_WEB(local_date_time) void stateui_web_local_date_time(double *into);

/// How far the zone named - the local one for none - is from UTC at noon on the day - now for a year of 0 - in
/// minutes; NaN for a zone the browser does not know.
STATEUI_WEB(utc_offset) double stateui_web_utc_offset(
    const char *zone, int32_t length, int32_t year, int32_t month, int32_t day);

/// How many seconds the device's zone stands from UTC at `second` since 1970; not a number where the browser cannot say.
STATEUI_WEB(utc_offset_at) double stateui_web_utc_offset_at(double second);

/// Tells a screen reader the words, through the page's polite live region.
STATEUI_WEB(announce) void stateui_web_announce(const char *words, int32_t length);

/// Offers the words and the address - a length of -1 for one not given - to the browser's share sheet, `listener` told
/// once it answers: event 1 and "1" shared or "0" cancelled, or 0 and why not, each read by `file_words`.
STATEUI_WEB(share) void stateui_web_share(const char *words, int32_t wordsLength, const char *address, int32_t addressLength,
                                          int32_t listener);

/// Puts the words on the browser's clipboard; `clipboard_read` tells `listener` once the browser answers: event 1
/// and the words it holds, or 0 and why not, each read by `file_words`.
STATEUI_WEB(clipboard_write) void stateui_web_clipboard_write(const char *words, int32_t length, int32_t listener);
STATEUI_WEB(clipboard_read) void stateui_web_clipboard_read(int32_t listener);

/// Takes the focus off the field holding it, whose on-screen keyboard goes with it; whether one held it.
STATEUI_WEB(blur_field) int32_t stateui_web_blur_field(void);

/// Does an Edit menu's own entry - undo 0, redo 1, cut 2, copy 3, paste 4, delete 5, select all 6 - to the field the
/// user last typed into, which takes the focus back.
STATEUI_WEB(edit) void stateui_web_edit(int32_t command);

/// Puts the focus on the element, or the first in it that takes it; whether the element or one in it holds it.
STATEUI_WEB(begin_move) int32_t stateui_web_begin_move(int32_t element);
STATEUI_WEB(finish_move) void stateui_web_finish_move(int32_t element, int32_t available);

STATEUI_WEB(focus) int32_t stateui_web_focus(int32_t element);

/// Takes the focus off the element or the one in it holding it.
STATEUI_WEB(unfocus) void stateui_web_unfocus(int32_t element);

/// Whether the element, or one in it, holds the focus.
STATEUI_WEB(holds_focus) int32_t stateui_web_holds_focus(int32_t element);

/// What the browser keeps under the key for this page's site, read in two steps: its length in bytes, then
/// `copy_read`; `store` keeps the words in its place, and answers whether it could.
STATEUI_WEB(stored) int32_t stateui_web_stored(const char *key, int32_t length);
STATEUI_WEB(store) int32_t stateui_web_store(const char *key, int32_t keyLength, const char *words, int32_t length);
/// The files the page says the application's `Images` hold, a name a line, read in two steps: their length in bytes -
/// -1 where the page says none - then `copy_read`.
STATEUI_WEB(pictures) int32_t stateui_web_pictures(void);
