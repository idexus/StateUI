import StateUI

/// Single-line text fields, with focus, caret, selection and keyboard choices.
struct TextFieldSample: SampleContent, ExampleContent {
    // listing: TextFieldSample
    @State private var name = ""
    @State private var editing = false
    @State private var code = ""
    @State private var selection = TextSelection()
    @State private var userSelections = 0
    @State private var email = ""
    @State private var done = 0
    @State private var hidden = true
    @State private var password = ""
    @State private var user = ""
    @State private var newPassword = ""
    @State private var signInCode = ""
    @State private var outlined = ""
    // listing: end

    static let id = "textField"
    static let title = "TextField"
    static let summary = "A single-line field writing every edit back to its binding."

    // listing: TextFieldSample
    var body: some View {
        VStack {
            // The greeting below reads `name` and the words under the serial
            // number read its selection, so a keystroke in the name or a caret
            // moved in the number builds this closure; the fields read
            // nothing - they are handed the state - and typing an address or a
            // password builds nothing at all.
            DebugInfoLabel()

            TextField($name)
                .accessibilityIdentifier("entry.name")
                .accessibilityLabel("Name")
                .placeholder("Type your name")
                .showsClearButton(true)
                .isFocused(into: $editing)

            Text(name.isEmpty ? "Hello, stranger" : "Hello, \(name)!")
                .font(.size(17))
                .textAlignment(horizontal: .center)

            Text(editing ? "the field has the focus" : "the field does not have the focus")
                .font(.size(12))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)

            Text("return pressed \(done)x")
                .font(.size(12))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)

            // A field for something that is not prose: the platform's
            // underline and its next-word guesses only get in the way, every
            // letter typed stands in capitals, as a serial number's do, and
            // its selection is a state: the field shows the one written and
            // writes back the one its user makes.
            TextField($code)
                .accessibilityIdentifier("entry.code")
                .accessibilityLabel("Serial number")
                .placeholder("a serial number")
                .textCase(.uppercase)
                .isSpellCheckEnabled(false)
                .isTextPredictionEnabled(false)
                .selection($selection)
                .onSelectionChanged { _ in userSelections += 1 }

            Text("\(selection.count) selected from \(selection.start) · \(userSelections) user changes")
                .accessibilityIdentifier("entry.selection")
                .font(.size(12))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)

            // A count past the words' end is held to them: `.max` selects
            // the lot, and a start at their end puts the caret after them.
            Button(selection.count == 0 ? "Select the lot" : "Clear the selection", action: selectOrClear)
                .alignment(horizontal: .center)

            TextField("read only")
                .accessibilityIdentifier("entry.readOnly")
                .accessibilityLabel("A field that cannot be typed in")
                .isReadOnly(true)

            TextField($password)
                .accessibilityIdentifier("entry.password")
                .accessibilityLabel("Password")
                .placeholder("a password")
                .isPassword(hidden)
                .submitLabel(.done)

            Toggle("Hidden", isOn: $hidden).kind(.switch)
                .accessibilityIdentifier("entry.hidden")
                .alignment(horizontal: .center)

            // The keyboard the platform brings up, a cap on the length, and
            // what the return key does when it is pressed.
            TextField($email)
                .accessibilityIdentifier("entry.email")
                .accessibilityLabel("Email address")
                .placeholder("an address, capped at 20")
                .inputPurpose(.email)
                .maximumLength(20)
                .onSubmitted { done += 1 }

            // Signing in: what each field holds is what the platform fills
            // it in with - a name it keeps, a strong password it makes and
            // keeps, a code it received.
            TextField($user)
                .accessibilityIdentifier("entry.username")
                .accessibilityLabel("User name")
                .placeholder("a user name")
                .inputPurpose(.username)

            TextField($newPassword)
                .accessibilityIdentifier("entry.newPassword")
                .accessibilityLabel("New password")
                .placeholder("a new password")
                .isPassword(true)
                .inputPurpose(.newPassword)

            TextField($signInCode)
                .accessibilityIdentifier("entry.signInCode")
                .accessibilityLabel("Sign-in code")
                .placeholder("a code sent to you")
                .inputPurpose(.oneTimeCode)

            // An outline of the application's own, in place of the
            // platform's frame, and the shape the field stands in.
            TextField($outlined)
                .accessibilityIdentifier("entry.outlined")
                .accessibilityLabel("Outlined")
                .placeholder("an outlined capsule")
                .stroke(Palette.accent)
                .lineWidth(1.5)
                .shape(.capsule)
        }
        .spacing(12)
    }

    private func selectOrClear() {
        selection = selection.count == 0 ? TextSelection(start: 0, count: code.count) : TextSelection(start: code.count)
    }
    // listing: end

    var notes: (any View)? {
        Text("The binding IS the two-way part: `TextField($name)` hands the state to the "
            + "host, which shows it in the field and lands every edit back on it. "
            + "Select text in the serial number field, then try the button. Only user selections increase the counter.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
