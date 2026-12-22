// A sample that holds its page still, shown as tabs.

import StateUI

/// One tab of a sample whose examples hold the page still.
enum SampleTab: Hashable {
    /// One of its examples, by its place among them.
    case example(Int)

    /// Its code: each example's notes and Swift, in turn.
    case code
}

extension Sample {
    /// The tabs of a page that holds still: each example, then the code.
    var tabs: [SampleTab] {
        examples.indices.map(SampleTab.example) + [.code]
    }

    /// What a tab is called: "Example", or "Example 1" and on, then "In Code".
    func caption(of tab: SampleTab) -> String {
        switch tab {
        case .example(let index):
            return name(ofExample: index)
        case .code:
            return "In Code"
        }
    }

    /// What stands beside a tab's caption: an example working, or code.
    func icon(of tab: SampleTab) -> ImageSource {
        switch tab {
        case .example:
            return "tab_example.png"
        case .code:
            return "tab_code.png"
        }
    }
}

/// One tab of a sample whose examples hold the page still: the line saying
/// what the sample is about, over one of its examples or over its code.
///
/// A gesture sample asks for this. A scroller claims a drag before the view
/// under it hears about it, so an example inside one loses every gesture that
/// looks like scrolling to the platform. The page is held to the window's
/// height instead, and each example takes a tab of its own. The code tab is
/// the one that scrolls: each example's notes and then its Swift, in turn -
/// the notes in no scroller of their own and each listing scrolling only
/// across, so nothing competes with the tab's own scroller.
///
/// Every tab stays in the tree while the sample is shown, so reading the code
/// and coming back keeps the example's state - what a gesture sample has to
/// show IS its state.
struct SampleTabPage: View {
    /// The gallery this page is in - its scene.
    @Environment(\.scene) var scene

    let sample: Sample

    let tab: SampleTab

    let nav: Navigation

    var body: some View {
        shown
        // Dressed as every page of the gallery is, and named and pictured for
        // its tab: the tab's caption and icon. The window takes the sample's
        // name from the tabs (`SamplePage.shown`).
        .galleryPage(sample.caption(of: tab))
        .pageIcon(sample.icon(of: tab))
    }

    @ViewBuilder
    private var shown: some View {
        if case .example(let index) = tab { held(index) } else { code }
    }

    /// The line under the title over an example, in one cell that fills the
    /// rest of the page: it holds the page still, with no scroller around it.
    private func held(_ index: Int) -> some View {
        Grid {
            summary

            // An example that scrolls itself takes the whole cell; one that
            // does not keeps its own height at the top.
            SamplePage.boxed(sample.examples[index].view, fills: sample.fills)
                .alignment(vertical: sample.fills ? .fill : .top)
                .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(16)
        .padding(24)
    }

    /// The examples' notes and Swift in one scroller, under the line about the
    /// sample. It runs under the bars, the tabs at a phone's foot among them,
    /// as every page of the gallery that scrolls: its last line stops clear.
    private var code: some View {
        ScrollView {
            VStack {
                summary

                ForEach(Array(sample.examples.enumerated()), id: \.offset) { item in
                    explanation(of: item.element, at: item.offset)
                }
            }
            .spacing(24)
            .padding(24)
        }
        .orientations(.vertical)
        .ignoresSafeArea(.all)
    }

    private var summary: some View {
        Text(sample.summary)
            .font(.size(15))
            .textColor(Palette.subtle)
    }

    /// One example's notes and Swift, under "Notes" and "In Swift" - and,
    /// among several examples, under the example's name as well.
    private func explanation(of example: Example, at index: Int) -> some View {
        VStack {
            if sample.examples.count > 1 {
                ExampleTitle(sample.name(ofExample: index))
            }

            if let notes = example.notes {
                SamplePage.section("Notes", AnyView(notes))
            }

            SamplePage.section(example.codeHeading, CodeBlock(example.code))

            ForEach(example.hostCode.listings, id: \.language) { listing in
                SamplePage.section(
                    example.hostCode.heading(of: listing), CodeBlock(listing.code).language(listing.language))
            }
        }
        .spacing(16)
    }
}
