// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An aim: which control an act is about - where the element stands, the keys
// from the root down to it, declared on the view with `@Aim` and filled by the
// differ as it walks.
// Design: docs/design/core/acts.md#aims


/// Which control an act is aimed at, declared on the view beside its state.
///
///     @Aim(WebView.self) private var browser
///
///     WebView(address).aim(browser)
///     Button("Back").onClicked(policy: .ignoreWhileRunning) { try await browser.goBack() }
///
/// `.aim(_:)` puts it on a view, and the act reaches exactly that view: there is
/// no name to spell, and two instances of one composed view each aim at their
/// own. The declared type is the control, so the aim offers what that control
/// can do - `focus()` on one that takes the keyboard's focus, `goBack` on a web
/// view's. A view handed an aim keeps it in a plain property and aims at its
/// parent's control.
///
/// An aim is not a key: a collection's rows still want `.id()`, and the two
/// compose. An act on an aim that reached no view, or two, throws, and so does
/// one whose view has left - whatever view stands in its place since.
@propertyWrapper
@MainActor
public final class Aim<Target>: @MainActor CustomStringConvertible {
    /// Where the place lives - untyped, because the tree holds it too. Replaced at most
    /// once, by adoption, before anything holding the view can act.
    private(set) var box = AimBox()

    /// An aim at a control of this kind, aimed at nothing until `.aim(_:)`
    /// puts it on a view and that view renders.
    ///
    ///     @Aim(TextField.self) private var field
    ///
    /// - Parameter target: the kind of control it aims at.
    public init(_ target: Target.Type) {}

    /// The aim itself - what the declared property answers, and what
    /// `.aim(_:)` and the acts are written against.
    public var wrappedValue: Aim<Target> { self }

    /// Where it is aimed - "#17", the name an `.id()` gave the view,
    /// "nowhere" or "two views" - so printing one says something useful.
    public var description: String { box.label }

    /// The argument that tells the host which view an act is about: where the
    /// element stands, each key from the root down to it a number or the `.id()`
    /// name. Throws rather than guess where the aim is on no view or on two.
    var target: MemberValue {
        get throws { try box.target }
    }

    /// Where the element the aim is put on stands: the keys from the root down to it; nil where it is on none, or
    /// on two.
    @_spi(Host) public var place: [ElementID]? { box.place }

    /// The element the aim is put on, by its own key; nil where it is on none, or on two.
    @_spi(Host) public var element: ElementID? { box.place?.last }

    /// Performs an act of the aimed element's contract on it - the element
    /// first, then the arguments the contract declares - and answers with the
    /// values it declares.
    ///
    ///     extension Aim where Target == TrafficLight {
    ///         func flash(times: Int) async throws {
    ///             try await call(TrafficLightContract.flash, times)
    ///         }
    ///     }
    ///
    /// An application aims an act of its own at a control of its own this way:
    /// the host half registers a performer under the act's name and turns the
    /// identity back into the control. Both halves or neither - an aim this
    /// side sends alone is one no performer can resolve.
    ///
    /// Throws where the aim is on no view or on two, where the host could not
    /// perform the act, and where the answer is not what the contract
    /// declares. In a run a later event, its task's cancellation or its element
    /// leaving superseded, it throws `CancellationError` and the act never leaves.
    ///
    /// - Parameters:
    ///   - act: the member, written with its contract.
    ///   - arguments: its arguments, in the order the contract declares them.
    /// - Returns: the answer, as the contract declares it.
    @discardableResult
    public func call<
        Owner: WornContract, each Argument: HostRepresentable, each Answer: HostRepresentable
    >(
        _ act: ElementAct<Owner, (repeat each Argument), (repeat each Answer)>,
        _ arguments: repeat each Argument
    ) async throws -> (repeat each Answer) {
        let aimed = try target
        WornMembers.takes(box.contract, act)
        let reply = try await Renderer.shared.call(
            act.token, [aimed] + MemberValues.encode(repeat each arguments))
        return try MemberValues.answer(reply, of: act.token.name, as: repeat (each Answer).self)
    }
}

extension Aim: StateBox {
    /// Takes over the box of the aim this one follows, so every aim a view was built
    /// with aims through one box.
    func adopt(from other: AnyObject) {
        if let other = other as? Aim<Target> {
            box = other.box
        }
    }

    /// The box, which is what says two aims are one.
    var lender: AnyObject { box }
}

/// Any aim - what the state walk asks to tell an aim a view was handed from one it
/// declares.
/// Design: docs/design/core/acts.md#an-aim-a-view-is-handed
@MainActor
protocol AnyAim: AnyObject {
    /// The box it aims through.
    var box: AimBox { get }
}

extension Aim: AnyAim {}

/// The box behind an `Aim`, where the differ leaves where the element stands and
/// an act reads it.
@MainActor
final class AimBox: Hashable {
    /// The contract of the element it was last put on, which says what acts it takes.
    var contract: (any ElementContract.Type)?

    /// Where the element this was last put on stands: the keys from the root down to it.
    private var standing: [ElementID]?

    /// The identities a list wearing this wrote for an item, in the order they show - set as the list is built.
    var resolves: ((Any) -> [String])?

    /// Which walk last attached it, so a second view in one walk is a conflict.
    private var walk = 0

    /// Whether the last walk found it on two elements; the next walk's first
    /// attachment clears it.
    private var conflicted = false

    /// Attaches where the element stands, `place`: the first attachment of a walk takes it, a second in the same
    /// walk is a conflict.
    func attach(_ place: [ElementID], walk: Int) {
        if self.walk != walk {
            self.walk = walk
            standing = place
            conflicted = false
        } else if standing != place {
            conflicted = true
        }
    }

    /// The element `element` it was put on left the tree: unless this walk put it on another, it is on no view now -
    /// its view's removal revokes it as it does the view's handlers.
    func leave(_ element: ElementID, walk: Int) {
        guard self.walk != walk, standing?.last == element else { return }
        standing = nil
        conflicted = false
    }

    /// The act argument this box aims with - each key from the root down, a number or the author's name as text,
    /// as an element's own manual id crosses - or why it cannot.
    var target: MemberValue {
        get throws {
            if conflicted {
                throw StateUIError.aimOnTwoViews
            }
            guard let standing else { throw StateUIError.aimOnNoView }
            return .values(standing.map { key in
                switch key {
                case .numbered(let number): .number(Double(number))
                case .named(let name): .string(name)
                }
            })
        }
    }

    /// Where the element this is on stands; nil where on none, or on two.
    var place: [ElementID]? { conflicted ? nil : standing }

    /// What `Aim.description` says.
    var label: String {
        if conflicted { return "two views" }

        switch standing?.last {
        case .numbered(let number)?: return "#\(number)"
        case .named(let name)?: return name
        case nil: return "nowhere"
        }
    }

    /// Two boxes are the same box: this is storage, the way a `@State` is.
    nonisolated static func == (left: AimBox, right: AimBox) -> Bool {
        left === right
    }

    /// By identity, matching `==`.
    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}
