// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CGTKTesting
import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What GTK holds of a member, read from the widget: a field's words and keys, a text's runs, a font as GTK's own
/// style gives it, a scroller's adjustments, a tab's page, and what assistive technology meets - each through GTK's
/// own reading of it.
/// Design: docs/design/host/conformance.md#the-driver
extension GTKDriver {
    /// The kind Orca meets `element` as: the accessible role GTK gives the widget it presents, in StateUI's names.
    func metRole(_ element: MountedElement) throws -> AccessibilityRole? {
        guard let view = (element.native as? GTKElement)?.view else { throw DriverCannot("read the kind \(element.type.name) is met as") }
        return switch gtk_accessible_get_accessible_role(view.presentedControl.opaque) {
        case GTK_ACCESSIBLE_ROLE_IMG: .image
        case GTK_ACCESSIBLE_ROLE_BUTTON: .button
        case GTK_ACCESSIBLE_ROLE_LINK: .link
        case GTK_ACCESSIBLE_ROLE_CHECKBOX, GTK_ACCESSIBLE_ROLE_SWITCH, GTK_ACCESSIBLE_ROLE_TOGGLE_BUTTON: .toggle
        case GTK_ACCESSIBLE_ROLE_SLIDER, GTK_ACCESSIBLE_ROLE_SPIN_BUTTON: .adjustable
        case GTK_ACCESSIBLE_ROLE_LABEL: .text
        default: nil
        }
    }

    /// What `element` holds of `property`, read from its widget; nil for a member this does not read.
    func reads(_ property: PropertyKey, on element: MountedElement, view: GTKView?) -> MemberValue?? {
        if property == .isFontAutoScalingEnabled { return scalesHolds(element, view) }
        if element.type == .textSpan { return spanHolds(property, element) }
        if let assisted = accessibilityHolds(property, element, view) { return assisted }
        if property == .keyboardShortcut, let shortcut = (view as? GTKButtonView)?.shortcutForTesting {
            return .some(GTKShortcuts.shortcut(keyval: shortcut.keyval, modifiers: shortcut.modifiers)?.memberValue)
        }
        if property == ButtonContract.role.token, let button = view as? GTKButtonView {
            // As the classes libadwaita draws a role by; the way out wears none, its Escape its only mark.
            let has = { (name: String) in gtk_widget_has_css_class(button.widget, name) != 0 }
            if has("suggested-action") { return .some(ButtonRole.primary.memberValue) }
            if has("destructive-action") { return .some(ButtonRole.destructive.memberValue) }
            let shortcut = button.shortcutForTesting.flatMap { GTKShortcuts.shortcut(keyval: $0.keyval, modifiers: $0.modifiers) }
            return .some(shortcut == KeyboardShortcut(.escape, modifiers: []) ? ButtonRole.cancel.memberValue : MemberValue.nothing)
        }
        if property == .tooltip {
            return .some(view.flatMap { gtk_widget_get_tooltip_text($0.widget) }.map { String(cString: $0) }?.memberValue)
        }
        if property == PageElementContract.title.token, let tab = tabFace(of: element) { return .some(tab.words.memberValue) }
        if property == .icon, let tab = tabFace(of: element) {
            return .some(ShownPictures.named([tab.picture], as: element.value(.icon).map { .values([$0]) }).values?.first)
        }
        switch view {
        case let field as GTKTextFieldView: return fieldHolds(property, field)
        case let editor as GTKTextEditorView: return editorHolds(property, editor)
        case let text as GTKTextualView: return labelHolds(property, text.label.opaque, text.label)
        case let button as GTKButtonView: return button.captionLabel.flatMap { labelHolds(property, $0, button.widget) }
        case let check as GTKCheckBoxView: return Self.label(in: check.widget).flatMap { labelHolds(property, $0.opaque, $0) }
        case let button as GTKToggleButtonView:
            return Self.label(in: button.widget).flatMap { labelHolds(property, $0.opaque, $0) }
        case let toggle as GTKSwitchView: return labelHolds(property, toggle.caption.opaque, toggle.caption)
        case let picker as GTKPickerView: return Self.label(in: picker.widget).flatMap { wordsHolds(property, $0) }
        case let picker as GTKPopoverPickerView: return wordsHolds(property, picker.label)
        case let stepper as GTKStepperView: return stepperHolds(property, stepper)
        case let scroll as GTKScrollView: return scrollHolds(property, scroll)
        case let tabs as GTKTabView where property == .selectedTab: return Self.shownTab(of: tabs).map(\.memberValue)
        case _ where property == .showsNavigationBar && element.type == .page:
            return (try? bars(of: element)).map { (adw_toolbar_view_get_reveal_top_bars($0.widget.opaque) != 0).memberValue }
        case _ where property == .showsTitle && element.type == .page:
            return (try? bars(of: element)).map { (gtk_widget_get_visible($0.titleWidget) != 0).memberValue }
        // Where the header bar stands the title, as drawn.
        case _ where property == .titlePosition && element.type == .page:
            return (try? bars(of: element)).map {
                (Self.standsAtStart($0.titleWidget, on: $0.header) ? TitlePosition.start : .automatic).memberValue
            }
        case _ where property == .showsCloseButton && element.type == .page:
            return (try? bars(of: element)).map {
                (adw_header_bar_get_show_end_title_buttons($0.header.opaque) != 0).memberValue
            }
        case _ where property == .showsBackButton && element.type == .page:
            return (try? bars(of: element)).map { (adw_header_bar_get_show_back_button($0.header.opaque) != 0).memberValue }
        case let layout as GTKLayoutView: return layoutHolds(property, layout)
        default: return nil
        }
    }

    // MARK: - Fields

    private func fieldHolds(_ property: PropertyKey, _ field: GTKTextFieldView) -> MemberValue?? {
        let editable = field.widget.opaque
        let words = UnsafeMutablePointer<GtkText>(gtk_editable_get_delegate(editable))!
        switch property {
        case .placeholder: return .some(gtk_text_get_placeholder_text(words).map { String(cString: $0).memberValue })
        // GTK counts in Unicode scalars; the characters they cover are read back
        // (`InputWordsArithmetic.characterSelection`).
        case .selection:
            let words = gtk_editable_get_text(editable).map { String(cString: $0) } ?? ""
            var (start, end): (Int32, Int32) = (0, 0)
            _ = gtk_editable_get_selection_bounds(editable, &start, &end)
            let selection = InputWordsArithmetic.characterSelection(scalarStart: Int(start), length: Int(end - start),
                in: words)
            return TextSelection(start: selection.start, count: selection.length).memberValue
        case .isReadOnly: return (gtk_editable_get_editable(editable) == 0).memberValue
        case .isPassword: return (gtk_text_get_visibility(words) == 0).memberValue
        case .horizontalTextAlignment: return Self.alignment(gtk_editable_get_alignment(editable)).memberValue
        case .isSpellCheckEnabled, .isTextPredictionEnabled, .inputPurpose:
            return Self.traits(property, gtk_text_get_input_hints(words), gtk_text_get_input_purpose(words))
        default: return wordsHolds(property, field.widget)
        }
    }

    private func editorHolds(_ property: PropertyKey, _ editor: GTKTextEditorView) -> MemberValue?? {
        guard let found = GTKTestHost.descendants(of: editor.widget).first(where: {
            GTKTestHost.holds($0, gtk_text_view_get_type())
        }) else { return nil }
        let text = found.of(GtkTextView.self)
        guard let buffer = gtk_text_view_get_buffer(text) else { return nil }
        switch property {
        case .placeholder:
            let placeholder = GTKTestHost.descendants(of: editor.widget).first {
                gtk_widget_has_css_class($0, GTKTextEditorView.placeholderClass) != 0
            }
            return .some(placeholder.map { String(cString: gtk_label_get_text($0.opaque)) }.flatMap {
                $0.isEmpty ? nil : $0.memberValue
            })
        // GTK counts in Unicode scalars; the characters they cover are read back.
        case .selection:
            var (first, last) = (GtkTextIter(), GtkTextIter())
            gtk_text_buffer_get_bounds(buffer, &first, &last)
            let text = gtk_text_buffer_get_text(buffer, &first, &last, 0)
            defer { g_free(text) }
            let words = text.map { String(cString: $0) } ?? ""
            var (start, end) = (GtkTextIter(), GtkTextIter())
            _ = gtk_text_buffer_get_selection_bounds(buffer, &start, &end)
            let (from, to) = (Int(gtk_text_iter_get_offset(&start)), Int(gtk_text_iter_get_offset(&end)))
            let selection = InputWordsArithmetic.characterSelection(scalarStart: from, length: to - from, in: words)
            return TextSelection(start: selection.start, count: selection.length).memberValue
        case .isReadOnly: return (gtk_text_view_get_editable(text) == 0).memberValue
        case .horizontalTextAlignment:
            let justified = gtk_text_view_get_justification(text)
            let alignment: TextAlignment = justified == GTK_JUSTIFY_CENTER ? .center : justified == GTK_JUSTIFY_RIGHT ? .end : .start
            return alignment.memberValue
        case .isSpellCheckEnabled, .isTextPredictionEnabled, .inputPurpose:
            return Self.traits(property, gtk_text_view_get_input_hints(text), gtk_text_view_get_input_purpose(text))
        default:
            return wordsHolds(property, found)
        }
    }

    /// What typing is given, as GTK tells the input method: spell checking and prediction, and the purpose they and
    /// the keys say together.
    private static func traits(_ property: PropertyKey, _ hints: GtkInputHints, _ purpose: GtkInputPurpose) -> MemberValue? {
        let has = { (hint: GtkInputHints) in hints.rawValue & hint.rawValue != 0 }
        switch property {
        case .isSpellCheckEnabled: return has(GTK_INPUT_HINT_SPELLCHECK).memberValue
        case .isTextPredictionEnabled: return has(GTK_INPUT_HINT_WORD_COMPLETION).memberValue
        default:
            let read: InputPurpose = switch purpose {
            case GTK_INPUT_PURPOSE_EMAIL: .email
            case GTK_INPUT_PURPOSE_NUMBER: .numeric
            case GTK_INPUT_PURPOSE_PHONE: .telephone
            case GTK_INPUT_PURPOSE_URL: .url
            default:
                has(GTK_INPUT_HINT_EMOJI) ? .chat
                    : has(GTK_INPUT_HINT_UPPERCASE_SENTENCES) ? .text
                    : has(GTK_INPUT_HINT_NO_SPELLCHECK) && !has(GTK_INPUT_HINT_WORD_COMPLETION) ? .plain : .automatic
            }
            return read.memberValue
        }
    }

    // MARK: - The desktop's text scale

    /// Whether `element`'s words grow with the desktop's text scale: how tall they stand where it is doubled, beside
    /// how tall they stand now - a span's run in its label, else the widget.
    private func scalesHolds(_ element: MountedElement, _ view: GTKView?) -> MemberValue?? {
        if element.type == .textSpan {
            guard let (label, start, _) = Self.run(of: element) else { return nil }
            return Self.grows(GTKWidget(label)) {
                var place = PangoRectangle()
                pango_layout_index_to_pos(gtk_label_get_layout(label), Int32(start), &place)
                return Double(place.height) / Double(PANGO_SCALE)
            }.memberValue
        }
        guard let widget = view?.widget else { return nil }
        // An editor's box keeps its height; its text view's words are measured.
        let words = view is GTKTextEditorView
            ? GTKTestHost.descendants(of: widget).first { GTKTestHost.holds($0, gtk_text_view_get_type()) } ?? widget
            : widget
        return Self.grows(widget) {
            var natural: Int32 = 0
            gtk_widget_measure(words, GTK_ORIENTATION_VERTICAL, -1, nil, &natural, nil, nil)
            return Double(natural)
        }.memberValue
    }

    /// Whether what `height` measures grows as the desktop's text scale doubles - its own given back after.
    private static func grows(_ widget: GTKWidget, _ height: () -> Double) -> Bool {
        let standing = height()
        let dots = desktopDots
        desktopDots = dots * 2
        GTKTestHost.pump(0.05)
        defer {
            desktopDots = dots
            GTKTestHost.pump(0.05)
        }
        return height() > standing + 0.5
    }

    /// The desktop's dots an inch, in GTK's 1024ths - what GNOME's text scale writes.
    private static var desktopDots: Int32 {
        get {
            var value = GValue()
            g_value_init(&value, g_type_from_name("gint"))
            defer { g_value_unset(&value) }
            g_object_get_property(UnsafeMutablePointer<GObject>(gtk_settings_get_default()), "gtk-xft-dpi", &value)
            let dots = g_value_get_int(&value)
            return dots > 0 ? dots : 96 * 1024
        }
        set {
            var value = GValue()
            g_value_init(&value, g_type_from_name("gint"))
            defer { g_value_unset(&value) }
            g_value_set_int(&value, newValue)
            g_object_set_property(UnsafeMutablePointer<GObject>(gtk_settings_get_default()), "gtk-xft-dpi", &value)
        }
    }

    // MARK: - Words

    /// The words' color and font GTK's style gives `widget`.
    private func wordsHolds(_ property: PropertyKey, _ widget: GTKWidget) -> MemberValue?? {
        guard let description = pango_context_get_font_description(gtk_widget_get_pango_context(widget)) else {
            return nil
        }
        switch property {
        case .textColor: return Self.color(of: widget).memberValue
        case .fontSize: return (Double(pango_font_description_get_size(description)) / Double(PANGO_SCALE)).memberValue
        case .fontFamily: return .some(pango_font_description_get_family(description).map { Name(String(cString: $0)).memberValue })
        case .fontWeight:
            return FontWeight(nearest: Double(pango_font_description_get_weight(description).rawValue)).memberValue
        case .fontAttributes:
            var attributes: FontAttributes = []
            if pango_font_description_get_style(description) == PANGO_STYLE_ITALIC { attributes.insert(.italic) }
            if Self.tabularDigits(widget) { attributes.insert(.monospacedDigits) }
            return attributes.memberValue
        default: return nil
        }
    }

    /// Whether `widget` draws every digit as wide as the others, where GTK lets it be read: a label's layout, which
    /// takes its style's features; a field's words' own attributes; the tags over an editor's first words.
    private static func tabularDigits(_ widget: GTKWidget) -> Bool {
        if GTKTestHost.holds(widget, gtk_label_get_type()) {
            return PangoRun(pango_layout_get_attributes(gtk_label_get_layout(widget.opaque)), at: 0).tabularDigits == true
        }
        if GTKTestHost.holds(widget, gtk_editable_get_type()) {
            let words = UnsafeMutablePointer<GtkText>(gtk_editable_get_delegate(widget.opaque))
            return PangoRun(gtk_text_get_attributes(words), at: 0).tabularDigits == true
        }
        guard GTKTestHost.holds(widget, gtk_text_view_get_type()),
              let buffer = gtk_text_view_get_buffer(widget.of(GtkTextView.self))
        else { return false }
        var start = GtkTextIter()
        gtk_text_buffer_get_start_iter(buffer, &start)
        let tags = gtk_text_iter_get_tags(&start)
        defer { g_slist_free(tags) }
        var (each, tabular) = (tags, false)
        while let node = each {
            var features = GValue()
            g_value_init(&features, g_type_from_name("gchararray"))
            g_object_get_property(node.pointee.data.assumingMemoryBound(to: GObject.self), "font-features", &features)
            if let said = g_value_get_string(&features), PangoRun.tabular(String(cString: said)) { tabular = true }
            g_value_unset(&features)
            each = node.pointee.next
        }
        return tabular
    }

    /// What a text holds: its runs' look over all its words, its lines and where they stand.
    private func labelHolds(_ property: PropertyKey, _ label: OpaquePointer, _ widget: GTKWidget) -> MemberValue?? {
        let run = PangoRun(gtk_label_get_attributes(label), at: 0)
        switch property {
        case .lineBreak: return Self.lineBreak(of: label).memberValue
        case .maximumLines:
            let lines = gtk_label_get_lines(label)
            return .some(gtk_label_get_wrap(label) != 0 && lines > 0 ? Int(lines).memberValue : nil)
        case .horizontalTextAlignment: return Self.alignment(gtk_label_get_xalign(label)).memberValue
        case .verticalTextAlignment: return VerticalTextAlignment(rawValue: Self.alignment(gtk_label_get_yalign(label)).rawValue)?.memberValue
        case .isSelectable: return (gtk_label_get_selectable(label) != 0).memberValue
        case .letterSpacing: return run.holds(property) ?? 0.0.memberValue
        case LanguageElementContract.language.token: return .some(run.holds(property))
        case .lineHeight, .textDecorations, .fontSize, .fontWeight, .fontAttributes, .fontFamily, .textColor:
            if let held = run.holds(property) { return held }
            return wordsHolds(property, widget)
        default: return nil
        }
    }

    /// What a span of a text holds: its words, and the look its run of them wears.
    private func spanHolds(_ property: PropertyKey, _ span: MountedElement) -> MemberValue?? {
        guard let (label, start, end) = Self.run(of: span) else { return nil }
        if property == .text {
            let words = Array(String(cString: gtk_label_get_text(label)).utf8)
            guard end <= words.count else { return nil }
            return String(decoding: words[start..<end], as: UTF8.self).memberValue
        }
        let run = PangoRun(gtk_label_get_attributes(label), at: UInt32(start))
        if property == .letterSpacing { return run.holds(property) ?? 0.0.memberValue }
        return run.holds(property)
    }

    /// The label a span runs in, and the bytes of its words there: the runs before it, each its words in their case.
    private static func run(of span: MountedElement) -> (OpaquePointer, Int, Int)? {
        var holder = span.parent
        while let each = holder, !((each.native as? GTKElement)?.view is GTKTextualView) { holder = each.parent }
        guard let holder, let label = ((holder.native as? GTKElement)?.view as? GTKTextualView)?.label.opaque,
              let runs = holder.textRuns,
              let index = span.parent?.children.filter({ $0.type == .textSpan }).firstIndex(where: { $0 === span }),
              runs.indices.contains(index)
        else { return nil }
        let start = runs[..<index].reduce(0) { $0 + $1.text.utf8.count }
        return (label, start, start + runs[index].text.utf8.count)
    }

    /// Whether `title` stands at the start of `bar`, as drawn: its middle well before the bar's.
    private static func standsAtStart(_ title: GTKWidget, on bar: GTKWidget) -> Bool {
        var bounds = graphene_rect_t()
        guard gtk_widget_compute_bounds(title, bar, &bounds) != 0 else { return false }
        return Double(bounds.origin.x + bounds.size.width / 2) < Double(gtk_widget_get_width(bar)) / 2 - 24
    }

    /// The child label GTK shows a check button's caption in.
    private static func label(in widget: GTKWidget) -> GTKWidget? {
        GTKTestHost.descendants(of: widget).first { GTKTestHost.holds($0, gtk_label_get_type()) }
    }

    private static func alignment(_ share: Float) -> TextAlignment {
        share < 0.25 ? .start : share > 0.75 ? .end : .center
    }

    // MARK: - Values, scrollers and layouts

    private func stepperHolds(_ property: PropertyKey, _ stepper: GTKStepperView) -> MemberValue?? {
        var (low, high, step, page) = (0.0, 0.0, 0.0, 0.0)
        gtk_spin_button_get_range(stepper.widget.opaque, &low, &high)
        gtk_spin_button_get_increments(stepper.widget.opaque, &step, &page)
        switch property {
        case RangeElementContract.minimum.token: return low.memberValue
        case RangeElementContract.maximum.token: return high.memberValue
        case .step: return step.memberValue
        default: return nil
        }
    }

    private func scrollHolds(_ property: PropertyKey, _ scroll: GTKScrollView) -> MemberValue?? {
        guard let scrolled = GTKTestHost.descendants(of: scroll.widget).first(where: {
            GTKTestHost.holds($0, gtk_scrolled_window_get_type())
        })?.opaque else { return nil }
        var policies = (horizontal: GTK_POLICY_AUTOMATIC, vertical: GTK_POLICY_AUTOMATIC)
        gtk_scrolled_window_get_policy(scrolled, &policies.horizontal, &policies.vertical)
        let visibility = { (policy: GtkPolicyType) -> ScrollIndicatorVisibility in
            policy == GTK_POLICY_ALWAYS ? .visible : policy == GTK_POLICY_NEVER || policy == GTK_POLICY_EXTERNAL ? .never : .automatic
        }
        switch property {
        case .scrollOffset:
            return [gtk_adjustment_get_value(gtk_scrolled_window_get_hadjustment(scrolled)),
                    gtk_adjustment_get_value(gtk_scrolled_window_get_vadjustment(scrolled))].memberValue
        case .horizontalScrollIndicator: return visibility(policies.horizontal).memberValue
        case .verticalScrollIndicator: return visibility(policies.vertical).memberValue
        default: return layoutHolds(property, scroll)
        }
    }

    /// Whether a layout cuts what stands past its edges, and whether a press beside its children goes through it -
    /// GTK's own overflow and its own reading of what the layout's box contains.
    private func layoutHolds(_ property: PropertyKey, _ layout: GTKLayoutView) -> MemberValue?? {
        runtime?.layOut()
        switch property {
        case .clipsContent: return (gtk_widget_get_overflow(layout.widget) == GTK_OVERFLOW_HIDDEN).memberValue
        case .letsInputThrough:
            let (width, height) = (Double(gtk_widget_get_width(layout.widget)), Double(gtk_widget_get_height(layout.widget)))
            return (gtk_widget_contains(layout.widget, width / 2, height / 2) == 0).memberValue
        default: return nil
        }
    }

    /// What a tabbed view's bar shows of the page `element`, its words and its picture's file; nil where no tab shows it.
    private func tabFace(of element: MountedElement) -> (words: String, picture: String?, side: IconSide)? {
        guard let parent = element.parent, parent.type == .tabView, let tabs = (parent.native as? GTKElement)?.view as? GTKTabView,
              let place = parent.arrangedChildren.firstIndex(where: { $0 === element })
        else { return nil }
        let faces = Self.faces(of: tabs.switcher)
        return faces.indices.contains(place) ? faces[place] : nil
    }

    /// The tab GTK's stack shows, by its place among the tabs.
    private static func shownTab(of tabs: GTKTabView) -> Int? {
        guard let stack = GTKTestHost.descendants(of: tabs.widget).first(where: { GTKTestHost.holds($0, gtk_stack_get_type()) }),
              let shown = gtk_stack_get_visible_child(stack.opaque)
        else { return nil }
        var place = 0
        var child = gtk_widget_get_first_child(stack)
        while let each = child {
            if each == shown { return place }
            place += 1
            child = gtk_widget_get_next_sibling(each)
        }
        return nil
    }

    /// Activates the item `element` stands in, as a double click or Return on its row does: the list's own
    /// `activate`; false where it stands in no item.
    func activateItem(_ element: MountedElement, in items: MountedElement) throws -> Bool {
        guard let view = (items.native as? GTKElement)?.view as? GTKItemsView, let list = view.list else { return false }
        var item = element
        while let parent = item.parent, parent !== items { item = parent }
        guard let identity = view.holders.identity(of: item),
              let place = view.holders.identities.firstIndex(of: identity)
        else { return false }
        GTKTestHost.emit(list.opaque, "activate", [Double(place)])
        return true
    }

    /// A quick run of `count` clicks on the item `element` stands in, as GTK's row runs them (`gtklistfactorywidget.c`,
    /// 4.22): each press seen by the list first, the row activated on the second, the row's selection as it is let
    /// go, then the list's own click.
    func clickItem(_ element: MountedElement, in items: MountedElement, count: Int) throws -> Bool {
        guard let view = (items.native as? GTKElement)?.view as? GTKItemsView, let list = view.list,
              let input = view.listInput else { return false }
        var item = element
        while let parent = item.parent, parent !== items { item = parent }
        guard let identity = view.holders.identity(of: item),
              let place = view.holders.identities.firstIndex(of: identity),
              let cell = view.holders.holder(of: identity) as? GTKItemCell
        else { return false }
        runtime?.layOut()
        var middle = graphene_point_t(
            x: Float(gtk_widget_get_width(cell.widget)) / 2, y: Float(gtk_widget_get_height(cell.widget)) / 2)
        var at = graphene_point_t()
        guard gtk_widget_compute_point(cell.widget, list, &middle, &at) != 0 else { return false }
        let (x, y) = (Double(at.x), Double(at.y))
        for run in 1...max(count, 1) {
            GTKTestHost.emit(input.pressSeen, "pressed", [Double(run), x, y])
            if run == 2 { GTKTestHost.emit(list.opaque, "activate", [Double(place)]) }
            GTKTestHost.emit(input.click, "pressed", [Double(run), x, y])
            if let mode = view.selectionMode, mode != .none {
                var parts = [g_variant_new_uint32(guint32(place)), g_variant_new_boolean(0), g_variant_new_boolean(0)]
                _ = gtk_widget_activate_action_variant(list, "list.select-item", g_variant_new_tuple(&parts, 3))
            }
            GTKTestHost.emit(input.click, "released", [Double(run), x, y])
        }
        return true
    }

    // MARK: - Assistive technology

    /// What assistive technology meets of the view, as GTK holds it: GTK reads none back, so its own checks are asked
    /// whether it holds what the tree gave; another value, or none, reads as such.
    private func accessibilityHolds(_ property: PropertyKey, _ element: MountedElement, _ view: GTKView?) -> MemberValue?? {
        guard let view else { return nil }
        let accessible = view.presentedControl.opaque
        let differs = { (message: UnsafeMutablePointer<CChar>?) -> Bool in
            defer { g_free(message) }
            return message != nil
        }
        switch property {
        case .accessibilityRole where view is GTKSplitDividerView:
            guard gtk_accessible_get_accessible_role(accessible) == GTK_ACCESSIBLE_ROLE_SEPARATOR,
                  g_type_check_instance_is_a(view.widget.of(GTypeInstance.self), gtk_accessible_range_get_type()) != 0
            else { return .some(nil) }
            return AccessibilityRole.adjustable.memberValue
        case .accessibilityLabel, .accessibilityHint:
            let property = property == .accessibilityLabel ? GTK_ACCESSIBLE_PROPERTY_LABEL : GTK_ACCESSIBLE_PROPERTY_DESCRIPTION
            guard gtk_test_accessible_has_property(accessible, property) != 0 else { return .some(nil) }
            // The words the host layer gives: the author's, or a button's words out of sight.
            let words = element.accessibilityDescription
            let given = (property == GTK_ACCESSIBLE_PROPERTY_LABEL ? words.label : words.hint) ?? ""
            return differs(stateui_test_accessible_property_is_words(UnsafeMutableRawPointer(accessible), Int32(property.rawValue), given))
                ? "(GTK holds other words)".memberValue : given.memberValue
        case .accessibilityHeading:
            guard gtk_accessible_get_accessible_role(accessible) == GTK_ACCESSIBLE_ROLE_HEADING,
                  gtk_test_accessible_has_property(accessible, GTK_ACCESSIBLE_PROPERTY_LEVEL) != 0
            else { return AccessibilityHeadingLevel.none.memberValue }
            for level in (1...6).compactMap({ AccessibilityHeadingLevel(rawValue: $0) }) {
                if !differs(stateui_test_accessible_property_is_number(
                    UnsafeMutableRawPointer(accessible), Int32(GTK_ACCESSIBLE_PROPERTY_LEVEL.rawValue), Int32(level.rawValue))) {
                    return level.memberValue
                }
            }
            return nil
        case .accessibilityPresence:
            // GTK presents no accessible whose role is none, nor anything in it - the view alone as the register
            // records it missing.
            guard gtk_accessible_get_accessible_role(accessible) == GTK_ACCESSIBLE_ROLE_NONE else {
                return AccessibilityPresence.element.memberValue
            }
            let alone = element.accessibilityDescription.presence == .hidden
                && register.judgment(of: "accessibilityPresence", on: element.type.name, from: "VisualElement")
                    .map { if case .partial = $0 { true } else { false } } == true
            return (alone ? AccessibilityPresence.hidden : .hiddenWithContents).memberValue
        default: return nil
        }
    }
}

/// The look a text's runs give the words at one place, as Pango holds it: read from Pango's copy of the
/// attributes, every one of which it destroys, with the list, as it goes.
final class PangoRun {
    private var attributes: [UnsafeMutablePointer<PangoAttribute>] = []

    /// The copy Pango hands over, whose attributes and list are the run's to free.
    private let copied: UnsafeMutablePointer<GSList>?

    init(_ list: OpaquePointer?, at index: UInt32) {
        copied = list.flatMap { pango_attr_list_get_attributes($0) }
        var link = copied
        while let each = link {
            if let attribute = each.pointee.data?.assumingMemoryBound(to: PangoAttribute.self),
               attribute.pointee.start_index <= index, index < attribute.pointee.end_index {
                attributes.append(attribute)
            }
            link = each.pointee.next
        }
    }

    deinit {
        var link = copied
        while let each = link {
            if let attribute = each.pointee.data?.assumingMemoryBound(to: PangoAttribute.self) {
                pango_attribute_destroy(attribute)
            }
            link = each.pointee.next
        }
        g_slist_free(copied)
    }

    private func first(_ type: PangoAttrType) -> UnsafeMutablePointer<PangoAttribute>? {
        attributes.last { $0.pointee.klass.pointee.type == type }
    }

    /// What the run holds of `property`; nil where no attribute of the run says it.
    func holds(_ property: PropertyKey) -> MemberValue? {
        switch property {
        case .fontSize:
            // Pixels where the words stand fixed; typographic points, back in StateUI's, where they scale.
            let size = { (attribute: UnsafeMutablePointer<PangoAttribute>) in
                Double(attribute.withMemoryRebound(to: PangoAttrSize.self, capacity: 1) { $0.pointee.size })
                    / Double(PANGO_SCALE)
            }
            return (first(PANGO_ATTR_ABSOLUTE_SIZE).map(size) ?? first(PANGO_ATTR_SIZE).map { size($0) * 96 / 72 })?
                .memberValue
        case .fontFamily:
            return first(PANGO_ATTR_FAMILY).map {
                Name(String(cString: $0.withMemoryRebound(to: PangoAttrString.self, capacity: 1) { $0.pointee.value })).memberValue
            }
        case .fontWeight:
            return first(PANGO_ATTR_WEIGHT).map { FontWeight(nearest: Double(Self.number($0))).memberValue }
        case .fontAttributes:
            guard first(PANGO_ATTR_STYLE) != nil || tabularDigits != nil else { return nil }
            var attributes: FontAttributes = []
            if first(PANGO_ATTR_STYLE).map(Self.number) == Int32(PANGO_STYLE_ITALIC.rawValue) { attributes.insert(.italic) }
            if tabularDigits == true { attributes.insert(.monospacedDigits) }
            return attributes.memberValue
        case .textColor: return color(PANGO_ATTR_FOREGROUND, PANGO_ATTR_FOREGROUND_ALPHA)?.memberValue
        case .background: return color(PANGO_ATTR_BACKGROUND, PANGO_ATTR_BACKGROUND_ALPHA).map { Material.color($0).memberValue }
        case LanguageElementContract.language.token:
            return first(PANGO_ATTR_LANGUAGE).map {
                let language = $0.withMemoryRebound(to: PangoAttrLanguage.self, capacity: 1) { $0.pointee.value }
                return LanguageTag(String(cString: pango_language_to_string(language))).memberValue
            }
        case .letterSpacing:
            return first(PANGO_ATTR_LETTER_SPACING).map { (Double(Self.number($0)) / Double(PANGO_SCALE)).memberValue }
        case .lineHeight:
            return first(PANGO_ATTR_LINE_HEIGHT).map {
                $0.withMemoryRebound(to: PangoAttrFloat.self, capacity: 1) { $0.pointee.value }.memberValue
            }
        case .textDecorations:
            var decorations: TextDecorations = []
            if let underline = first(PANGO_ATTR_UNDERLINE).map(Self.number), underline != Int32(PANGO_UNDERLINE_NONE.rawValue) {
                decorations.insert(.underline)
            }
            if let struck = first(PANGO_ATTR_STRIKETHROUGH).map(Self.number), struck != 0 { decorations.insert(.strikethrough) }
            return decorations.memberValue
        default: return nil
        }
    }

    /// Whether the run's font features draw every digit as wide as the others; nil where none says.
    var tabularDigits: Bool? {
        first(PANGO_ATTR_FONT_FEATURES).map {
            Self.tabular(String(cString: $0.withMemoryRebound(to: PangoAttrFontFeatures.self, capacity: 1) {
                $0.pointee.features
            }))
        }
    }

    /// Whether `features` - as a run writes them, `tnum 1`, or as GTK's style does, `"tnum" 1` - leave `tnum` on:
    /// its last mention, with no value or one other than 0 or off.
    static func tabular(_ features: String) -> Bool {
        var on = false
        for feature in features.split(separator: ",") {
            let words = feature.split(separator: " ").map { $0.filter { $0 != "\"" && $0 != "'" } }
            guard words.first == "tnum" else { continue }
            on = words.count < 2 || !["0", "off"].contains(words[1])
        }
        return on
    }

    private static func number(_ attribute: UnsafeMutablePointer<PangoAttribute>) -> Int32 {
        attribute.withMemoryRebound(to: PangoAttrInt.self, capacity: 1) { $0.pointee.value }
    }

    /// A color and its alpha, each 0 to 65535 in Pango, as the tree writes a color.
    private func color(_ type: PangoAttrType, _ alphaType: PangoAttrType) -> Color? {
        guard let attribute = first(type) else { return nil }
        let color = attribute.withMemoryRebound(to: PangoAttrColor.self, capacity: 1) { $0.pointee.color }
        let alpha = first(alphaType).map { Int(Self.number($0)) } ?? 65535
        let channel = { (value: Int) in Int((Double(value) / 65535 * 255).rounded()) }
        return Color(
            red: channel(Int(color.red)), green: channel(Int(color.green)), blue: channel(Int(color.blue)),
            opacity: Double(channel(alpha)) / 255)
    }
}
