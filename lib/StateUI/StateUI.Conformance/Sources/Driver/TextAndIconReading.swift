// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a host shows of an element's words and picture, read from its native control, said as the member says it
/// (`TextAndIconElementContract.shows`): both, the words alone or the picture alone - one reading for every driver.
@_spi(Host) public enum TextAndIconReading {
    /// `text` whether its words show, `icon` whether its picture does.
    public static func said(text: Bool, icon: Bool) -> MemberValue {
        (text && icon ? TextAndIconShown.textAndIcon : text ? .textOnly : .iconOnly).memberValue
    }
}
