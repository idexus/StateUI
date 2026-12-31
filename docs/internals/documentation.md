# Where each thing is written

The documentation has two readers. An **application's author** - a person or a coding agent, often both at one
application - needs to know what to choose, how to write it, and how to see that it works. Whoever **changes the
library** needs its parts, its rules and its reasons. Each has a part of their own, and nothing is written in both.

| Part | For | Holds |
| --- | --- | --- |
| [README.md](../../README.md), [getting started](../getting-started.md), [`authoring/`](../authoring/README.md) | the author | the way in: what StateUI is, a first application, one way of working for a person and a coding agent |
| [`concepts/`](../concepts/why.md) | the author | the ideas everything rests on: why, state, motion, environment, localization |
| `interface/` | the author | one task a page: how to choose, and how the pieces work together |
| [`controls/`](../controls/README.md), [`controls/tiers/`](../controls/README.md) | the author | everything about one element, or about one capability many elements share |
| `hosts/`, [`editors/`](../editors/VSCode/README.md) | the author | building, running and packaging for one platform, and a native control of the application's own there |
| [Platform contract](../platform-contract.md) | the author | what each platform does, by the verdict of a test |
| [`internals/`](README.md), [`design/`](../design/README.md) | who changes the library | its parts, its rules, its tests, its reasons |

## One home for each thing

A fact, a table and an example stand in one place. Every other page that needs them links there.

| What | Its home |
| --- | --- |
| how one element is written, its forms, its events, its look, where platforms differ | its page in `controls/` |
| a capability many elements share: a font, a tint, a text's alignment, what every field has | its tier's page in `controls/tiers/` |
| which element to choose | the tables at the top of [the control dictionary](../controls/README.md) and of each chapter |
| how elements work together: a form, a page with a bar, a list with a detail, a layout that adapts | the chapter in `interface/` |
| a rule every element keeps: a state or a value, who hears a change, what animates | `concepts/` |
| what a machine needs, a command that builds or runs one platform | that platform's page in `hosts/` |
| a task from the request to its passing test | a recipe in `authoring/` |
| why the library is shaped so, for its author | [why](../concepts/why.md) |
| a rule for changing it, a shape weighed and rejected | [the rules of the public API](api-rules.md) |

**A repetition has to earn its place.** Say a thing twice only to show a difference - two controls side by side, two
platforms, the wrong way beside the right one - or where a reader would otherwise copy an example that cannot stand
alone. A sentence and a link serve every other case.

## A page an author can work from

A page is done when somebody who arrives at it - a person in a hurry, or an agent with little else in its context -
chooses the right name, uses it in its ordinary form, and knows the limits that matter. A rule that many pages need is
explained once; a page repeats its **consequence** where missing it would make the example there wrong, and links to the
rule. An overview helps to choose, a control's page explains the control, a chapter how several work together, and a recipe
proves one behavior whole. So each page:

1. **says what to choose first.** A table of *you want → write* comes before how it works.
2. **shows the ordinary case first,** then what is rare. Every example is whole, compiles, and does something a reader
   can see: a button with an empty action teaches nothing.
3. **names the mistake.** What a reader is likely to write instead, what they would see then, and the words the log says.
4. **says the default** of everything it names, and every value a closed set offers.
5. **says how to see that it works:** the test, the act or the line in the log.
6. **links once** to each thing it does not explain.

It is as long as its subject needs. A small element has a short page.

## How it is written

- Plain words and short sentences, in the present tense. A table or six lines of code before a paragraph of ten facts.
- The names of the public API as they are spelled: `.font(size:)`, never "the font size modifier".
- Neither history nor a comparison with another framework. A word of the library's inside - the differ, the patch, a
  host's class - stands on an author's page only where the author acts on it, as in registering a native control.
- What a word does, said by its plain name: a control *shows* and *appears*, a handler *is called* or *is given*, a
  function *returns*, a type *conforms*, a pointer *presses*. "Stands", "says", "hears" and "wears" are the library's own
  shorthand.
- A guarantee with its edge: what the library refuses, and what stays the author's to check.
- An example's button whose action runs past one line is a named function passed as `action:`. A view with two
  closures has each on lines of its own.
- A page of `controls/` is rendered: its words stand in `lib/StateUI/Core/Tests/Support/Guides`, its members, their
  spelling and their values come from the sources ([a page rendered from its
  contract](../design/contracts/dictionary.md)). `stateui repo docs update` writes it.
- Every Swift block compiles in the Gallery's suite, and every link and anchor is checked by the core's
  ([what the tests hold](development.md#what-the-tests-hold)).
