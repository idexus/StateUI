// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKRegistrations {
    /// A TextField, a TextEditor and a SearchField: their words are `TextElementContract.text` and the change they
    /// report is `TextInputContract.textChanged`. Each member reaches the view only where the tree changed it,
    /// which keeps the user's typing and caret their own.
    static func fields(_ registry: Registry<GTKView>) {
        registry.add(TextFieldContract.self, create: { reports in
            let field = GTKTextFieldView()
            hearInput(field, reports)
            field.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return field
        }, members: { field in
            field.applies(inputMembers) { view, values in applyInput(view, values) }
            field.property(TextFieldContract.isPassword) { view, hidden in view.setPassword(hidden ?? false) }
            field.applies(outlineMembers) { view, values in applyOutline(view, values) }
            field.declares(TextInputContract.textChanged)
            field.declares(TextInputContract.selectionChanged)
            field.declares(SubmitElementContract.submitted)
        })
        registry.add(TextEditorContract.self, create: { reports in
            let editor = GTKTextEditorView()
            hearInput(editor, reports)
            return editor
        }, members: { editor in
            editor.applies(inputMembers) { view, values in applyInput(view, values) }
            editor.property(TextEditorContract.growsWithText) { view, grows in view.setGrowsWithText(grows ?? false) }
            editor.applies(outlineMembers) { view, values in applyOutline(view, values) }
            editor.declares(TextInputContract.textChanged)
            editor.declares(TextInputContract.selectionChanged)
        })
        registry.add(SearchFieldContract.self, create: { reports in
            let search = GTKSearchFieldView()
            hearInput(search, reports)
            search.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return search
        }, members: { search in
            search.applies(inputMembers) { view, values in applyInput(view, values) }
            search.applies(outlineMembers) { view, values in applyOutline(view, values) }
            search.declares(TextInputContract.textChanged)
            search.declares(TextInputContract.selectionChanged)
            search.declares(SubmitElementContract.submitted)
        })
        // The page's search on its bar: the same field in the search bar beneath the header bar; what is typed lands
        // on its state, heard by no event.
        registry.add(ToolbarSearchFieldContract.self, create: { reports in
            let search = GTKSearchFieldView()
            search.onTextChanged = { typed in reports.report(TextElementContract.text, typed) }
            search.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return search
        }, members: { search in
            search.applies(TextElementContract.text, PlaceholderElementContract.placeholder,
                           EnabledElementContract.isEnabled) { view, values in applyInput(view, values) }
            search.declares(SubmitElementContract.submitted)
        })
    }

    /// A field's outline and the shape its ground and outline follow.
    private static let outlineMembers = PropertyList(
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape)

    private static func applyOutline<Realized: ElementContract>(_ view: any GTKTextInputView, _ values: ElementValues<Realized>) {
        view.setOutline(
            stroke: values[BorderElementContract.stroke]?.memberValue, lineWidth: values[BorderElementContract.lineWidth],
            shape: values[BorderElementContract.shape]?.memberValue)
    }

    private static func hearInput<Realized: ElementContract>(_ view: any GTKTextInputView, _ reports: ControlReports<Realized>) {
        view.onTextChanged = { typed in reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged) }
        view.onSelectionChanged = { moved in
            reports.report(TextInputContract.selection, moved, as: TextInputContract.selectionChanged)
        }
    }

    /// What every view the user types in takes: its words, their bound and what shows while they are none, whether
    /// and how it takes them, their look and where they stand, and the caret and the selection.
    private static let inputMembers = PropertyList(
        TextElementContract.text, TextualElementContract.textCase, PlaceholderElementContract.placeholder,
        TextInputContract.maximumLength, EnabledElementContract.isEnabled, TextInputContract.isReadOnly,
        TextInputContract.isSpellCheckEnabled, TextInputContract.isTextPredictionEnabled,
        TextInputContract.inputPurpose)
        + TextMembers.lookMembers
        + PropertyList(
            TextInputContract.placeholderColor, TextAlignmentElementContract.horizontalTextAlignment,
            TextInputContract.cursorPosition, TextInputContract.selectionLength, TextInputContract.selection)

    private static func applyInput<Realized: ElementContract>(_ view: any GTKTextInputView, _ values: ElementValues<Realized>) {
        if values.changed(TextInputContract.maximumLength) {
            view.setMaximumLength(values[TextInputContract.maximumLength].flatMap { $0 > 0 ? $0 : nil })
        }
        if values.changed(TextualElementContract.textCase) { view.setTextCase(values[TextualElementContract.textCase]) }
        if values.changed(TextElementContract.text) || values.changed(TextualElementContract.textCase) {
            let textCase = values[TextualElementContract.textCase] ?? .none
            view.setText(textCase.applied(to: values[TextElementContract.text] ?? ""))
        }
        if values.changed(PlaceholderElementContract.placeholder) { view.setPlaceholder(values[PlaceholderElementContract.placeholder]) }
        if values.changed(EnabledElementContract.isEnabled) {
            view.setEnabled(values[EnabledElementContract.isEnabled] ?? true)
        }
        if values.changed(TextInputContract.isReadOnly) || InputTraits.changed(values) != nil {
            let (hints, purpose) = GTKTextFieldView.input(InputTraits(values))
            view.setBehavior(readOnly: values[TextInputContract.isReadOnly] ?? false, hints: hints, purpose: purpose)
        }
        if TextMembers.look(values) != nil || values.changed(TextInputContract.placeholderColor) {
            let look = TextMembers.look(of: values)
            view.setWordsClass(GTKStyleSheet.words(
                look, placeholder: values[TextInputContract.placeholderColor].flatMap { GTKBrush.rgba($0.memberValue) },
                digits: false))
            view.setTabularDigits(look.attributes.contains(.monospacedDigits))
        }
        if values.changed(TextAlignmentElementContract.horizontalTextAlignment) {
            view.setAlignment(values[TextAlignmentElementContract.horizontalTextAlignment] ?? .start)
        }
        let asked = values[TextInputContract.selection] ?? values[TextInputContract.cursorPosition].map {
            TextSelection(start: $0, count: values[TextInputContract.selectionLength] ?? 0)
        }
        if values.changed(TextInputContract.selection) || values.changed(TextInputContract.cursorPosition)
            || values.changed(TextInputContract.selectionLength), let asked {
            view.select(start: asked.start, length: asked.count)
        }
    }
}
