import StateUI

/// A conversation whose field and Send button stand at the foot of its page: the inset grows with the field's lines and
/// stands on the keyboard, and at the conversation's end the last message stays in sight as it grows.
struct PageFootSample: SampleContent, ExampleContent {
    // listing: PageFootSample
    @State private var presented = false
    @State private var path: [Int] = []
    @State private var messages = Self.talk
    @State private var draft = ""
    /// The list of messages, which opening and Send scroll.
    @State private var list = Control<ItemsView<Int>>()
    /// How tall the field stands at one line: the least it has stood at.
    @State private var oneLine = 0.0
    @State private var edgeLook = ScrollEdgeLook.automatic
    static let edgeLooks: [ScrollEdgeLook] = [.automatic, .hard, .none]

    /// One message: what it says, and whether it is ours.
    struct Message: Hashable {
        let text: String
        let mine: Bool
    }

    /// A conversation long enough to scroll under the field.
    static let talk: [Message] = [
        ("Are we still on for Saturday?", false), ("Yes! Ten o'clock at the station?", true),
        ("Perfect. Should I bring anything?", false), ("Just good shoes - the trail is muddy after the rain.", true),
        ("Noted. How long is the walk?", false), ("About four hours there and back, with a stop for lunch.", true),
        ("Lunch where?", false), ("There's a hut at the top. They make the best soup.", true),
        ("Sold. Is Anna coming too?", false), ("She said she'd try, but she has a deadline.", true),
        ("Tell her the soup is non-negotiable.", false), ("Ha, I will.", true),
        ("What if it rains again?", false), ("Then we take the lower path through the forest.", true),
        ("You've thought of everything.", false), ("I've done this walk a few times.", true),
        ("Can you send me the map?", false), ("I'll send it tonight.", true),
        ("Thanks! See you Saturday.", false), ("See you - don't forget the shoes!", true),
    ].map { Message(text: $0.0, mine: $0.1) }

    // listing: end

    static let id = "pageFoot"
    static let title = "Page foot"
    static let summary = "A field at the foot of a page: the page stands clear of it, its rows scrolling under it."

    // listing: PageFootSample
    var body: some View {
        VStack {
            // How the rows show at the edges of the bar and the field as they pass under them.
            Picker(Self.edgeLooks, selection: $edgeLook) { "\($0)".titled }
                .accessibilityLabel("Edge")
                .kind(.segmented)

            Button("Open the conversation") { presented = true }
                .accessibilityIdentifier("pageFoot.open")
                .sheet(isPresented: $presented) { conversation }
        }
        .spacing(12)
    }

    private var conversation: some View {
        NavigationStack($path) {
            // Theirs on the left, ours on the right; the list opens at its
            // end, and a message sent scrolls there.
            ItemsView(Array(messages.indices)) { index in
                VStack { bubble(messages[index]) }
                    .padding(horizontal: 16, vertical: 4)
            }
            .layout(.list())
            .control(list)
            .onCreated { try await list.scroll(to: messages.count - 1, alignment: .end) }
            .onChanged(messages.count, policy: .cancelPrevious) {
                try await list.scroll(to: messages.count - 1, alignment: .end)
            }
            .ignoresSafeArea(.all)
            // The field and its inset grow together as the text wraps.
            // The rows scroll under both.
            .safeAreaInset(edge: .bottom) {
                Grid {
                    ZStack {
                        TextEditor($draft)
                            .placeholder("Message")
                            .accessibilityIdentifier("pageFoot.message")
                            .growsWithText(true)
                            .background(Color.transparent)
                            .lineWidth(0)
                    }
                    // Keep the text clear of the round ends. The corners
                    // keep the same radius as more lines grow the field.
                    .padding(horizontal: 7, vertical: 0)
                    #if ANDROID
                    .background(Palette.field)
                    #else
                    .background(.glass(.regular.isInteractive(true)))
                    #endif
                    .shape(.roundedRectangle(oneLine / 2))
                    .samples(\.layoutFrame) { frame in
                        if oneLine == 0 || frame.height < oneLine { oneLine = frame.height }
                    }
                    Button("Send", action: send)
                        .alignment(vertical: .bottom)
                        .gridColumn(1)
                }
                .columns(.fill, .automatic)
                .columnSpacing(10)
                .padding(12)
            }
            .galleryPage("Conversation")
        } destination: { _ in
            Text("")
        }
        // The bar at the top and the field show the same edge, which comes
        // from the picker's state as it is written: nothing is built again,
        // and a field being typed into keeps the keyboard.
        .scrollEdge($edgeLook)
    }

    private func send() {
        guard !draft.isEmpty else { return }
        messages.append(Message(text: draft, mine: true))
        draft = ""
    }

    /// A message in its bubble, at its side of the conversation.
    private func bubble(_ message: Message) -> some View {
        ZStack {
            Text(message.text)
                .textColor(message.mine ? Palette.onAccent : Palette.text)
        }
        .padding(horizontal: 12, vertical: 8)
        .background(message.mine ? Palette.accent : Palette.raised)
        // A capsule at one line - a corner never rounds past half the
        // height - and round corners on more.
        .shape(.roundedRectangle(20))
        .maximumWidth(300)
        .alignment(horizontal: message.mine ? .end : .start)
    }
    // listing: end

    var notes: (any View)? {
        Text("Choose how the rows show at the edges, open the conversation and scroll; at its end write a few "
            + "lines: the foot grows with them, and the last message stays in sight. Send adds yours on the "
            + "right and takes the conversation to its end.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
