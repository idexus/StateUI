// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The properties of a view of type `Target` that are read as the host shows
/// them, each by its name: where every key handed to `samples(_:)` starts.
///
///     Slider($level).samples(\.value) { shown in percent = Int(shown * 100) }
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
