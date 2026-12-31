// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The frames a case reads whole: the eight numbers a host reports, before a key takes its space's.
extension SampleKeys where Target: View {
    /// Where the view's layout puts it.
    public var layoutNumbers: SampleKey<[Double]> { SampleKey(ViewContract.layoutFrame) }

    /// The rectangle around what is drawn of it.
    public var presentationNumbers: SampleKey<[Double]> { SampleKey(ViewContract.presentationFrame) }
}

extension View {
    /// Hands `take` the numbers of each frame the view's layout puts it at.
    public func hearsLayoutFrame(_ take: @escaping @MainActor ([Double]) -> Void) -> Modified {
        samples(\.layoutNumbers, .always, take)
    }

    /// Hands `take` the numbers of each rectangle the view is drawn in.
    public func hearsPresentationFrame(_ take: @escaping @MainActor ([Double]) -> Void) -> Modified {
        samples(\.presentationNumbers, .always, take)
    }
}

/// A frame a specimen reports, and what hears its numbers.
@MainActor
public struct HearFrame: Worn {
    /// The frame: `ViewContract.layoutFrame` or `.presentationFrame`.
    let frame: ElementProperty<ViewContract, [Double]>

    /// What hears it.
    let take: @MainActor ([Double]) -> Void

    /// `frame` heard by `take`.
    public init(
        _ frame: ElementProperty<ViewContract, [Double]>, _ take: @escaping @MainActor ([Double]) -> Void
    ) {
        (self.frame, self.take) = (frame, take)
    }

    public func worn<Element: ModifiableElement>(by element: Element) -> Element where Element.Modified == Element {
        guard let view = element as? any View else { return element }
        return hearing(view) as? Element ?? element
    }

    /// `view` hearing the frame: itself again, as each of its modifiers answers.
    private func hearing<Shown: View>(_ view: Shown) -> Any {
        frame.token == ViewContract.layoutFrame.token
            ? view.hearsLayoutFrame(take) : view.hearsPresentationFrame(take)
    }
}
