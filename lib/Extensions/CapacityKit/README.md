# CapacityKit

Show how much of a limit is in use with a single gauge. Add the CapacityKit
product to a Swift target that uses StateUI. Both numbers use the same unit.

```swift
import CapacityKit
import StateUI

struct StorageSummary: View {
    var body: some View {
        CapacityGauge(Capacity(used: 57, limit: 50))
    }
}
```

The arc fills to its limit. The text and accessibility value show 114%.
A zero or invalid limit displays a dash. Leave the gauge room to fill its
cell, up to 200 points wide. Centering a gauge in a slot that shrinks to
its text can leave too little room for the arc.

`Capacity` is a public `ChannelValue` with two lanes, the amount first and
the limit second. The gauge draws a typed path using `Canvas(value:)`.
A client can also sample a shared binding with `Canvas(sampling:)`.

## Test without PackLight

Run `stateui repo test --suite capacitykit` from the repository root.
The package includes **CapacityLab**, a test application that opens
independent windows through StateUITesting. Its second display samples
a binding. The tests advance a clock by hand, change the room and
redirect motion midway. The lab lives in the test target. The public
library has no dependency on the app or the test runner.
