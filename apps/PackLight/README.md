# PackLight

Plan a trip, check off equipment and see how much the packed items weigh.
Run these commands from the StateUI checkout.

```sh
stateui run --project apps/PackLight --host appkit
stateui run --project apps/PackLight --host web --configuration release
stateui repo test --suite packlight
stateui repo test --suite capacitykit
stateui preview --scenario packlight.edit
stateui preview --scenario packlight.weight
```

## Try a trip

- In **Dolomites weekend**, increase the water bottle quantity to two.
  The packed weight changes from 4.95 kg to 5.7 kg. The gauge reads 114%
  and the pack is 700 g over its 5 kg limit. Undo the change on the toolbar.
- Select an item name and edit the name, note, grams per item and category
  in that row. Save with the checkmark or cancel with the cross. Sort the
  list while editing. The draft stays with the same item, even if another
  item has the same name.
- Search by name, note or category. To reorder, clear the
  search, finish editing and choose **List order**. Hold anywhere on an item
  and drag the whole row onto another. A short tap still edits or checks it. The quantity applies
  to every unit of that row. Only checked rows contribute to the weight.
- Use the sidebar to choose a trip or start another one. The platform
  determines when the sidebar slides over the current trip. The summary
  moves above the items when the detail has less than 768 points.

## Keep a list

Each new window starts with three example trips. The weight limit and
display unit are application settings. **Save a list before closing its
window** to keep your changes. The trip actions menu can export, copy and
share the checklist. The system can decline a share or clipboard operation.
Open a saved file or drop it on the trip sidebar to create a new trip.
The original trips stay in place.

A UTF-8 checklist starts with the trip name. Each item has a check mark,
count, whole grams per unit, category and name. An indented note belongs to
the preceding item. For example,

```text
# Weekend
- [x] 2 × 750 g | Food & water | Water bottle
  > Side pocket
- [ ] 1 × 130 g | Clothing | Gloves
```

A trip holds up to 500 items. Each row has 1–99 units of 1–99,999 grams.
Names and notes occupy up to 512 UTF-8 bytes each. A file can be up to 1 MiB.
An unreadable record rejects the whole import.

## Check another StateUI revision

Use the application and [CapacityKit](../../lib/Extensions/CapacityKit/README.md)
at the same known revision. Keep their sources, resources and tests unchanged.
Point their SwiftPM dependency paths at the checkout being tested, including
the public test package and any platform heads. From the copied application,
run `stateui test list` and `stateui test run --suite PackLight`. The tests
exercise application behavior through public controls and test windows.
They read registered file bytes and handle cancellation, an unconfirmed
share, a selected target and a completed activity.
Use the running app to verify the native toolbar, focus above a software
keyboard, file dialogs and the share sheet.
