// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How a state crosses to the host for a property a control takes from it - what `setValue(_:on:as:)` is told. A
/// state takes only the ways its value can: animated where the host can animate it, a feed where it is numbers.
///
///     setValue(RatingBarContract.rating, on: state, as: .animated)
public struct StatePassage<Value>: Equatable, Sendable {
    /// The four ways, which the state's value narrows.
    enum Way: Equatable, Sendable {
        case oneWay, twoWay, feed, animated
    }

    /// The way this passage is.
    let way: Way

    /// Written to the host as it stands; nothing comes back.
    public static var oneWay: Self { Self(way: .oneWay) }

    /// Written to the host as it stands, and what the control reports lands back on the state - a switch flipped,
    /// a choice made.
    public static var twoWay: Self { Self(way: .twoWay) }

    /// Which way the value crosses at the host.
    var direction: AttachmentDirection {
        switch way {
        case .oneWay: .out
        case .twoWay, .animated: .inOut
        case .feed: .in
        }
    }

    /// Which of the host's doors a value of numbers goes through.
    var door: AttachmentDoor {
        switch way {
        case .oneWay, .twoWay: .plain
        case .feed: .feed
        case .animated: .animated
        }
    }
}

extension StatePassage where Value: LaneValue {
    /// Written by the host alone, and read by the application - what an element's own host measures.
    public static var feed: Self { Self(way: .feed) }
}

extension StatePassage where Value: ChannelValue {
    /// Animated by the host on the state's channel, and what the user moves reported back - so
    /// `$x.motionChannel?.move(to:)` moves the property, and a native control's report lands on the state.
    public static var animated: Self { Self(way: .animated) }
}
