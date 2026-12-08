// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension WebRegistrations {
    /// The stacks, the grid and the ZStack: the room a layout leaves around and between its children, and the box it
    /// paints.
    static func layouts(_ registry: Registry<WebDOMView>) {
        registry.add(SplitViewContract.self, create: { _ in WebSplitView() }) { split in
            split.applies(LayoutMembers.splitMembers) { view, values in
                view.setPadding(values[PaddingElementContract.padding])
                view.arrange()
            }
            split.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            split.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
            split.declares(SplitViewContract.resized)
        }
        // A workspace surface places its groups' panels, headers, contents and dividers by its arrangement, as a split
        // places its panes.
        // Design: docs/design/host/workspace.md#one-element-many-places
        registry.add(SplitWorkspaceContract.self, create: { _ in WebSplitView(takingParts: ()) }) { surface in
            surface.applies(LayoutMembers.workspaceMembers) { view, values in
                view.setPadding(values[PaddingElementContract.padding])
                view.arrange()
            }
            surface.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            surface.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
            surface.declares(SplitWorkspaceContract.branchResized)
            surface.declares(SplitWorkspaceContract.dropTargetChanged)
            surface.declares(SplitWorkspaceContract.dropped)
            surface.declares(SplitWorkspaceContract.focusEntered)
            surface.declares(SplitWorkspaceContract.variantChanged)
        }
        registry.add(SplitDividerContract.self, create: { _ in WebSplitDivider() }) { divider in
            divider.property(SplitDividerContract.after) { view, _ in (view.placingLayout as? WebSplitView)?.arrange() }
            divider.declares(SplitDividerContract.contextChanged)
        }
        registry.add(StackContract.self, create: { _ in WebLayoutView(arrangement: .stack(.vertical)) }) { stack in
            stack.applies(LayoutMembers.stackMembers) { view, values in
                view.setStack(orientation: values[StackContract.orientation] ?? .vertical,
                    spacing: values[StackElementContract.spacing] ?? 0, lines: StackArithmetic.Lines(values))
                view.setPadding(values[PaddingElementContract.padding])
            }
            stack.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            stack.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }

        // A spacer is a box of its own its stack's flexbox grows, drawn as a layout's box; a separator in a stack is
        // the document's own rule.
        // Design: docs/design/host/layout.md#a-spacer
        registry.add(SpacerContract.self, create: { _ in WebLayoutView(arrangement: .layers) }) { space in
            space.applies(LayoutMembers.regionMembers) { view, values in applyBox(view, values) }
            space.realizesPreferredLengthsThroughItsStack()
        }
        registry.add(SeparatorContract.self, create: { _ in
            let rule = WebDOMView(tag: "hr")
            rule.attribute("class", "stateui-separator")
            return rule
        })

        registry.add(GridContract.self, create: { _ in WebLayoutView(arrangement: .grid) }) { grid in
            grid.applies(
                GridContract.rows, GridContract.columns, GridContract.rowSpacing, GridContract.columnSpacing,
                PaddingElementContract.padding) { view, values in
                view.setTracks(rows: values[GridContract.rows] ?? [], columns: values[GridContract.columns] ?? [])
                view.setGridSpacing(rows: values[GridContract.rowSpacing] ?? 0, columns: values[GridContract.columnSpacing] ?? 0)
                view.setPadding(values[PaddingElementContract.padding])
            }
            grid.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            grid.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }

        registry.add(ZStackContract.self, create: { _ in WebLayoutView(arrangement: .layers) }) { layers in
            layers.property(PaddingElementContract.padding) { view, padding in view.setPadding(padding) }
            layers.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            layers.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }
        // A surface is a box of its own that holds nothing, drawn as a layout's box.
        // Design: docs/design/host/layout.md#a-surface
        registry.add(SurfaceContract.self, create: { _ in WebLayoutView(arrangement: .layers) }) { fill in
            fill.applies(LayoutMembers.regionMembers) { view, values in applyBox(view, values) }
        }

        // A motion layout stands on the layers: its children where its run of placements puts them. It has no size
        // of its own, which CSS's size containment says.
        // Design: docs/design/host/layout.md#a-motion-layout
        registry.add(MotionLayoutContract.self, create: { _ in
            let layers = WebLayoutView(arrangement: .layers)
            layers.style("contain", "size")
            return layers
        }) { layers in
            layers.applies(LayoutMembers.boxMembers) { view, values in applyBox(view, values) }
            layers.property(LayoutContract.letsInputThrough) { view, lets in view.setLetsInputThrough(lets ?? false) }
        }
        // Where the user moves it is reported by the element, on the display's frames.
        // Design: docs/design/platforms/web/layout.md#scrolling
        registry.add(ScrollViewContract.self, create: { _ in WebScrollView() }) { scroll in
            scroll.applies(
                ScrollViewContract.orientations, ScrollViewContract.verticalScrollIndicator,
                ScrollViewContract.horizontalScrollIndicator, ScrollViewContract.scrollOffset,
                PaddingElementContract.padding) { view, values in
                let orientations = values[ScrollViewContract.orientations] ?? .vertical
                let bars = orientations == .horizontal
                    ? values[ScrollViewContract.horizontalScrollIndicator] : values[ScrollViewContract.verticalScrollIndicator]
                view.apply(
                    orientations: orientations, bars: bars ?? .automatic,
                    offset: values.changed(ScrollViewContract.scrollOffset) ? values[ScrollViewContract.scrollOffset] : nil)
                view.setPadding(values[PaddingElementContract.padding])
            }
            scroll.applies(scrollerBoxMembers) { view, values in
                // A scroller cuts what it shows by its own overflow, always: its box writes no cut.
                view.setBox(
                    background: values[BackgroundElementContract.background]?.memberValue,
                    stroke: values[BorderElementContract.stroke]?.memberValue,
                    lineWidth: values[BorderElementContract.lineWidth],
                    shape: values[BorderElementContract.shape]?.memberValue,
                    clips: false)
            }
            scroll.declares(ScrollViewContract.scrollStopped)
        }
    }

    /// What a scroller takes of its own box: what fills it, its outline and its shape.
    private static let scrollerBoxMembers = PropertyList(
        BackgroundElementContract.background, BorderElementContract.stroke, BorderElementContract.lineWidth,
        BorderElementContract.shape)


    private static func applyBox<Realized: ElementContract>(_ view: WebLayoutView, _ values: ElementValues<Realized>) {
        view.setBox(
            background: values[BackgroundElementContract.background]?.memberValue,
            stroke: values[BorderElementContract.stroke]?.memberValue,
            lineWidth: values[BorderElementContract.lineWidth],
            shape: values[BorderElementContract.shape]?.memberValue,
            clips: values[LayoutContract.clipsContent] ?? false)
    }

}
