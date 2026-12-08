// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension AndroidRegistrations {
    /// The stacks, the grid, the ZStack and the scroller: the room a layout leaves around and between its
    /// children, and the box it paints.
    static func layouts(_ registry: Registry<AndroidView>) {
        registry.add(SplitViewContract.self, create: { _ in AndroidSplitView() }) { split in
            split.applies(LayoutMembers.splitMembers) { view, _ in
                view.invalidateMeasurements()
            }
            split.applies(boxMembers) { view, values in applyBox(view, values) }
            split.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            split.property(LayoutContract.letsInputThrough) { view, lets in view.passEmptySpace(lets ?? false) }
            split.declares(SplitViewContract.resized)
        }
        // A workspace surface places its groups' panels, headers, contents and dividers by its arrangement, as a split
        // places its panes.
        // Design: docs/design/host/workspace.md#one-element-many-places
        registry.add(SplitWorkspaceContract.self, create: { _ in AndroidSplitView(takingParts: ()) }) { surface in
            surface.applies(LayoutMembers.workspaceMembers) { view, _ in
                view.invalidateMeasurements()
            }
            surface.applies(boxMembers) { view, values in applyBox(view, values) }
            surface.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            surface.property(LayoutContract.letsInputThrough) { view, lets in view.passEmptySpace(lets ?? false) }
            surface.declares(SplitWorkspaceContract.branchResized)
            surface.declares(SplitWorkspaceContract.dropTargetChanged)
            surface.declares(SplitWorkspaceContract.dropped)
            surface.declares(SplitWorkspaceContract.focusEntered)
            surface.declares(SplitWorkspaceContract.variantChanged)
        }
        registry.add(SplitDividerContract.self, create: { _ in AndroidSplitDividerView() }) { divider in
            divider.property(SplitDividerContract.after) { view, _ in view.invalidateMeasurements() }
            divider.declares(SplitDividerContract.contextChanged)
        }

        registry.add(StackContract.self, create: { _ in AndroidStackView(orientation: .vertical) }) { stack in
            stack.applies(LayoutMembers.stackMembers) { view, values in
                view.orientation = values[StackContract.orientation] ?? .vertical
                view.spacing = values[StackElementContract.spacing] ?? 0
                view.lines = StackArithmetic.Lines(values)
                view.padding = values[PaddingElementContract.padding] ?? Insets(0)
            }
            stack.applies(boxMembers) { view, values in applyBox(view, values) }
            stack.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            stack.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }

        // A spacer is a box of its own the stack's arithmetic sizes, drawn as a layout's box; a separator in a stack is
        // the theme's line.
        // Design: docs/design/host/layout.md#a-spacer
        registry.add(SpacerContract.self, create: { _ in AndroidZStackView() }) { space in
            space.applies(outlineMembers) { view, values in applyBox(view, values) }
            space.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            space.realizesPreferredLengthsThroughItsStack()
        }
        registry.add(SeparatorContract.self, create: { _ in AndroidSeparatorView() })

        registry.add(GridContract.self, create: { _ in AndroidGridView() }) { grid in
            grid.applies(
                GridContract.rows, GridContract.columns, GridContract.rowSpacing, GridContract.columnSpacing,
                PaddingElementContract.padding) { view, values in
                view.rows = values[GridContract.rows] ?? []
                view.columns = values[GridContract.columns] ?? []
                view.rowSpacing = values[GridContract.rowSpacing] ?? 0
                view.columnSpacing = values[GridContract.columnSpacing] ?? 0
                view.padding = values[PaddingElementContract.padding] ?? Insets(0)
            }
            grid.applies(boxMembers) { view, values in applyBox(view, values) }
            grid.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            grid.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }

        registry.add(ZStackContract.self, create: { _ in AndroidZStackView() }) { layout in
            layout.property(PaddingElementContract.padding) { view, padding in view.padding = padding ?? Insets(0) }
            layout.applies(boxMembers) { view, values in applyBox(view, values) }
            layout.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            layout.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }

        // A surface is a box of its own that holds nothing, drawn as a layout's box.
        // Design: docs/design/host/layout.md#a-surface
        registry.add(SurfaceContract.self, create: { _ in AndroidZStackView() }) { fill in
            fill.applies(outlineMembers) { view, values in applyBox(view, values) }
            fill.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
        }

        // A motion layout stands on the ZStack: its children where its run of placements puts them.
        registry.add(MotionLayoutContract.self, create: { _ in
            let layout = AndroidZStackView()
            layout.motionLayout = true
            return layout
        }) { layout in
            layout.applies(boxMembers) { view, values in applyBox(view, values) }
            layout.property(VisualElementContract.ignoresInput) { view, ignores in view.setIgnoresInput(ignores ?? false) }
            layout.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }

        // Where the user moves it is reported by the element, on the display's frames.
        // Design: docs/design/platforms/android/layout.md#scrolling
        registry.add(ScrollViewContract.self, create: { _ in AndroidScrollView() }) { scroll in
            scroll.applies(
                ScrollViewContract.orientations, ScrollViewContract.verticalScrollIndicator,
                ScrollViewContract.horizontalScrollIndicator, ScrollViewContract.scrollOffset,
                PaddingElementContract.padding) { view, values in
                view.apply(
                    orientations: values[ScrollViewContract.orientations] ?? .vertical,
                    padding: values[PaddingElementContract.padding] ?? Insets(0),
                    verticalBar: values[ScrollViewContract.verticalScrollIndicator] ?? .automatic,
                    horizontalBar: values[ScrollViewContract.horizontalScrollIndicator] ?? .automatic,
                    offset: values.changed(ScrollViewContract.scrollOffset) ? values[ScrollViewContract.scrollOffset] : nil)
            }
            scroll.applies(
                BorderElementContract.shape, BorderElementContract.stroke,
                BorderElementContract.lineWidth) { view, values in
                // A scroller always cuts what it shows to its bounds; a shape cuts it to the shape.
                view.setOutline(AndroidLayoutView.Box(
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    width: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue,
                    clips: values[BorderElementContract.shape] != nil))
            }
            scroll.declares(ScrollViewContract.scrollStopped)
            scroll.applies(RefreshElementContract.isRefreshEnabled, RefreshElementContract.isRefreshing) { view, values in
                view.applyRefresh(values)
            }
            scroll.declares(RefreshElementContract.refreshRequested)
        }
    }

    /// What a spacer or a surface takes of its box: its outline and its shape - it holds nothing to cut.
    private static let outlineMembers = PropertyList(
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape)

    /// What every layout takes of its own box: its outline, its shape and its cut.
    private static let boxMembers = PropertyList(
        BorderElementContract.stroke, BorderElementContract.lineWidth, BorderElementContract.shape,
        LayoutContract.clipsContent)

    private static func applyBox<Realized: ElementContract>(_ view: AndroidLayoutView, _ values: ElementValues<Realized>) {
        view.setOutline(AndroidLayoutView.Box(
            stroke: values[BorderElementContract.stroke]?.memberValue,
            width: values[BorderElementContract.lineWidth],
            shape: values[BorderElementContract.shape]?.memberValue,
            clips: values[LayoutContract.clipsContent] ?? false))
    }

}
