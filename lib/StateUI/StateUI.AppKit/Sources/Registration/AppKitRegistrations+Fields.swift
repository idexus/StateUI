// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AppKitRegistrations {
    /// The fields a user types in. Their words are `TextElementContract.text`
    /// and the change they report is `TextInputContract.textChanged` - two
    /// tiers, both worn. A text the host CARRIES IN is the host's to write, so
    /// the tree's words are not put over it; anything else the tree describes
    /// reaches the control only where the tree changed it, which is what keeps
    /// a user's typing and a user's caret their own.
    static func fields(_ registry: Registry<NSView>) {
        registry.add(TextFieldContract.self, create: { reports in
            let entry = AppKitTextFieldView()
            entry.onTextChanged = { typed in
                reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
            }
            entry.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            entry.onSelectionChanged = { reports.report(TextInputContract.selection, $0, as: TextInputContract.selectionChanged) }
            return entry
        }, members: { entry in
            entry.applies(Self.fieldMembers, TextFieldContract.isPassword) { view, values in
                let words = Self.words(values)
                view.textCase = values[TextualElementContract.textCase]

                view.apply(
                    text: words,
                    writeText: (values.changed(TextElementContract.text) || values.changed(TextualElementContract.textCase))
                        && words != nil,
                    placeholder: values[PlaceholderElementContract.placeholder],
                    placeholderColor: values[TextInputContract.placeholderColor]
                        .flatMap { nsColor($0.memberValue) },
                    foregroundColor: values[TextColorElementContract.textColor]
                        .flatMap { nsColor($0.memberValue) } ?? .controlTextColor,
                    backgroundColor: paintedColor(values[BackgroundElementContract.background]?.memberValue),
                    font: Self.font(values),
                    horizontalAlignment: values[TextAlignmentElementContract.horizontalTextAlignment],
                    enabled: values[EnabledElementContract.isEnabled] ?? true,
                    readOnly: values[TextInputContract.isReadOnly] ?? false,
                    secure: values[TextFieldContract.isPassword] ?? false,
                    maximumLength: values[TextInputContract.maximumLength],
                    traits: InputTraits(values),
                    cursorPosition: values[TextInputContract.selection]?.start ?? values[TextInputContract.cursorPosition],
                    selectionLength: values[TextInputContract.selection]?.count ?? values[TextInputContract.selectionLength],
                    writeSelection: Self.writesSelection(values))
            }
            entry.applies(Self.outlineMembers) { view, values in
                view.setOutline(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            entry.declares(TextInputContract.textChanged)
            entry.declares(TextInputContract.selectionChanged)
            entry.declares(SubmitElementContract.submitted)
        })

        registry.add(TextEditorContract.self, create: { reports in
            let editor = AppKitTextEditorView()
            editor.onTextChanged = { typed in
                reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
            }
            editor.onSelectionChanged = { reports.report(TextInputContract.selection, $0, as: TextInputContract.selectionChanged) }
            return editor
        }, members: { editor in
            editor.applies(Self.fieldMembers, TextEditorContract.growsWithText) { view, values in
                let words = Self.words(values)
                view.textCase = values[TextualElementContract.textCase]

                view.apply(
                    text: words,
                    writeText: (values.changed(TextElementContract.text) || values.changed(TextualElementContract.textCase))
                        && words != nil,
                    placeholder: values[PlaceholderElementContract.placeholder],
                    placeholderColor: values[TextInputContract.placeholderColor]
                        .flatMap { nsColor($0.memberValue) },
                    foregroundColor: values[TextColorElementContract.textColor]
                        .flatMap { nsColor($0.memberValue) } ?? .controlTextColor,
                    backgroundColor: paintedColor(values[BackgroundElementContract.background]?.memberValue),
                    font: Self.font(values),
                    horizontalAlignment: values[TextAlignmentElementContract.horizontalTextAlignment],
                    enabled: values[EnabledElementContract.isEnabled] ?? true,
                    readOnly: values[TextInputContract.isReadOnly] ?? false,
                    maximumLength: values[TextInputContract.maximumLength],
                    traits: InputTraits(values),
                    cursorPosition: values[TextInputContract.selection]?.start ?? values[TextInputContract.cursorPosition],
                    selectionLength: values[TextInputContract.selection]?.count ?? values[TextInputContract.selectionLength],
                    writeSelection: Self.writesSelection(values),
                    growsWithText: values[TextEditorContract.growsWithText] == true)
            }
            editor.applies(Self.outlineMembers) { view, values in
                view.setOutline(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue)
            }
            editor.declares(TextInputContract.textChanged)
            editor.declares(TextInputContract.selectionChanged)
        })

        registry.add(SearchFieldContract.self, create: { reports in
            let search = AppKitSearchFieldView()
            search.onTextChanged = { typed in
                reports.report(TextElementContract.text, typed, as: TextInputContract.textChanged)
            }
            search.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            search.onSelectionChanged = { reports.report(TextInputContract.selection, $0, as: TextInputContract.selectionChanged) }
            return search
        }, members: { search in
            search.applies(Self.fieldMembers, apply: Self.dressSearch)
            search.property(TextFieldElementContract.showsClearButton) { view, shows in
                view.setShowsClearButton(shows != false)
            }
            search.declares(TextInputContract.textChanged)
            search.declares(TextInputContract.selectionChanged)
            search.declares(SubmitElementContract.submitted)
        })

        // The page's search on its bar is the same field, wearing its text, placeholder and being enabled; the
        // toolbar stands it as its search item. What is typed lands on its state, heard by no event.
        registry.add(ToolbarSearchFieldContract.self, create: { reports in
            let search = AppKitSearchFieldView()
            search.onTextChanged = { typed in reports.report(TextElementContract.text, typed) }
            search.onSubmitted = { reports.raise(SubmitElementContract.submitted) }
            return search
        }, members: { search in
            search.applies(Self.barSearchMembers, apply: Self.dressSearch)
            search.declares(SubmitElementContract.submitted)
        })
    }

    /// What the page's search on its bar takes.
    private static let barSearchMembers = PropertyList(
        TextElementContract.text, PlaceholderElementContract.placeholder, EnabledElementContract.isEnabled)

    /// A search field dressed as `values` say - a member its element does not wear reads as none.
    private static func dressSearch<Realized: ElementContract>(_ view: AppKitSearchFieldView, _ values: ElementValues<Realized>) {
        let words = Self.words(values)
        view.textCase = values[TextualElementContract.textCase]

        view.apply(
            text: words,
            writeText: (values.changed(TextElementContract.text) || values.changed(TextualElementContract.textCase))
                && words != nil,
            placeholder: values[PlaceholderElementContract.placeholder],
            placeholderColor: values[TextInputContract.placeholderColor]
                .flatMap { nsColor($0.memberValue) },
            foregroundColor: values[TextColorElementContract.textColor]
                .flatMap { nsColor($0.memberValue) } ?? .controlTextColor,
            backgroundColor: paintedColor(values[BackgroundElementContract.background]?.memberValue),
            font: Self.font(values),
            horizontalAlignment: values[TextAlignmentElementContract.horizontalTextAlignment],
            enabled: values[EnabledElementContract.isEnabled] ?? true,
            readOnly: values[TextInputContract.isReadOnly] ?? false,
            maximumLength: values[TextInputContract.maximumLength],
            traits: InputTraits(values),
            cursorPosition: values[TextInputContract.selection]?.start ?? values[TextInputContract.cursorPosition],
            selectionLength: values[TextInputContract.selection]?.count ?? values[TextInputContract.selectionLength],
            writeSelection: Self.writesSelection(values))
    }

    /// A field's outline and the shape its ground and outline follow.
    private static let outlineMembers = PropertyList(
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape)

    /// What every field takes, whatever kind of field it is.
    private static let fieldMembers = PropertyList(
        TextElementContract.text, TextualElementContract.textCase, PlaceholderElementContract.placeholder,
        TextInputContract.placeholderColor, TextColorElementContract.textColor, BackgroundElementContract.background,
        FontElementContract.fontFamily, FontElementContract.fontSize, FontElementContract.fontAttributes,
        FontElementContract.fontWeight, FontElementContract.textRole,
        TextAlignmentElementContract.horizontalTextAlignment, EnabledElementContract.isEnabled,
        TextInputContract.isReadOnly, TextInputContract.maximumLength, TextInputContract.isSpellCheckEnabled,
        TextInputContract.isTextPredictionEnabled, TextInputContract.inputPurpose, TextInputContract.cursorPosition,
        TextInputContract.selectionLength, TextInputContract.selection)

    /// The caret moves only where the tree moved it, never because something
    /// else about the field changed.
    private static func writesSelection<Realized: ElementContract>(
        _ values: ElementValues<Realized>
    ) -> Bool {
        values.changed(TextInputContract.cursorPosition) || values.changed(TextInputContract.selectionLength)
            || values.changed(TextInputContract.selection)
    }
}

#endif
