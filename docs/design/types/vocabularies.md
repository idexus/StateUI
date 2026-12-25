# Closed vocabularies

A closed vocabulary is a set of choices StateUI names: a line break, an
alignment, an easing curve, a timing law, a battery state, a gesture phase.
Each crosses to a host as a number, never as its spelling, and the host maps
that number onto its own toolkit's member.

## The numbers belong to StateUI

A case's number is part of StateUI's contract, never a toolkit's. What a
case promises is what its documentation says; the number is only how it
crosses. A host translates its native value onto this vocabulary on the way
in and out, so a native enum's numbering never reaches the patch, and a
platform release cannot reinterpret a stored or reported value.

A vocabulary that crosses is declared `: Int32`, the width `.enumeration`
carries. It crosses as `.enumeration`, which one line of
`HostRepresentable` conformance gives it.

## Written out and appended

Every case writes its number out, rising in declaration order - most
vocabularies from 0; one may start elsewhere or leave a gap, as `NamedKey`
counts from 1 and leaves one before the function keys. A case inserted in the middle would renumber every case after it,
silently: every patch and every dump would say another number for the same
member, with nothing failing anywhere. Seeing the numbers is what makes that
hard to do by accident.

Appending a case is free; inserting or reordering one is not.
`ClosedVocabularyTests` holds every case of a crossing enum to a written
number, refuses an enum whose raw value is its spelling, and refuses a raw
value written out as text.

## An icon is a picture

The platform's own icons are a closed vocabulary a host reads, `PlatformIcon`
- each case numbered, appended, mapped by every host to its toolkit's icon.
An application writes none of its cases: an icon is a picture, so each is a
member of `ImageSource` by the same name (`.share`), given wherever a
picture is - `Image(.share)`, `Label("Home", icon: .home)`, a page's `.pageIcon(.edit)`.
A file is written in quotes and an icon after a dot, and nothing else names
a picture's kind. The members and the cases are two lists of one
vocabulary, held together by the compiler: `ImageSource.platform(_:)`
switches over every case to its member, so a case added without its member
does not compile. `ImageSource.platformIcons` lists them in the vocabulary's
order for a page that shows them all, and a picture says its name
(`description`).

## Flag sets carry bits

`FontAttributes`, `TextDecorations`, `ScreenDirections`, `SafeAreaEdges`, `Orientations` and `KeyModifiers` are option sets, so `.underline` and
`[.underline, .strikethrough]` both work. Their bits are StateUI's own by the same rule, each written out
and rising in declaration order - not always from `1 << 0`: `FontAttributes.italic` is `1 << 1` - and a
composite such as `.all` is the OR of its parts. A
set crosses as one `.enumeration` holding its bits.

## A kind first

Some values are one of several kinds, each made of different parts: a grid
length, a container's shape, a brush, a drawing instruction. Such a value crosses
as a list whose first value is the kind's number and whose rest is what that
kind is made of.

```text
  GridLength.proportional(2)       [1, 2]
  GridLength.automatic             [2, 1]      every length carries both parts
  BoxShape.roundedRectangle(12) [1, 12]
  BoxShape.ellipse                    [2]
  BoxShape.capsule                    [3]
  Brush.solidColor(.red)           [1, #FFFF0000]
```

Each type numbers its kinds in an internal `Kind` enum, written out by the
rule above - except `Material`, whose blur and glass continue the brush's
numbers as 4 and 5. `Brush.Kind` numbers from 1 rather than 0: the contract asks
only that both sides say the same number. A grid length's `.automatic` carries a
1, so every length is the same two parts and a host reads each one the same
way.

## Choices a state can carry

A vocabulary a property can take as `$x` conforms to `StateChoice`. It rides
the state image as one lane holding its member's number, read as a choice
(`LaneKind.choice`), and the host resolves that number through the same table
a described property goes through, so every member the tree can say, a state can say too. A choice has
no half-way: the host sets it as it stands, and writing the state rebuilds
nothing. Each conformance is one line beside the type's other conformances.

## An unknown member

A number an enum has no case for reads back as nil, and the property or
payload holding it is refused; a flag set reads whatever bits it holds.
