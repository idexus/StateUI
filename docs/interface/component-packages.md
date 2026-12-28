# Sharing a component in a Swift package

| You want | Start here |
| --- | --- |
| use an existing package in your application | [Add CapacityKit to an app](#add-capacitykit-to-an-app) |
| publish a reusable view of your own | [Create a package](#create-a-package) |
| let a custom value animate | [Keep the two quantities together](#keep-the-two-quantities-together) |
| exercise a package without a host app | [Test the boundary](#test-the-boundary) |

[PackLight](../../apps/PackLight/README.md) counts grams.
[CapacityKit](../../lib/Extensions/CapacityKit/README.md) knows only how
much is in use and what the limit is. The same gauge can show storage in
bytes or a load in grams. Supply both numbers in the same unit.

## Add CapacityKit to an app

Open the application's own `Package.swift`, the one beside `Sources/`.
SwiftPM needs two connections. One locates the package. The other makes
its product available to the target that imports it.

1. For an app in `apps/PackLight`, add this entry to the package's
   `dependencies` array. The path starts at the folder of the manifest.

   ```swift quote
   .package(path: "../../lib/Extensions/CapacityKit"),
   ```

2. Add the product to the `dependencies` of the shared UI target,
   `PackLightUI` here. When the package, product and module have the
   same name, the entry is simply

   ```swift quote
   "CapacityKit",
   ```

3. Add that same entry to a test target only if its tests import
   `CapacityKit` directly. Leave the platform heads alone. They build
   the shared target and get its dependencies through it.
4. Import the module in the Swift file using the gauge.

```swift
import StateUI
import CapacityKit

struct Bag: View {
    @State private var bottles = 1

    var body: some View {
        VStack {
            CapacityGauge(Capacity(used: 4200 + 750 * Double(bottles), limit: 5000))
            Button("One more bottle") { bottles += 1 }
        }
        .spacing(12)
    }
}
```

Put `Bag()` in your page. The first reading is 99%. One click gives
114%. The arc stops at the limit and the label still tells you the real
usage. If Swift says `no such module 'CapacityKit'`, check that the target
compiling this file lists the product. A package dependency alone only
makes the package available for selection.

See [the application manifest](../../apps/PackLight/Package.swift) and
[the running weight card](../../apps/PackLight/Sources/Equipment/WeightCard.swift).
For a separate checkout with the two projects side by side the package
path would be `../CapacityKit`. The app, its heads and the component
must all resolve the same StateUI checkout.

## Create a package

Run this beside your application. In a workspace, omit `--checkout` to use its library.

```sh
stateui new TrailKit --kind component --checkout /path/to/StateUI
cd TrailKit
stateui test run --suite TrailKit
```

The package contains a public `Caption` view, a test that imports the product and
a README showing the two connections to the app. A component has no platform
heads or application identifier. It stays out of the workspace's application list.
Use the same checkout for the app and its components.

Use the same name for the package folder, library product and Swift module.
Choose a name Swift can import without backticks. For example, the component
generator accepts `ClassKit` and rejects `class` before creating the folder.
The example uses these paths.

```text
lib/Extensions/CapacityKit/
  Package.swift
  Sources/CapacityKit/
    Values/Capacity.swift
    Views/CapacityGauge.swift
  Tests/CapacityKitTests/
    CapacityTests.swift
    CapacityLab.swift
    CapacityLabTests.swift
```

Start from [CapacityKit's manifest](../../lib/Extensions/CapacityKit/Package.swift).
Keep the platform minimums and Swift settings of the consuming app.
For the paths above the two package dependencies are

```swift quote
.package(name: "StateUIRoot", path: "../../.."),
.package(name: "StateUITesting", path: "../../../lib/StateUI/StateUI.Testing"),
```

The product publishes exactly the module the app imports.

```swift quote
products: [.library(name: "CapacityKit", targets: ["CapacityKit"])],
```

The library target selects the dynamic StateUI product on native hosts
and `StateUIStatic` on WebAssembly. Both are imported as `StateUI`.
Keep the manifest's `sharingModules` condition for the foundation
product. On Apple platforms and Windows the dynamic library carries it. Only the
test target needs `StateUITesting`. There is no platform registration
for a component built entirely from public views.

## Keep the two quantities together

Start with the input your component needs. When both the amount and
the limit can change during an animation, describe them as two lanes
of one [animatable value](extending.md#a-value-of-your-own). Keep their
order identical on the way out and back. Reject malformed input before
indexing it.

Here is a minimal version of the two source files together. Its bar
shows how the drawing uses the available width. The package's
[full gauge](../../lib/Extensions/CapacityKit/Sources/CapacityKit/Views/CapacityGauge.swift)
uses the same input to stroke a semicircle and supply an accessible
reading.

```swift
import StateUI

/// The two quantities measured in the same unit.
public struct Capacity: ChannelValue {
    /// How much is in use.
    public let used: Double
    /// The upper bound.
    public let limit: Double

    /// A measurement and its limit.
    public init(used: Double, limit: Double) {
        self.used = used
        self.limit = limit
    }

    /// One number for each quantity.
    public static var lanes: Int { 2 }
    /// The amount comes first.
    public var carried: CarriedForm { .lanes([used, limit]) }

    /// Restores a pair in the same order.
    public init?(carried: CarriedForm) {
        guard case .lanes(let values) = carried, values.count == Self.lanes else { return nil }
        self.init(used: values[0], limit: values[1])
    }
}

/// A bar that fills up to its limit.
public struct CapacityGauge: View {
    private let value: Capacity

    /// The value the app wants to show.
    public init(_ value: Capacity) { self.value = value }

    /// The current reading controls the width.
    public var body: some View {
        Canvas(value: value) { size, current in
            let fraction = current.limit > 0 ? min(1, max(0, current.used / current.limit)) : 0
            Draw.fillColor(.steelBlue)
            Draw.fillRectangle(x: 0, y: 0, width: size.width * fraction, height: size.height)
        }
        .height(12)
        .motionLaw(.eased(.milliseconds(300)))
    }
}
```

A public Swift struct still needs a public initializer for another
module to construct it. Keep the application's state with the application.
The component receives a value. Its drawing reads the frame given to
it and writes no state. When several views follow one shared animation,
use [Canvas sampling](../controls/Canvas.md) with the same binding.

## Test the boundary

Import the package as a client does. A value test should round-trip the
two lanes, reject a missing lane and keep a reading above the limit.
For a view test use [a test window](testing.md#test-a-measured-page)
with a size and [a clock](testing.md#time-wound-by-hand). Check the
halfway reading before changing direction. The test target can own
a small application, as [CapacityLab](../../lib/Extensions/CapacityKit/Tests/CapacityKitTests/CapacityLab.swift)
does, without importing PackLight.

At the root of this repository, run

```sh
stateui repo test --suite capacitykit
stateui repo test --suite packlight
stateui preview --scenario packlight.weight
```

For your own application, run `stateui test list` in its folder and
`stateui test run --suite <id>` with the printed name. Also build an
actual native head and the Web head. A test window can check behavior
and geometry. Inspect the running gauge for contrast, clipping and motion
in each theme.
