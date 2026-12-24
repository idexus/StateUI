# The dictionary and the matrix

`docs/controls/` holds one page per element contract and per tier, and
`docs/platform-contract.md` is the implementation matrix. Wherever a
contract can say it, both are rendered from the contracts and the verdicts
the hosts' test runs write, so the handbook cannot drift from the code.

## Rendered from the contracts

```text
  an element contract
      first paragraph of its doc  ------------->  the opening of its page
      its example  ---------------------------->  a Swift block under that paragraph
      its guide, where it has one  ------------>  the sections under the example
      layer  ---------------------------------->  the "Layer:" line; the meaning comes
                                                  from ElementLayer's case docs
      tiers, as worn  ------------------------->  "Inherits:", and a table per tier
      members  -------------------------------->  a row each: name, kind, value, layer,
                                                  a mark per host, notes
      the element's verdict and its members' ->  the hosts table under the legend: a row
                                                  per host - made, its members counted by
                                                  every mark, what it is there, why a mark
                                                  is empty
  a tier contract
      first paragraph  ------------------------>  the tier's page
      its example  ---------------------------->  a Swift block under that paragraph
      first sentence  ------------------------->  the tier list, and the line over the
                                                  tier's table on every element page
  each host's verdict files (exports/marks)  --->  the marks and their notes
  the matrix's native mapping  ---------------->  the hosts table's "Realization" column
  the views' on... modifiers  ----------------->  the modifier an event is heard through
```

The matrix's blocks - the dictionary's two tables, element creation, the
members, the shared members, the acts and the vocabulary - are rendered the
same way, between marker comments in `docs/platform-contract.md`, and so are
the index's - the legend, the controls, the parts of an application's
structure, the tiers and the layers - in `docs/controls/README.md`.

## The first paragraph

The dictionary reads the `///` lines directly above `public enum
...Contract:` and takes their first paragraph as one line. That paragraph
opens the element's page, and a tier's first sentence stands alone in the
tier list and above the tier's table on every element page that wears it.
So a contract's first paragraph says what the element is, in plain words, to
someone reading the dictionary: no example, no reference, and a first
sentence that stands on its own. Detail belongs to the view's own
documentation, and the page's example to the dictionary (Examples).

## Examples

Every page shows its contract in use right under its first paragraph: a
short Swift block, before the hosts and the members. An element's example
declares it as an application does - a control with its purpose value and a
modifier or two, a structure part through the modifier or the arrangement
that declares it (`.toolbar { }`, `.overlays { }`, `.sheet { }`); a tier's
example writes its members on one of the elements wearing it.

The examples are written once, in the dictionary's own source,
`ControlDictionary+Examples.swift` beside `ControlDictionary.swift` in the
core's tests: one entry per contract, keyed by the contract type, so an
example of a contract that is gone does not compile.
`ControlDictionaryTests` refuses a contract with no example or with two, and
an example of a contract with no page. The renderer copies each into its
page, and the Gallery's `DocumentationExamplesTests` compiles each block of
the pages as it compiles every block of the handbook - against the public
module, `import StateUI`, as an application is compiled. The core's own
tests import the library `@testable`, where an internal member compiles
too, so the examples are held as text there and proved where the handbook
is.

An example is self-contained: it declares the state it reads, as a
function body - `@State var count = 0` beside the control - or as the types
of a small application where its contract is one (`Application`, `Scene`,
`Window`, an arrangement).

A provider's element a host may not realize - a `Map` - shows under its
example what an application registers with such a host
(`ControlDictionary.registrations`): a sentence pointing to the hosts' pages,
where the Gallery's registration is cut from its heads - code written against a
host's facade, which that host's build compiles.

## Guides

Every element's page has a guide, and so has every tier's: what it is for, how
an application gives it its values, what its forms are for, what it is heard
by, what a reader is likely to write wrongly, and where the platforms differ,
each step with an example. It stands under the page's example and above the
tables, in the order an application meets the steps, and is as long as the
element needs ([where each thing is
written](../../internals/documentation.md)). The guides stand a file a group in
`Core/Tests/Support/Guides`, and are rendered with the page, so the page has one
source and `stateui repo docs check` refuses a line changed in the page alone.
Their Swift blocks are compiled as the examples are. `testEveryElementHasAGuide`
holds that none is missing but for the parts no application writes
(`unguided`). A guide says nothing of a member's marks, which the tables below
it carry.

## What a member is

Under the guide each member stands with how it is written, the values it takes
and what it is (`ControlDictionary+Members.swift`). The modifiers are those whose
bodies in `Views/` name the member, or a method of its name on the element, its
handle or a session, or the key it is read by where the element is what the key
asks for. A member written by a road no body names - an argument beside another, a
binding, a session's method - has its spelling in `writtenByAnotherRoad`, by hand,
and `testEverySpellingOfAMemberIsInTheAPI` holds each to the recorded API: its name,
its labels, the type of the member. The values of a
closed vocabulary are the cases in the recorded API; the words are the first
paragraph over the member in its contract. So a new member needs that
paragraph, written for whoever uses the element, and its page follows.

## A view with no contract

`Label`, `PositionDots` and `CarouselView` are composed of other views, and a
`Link` is a button in a link's form: none has a contract, and an author looks
them up as any control. Their pages stand among the others (`ControlDictionary+Compositions.swift`)
with a guide and their own modifiers, whose words are the first sentence of
each one's documentation.

## Marks

A mark is a test's verdict. A host's column shows only what its own suite's
run of the conformance families said of each member on each element: the
run writes one verdict a line under `lib/StateUI/exports/marks/<host>/<Family>.txt`,
and the dictionary reads those files and nothing else. A host none of whose
runs wrote a verdict has an empty column, whatever it implements.

A run judges a member by the host's register - `HostRegister`, the records
a host writes by hand and what its runtime registers - and by the case:

```text
  Button.clicked: ✅               a passing case proved it
  DatePicker.format: ☑️ <missing>  proved, while the register says what is missing
  Image.rotation: ✓ <why>          proved only through the host's own entry or read
  Map: – <why>                     the host's family never has it
  MapMarker.title: 🧩                 the host leaves it to the application, which
                                   registers its own control for it
  Line.from: not realized           empty: the host has no realization yet
  TextField.submitted: cannot ...  ·: the driver cannot do or read it, and why
  Text.isEnabled: does not apply - ...
                                   ·: the host's platform holds nothing the case
                                   reads, and why - beside any other case's word,
                                   that word stands
  SidebarView: waits on <member>     ⏸: realized, its case stopped by a member
                                   the host does not realize yet
  Toggle.toggled: ❌ <failure>      a case proving it failed, its first failure
  Text.lineBreak: ◐ <why>         one case proved it, another could not run or read
```

A family split into parts writes a file a part, and the dictionary takes the
worst word each subject has across them; a case that does not apply on the
host gives way there to any other case, so a member another part proves
stands proven.

A case runs only where the host realizes every member it covers; a member
the register calls never is marked – without the case running, and one of an
element the register leaves to the application (`byApplication`) - a map on
a platform with none of its own - is marked 🧩 so. A – counts as met: the
host has done all it will, and the contract is kept there by the family's
nature. A member proven only through the host's own entry or record, ✓,
counts as met too - it works and its effect is proven, by weaker evidence.
A 🧩 is shown and not counted: what the user gets there is the
application's. Every total gives each mark counted as met a row of its own,
and 🧩 one, so the evidence stays in sight beside the sum. The element
itself has a verdict of its own, `Button: ✅`: the creation table's mark, and
the "Created" cell of the hosts table, which stands under the legend, above
its own members and then its tiers'. Every view has one case that proves it
alone, `standsAloneOnAPage` - made with nothing written on it, alone on a
page, laid out in the window at a size - and an arrangement of pages one
that shows its first page; a case that proves the element together with a
member proves it too, and the weightiest verdict stands. So a member the
host does not realize, or its driver cannot read, never hides that the host
makes the element. A tier's member and an act are marked only on the page
of each element that has it: one element may realize what another does not,
so the platform contract names them with no mark rather than one that says
both.

A host writes its records with the contracts' members, so a misspelled name
does not compile: `.complete(ToggleElementContract.isOn)` judges a member on every
element wearing its contract, and `on:` judges it on one element alone -
`.notPlanned(BackgroundElementContract.background, on: SliderContract.self,
reason:)`. The elements it realizes none of, never has, or leaves to the
application it names by their contracts too (`[MapContract.self]`).

A tier's record reaches every element wearing the tier, and what the
host's shared machinery realizes becomes one: it serves each view the host
makes. A record on a tier that wears the member's - `background` on
`VisualElementContract`, its `BackgroundElement` worn through it - reaches the
elements wearing that tier, the nearest such record first, before the record
of the tier declaring the member. Where an element wearing the tier does not take such a member - a
toolbar item AppKit holds as no view - the element's own record says so,
`.unrealized(AutomationElementContract.accessibilityIdentifier, on:
ToolbarButtonContract.self, why:)`, and stands over the tier's: the member's
case does not run there and its cell stays empty. Only an element's record
says unrealized, which its type keeps. A text span has no view of its own on
any host - it is a run of its text's words - so no tier's record reaches it
(`HostRegister.viewless`): only its own records speak for it.

### A form never having a member

An element whose `kind` makes another control - a toggle, a switch, a check
box or a button that stays pressed - stands in each tier's cases once a form,
every form its host layer's `ToggleForm` names: `Toggle(switch)`,
`Toggle(checkbox)` and `Toggle(button)`, so every host runs every case on
each control. Where
one form never has a member its other forms have - AppKit's switch takes
the user's accent color, its check box a tint - the host records it on that
form alone, typed by the element's kind:

```text
.notPlanned(TintElementContract.tint, where: ToggleContract.kind, is: .switch,
            reason: "The switch takes the user's accent color.")
```

A form the host does not realize the member in yet says so the same way,
`.unrealized(_:where:is:why:)` - Android's switch takes no tint yet - and
its cell stays empty. The case does not run in that form, which marks the
member – where it is never there; in every
other form the member is realized in part, missing what the form's record
says - joined to what a record written for every form already says is
missing - and the ☑️ its case proves there outweighs the –, so the
element's cell is ☑️ and names the form. A verdict is the element's:
the form is cut off before the register is asked, and a verdict's subject
never names it. A driver's own road taken in one form alone - UIKit reads
its check box's state from its own flag - says the form in its reason,
`read isOn of Toggle(checkbox)`; a road every form shares says the element.

A host checks its own register in its suite (`HostRegister.problems`): a
record naming a member its owner does not wear, one written twice, a partial
one saying nothing is missing, a never or an unrealized one saying no
reason - and an element called both unrealized and never, both never and
the application's, or both unrealized and the application's.

```text
  ✅   proven by every test of it that ran on that host
  ✓    proven only through the host's own entry or read, which the driver names
  ☑️   proven, but the host records what is missing
  –    never on that host's family; its register or an absence case says why
  🧩   left to the application's own registration on that host
  ❌   a test of it failed; ◐ some tests proved it, another could not
  ·    the driver cannot yet do or read what its test needs, or the platform
       holds nothing it reads; ⏸ its test waits on a member not realized
  ⌛   said at another revision of its family than it stands at (Fresh verdicts)
       (empty) not realized, or no run - the note says which
```

## Fresh verdicts

A verdict stands until a change changes what its family's cases prove, and
the one who makes such a change says so. The conformance package, where the
families are, holds the revision each stands at in
`lib/StateUI/StateUI.Conformance/revisions.txt` - a line naming the family alone on
every host, a line naming a host and the family on that host alone, 1 where
no line names it (`HostVerdict.revision`). A change to the cases, or to what every host
decides alike, raises the family's own; a change one host alone makes raises
that host's. Any other change of the sources - a comment, a sign, a rule no
case proves - raises nothing and leaves every mark standing.

Each host's run writes, over each verdict file it writes, the revision its
family stands at: `# revision 1.1`, every host's, then its own. A host that
reads the repository takes it from the file (`<Host>Exports.revision`);
the stateui tool writes it over the files it takes off an Android device,
as the conformance package's reader of a revision gives it. The renderer shows a verdict whose file names
another revision, or none, ⌛ with no note: what it said is no verdict of the
family as it stands, and a note repeating it on every stale cell of every host
only hides the notes that count. A run of the family makes it fresh again;
nothing a person remembers does.

A run asked for the stale families alone - `STATEUI_STALE_ONLY=1`, `-Stale` on
Windows, `StateUI: Conformance - Rebuild changed` in the editor - runs only the
families whose file names another revision, or none, or has no file yet; the
others end at once, their files left as they stand.

A case's outcome is the verdict of what it proves, never of what it only
needs: `needs:` holds the button whose click makes the change, and the case
runs only where the host realizes it too. The verdicts of one subject from all
its cases combine into the worst: a case that does not apply gives way to any
other word, and "not realized" to any word of a case; a failure stands over
everything, and a proof beside a case that could not run or read makes ◐,
saying the first reason in the order of its words of every case that did not
prove it - so a family run in parts says what it says run whole; of
proofs, ☑️ stands over ✅ and ✅ over ✓, so a proof is whole only where every
case proved it. The verdicts combine in the order of their text, not of the
cases: two at a time is not associative, and a mark must not move because a
case did. A case that proves its members absent on a host - a
view that refuses the keyboard and hears nothing never takes the focus there
- ends with `absent`, and they are – there with why. A case needing what the
platform holds nothing of - a value no control of it keeps, which the driver
lists in `platformHasNone` or its read throws with `because:` - does not
apply there: the member's other cases judge it, and only a member no other
case judges stays `·` with why.

### A mark the register moves

Not every mark is a run's word. "Not realized", ⏸, 🧩, a – by the host's
family and what a ☑️ misses come from the host's register, and a register
changes with no change to a family's cases: a host registers an element it
drew all along, a record written as never becomes one realized in part. The
revision stands, so the file still reads as fresh while no run would write it
again.

So each host's own tests hold its verdict files to its register as it is
today, running no case (`Conformance.outdated`): a member no case runs for
carries the register's word whole; one a case runs for carries nothing only a
register says, and the ☑️ its register gives. What only a run can say stands: ❌,
· of the driver, ◐ of a case that could not read, ✓ of a member realized whole, a
member a case proved absent - where the case says it may (`mayProveAbsence`). A –
beside any other case, a ✓ beside a member now realized in part, a ◐ that waited on
a member and a case stopped by one never had are the register's. A line it names is a family to run
again on that host with `--record`; no revision is raised, as no case changed.
The driver's word moves a mark the same way (`HostDriver.byHost`): what it now reads by the
host's own record is no ✅ of the one case that reads it back, though another case may prove
the member by the toolkit; and a ✓ whose reason the driver gives no more is none.
A file at another revision is left out: its marks show ⌛ already. An Android
device reads no repository, so the tool lays the files beside the tests.

## Rendering again

`stateui repo docs update` renders the pages and matrix blocks.
`stateui repo docs check` rejects
a document that differs from what the contracts render, a line that is no
verdict, and a verdict on what no contract of its element declares. A change
to a contract's first paragraph, its example, a member or a layer is committed together
with the pages it renders. Use
[the conformance command](../../internals/development.md#conformance-and-marks)
with `--record` to refresh host verdicts and regenerate the pages.
