// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// A TextField, a SearchField and a TextEditor: their words are `TextElementContract.text` and the change
    /// they report is `TextInputContract.textChanged`. Each member reaches the field only where the tree
    /// changed it, which keeps the user's typing and caret their own.
    static func fields(_ registry: Registry<AndroidView>) {
        registry.add(TextFieldContract.self, create: { reports in
            let field = AndroidTextInputView(.field)
            field.onTextChanged = { typed in
                reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
            }
            field.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            field.onSelectionChanged = { reports.report(TextInputContract.selection, $0, as: TextInputContract.selectionChanged) }
            return field
        }, members: { field in
            field.applies(inputMembers, TextFieldContract.isPassword) { view, values in applyField(view, values) }
            field.property(SubmitElementContract.submitLabel) { view, key in view.setReturnKey(key) }
            field.applies(outlineMembers) { view, values in applyOutline(view, values) }
            field.declares(TextInputContract.textChanged)
            field.declares(TextInputContract.selectionChanged)
            field.declares(SubmitElementContract.submitted)
        })

        registry.add(SearchFieldContract.self, create: { reports in
            let search = AndroidTextInputView(.search)
            search.onTextChanged = { typed in
                reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
            }
            search.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            search.onSelectionChanged = { reports.report(TextInputContract.selection, $0, as: TextInputContract.selectionChanged) }
            return search
        }, members: { search in
            search.applies(inputMembers) { view, values in applyField(view, values) }
            search.property(SubmitElementContract.submitLabel) { view, key in view.setReturnKey(key) }
            search.applies(outlineMembers) { view, values in applyOutline(view, values) }
            search.declares(TextInputContract.textChanged)
            search.declares(TextInputContract.selectionChanged)
            search.declares(SubmitElementContract.submitted)
        })

        // The page's search on its bar: the same field, the bar's search action's view; what is typed lands on its
        // state, heard by no event.
        registry.add(ToolbarSearchFieldContract.self, create: { reports in
            let search = AndroidTextInputView(.search)
            search.onTextChanged = { typed in reports.report(TextElementContract.text, typed) }
            search.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return search
        }, members: { search in
            search.applies(TextElementContract.text, PlaceholderElementContract.placeholder,
                           EnabledElementContract.isEnabled) { view, values in applyField(view, values) }
            search.property(SubmitElementContract.submitLabel) { view, key in view.setReturnKey(key) }
            search.declares(SubmitElementContract.submitted)
        })

        registry.add(TextEditorContract.self, create: { reports in
            let editor = AndroidTextInputView(.editor)
            editor.onTextChanged = { typed in
                reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
            }
            editor.onSelectionChanged = { reports.report(TextInputContract.selection, $0, as: TextInputContract.selectionChanged) }
            return editor
        }, members: { editor in
            editor.applies(inputMembers) { view, values in applyField(view, values) }
            editor.property(TextEditorContract.growsWithText) { view, grows in view.setGrows(grows ?? false) }
            editor.applies(outlineMembers) { view, values in applyOutline(view, values) }
            editor.declares(TextInputContract.textChanged)
            editor.declares(TextInputContract.selectionChanged)
        })
    }

    /// A field's outline and the shape its ground and outline follow.
    private static let outlineMembers = PropertyList(
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape)

    private static func applyOutline<Realized: ElementContract>(
        _ view: AndroidTextInputView, _ values: ElementValues<Realized>
    ) {
        view.setOutline(
            stroke: values[BorderElementContract.stroke]?.memberValue, width: values[BorderElementContract.lineWidth],
            shape: values[BorderElementContract.shape]?.memberValue)
    }

    /// What every field takes whole.
    private static let inputMembers = PropertyList(TextElementContract.text, TextualElementContract.textCase)
        + TextMembers.lookMembers
        + PropertyList(
            PlaceholderElementContract.placeholder, TextInputContract.placeholderColor,
            TextAlignmentElementContract.horizontalTextAlignment, TextInputContract.inputPurpose,
            TextInputContract.isTextPredictionEnabled, TextInputContract.maximumLength,
            TextInputContract.cursorPosition, TextInputContract.selectionLength, TextInputContract.selection,
            TextInputContract.isReadOnly, EnabledElementContract.isEnabled)

    private static func applyField<Realized: ElementContract>(
        _ view: AndroidTextInputView, _ values: ElementValues<Realized>
    ) {
        if values.changed(TextFieldContract.isPassword) {
            view.setPassword(values[TextFieldContract.isPassword] ?? false)
        }
        if values.changed(TextualElementContract.textCase) { view.textCase = values[TextualElementContract.textCase] }
        if values.changed(TextElementContract.text) || values.changed(TextualElementContract.textCase),
           let words = words(values) {
            view.setText(words)
        }
        if let look = TextMembers.look(values) { view.setLook(look) }
        if values.changed(PlaceholderElementContract.placeholder) {
            view.setPlaceholder(values[PlaceholderElementContract.placeholder])
        }
        if values.changed(TextInputContract.placeholderColor) {
            view.setPlaceholderColor(values[TextInputContract.placeholderColor]?.memberValue)
        }
        if values.changed(TextInputContract.inputPurpose) || values.changed(TextInputContract.isTextPredictionEnabled) {
            view.setTraits(InputTraits(
                spellChecked: true, predicted: values[TextInputContract.isTextPredictionEnabled] ?? true,
                purpose: values[TextInputContract.inputPurpose]))
        }
        if values.changed(TextAlignmentElementContract.horizontalTextAlignment) {
            view.setAlignment(values[TextAlignmentElementContract.horizontalTextAlignment] ?? .start)
        }
        if values.changed(EnabledElementContract.isEnabled) {
            view.setEnabled(values[EnabledElementContract.isEnabled] ?? true)
        }
        if values.changed(TextInputContract.isReadOnly) { view.setReadOnly(values[TextInputContract.isReadOnly] ?? false) }
        view.maximumLength = values[TextInputContract.maximumLength].map { max(0, $0) }

        if values.changed(TextInputContract.cursorPosition) || values.changed(TextInputContract.selectionLength)
            || values.changed(TextInputContract.selection) {
            let asked = values[TextInputContract.selection]
            view.select(
                from: asked?.start ?? values[TextInputContract.cursorPosition] ?? 0,
                length: asked?.count ?? values[TextInputContract.selectionLength] ?? 0)
        }
    }

    /// The words to put on a field, in their case: none where the host carries them in, since the field is their
    /// source.
    private static func words<Realized: ElementContract>(_ values: ElementValues<Realized>) -> String? {
        guard !values.carriedIn(TextElementContract.text) else { return nil }
        return (values[TextualElementContract.textCase] ?? .none).applied(to: values[TextElementContract.text] ?? "")
    }
}
