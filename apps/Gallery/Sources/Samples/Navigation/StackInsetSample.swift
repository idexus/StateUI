import StateUI

/// A stack with an inset of its own: a field under its pages, which stays, its keyboard and all, as pages come and go.
struct StackInsetSample: SampleContent, ExampleContent {
    // listing: StackInsetSample
    @State private var presented = false
    @State private var path: [Int] = []
    @State private var note = ""
    // listing: end

    static let id = "stackInset"
    static let title = "Stack inset"
    static let summary = "A field around a stack's pages: it keeps the keyboard as a page is pushed over another."

    // listing: StackInsetSample
    var body: some View {
        Button("Open the tour") { presented = true }
            .sheet(isPresented: $presented) { tour }
    }

    private var tour: some View {
        NavigationStack($path) {
            stop(1)
        } destination: { number in
            stop(number)
        }
        // Written on the stack, the inset is the stack's: no page of it
        // moves the field, or takes the keyboard from it.
        .safeAreaInset(edge: .bottom) {
            VStack {
                TextField($note)
                    .placeholder("Your notes")
            }
            .padding(12)
        }
    }

    private func stop(_ number: Int) -> some View {
        VStack {
            Text("Stop \(number)")
                .font(.size(28))
            Button("Next stop") { path.append(number + 1) }
            Button("Close") { presented = false }
        }
        .spacing(16)
        .alignment(horizontal: .center, vertical: .center)
        .galleryPage("Stop \(number)")
    }
    // listing: end

    var notes: (any View)? {
        Text("Open the tour, start a note and press Next stop: the page changes, and you go on typing where you were.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
