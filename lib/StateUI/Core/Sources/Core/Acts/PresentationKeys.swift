// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The properties of a view of type `Target` a movement may be sent to, each
/// by its name: where every key handed to an aim's `move` starts.
///
///     try panel.move(\.width, to: 200)
///
/// A view has the keys of its own contract and of the tiers it wears, so a
/// stack has `\.width` and `\.spacing` and no `\.fontSize`. An application's
/// own control adds its own:
///
///     extension PresentationKeys where Target == RatingBar {
///         var rating: MovingKey<Double> { MovingKey(RatingBarContract.rating) }
///     }
public struct PresentationKeys<Target> {
    init() {}
}
