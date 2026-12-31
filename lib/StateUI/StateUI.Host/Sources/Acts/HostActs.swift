// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The acts every host performs itself - the application calls them and no control of its own stands behind them -
/// and how the ones that ask the time are read and answered, the same on every host.
/// Design: docs/design/host/runtime.md#acts
@_spi(Host) public enum HostActs {
    /// The acts every host performs: the focus, where a view stands, the questions for the user and a word to a
    /// screen reader, the
    /// clipboard, the time and the zones, the on-screen keyboard, a value kept - the application's or a scene's - a
    /// handler's failure told, the theme and the accent the application shows in, and a call stopped as its
    /// caller's run ends.
    public static let performed: [any ContractMember] = [
        FocusElementContract.focus, FocusElementContract.unfocus, ViewContract.presentationSample,
        ApplicationContract.alert, ApplicationContract.announce, ApplicationContract.cancelCall,
        ApplicationContract.chooseAction,
        ApplicationContract.confirm, ApplicationContract.currentTime,
        ApplicationContract.handlerFailed, ApplicationContract.hideOnScreenKeyboard,
        ApplicationContract.persistSceneValue, ApplicationContract.persistValue, ApplicationContract.prompt,
        ApplicationContract.readClipboard, ApplicationContract.share, ApplicationContract.useAccentColor,
        ApplicationContract.useTheme,
        ApplicationContract.utcOffset, ApplicationContract.writeClipboard,
    ]

    /// The acts a host with a `FileToolkit` performs: the files the user opens and saves, read, and what the system
    /// launches.
    public static let files: [any ContractMember] = [
        ApplicationContract.openFiles, ApplicationContract.saveFile, ApplicationContract.readFile, ApplicationContract.replaceFile,
        ApplicationContract.launchFile, ApplicationContract.launchAddress,
    ]

    /// The acts a host with a `NetworkToolkit` performs: the requests the application sends.
    public static let network: [any ContractMember] = [ApplicationContract.sendRequest]

    /// The answer to `currentTime`: the local day - its year, month and day - and the hour, the minute, the second
    /// and the millisecond of the local time.
    public static func currentTime(_ now: LocalDateTime) -> [MemberValue] {
        let (date, time) = (now.date, now.time)
        return [[date.year, date.month, date.day, time.hour, time.minute, time.second, time.millisecond]
            .map(Double.init).memberValue]
    }

    /// What `utcOffset` asks of: a zone by its name - nil for the local one - on a day - nil for now. Nil where a day is
    /// given and reads as none: it is never taken for now.
    public static func utcOffsetQuestion(_ call: HostActCall) -> (zone: String?, day: LocalDate?)? {
        let zone = call.arguments.value(0)?.string
        guard let given = call.arguments.value(1), given != .nothing else { return (zone, nil) }
        return LocalDate(memberValue: given).map { (zone, $0) }
    }

    /// The answer to `utcOffset`: how far the zone is from UTC, in minutes.
    public static func utcOffset(minutes: Int) -> [MemberValue] {
        [.number(Double(minutes))]
    }

    /// Why `utcOffset` fails for a day no calendar a toolkit holds has (`CalendarArithmetic.exists`).
    public static func noDay(_ day: LocalDate) -> ActFailure {
        ActFailure("no day \(day.year)-\(day.month)-\(day.day) stands in the calendar")
    }

    /// Why `utcOffset` fails for a zone the platform does not know.
    public static func unknownZone(_ name: String?) -> ActFailure {
        ActFailure("no time zone '\(name ?? "")' is known")
    }
}
