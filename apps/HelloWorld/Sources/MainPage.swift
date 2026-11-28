import StateUI

/// The opening page: a text entry and counter shared by every host.
///
/// Its body reads `name` and `count`, so a keystroke or a click builds it
/// again - the greeting and the button's words follow - while the `@State`
/// on it survives the rebuild. A view whose inputs and states stand as they
/// were is carried into the next render unchanged.
struct MainPage: View {
    @State private var count = 0
    @State private var name = ""

    var body: some View {
        VStack {
            Image("stateui_tile.png")
                .height(120)
                .horizontalAlignment(.center)

            Text(name.isEmpty ? "Hello, StateUI!" : "Hello, \(name)!")
                .fontSize(28)
                .fontWeight(.bold)
                .horizontalAlignment(.center)

            TextField($name)
                .placeholder("Type your name")
                .maximumLength(40)
                .width(240)

            Button(Self.caption(clicks: count))
                .accessibilityIdentifier("main.click")
                .onClicked { count += 1 }
                .horizontalAlignment(.center)
                .margin(20)
        }
        .spacing(16)
        .verticalAlignment(.center)
        .padding(30)
        .pageTitle("HelloWorld")
    }

    /// What the button says once it has been clicked `count` times.
    static func caption(clicks count: Int) -> String {
        count == 0 ? "Click me" : "Clicked \(count) time\(count == 1 ? "" : "s")"
    }
}
