# Glossary

StateUI's words and the common term for each. Comments and design notes use
the common term where one exists; a name in the API keeps its StateUI word,
and this table maps the two.

## People and structure

| StateUI term | Common term | What it means here |
| --- | --- | --- |
| user | user | the person using the application |
| application, scene, window, page | same | the structure an application declares: `Application -> Scene -> windows -> a view`, each view standing on a page |
| element | node | one entry of the described tree: a control, a layout, a part of the structure |
| element contract | node schema | a node type's declaration: its tiers and each member with its value's type |
| tier | trait | a set of contract members: a `Tier` several elements share, such as `VisualElement`; an `ApplicationTier` the application's acts and events with no control behind them |
| member | property, event or method | a property, an event or an act an element declares |
| wear (a tier) | adopt, conform to | an element contract taking a tier's members |
| layer (`ElementLayer`) | implementation source | who realizes a node type or a member: the platform, an adaptation, StateUI, the structure or a provider |
| `Text` (the element) | text, label | words shown and not edited; in a comment "a text" is a `Text`, its runs `TextSpan`s; a platform's own label control - `UILabel`, `GtkLabel` - keeps its name |
| `Label` (the element) | label | words with their picture, the two one row: a composition in content, the bar's words on a bar; `accessibilityLabel` is a caption naming something else |
| face (`ControlFace`) | label content | what a control shows of itself - its words, its picture - and what it hands its own content: `face.text`, the control's words as a text; a control's `icon` is its picture, shown by an `Image` and described by an `ImageSource` |
| slot | named placeholder | a structural child that holds authored content in a known place: `TitleView` |
| slot child | auxiliary child | a child a modifier appends after the laid-out ones: a context menu |
| watcher (`.onChanged`) | change observer | a view that runs code when a value it watches changes |
| mixin tier | mixin, trait | a tier several contracts wear for one group of members |
| Normal (control state) | default state | the control state a control is in when none of its other states holds |
| anchor | - | the element a view whose root may change stands on, holding what is written on it to outlive a branch; no view of its own |
| arrangement | page container | a page that arranges other pages: a stack, tabs, a sidebar view |
| arrangement (navigation) | navigation container | `NavigationStack`, `TabView` and `SidebarView`: what decides which page shows |
| session | per-instance runtime state | the values one opening of an application, a scene or a window holds |
| phase (`SessionPhase`) | lifecycle state | where a session stands: `.active` in front and in use, `.inactive` shown but not in use, `.background` out of sight - one vocabulary for the application, a scene and a window |

## State and reactivity

| StateUI term | Common term | What it means here |
| --- | --- | --- |
| `@State` | state | the one declaration of mutable state: owns the value and manages its state |
| `Binding` (`$x`, `@Binding`) | binding | a state borrowed, with the host's reactive channel - what every member taking a state takes |
| part (`$x.member`, `$x[i]`) | lens | one property or position of a state, lent as a `Binding` of its own: read and written through the owner's record |
| a part's source | derived store | the state a control, a conversion, an engine or a reading body takes for one part: found by the owner and the road, following the owner's record |
| body rebuild, reactive path 1 | re-render | a body that read a written state runs again and is diffed |
| reader (of a state) | dependent, subscriber | the body or content that read a state and is rebuilt when it changes |
| binding twin | binding overload | the `Binding` form of a value modifier |
| driven property | bound property | a control property that reads a state the host carries |
| follow (`following:`) | depend on, subscribe to | what wakes an engine: a write to a state it follows, or a changed sample of a state it samples (`engine(sampling:)`) |
| track (`tracking:`) | follow continuously | an engine that follows and keeps running on the next cycles while it answers `.again` |
| conversion (`convert`) | derived binding | a binding whose destination is worked out from other states' destinations, with a way back where one is given |
| way back (`back:`) | inverse mapping | what a write into a conversion's result writes to its sources |
| origin (`WriteOrigin`) | change source | who wrote a state: the user, the program, an animation's frame, a measurement, a conversion |
| lender, lent | source storage | what a binding borrows: the state's storage, and which part of it where it lends one |
| road (`PartRoad`, `PartPath`) | lens path | every step from a state to one part of it - a property, an element - and how the part is read out and written back |
| reading (`.samples`) | throttled copy | what one view shows of one property, read by its key into ordinary state or a closure at a pace |
| host-carried state, reactive path 2 | bound control value | a state a native control shows and changes with no rebuild |
| attachment, wear (a state), wearer | binding, bound control | a control property tied to a state |
| report | host report | a value the host hands the core, said with who wrote it (`WriteOrigin`) - the user's change on a control, the platform's measurement, a frame of the host's animation, or the program's stop |
| feed | host-supplied value | a value only the platform knows, such as the focus or a sidebar's place, written into a state |
| kept value (`persistentKey:`) | persisted state | a state saved in a store and read back at launch |
| standard environment, provider | environment object | the typed values an application and its host provide down the tree |
| themed pair, the half in force | light and dark variant, the active variant | a value with one side for each theme, and the side the theme picks |
| engine | frame callback | application code the display cycle runs on the frame after a state it follows is written or a render describes it, and on every frame while it answers `.again` |

## Identity and diffing

| StateUI term | Common term | What it means here |
| --- | --- | --- |
| identity, `.id()`, `ElementID` | key | what keeps an element the same element across renders: an explicit `.id()`, then the builder path, then the position |
| transition id, its scope (`transitionID(_:)`, `transitionScope(_:)`) | shared element key | what two views drawn as one as one leaves and the other comes share - never who either is; the scope, where such views meet on a page |
| render | reconcile | build the patch between the tree the host holds and the tree the state describes |
| patch (`HostPatch`) | diff | the sparse change from one tree to the next |
| road (walk, build, complete) | render mode | how a render reaches the elements it describes |
| path (builder) | structural key | where a statement stood in its builder: `1.else` |
| `Views` | view sequence | what a container holds: none, one or several views in order, each keyed |
| `Statements`, `Either` | statement sequence, branch | a builder's several statements; the branches of an `if`/`else` |
| clean walk (`revisit`) | partial re-render | only the elements whose reads meet the changes are rebuilt |
| resync (`describeAll`) | full sync | the complete tree sent to a host that lost its generation |
| settle pass | handler flush | the handlers a render found run, their writes merged into the same message |
| carry, carried view | skipped subtree | a composed view whose inputs and reads held is not built, compared or sent |
| inputs (`Input`) | props | a view's stored values, compared to decide whether to carry it |
| placeholder (`Node.Composed`) | lazy node | a composed view not built yet |
| view scope (`ViewScope`) | transparent container, group | a composed view written in place, holding one view: no element and no layout of its own |
| producer | deferred children | a container's content, run when the element is described |
| generation, baseline | version | the tree a patch was computed against |
| drift | desync | a patch that does not match the tree the host holds |
| mount, mounted element | mounted node | the host's live instance of an element; `mount` is its instance number |
| realization | native adapter | how a host implements an element with its toolkit's control |
| described property | declared value | a property value the patch carries |
| closed vocabulary, open vocabulary (`Name`) | enumeration, interned name | a fixed set of numbered choices, and a set an author names |
| kind first (`Kind`) | tagged value | a structured value whose first part says which shape follows |
| state image, carried value | state buffer | a bound state's value as the host reads and writes it |
| dirty word | dirty mask | the bits saying which parts of a value changed |
| board (`CycleBoard`) | per-clock frame state | one clock's images, engines and cycle |
| image (`CarriedImage`) | shared value buffer | the bytes both sides read for a carried state |
| crossing | boundary encoding | the published bytes, inherited and custom timing resolved |
| door (`AttachmentDoor`) | binding kind | how a carried state reaches a control: text, plain value, animated value, feed |
| passage (`StatePassage`) | binding direction | how a state crosses to an extension's control: animated, one way, two ways, a feed |
| latch, publish | snapshot, commit | the first and the last step of a cycle |
| stamp | write counter | what an engine compares to know a state changed |
| armed, stirred, awake | wake reasons | why an engine runs on a frame |

## Motion

| StateUI term | Common term | What it means here |
| --- | --- | --- |
| motion law, law (`MotionLaw`) | animation timing | how a change animates: an eased curve over a duration, a spring, a glide, or none - what a view, a binding or the application declares with `.motionLaw`; a state travels under the law declared for its binding (`.motionLaw(_:for:)`), else the application's |
| law arithmetic (`MotionLawArithmetic`) | timing function | the value a law's curve, spring or glide gives at a time, worked out once for every host |
| channel (`$x.motionChannel`, `MotionChannel`) | animated value's handle | how the host shows a state while something shows it: a movement sent (`move(to:_:)`), a stop; inside the core its lanes are `ChannelLanes`, on the state's channel image |
| sample (`MotionSample`) | presentation value | where the host shows a state on its last frame: the value, the destination it is taken to and its speed |
| movement, run (`MotionRun`) | animation handle | one `move(to:)`, awaited for its result |
| result (`MotionResult`) | completion status | the one way a movement ended: reached, superseded, stopped, detached, not started |
| key (`SampleKeys`, `SampleKey`) | property reference | the name a view's property is read by as the host shows it, with the type of its value: `\.width` |
| consumer (of a state channel) | subscriber | what keeps a state's channel alive: a property showing the state, an engine sampling or animating it, a hand moving it |
| animation (`Animation`) | animation | one running animation of one value |
| animator (`Animator`), advance | animator, advance a frame | the one place a runtime advances every animation |
| lane | component | one number of an animated value: x of a point, red of a color |
| lane kind (`LaneKind`) | component type | what a host reads a carried value's lanes as: numbers, a Boolean, a choice, a color, a material |
| lane group (`ChannelLaneGroup`, `HostChannelLaneGroups`) | animation state field | the lanes of a channel that say one thing - its value, its destination, its speed, its law, its waiter, its stops: what a write lays and a host's report names |
| land, arrive | finish | an animation reaching its destination |
| snap | jump | a change applied at once, with no animation |
| travels, cleared, moves (member facts) | animatable, reset when unset, animation group | what a member's contract says about how its value changes |
| travel, traveling layout | layout animation | a layout's children animating to their new places |
| turn, tilt (`ViewTransform`) | foreshortening | a view turned away about its vertical or horizontal axis drawn flat - as narrow or as short as the angle leaves it, the same picture on every platform; `rotationX` and `rotationY` are the platform's own three-dimensional turn, which each projects its own way |
| state channel | animated state source | the one place a runtime animates a bound state for every control tied to it |
| described motion | property animation | the animation a patch describes for a property |

## The runtime

| StateUI term | Common term | What it means here |
| --- | --- | --- |
| long press (`onLongPressed`, `Hearing.longPresses`) | long press, press and hold, long click | a press kept still as long as the view waits for one, or the platform's own time: one event, no tap as it lets go |
| hold (the hand's: `holdsView`, `holdsPlacedView`) | grab, grip | the hand keeping a value or a view under it from its press to its lift - never the long press |
| host | platform layer | the package that shows StateUI with one toolkit, `lib/StateUI/StateUI.<Host>` |
| runtime | platform runtime | a host's elements: the host layer and its toolkit half |
| host layer | shared platform code | the toolkit-neutral elements in `lib/StateUI/StateUI.Host`, the module `StateUIHost` |
| backend | plug-in | a package of its own, `lib/Backends/<Element>.<Host>`, realizing one library element on one host where its engine is a library the platform does not ship; the application's head registers it |
| the application's (`byApplication`, 🧩) | application-provided | an element a host leaves to a control the application registers itself - a map where the platform has none |
| display cycle, cycle | frame update | the ordered work of one display frame |
| frame clock | display link, vsync | what ticks once per display frame while something holds it |
| doorbell | wake-up | how a turn is posted to the UI thread's queue from any thread, when a job is queued or the UI thread made work |
| pump, turn | event-loop pass | one pass of the host's work: jobs, a cycle, a render, then acts |
| transition (`Transition`) | enter and exit animation | how a view comes as the tree gains it: the effect its entry sets out from, held with the one its exit goes to |
| effect (`TransitionEffect`) | an animation's from-state | a view as it is drawn while absent - faded, moved, scaled - against how it stands |
| joining, appearing (`LayoutEntry`) | insertion, first layout | how a child given its first place comes to it: into a layout already standing, or with its layout as that is first arranged |
| kept as it leaves (`RetainedExits`) | exit animation retention | a dropped view drawn on, no more the application's, until its transition's exit ends |
| active, exiting, released (`ElementLifecycle`) | mounted, unmounting, unmounted | where an element stands in its life in the mounted tree: the application's; no more the application's, its view still standing; gone |
| deactivate, release | teardown | the two steps of leaving: an element stops being the application's, then its presentation ends |
| program write | programmatic change | a write to a control made by the program, not the user |
| act | imperative call | a call the application makes on a control through its handle, such as `focus`, or of its application's tier, such as launching an address or sending a request |
| run | in-flight handler call | one going of a handler that awaits, or of a task through a gate, from its start to its end |
| gate (`GatePolicy`, `Gate`) | concurrency policy | what an event or a task does while a run is under way: let go, cancel the run before it, wait, or run beside it - a handler's own, or shared by every handler and task written with it |
| superseded run | cancelled task | a run a later event, its task's cancellation or its element leaving ended: it changes nothing more |
| chosen file (`ChosenFile`) | file handle, picked file | a file the user opened or saved in a dialog: its name, and its place, which only the host reads |
| kind of file (`FileType`) | file type filter | a caption and the extensions a dialog shows or offers |
| launch | open with the default application | a file or an address handed to the system, which opens it in the application it gives it |
| handle (`Control<Target>`) | control reference | the object an act is called through, kept in a state and pinned on its control with `.control(_:)` |
| pin | attachment, binding of a reference | one element wearing a handle now; a handle answers with exactly one |
| completion id | continuation handle | the negative id an awaited act or animation is answered by |
| declaration (`HostDeclaration`) | capability manifest | which elements and members a host realizes: presence, not ownership |
| honors (`device.honors(member)`) | supports | whether the host the application runs on realizes a member, in full or in part, by its register: what an application asks before relying on it |
| tally, pass, complaint | render counters, trace record, logged warning | what the core's diagnostics count, trace and say once |
| arrangement (layout) | layout pass | a layout placing its children |
| placement | frame | the rectangle a layout gives a child |
| shade, rank | dimming overlay, z-order | what a placement run draws over a child, and its order among siblings |
| motion layout (`MotionLayout`) | custom layout driven by a value | views placed by the application's own arithmetic on the host's frames, worked out from the room and the layout's parameters |
| layout parameters (`LayoutParameters`) | animatable layout parameters | the state a motion layout is worked out from: one number an axis, each axis one degree of freedom, moved by the user's hand or the program |
| no parameters (`NoLayoutParameters`) | a static custom layout | what a motion layout worked out of its room and its views alone is placed by: no axis, no state, nothing moved |
| room | layout boundary | a container its place sizes, which lays out a change inside itself; in a view's own text, the space it is given |
| seat | layout position | a child's place in a layout while it animates |
| section (`ItemsSection`) | list section, group | a run of a list's items under its own header and footer, known by its `.id`: `ItemsView(sections:)` |
| fill (`Alignment.fill`) | stretch | a child taking its whole slot across or down, where it would stand at its own size |
| fill (`.fill(_:)` on a shape) | fill paint | the brush a shape's inside is painted with, beside its outline's `stroke` |
| fill (`GridLength.fill`) | star sizing, fractional track | a grid track or split panel taking one share of the room the fixed and automatic lengths leave. `GridTracks.fill(count:)` defines several such grid tracks |
| surface (`Surface`) | filler view, background view | a view holding nothing that takes the room it is offered, made of its background's material |
| spacer (`Spacer`) | spacer, flexible space | room that pushes along a stack, taking what its siblings leave; "space" stays a coordinate space and a key |
| orientations (`Orientations`) | scroll axes | across, up and down, both (`.all`) or none: the ways a scroller scrolls and a dragged view follows the hand |
| bottom view (`.bottomView`) | bottom accessory, input bar | the view a page stands at its foot, above the keyboard; the bar a page's `.toolbar(.bottom)` items stand on is the bottom bar |
| sidebar pane (`SidebarViewPane`) | sidebar, detail column | the sidebar or detail pane of a `SidebarView`, identified by `.sidebar` or `.detail` when placing a toolbar item |
| split view (`SplitView`) | resizable panes | a row or column of panels whose neighbors can exchange room across their shared divider |
| split divider | adjustable separator | the focusable handle between neighboring panels, with a system or author-supplied drawing |
| workspace (`SplitWorkspace`) | docking layout, tab groups | regions of tab groups the user can resize, and later move tabs and groups among, presented from a `SplitLayout` |
| size (`SplitSize`, workspace) | slot length | the length a workspace's group, branch or region takes along its parent's axis, with its bounds and the user's adjustment: what `size(_:minimum:maximum:)` declares and an archive or a bookmark keeps; the room a child is given stays its slot |
| selected, selection (`SplitSelection`, workspace) | current tab, target | selected is the tab a group shows (`selected(in:)`, `SplitGroupContext.selected`); a selection is what a command covers - one tab, or a group with its tabs in order - which `externalAddress` and a bookmark read |
| place | slot, host view | a child of a workspace's element standing for a group's panel or header, an opening's content or a divider; moving a tab never gives its content a new parent |
| text role (`TextRole`) | text style, type ramp step | the step of the platform's type ramp words stand at: display, title, subtitle, headline, body, caption |
| theme (`Theme`) | color scheme, appearance | light or dark: the one an application holds (`application.theme`) and the one in force (`info.theme`) |
| gesture (`InteractionGesture`) | gesture recognizer kind | what of the user's hand moves a value: a hand one way, a swipe, two fingers spreading or turning |
| record, mark (the dictionary) | declaration entry, support status | a host's statement that it realizes a member, and the ✅ or ☑️ it earns |
