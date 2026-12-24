# The C library

`StateUIFoundation` is the ground StateUI and an application build on that
needs no interface: the platform's C library behind one import, what is
built on it, and the model's days, times and zone names. It is a
module of the StateUI package, travels in the StateUI library, and is a product
of its own for a package of models.

Every platform names its C library differently - Darwin, Android, Glibc,
CRT on Windows, WASILibc on the Web - and a file that wants `exp`, `sin` or
`pow` would otherwise say all five. `StateUIFoundation` imports the one
there is and passes it on: `import StateUIFoundation` is that arithmetic on
every platform. It passes the library on rather than declaring functions of
its own of the same names, so a file that also imports Apple's Foundation,
which passes Darwin on too, meets one `exp`, not two. A platform whose C
library it does not know stops the build there, by name, rather than leaving
an empty module to fail far away at the first `exp`.

What a platform holds beyond its C library is no part of what it passes on:
a basic built on it imports it under its own condition - Windows' threads
below - and so does a file that needs it for itself, Apple's run loop.

An application that imports the foundation meets the C library and the model's
four types: every basic it builds on the library is the host's, behind
`@_spi(Host)`, and a guard (`FoundationSurfaceTests`) refuses another
declaration it opens to anyone else.

One import for the arithmetic is kept on every platform for what the other one
costs. On the Web, one `import Foundation` for one `sin` in a module of its own
takes a program that already encodes JSON by `FoundationEssentials` from 3.7 to
19 megabytes compressed: Foundation's calendars and languages come with it. The
foundation itself imports the C library alone (`testTheModelsModuleStandsAlone`).

## The model's types

`LocalDate`, `LocalTime`, `LocalDateTime` and `TimeZoneName` stand here so a
package of models takes them with no interface ([values without a
zone](../types/dates-and-time.md#values-without-a-zone)). StateUI passes the
four on by name (`ModelTypes.swift`), so `import StateUI` shows them and shows
no C library with them: an application that wants `sin` in a view imports this
module too, and meets one declaration of each type, not two.

## One copy in a process

StateUI's dynamic library holds this module, and an application's package of
models may link the product `StateUIFoundation` beside it. Two copies would be
two types: a cast fails and a conformance is not found, with nothing said at
the build. Swift Build, SwiftPM's build system by default since Swift 6.4,
sees the module taken by two roads and makes one dynamic library of it for the
process. Whoever had it through StateUI's library alone then finds none of its
symbols, so every package of StateUI's own that a head is built of takes the
product by name (`testEveryPackageOfTheLibraryTakesTheModelsModuleItself`), and
an application takes nothing more: its head brings the library, and it is one in
every application, with a package of models or without. The Gallery's models are
such a package (`apps/Gallery/Models`), so every host's build proves the graph.

On Windows Swift Build shares no module. A module's product type there is an
object library, which its check for a module linked twice does not take for one
(`org.swift.product-type.library.object`, `ProductPlan` of 6.4.2), so the linker
meets each symbol twice and stops. StateUI's library carries the one copy there
as it always did: a package that builds on Windows takes the product everywhere
else (`sharingModules`), and a package of models takes `StateUI` there. When
Swift Build shares modules on Windows too, the conditions go.

The native build system, which SwiftPM is taking away, puts one copy in the
library and one in the application. The handbook says so
([the product and the import](../../concepts/dates-and-time.md#the-product-and-the-import)).

`Date` is the one name the library takes from Apple's Foundation, in three
sources and by the narrowest module that holds it: `FoundationEssentials` where
the platform has it, Foundation on Apple
(`testTheLibraryKeepsItsFourNonNegotiables`).

## Which thread

`currentThreadNumber()`, the host's, says which thread code runs on, as a number to
compare - the thread's own, as a debugger shows it: `pthread_threadid_np` on
Apple, `pthread_self` where there are other POSIX threads, `GetCurrentThreadId`
on Windows, and nought on the Web, where one thread runs everything. Two
threads alive at once never share one; an ended thread's may come back. The UI
thread's executor keeps the number of the thread it drains on, and compares.
An application asks whether it runs on the UI thread as Swift asks it,
`MainActor.preconditionIsolated`.

## The environment and the standard error

`environmentVariable(_:)` reads one of the process's environment variables -
`_dupenv_s` on Windows, `getenv` elsewhere - and `writeStandardError(_:)`
writes to the standard error, which nothing buffers, every byte of it: a write
the system cuts short, or a signal interrupts, goes on from where it stopped.
They stand here, the host's, so the host layer and every host read a switch
and write a line without a condition of their own.

## Conditions

`canImport` asks for a module only to import it; what a platform does is
asked by `os()`. A chain choosing what each platform does names every
platform it knows and ends in `#error`, so a platform it does not know stops
the build by name rather than taking a branch written for another.

## Its tests on every platform

Each branch is proved where it runs: the foundation's tests
(`StateUIFoundationTests`) on the Mac with the root package's, on Linux and on
Windows first in a whole run of the GTK and the WinUI host's tests
(`stateui repo test --suite host:gtk`, `host:winui`), and the thread number in Android's test
application and in the Web suite, through `@_spi(Host)` as a host imports it, the one platform each that compiles its
branch.
