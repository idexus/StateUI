// Where the gallery opens.

import StateUI

/// What this is, and every group there is.
///
/// The one page that names the whole catalog, so a user who has never seen the
/// library can find the control they came for without opening the sidebar. The
/// groups are a GALLERY: one card each, swiped through, and the card in the
/// middle says underneath what is in it and opens when it is tapped.
///
/// **THE PAGE IS ARRANGED FROM ITS OWN MEASUREMENT**, which is the interesting
/// thing about it and the reason it is written the way it is. The run of cards
/// is given what the rows can spare, and what they can spare is not known until
/// the page has been laid out - so the measurement is read TWICE, by two roads,
/// because the two answers are different in kind. How TALL the run stands moves
/// with every pass the layout settles through and is worn rather than drawn, so
/// it is `.frame` into a driven state and `.engine(tracking:)` over it: no render, on
/// the host's own frames. WHICH ROWS THERE ARE is described, so it renders -
/// but only when a user turns the device or drags the window past a
/// threshold, which is a handful of times in a session rather than a handful of
/// times a second.
struct HomePage: View {
    /// The gallery this page is in - its scene.
    @Environment(\.scene) var scene

    /// The application, which launches the repository's address.
    @Environment(\.application) private var application

    let catalog: Catalog

    /// Where the gallery is - a card pushes its group.
    let nav: Navigation

    /// Which group's card is in the middle. The gallery writes it as the user
    /// swipes, so the words under the cards follow the hand.
    @State private var chosen = 0

    /// The device: its form factor for the count and the footer's word, and its
    /// screen, which decides whether a phone is on its side.
    @Environment(\.device) var device

    /// How much of the page stands beside the cards.
    ///
    /// THE ONE THING THE MEASUREMENT DECIDES THAT IS DESCRIBED, which is why it
    /// is the one thing about the room that renders. A row that is not there is
    /// not a size, so no driven value can say it.
    @State private var chrome = Chrome.full

    /// How tall the run of cards stands, which the engine below answers.
    ///
    /// A SIZE WORKED OUT FROM A MEASUREMENT DOES NOT TRAVEL, and here that is
    /// what the WRITE says rather than a word beside it: the engine writes a
    /// whole journey already standing at its answer, so every write is an
    /// arrival. Sent as the plain name - which is a set point, and a journey -
    /// this size would crawl to its answer under the application's motion -
    /// 200 ms unless said - with everything under the run riding every step of
    /// it.
    @State private var box = HomePage.gallery

    /// How far the page has come in.
    ///
    /// THE ROOM IS NOT KNOWN UNTIL IT IS MEASURED, and this page is arranged
    /// FROM that measurement: the cards' box is what the star row can spare,
    /// which the star row cannot say until it has been laid out. So the first
    /// arrangement is a guess, the second is the answer, and the step between
    /// them is a jump - not in the cards alone, but in everything standing
    /// under them.
    ///
    /// Rather than hide the step, the page arrives once it is over - and
    /// DRIVEN, so the engine below both decides when that is and starts it,
    /// in the same cycle and without a render either side of it.
    @State private var shown = 0.0

    /// The page's own room, as the platform lays it out.
    ///
    /// READ BY ITS KEY, so it is written as the page's frame is shown and
    /// nothing is built again for it. Two things read it: the engine below, which is what sizes
    /// the run, and the entrance, which waits for it to hold still.
    @State private var room = Rect(x: 0, y: 0, width: 0, height: 0)

    /// The library's home opening: the panel and its button go through it, so a tap both hear opens it once.
    @State private var opening = Gate(.ignoreWhileRunning)

    /// Where StateUI lives.
    private static let repository = "https://github.com/idexus/StateUI"

    /// Where the entrance has got to - the engine's own step.
    ///
    /// ORDINARY STATE THAT NOTHING DESCRIBES: kept by property name across
    /// renders, read and written by the arithmetic alone, and a write to it
    /// asks for no render because no body reads it. The three below are the
    /// same shape - what an engine remembers between cycles is a `@State`
    /// like any other, told apart from a described one by nothing but where
    /// it is used.
    @State private var phase = Entrance.measuring

    /// The room as the cycle before this one saw it, which is what "held
    /// still" is measured against.
    @State private var held = Rect(x: 0, y: 0, width: 0, height: 0)

    /// How long the room has held still, in seconds - started over by
    /// every cycle that sees it move.
    @State private var still = 0.0

    /// How long the entrance has waited altogether, in seconds.
    ///
    /// COUNTED ACROSS EVERY MOVE, where `still` counts since the last one: a
    /// room that moves starts that clock over, so it alone could never run
    /// out of patience.
    @State private var waited = 0.0

    var body: some View {
        let groups = catalog.groups

        // THE CEILING AND THE CHROME ARE READ HERE, in the body, and handed to
        // the arithmetic below rather than looked up inside it. A read an
        // ENGINE makes is recorded NOWHERE - it runs on the host's own frames,
        // outside every render - so a value only the engine looked at would
        // move with nothing built again, and the run would stand at the height
        // the last shape gave it.
        let ceiling = affords
        let wearing = chrome
        let stepping = device.info.formFactor == .desktop

        // A GRID OF THREE ROWS: the heading takes what it needs, the run of
        // cards takes what is LEFT, and the two lines about what this is sit at
        // the foot.
        //
        // ONE GRID RATHER THAN A BRANCH PER SHAPE. An `if` in a builder is a
        // branch KEY, so a page that crossed the threshold would destroy the
        // run of cards and build it again; a row whose view is not visible
        // collapses to nothing, and the pair - centered in the star row - then
        // stands in the middle of the page by itself.
        return Grid {
            VStack {

                // The mark, the name and what it is, on the identity gradient -
                // the one place in the app that says all three at once.
                //
                // The panel paints its own background and takes away its
                // edge: the Card style draws a hairline, which would show
                // around the gradient.
                ZStack {
                    VStack {
                        Image("stateui_mark.png")
                            .width(84)
                            .height(84)
                            .horizontalAlignment(.start)

                        Text("StateUI Gallery")
                            .fontSize(34)
                            .fontWeight(.bold)
                            .tracking(-0.5)
                            .textColor(Palette.onBrand)

                        Text("Native interfaces, written in Swift")
                            .fontSize(15)
                            .textColor(Palette.onBrand)
                            .opacity(0.85)
                    }
                    .spacing(10)
                    .padding(22)

                    // The library's home, at the panel's top right; the whole panel opens it too.
                    VStack {
                        Button("Open on GitHub")
                            .fontSize(13)
                            .textColor(Palette.onBrand)
                            .background(Color(hex: 0xFFFFFF, opacity: 0.2))
                            .stroke(.transparent)
                            .shape(.capsule)
                            .padding(horizontal: 14, vertical: 6)
                            .onClicked(gate: opening) { try await application.launch(Self.repository) }
                    }
                    .padding(14)
                    .horizontalAlignment(.end)
                    .verticalAlignment(.start)
                }
                .onTapped(gate: opening) { try await application.launch(Self.repository) }
                .style(.card)
                .background(Palette.identity)
                .stroke(.transparent)
                .lineWidth(0)
                .shape(.roundedRectangle(18))

                SectionTitle("\(catalog.sampleCount(on: device)) SAMPLES "
                    + "IN \(groups.count) GROUPS")
            }
            .spacing(14)
            .verticalAlignment(.start)
            // A PHONE ON ITS SIDE has no height for a heading: the cards are
            // what the page is for, so they are what it keeps.
            .isVisible(wearing.heads)
            .gridRow(0)

            VStack {
                // ONE CARD PER GROUP, turned by a finger, a trackpad or a
                // wheel. Nothing here is described while the run moves: the
                // gallery's arithmetic follows the scroller on the host's own
                // frames, and the one render is the card CHANGING - which is
                // what the words below are written from.
                GalleryView(groups, id: \.route) { group in
                    GroupFace(title: group.title, summary: group.summary, picture: group.card)
                }
                .position($chosen)
                .release(.projected(.spring(response: .milliseconds(500), damping: 0.8)))
                // EACH CARD A LIGHT BODY: it lags a breath behind the turn
                // and settles back onto its place.
                .itemBody(.followsLayout(response: .milliseconds(320), damping: 0.75))
                .onItemActivated { route in nav.push(.group(route)) }
                // THE FAR CARDS DARKEN RATHER THAN FADE. A faded card here
                // would show the card BEHIND it - the wheel stands them one
                // over another - so what reads as depth is a shade over the
                // card rather than the card going transparent. It wears the
                // card's own corners, which is why the view is the
                // application's to give.
                .shade {
                    Rectangle()
                        .fill(Color(hex: 0x000000))
                        .cornerRadius(16)
                }
                // WHAT THE ROWS CAN SPARE, worn on the host's own frames. The
                // state is written by the engine under this grid, so a page
                // settling through half a dozen passes costs no render at all.
                .height($box)

                // AND THE SAME RUN, A CARD AT A TIME, directly under the cards
                // it steps. ON A DESKTOP ONLY: a finger has the run itself and
                // needs no buttons, where a mouse without a wheel - or a hand
                // on a keyboard - has no way to turn it at all.
                if device.info.formFactor == .desktop {
                    Steps(position: $chosen, count: groups.count)
                        .isVisible(wearing.steps)
                }

                // WHAT THE CARD IN THE MIDDLE IS, in the words its own face
                // has no room for. The NAME is not among them: the card
                // carries it, and saying it again a card's width below reads
                // as two things rather than one.
                //
                // THE BLOCK IS ONE HEIGHT WHATEVER IT SAYS, and the words
                // inside it are not cut to make that true. The summaries are
                // sentences of different lengths, so left to itself this
                // block is one line taller under one card than the next - and
                // its height is what the star row above it has LEFT to give
                // the run. A user swiping would then resize the gallery
                // from card to card, which lays the whole page out afresh and
                // moves everything under it.
                //
                // So the block is given the room the longest of them needs
                // and the words stand at the TOP of it: the count first, every
                // summary under it wrapping to as many lines as it wants, and
                // what changes between cards is how much of the block is
                // empty underneath rather than how tall it is.
                Caption(catalog: catalog, position: $chosen)
                    .height(Self.caption)
                    .verticalAlignment(.start)
                    .isVisible(wearing.captions)
            }
            .spacing(Self.gap)
            .verticalAlignment(.center)
            .gridRow(1)

            // WHAT THIS IS, at the FOOT of the page and centered: the cards are
            // what a user came for, and these two lines are what they read
            // once they have found it. They go completely when the cards' cell
            // runs short - an auto row keeps its height whatever is left, and
            // words that no longer fit would be drawn OVER what is above them.
            VStack {
                // ON THE WEB a page anyone may open says whose it is.
                #if WEB
                Text()
                    .spans {
                        TextSpan("Copyright © 2026 Paweł Krzywdziński and Contributors · ")
                            .fontSize(11).textColor(Palette.subtle)
                        TextSpan("StateUI").fontWeight(.bold).fontSize(11).textColor(Palette.subtle)
                        TextSpan(" is a trademark of Paweł Krzywdziński. ").fontSize(11).textColor(Palette.subtle)
                        TextSpan("Swift").fontWeight(.bold).fontSize(11).textColor(Palette.subtle)
                        TextSpan(" is a trademark of Apple Inc.").fontSize(11).textColor(Palette.subtle)
                    }
                    .fontSize(11)
                    .lineBreak(.wordWrap)
                    .horizontalTextAlignment(.center)
                #else
                Text("Every example here is described in Swift and rendered as real "
                    + "native controls.")
                    .fontSize(15)
                    .textColor(Palette.subtle)
                    .horizontalTextAlignment(.center)

                // The architecture is compiled in; the platform and the formFactor - phone, tablet,
                // desktop - are the host's answer, which is what lets the
                // catalog list desktop chrome only where it draws.
                Text("native: \(device.info.platform) (\(device.info.architecture)) · \(device.info.formFactor)")
                    .fontSize(11)
                    .textColor(Palette.subtle)
                    .horizontalTextAlignment(.center)
                #endif
            }
            .spacing(4)
            .isVisible(wearing.foots)
            .gridRow(2)
        }
        .rows(.automatic, .fill, .automatic)
        .rowSpacing(Self.gap)
        // The margin is the rows' own to lose: the frame below is this grid's
        // outer one, so the arithmetic takes the margin off explicitly.
        .padding(horizontal: Self.margin, vertical: Self.margin)
        // THE PAGE'S OWN ROOM, read by its key into a state the arithmetic
        // that sizes the run reads. Nothing is built for it, which is the whole
        // difference between this and measuring a page with a `GeometryReader`:
        // the run's height would ride a render per settling pass, and
        // everything under it with it.
        .samples(\.layoutFrame, into: $room)
        .engine(tracking: $room) { cycle in
            // NOTHING IS DECIDED FROM A ROOM NOBODY HAS MEASURED. Every render
            // arms every engine, so this runs once over the room as DECLARED -
            // before any layout has happened - and a frame is read only once
            // the platform has really laid the view out. Until then
            // the state holds what is written beside it, and there is nothing
            // here to work out.
            if room.height > 0 {
                // A SIZE WORKED OUT FROM A MEASUREMENT DOES NOT TRAVEL, and
                // `snap(to:)` is the one write that says so - there, going
                // nowhere, standing still. Written as the plain name, which is
                // a set point, this number would crawl to its answer under the
                // application's motion - 200 ms unless said - with everything
                // under the run riding every step of it.
                $box.journey.snap(to: Self.fitted(in: room, at: ceiling, stepping: stepping).run)
            }

            guard phase == .measuring else { return .wait }

            waited += cycle.elapsedSeconds

            // THE ROOM MOVING STARTS THE CLOCK OVER: what is being waited for
            // is a measurement that has HELD STILL, not one that has merely
            // arrived.
            if room != held {
                held = room
                still = 0
            } else {
                still += cycle.elapsedSeconds
            }

            let settled = room.height > 0 && still >= Self.steady

            // AND PATIENCE IS THE OTHER BOUND. An entrance is worth less than a
            // page nobody can see, so a room that never settles - or never
            // arrives at all - must not hold the page at nothing for ever.
            // Keeping it is the engine's OWN business: an engine that answers
            // `.again` holds the display's clock open, and nothing else will
            // ever put it still.
            guard settled || waited >= Self.patience else { return .again }

            $shown.journey.move(to: 1, .eased(Self.entrance))
            // `phase` is named in no `tracking:`, so writing it wakes
            // nothing and the entrance is over for good - the engine goes on
            // waking for `room`, sizing the run, and answering `.wait` at the
            // guard above.
            phase = .arriving

            return .wait
        }
        // AND THE SAME MEASUREMENT AGAIN, for the one answer that is DRAWN
        // rather than worn. A body reading `room` would be built again on every
        // settling pass, so a row's presence is taken from a report the tree
        // hears instead. This one is quiet - it writes only where the
        // answer actually flips, which a user does by turning the device or
        // dragging the window past a threshold.
        .onFrameChanged { frame in
            let answer = Self.fitted(in: frame, at: ceiling, stepping: stepping).chrome
            guard answer != chrome else { return }

            chrome = answer
        }
        // THE ROWS STAND WHERE THE ROOM PUTS THEM, AT ONCE: their places are
        // worked out from the very measurement that decides them, and a row
        // traveling there would lag the room it was measured in. Reading a
        // frame says nothing of the kind by itself, so the grid says it.
        .motionLaw(.none)
        .opacity($shown)
        // No home button: this is it. The inspector stays, as it does on
        // every page - what each render cost is a question about any of them.
        // The card names the page, which shows no title of its own.
        .galleryPage("Home")
        .showsTitle(false)
    }

    /// Where the page is in coming in.
    private enum Entrance {
        /// Waiting for the room to hold still.
        case measuring

        /// The fade is running, and the engine has nothing left to do.
        case arriving
    }

    /// How much of the page stands beside the run of cards.
    ///
    /// ON THE WEB THE FOOT ALWAYS STANDS - it says whose the page is - and what
    /// stands under the cards is what the room gives up first instead: the
    /// buttons stepping them, then the words, both before the cards shrink.
    private enum Chrome {
        /// The heading, the cards, what stands under them and the two lines at
        /// the foot.
        case full

        /// The heading, the cards and the words under them, the buttons gone -
        /// on the Web.
        case worded

        /// The heading and the cards - the room has nothing to spare below.
        case heading

        /// The cards alone, which is what a phone on its side is.
        case cards

        /// Whether the block that says what this is stands.
        var heads: Bool { self != .cards }

        /// Whether the two lines at the foot stand.
        var foots: Bool {
            #if WEB
            true
            #else
            self == .full
            #endif
        }

        /// Whether the buttons stepping the cards stand.
        var steps: Bool {
            #if WEB
            self == .full
            #else
            true
            #endif
        }

        /// Whether the words saying what the middle card is stand.
        var captions: Bool {
            #if WEB
            self == .full || self == .worded
            #else
            true
            #endif
        }
    }

    /// The most chrome this DEVICE carries, before any room is measured.
    ///
    /// A phone on its side has no height for a heading. And the two lines at the
    /// foot are not a phone's at any size: its room is under the threshold
    /// however it is held, so asking would show them on the first render and
    /// take them away on the first measurement - which is a flash, and a resize
    /// of everything above them for nothing. Where there is never room, the
    /// answer is not to ask.
    private var affords: Chrome {
        guard device.info.formFactor == .phone else { return .full }

        return device.display.orientation == .landscape ? .cards : .heading
    }

    /// What the room holds, and how tall the run of cards stands in it.
    ///
    /// ONE FUNCTION BECAUSE TWO READERS ASK IT: the engine takes the height and
    /// the frame watcher takes the chrome. Answered apart they could disagree -
    /// a run sized for a heading no longer described overflows the row it
    /// stands in, and the words under it are what goes off the bottom.
    ///
    /// - Parameters:
    ///   - room: the page's own frame, as the platform laid it out.
    ///   - most: the most chrome this device carries.
    ///   - stepping: whether the buttons stepping the run stand under it.
    /// - Returns: the chrome that fits, and how tall the run stands.
    private static func fitted(in room: Rect, at most: Chrome, stepping: Bool) -> (chrome: Chrome, run: Double) {
        #if WEB
        return webFitted(in: room, at: most, stepping: stepping)
        #else
        // What the rows have to share, once the page's own margin is out.
        let usable = room.height - 2 * margin

        // WHAT IS LEFT FOR THE CARDS once the heading, the gap and the words
        // have theirs - the one number every choice below is made from, and
        // arithmetic over stated heights rather than a second measurement.
        let spare = usable - heading - gap - words

        // THE HEADING STANDS WHILE WHAT IT LEAVES IS STILL A RUN WORTH DRAWING.
        // It is the page saying what it is, which is why it goes last rather
        // than first: a phone's room holds it and a run at about half its
        // ceiling, and that is a better page than cards alone. Only where the
        // run would be smaller than it is worth drawing at do the cards take
        // the whole room.
        let heads = most.heads && spare >= least

        // AND THE TWO LINES AT THE FOOT go after both, being what a user
        // reads once they have found the cards. They cost the run their own
        // height, so they stand only where it can spare it AND still reach its
        // ceiling - a page that had to shrink the cards has nothing to add at
        // the bottom.
        let foots = most.foots && heads && spare - gap - footer >= gallery

        return (foots ? .full : (heads ? .heading : .cards),
                // The run takes what is left, up to its own ceiling.
                max(min(heads ? spare : usable - words, gallery), least))
        #endif
    }

    /// What the room holds on the Web, and how tall the run of cards stands in
    /// it. The foot stands always; the buttons stepping the run and then the
    /// words under it stand only beside a run at its ceiling, so they go
    /// first, in that order; only then does the run give up its height, down
    /// to the least worth drawing, and past that the heading goes.
    private static func webFitted(in room: Rect, at most: Chrome, stepping: Bool) -> (chrome: Chrome, run: Double) {
        let usable = room.height - 2 * margin - gap - footer
        let spare = usable - heading - gap
        let heads = most.heads && spare >= least
        let worded = heads && spare - words >= gallery
        let stepped = worded && stepping && spare - words - gap - buttons >= gallery
        let run = !heads ? usable : stepped ? spare - words - gap - buttons : worded ? spare - words : spare
        return (stepped ? .full : worded ? .worded : heads ? .heading : .cards, max(min(run, gallery), least))
    }

    /// How long the measurement has to hold still before the page takes it
    /// as settled, in seconds on the cycle's own clock.
    private static var steady: Double { 0.24 }

    /// How long it is worth waiting for a measurement at all, in seconds -
    /// past which the page simply arrives, an entrance being worth less than a
    /// page nobody can see.
    private static var patience: Double { 1.5 }

    /// How long the page takes to come in, in milliseconds.
    private static var entrance: Duration { .milliseconds(700) }

    /// The page's own margin, which the rows do not get to share.
    private static var margin: Double { 24 }

    /// How tall the block that says what this is stands - the mark, the name,
    /// the sentence under it and the count.
    ///
    /// STATED RATHER THAN MEASURED, for the reason `caption` is: the room
    /// left for the cards is what this block does not take, so measuring it
    /// would size the run from something the run's own layout can move.
    /// Rounded UP, so a font a platform draws a little larger costs the page
    /// nothing but a few points of slack.
    private static var heading: Double { 250 }

    /// A run of cards at its largest - the gallery's own ceiling.
    private static var gallery: Double { 400 }

    /// The buttons stepping the run, as tall as the style's touch floor.
    private static var buttons: Double { 44 }

    /// The two lines at the foot, their gap included - both what they take out
    /// of the page and what they give it back by going: on the Web the line
    /// saying whose it is, wrapped onto three where the page is narrow.
    private static var footer: Double {
        #if WEB
        50
        #else
        54
        #endif
    }

    /// How tall the words under the run are - room for a summary of up to
    /// three lines and the count, at the sizes above.
    ///
    /// STATED RATHER THAN MEASURED, which is the whole point: a summary is a
    /// sentence, sentences differ in length, and a block left to its own
    /// height is a different height under every card. The run's room is what
    /// this block leaves, so that would resize the gallery on every swipe.
    /// Room for the longest rather than a cut to fit the shortest - nothing
    /// here is truncated, and a card whose summary is one line simply leaves
    /// the bottom of the block empty.
    private static var caption: Double { 88 }

    /// The gap between the run and the words under it.
    private static var gap: Double { 12 }

    /// What the words under the cards take out of the pair's room, the gap
    /// joining them included.
    private static var words: Double { caption + gap }

    /// The smallest a run of cards is worth drawing at.
    private static var least: Double { 150 }
}

/// WHAT THE CARD IN THE MIDDLE IS, in the words its own face has no room for.
///
/// A VIEW OF ITS OWN, AND IT IS THE READER OF THE POSITION - which is the whole
/// of why it is one: the page around it holds the heading, the run and the
/// footer, and a caption read in the PAGE's own closure would rebuild all of
/// them every card crossed. Here the read is this view's, so a card crossed
/// describes these two labels and leaves the page standing.
///
/// It is handed the catalog rather than the group: a class, compared by
/// identity, where a group holds its samples and could never compare cheaply.
private struct Caption: View {
    /// Every group there is - a class, so this view's inputs are three cheap
    /// ones.
    let catalog: Catalog

    /// Which card is in the middle. READ here, which is what makes this view
    /// the one built again when the user swipes.
    @Binding var position: Int

    /// What the device is and has, for the count - a phone is shown fewer samples.
    @Environment(\.device) private var device

    var body: some View {
        let groups = catalog.groups
        let group = groups[min(max(position, 0), max(groups.count - 1, 0))]

        // THE NAME IS NOT AMONG THEM: the card carries it, and saying it again
        // a card's width below reads as two things rather than one.
        return VStack {
            Text("\(group.shown(on: device).count) samples · tap the card to open")
                .fontSize(12)
                .textColor(Palette.accent)
                .horizontalTextAlignment(.center)

            Text(group.summary)
                .fontSize(14)
                .textColor(Palette.subtle)
                .horizontalTextAlignment(.center)
        }
        .spacing(4)
    }
}

/// The same run, a card at a time, directly under the cards it steps.
///
/// ON A DESKTOP ONLY: a finger has the run itself and needs no buttons, where a
/// mouse without a wheel - or a hand on a keyboard - has no way to turn it at
/// all. A VIEW OF ITS OWN for the reason the caption is one: whether an arrow
/// can be pressed follows the position, so this reads it and the page does not.
private struct Steps: View {
    /// Which card is in the middle - read for the arrows, written by them.
    @Binding var position: Int

    /// How many there are, which is where the arrows stop.
    let count: Int

    var body: some View {
        HStack {
            step("‹", to: position - 1)
            step("›", to: position + 1)
        }
        .spacing(10)
        .horizontalAlignment(.center)
    }

    /// One arrow: where it goes, and whether there is anything there.
    private func step(_ caption: String, to: Int) -> some View {
        Button(caption)
            .isEnabled(to >= 0 && to < count)
            .onClicked { position = to }
    }
}

/// One card of the run: a picture with a caption over it.
///
/// A VIEW OF ITS OWN, BUILT WITH TWO STRINGS AND A PICTURE, all compared by
/// value, which is what lets the run be described again - for the page's
/// caption, for a shape, for a press - while every card is CARRIED: a
/// composed view built with the same inputs is not built again, and the run
/// costs what the caption costs.
private struct GroupFace: View {
    let title: String
    let summary: String
    let picture: ImageSource

    var body: some View {
        ZStack {
            Grid {
                Image(picture)
                    .contentMode(.fill)

                Grid {
                    Text(title)
                        .fontSize(18)
                        .fontWeight(.bold)
                        .textColor(Palette.onBrand)
                        .lineBreak(.tailTruncation)
                        .padding(horizontal: 12, vertical: 10)
                }
                .background(Color(hex: 0x000000, opacity: 0.7))
                .verticalAlignment(.end)
            }
            // THE PICTURE IS CUT AT THE CARD'S EDGE: a picture told to FILL
            // the card is painted at its own size all over the layout, so the
            // grid holding it - a layout, with edges to cut at - clips it.
            .clipsContent(true)
        }
        .style(.card)
        // A CARD OF THE RUN IS A PICTURE WITH A CAPTION OVER IT, and the run
        // itself takes the touch - so nothing here is a control on any
        // platform. The card says which group it is, and what its summary
        // says, which is what a user who cannot see the picture goes by and
        // what a script asks for by name. Handle.swift has the rule.
        .accessibilityIdentifier(handle("group", title))
        .accessibilityLabel(title)
        .accessibilityHint(summary)
        .lineWidth(0)
        .shape(.roundedRectangle(16))
    }
}
