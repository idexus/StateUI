// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A contract of acts and events with no control behind them - an alert,
/// the clock, a battery that reports - which belong to the application.
///
///     enum NotesContract: ApplicationTier {
///         static let name = "Notes"
///
///         static let batteryLevel = ElementAct<Self, Void, Double>("batteryLevel")
///         static let batteryChanged = ElementEvent<Self, (Double, Bool)>("batteryChanged")
///
///         static let members: [any ContractMember] = [batteryLevel, batteryChanged]
///     }
///
///     let level = try await application.call(NotesContract.batteryLevel)
///
/// Its acts are called with `application.call` and `application.tell` and its events
/// heard with `HostEvents.on`: none of them names a control. An act of an
/// element's own is called through the element's handle instead, `Control.call`.
public protocol ApplicationTier: Contract {}
