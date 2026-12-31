// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#pragma once

// The layout of an ItemsView's grid: rows of columns sharing its width, each item where its place among them says.
// Design: docs/design/platforms/winui/items.md#a-grids-rows

#include "Relay.h"

namespace stateui {
    /// The layout of `list`'s grid, at least `minimum` a column and `spacing` apart both ways, every item as tall as the
    /// first that takes room, and `estimate` before one is measured.
    controls::VirtualizingLayout itemsGrid(controls::ItemsView const &list, double minimum, double spacing, double estimate);

    /// The view of `list` moved: its grid, where it is one, lays out the rows it shows where it laid out none of them.
    void itemsGridViewed(controls::ItemsView const &list);
}
