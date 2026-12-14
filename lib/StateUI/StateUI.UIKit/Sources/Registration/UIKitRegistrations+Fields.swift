// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension UIKitRegistrations {
    /// A TextField, a TextEditor and a SearchField: their words are `TextElementContract.text` and the change they
    /// report is `TextInputContract.textChanged`. Each member reaches the view only where the tree changed it,
    /// which keeps the user's typing and caret their own.
    static func fields(_ registry: Registry<UIView>) {
        registry.add(TextFieldContract.self, create: { reports in
            let field = UIKitTextFieldView()
            hearInput(field, reports)
            field.typing.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return field
        }, members: { field in
            field.applies(inputMembers) { view, values in applyInput(view, values) }
            field.applies(outlineMembers) { view, values in applyOutline(view, values) }
            field.property(TextFieldContract.isPassword) { view, hidden in view.isSecureTextEntry = hidden ?? false }
            field.property(SubmitElementContract.submitLabel) { view, key in
                view.setReturnKey(InputTraits.submitLabel(key, searching: false))
            }
            field.property(TextFieldElementContract.showsClearButton) { view, shows in
                view.clearButtonMode = shows == true ? .whileEditing : .never
            }
            field.declares(TextInputContract.textChanged)
            field.declares(TextInputContract.selectionChanged)
            field.declares(SubmitElementContract.submitted)
        })
        registry.add(TextEditorContract.self, create: { reports in
            let editor = UIKitTextEditorView()
            hearInput(editor, reports)
            return editor
        }, members: { editor in
            editor.applies(inputMembers) { view, values in applyInput(view, values) }
            editor.applies(outlineMembers) { view, values in applyOutline(view, values) }
            editor.property(TextEditorContract.growsWithText) { view, grows in view.growsWithText = grows ?? false }
            editor.declares(TextInputContract.textChanged)
            editor.declares(TextInputContract.selectionChanged)
        })
        registry.add(SearchFieldContract.self, create: { reports in
            let search = UIKitSearchFieldView()
            hearInput(search, reports)
            search.typing.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return search
        }, members: { search in
            search.applies(inputMembers) { view, values in applyInput(view, values) }
            search.applies(outlineMembers) { view, values in applyOutline(view, values) }
            search.property(SubmitElementContract.submitLabel) { view, key in
                view.setReturnKey(InputTraits.submitLabel(key, searching: true))
            }
            // UIKit's search field shows its button while editing unless told not to.
            search.property(TextFieldElementContract.showsClearButton) { view, shows in
                view.clearButtonMode = shows == false ? .never : .whileEditing
            }
            search.declares(TextInputContract.textChanged)
            search.declares(TextInputContract.selectionChanged)
            search.declares(SubmitElementContract.submitted)
        })
        // The page's search on its bar: its search controller's bar, what is typed landing on its state, heard by no
        // event.
        registry.add(ToolbarSearchFieldContract.self, create: { reports in
            let bar = UIKitBarSearchView()
            bar.onTextChanged = { typed in reports.report(TextElementContract.text, typed) }
            bar.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return bar
        }, members: { search in
            search.applies(TextElementContract.text, PlaceholderElementContract.placeholder,
                           EnabledElementContract.isEnabled) { bar, values in
                if let words = TextMembers.words(values) { bar.show(words) }
                if values.changed(PlaceholderElementContract.placeholder) {
                    bar.placeholder = values[PlaceholderElementContract.placeholder]
                }
                bar.takesInput = values[EnabledElementContract.isEnabled] ?? true
            }
            search.property(SubmitElementContract.submitLabel) { bar, key in
                bar.searchTextField.returnKeyType = UIReturnKeyType(InputTraits.submitLabel(key, searching: true))
            }
            search.declares(SubmitElementContract.submitted)
        })
    }

    /// A field's outline and the shape its ground and outline follow.
    private static let outlineMembers = PropertyList(
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape)

    private static func applyOutline<Realized: ElementContract>(
        _ view: any UIKitTextInputView, _ values: ElementValues<Realized>
    ) {
        view.outline.set(
            stroke: values[BorderElementContract.stroke]?.memberValue, lineWidth: values[BorderElementContract.lineWidth],
            shape: values[BorderElementContract.shape]?.memberValue)
        view.setNeedsLayout()
    }

    private static func hearInput<Realized: ElementContract>(_ view: any UIKitTextInputView, _ reports: ControlReports<Realized>) {
        view.typing.onTextChanged = { typed in
            reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
        }
        view.typing.onSelectionChanged = { moved in
            reports.report(TextInputContract.selection, moved, as: TextInputContract.selectionChanged)
        }
    }

    /// What every view the user types in takes: its words in their case, their bound and what shows while they are none, whether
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

    private static func applyInput<Realized: ElementContract>(
        _ view: any UIKitTextInputView, _ values: ElementValues<Realized>
    ) {
        if values.changed(TextInputContract.maximumLength) {
            view.typing.maximumLength = values[TextInputContract.maximumLength].flatMap { $0 > 0 ? $0 : nil }
        }
        if values.changed(TextualElementContract.textCase) { view.typing.textCase = values[TextualElementContract.textCase] }
        if let words = TextMembers.words(values) {
            view.typing.isWriting = true
            view.setText(words)
            view.typing.isWriting = false
            view.typing.selections.wordsWritten(words)
        }
        if values.changed(PlaceholderElementContract.placeholder) || values.changed(TextInputContract.placeholderColor) {
            view.setPlaceholder(
                values[PlaceholderElementContract.placeholder],
                color: values[TextInputContract.placeholderColor].flatMap { UIColor(stateUI: $0.memberValue) })
        }
        if values.changed(EnabledElementContract.isEnabled) || values.changed(TextInputContract.isReadOnly)
            || values.changed(TextInputContract.isSpellCheckEnabled)
            || values.changed(TextInputContract.isTextPredictionEnabled)
            || values.changed(TextInputContract.inputPurpose) {
            view.setBehavior(
                enabled: values[EnabledElementContract.isEnabled] ?? true,
                readOnly: values[TextInputContract.isReadOnly] ?? false,
                inputTraits: UIKitInputTraits(InputTraits(values)))
        }
        if let look = TextMembers.look(values) { view.setLook(look) }
        if values.changed(TextAlignmentElementContract.horizontalTextAlignment) {
            view.setAlignment(values[TextAlignmentElementContract.horizontalTextAlignment] ?? .start)
        }
        let asked = values[TextInputContract.selection] ?? values[TextInputContract.cursorPosition].map {
            TextSelection(start: $0, count: values[TextInputContract.selectionLength] ?? 0)
        }
        if values.changed(TextInputContract.selection) || values.changed(TextInputContract.cursorPosition)
            || values.changed(TextInputContract.selectionLength), let asked {
            // The program's own: told to nobody.
            view.typing.isWriting = true
            view.select(start: asked.start, length: asked.count)
            view.typing.isWriting = false
            view.typing.selections.applied(asked, in: view.words)
        }
    }
}
#endif
