# Fonts

`Font` is the font words are set in, as one value: its step of the
platform's type ramp, its family, its size, its weight, its slant and digits.
An element showing words takes it with `.font(_:)`, and so do a style, a
control state and a span of a text. This note gives the reasons; the
declarations' own documentation says how to use them.

## A font says its parts

A font holds each of its five parts said or not, and writes only the parts
said (`Font.write(into:)`), each into its own member of the font tier:
`textRole`, `fontFamily`, `fontSize`, `fontWeight`, `fontAttributes`.

```text
  .font(.title)                    textRole
  .font(.size(13))                 fontSize
  .font(.monospaced.size(13))      fontFamily, fontSize
  .font(.title.weight(.semibold))  textRole, fontWeight
```

So a font laid over another keeps what it does not say. A style gives a
heading its family and size; `.font(.weight(.bold))` on one heading makes it
bold and leaves the family and the size the style gave. The same holds
wherever a font stands over another: a span over its text, a control state
over the element at rest, an element over its style.

A part said stands over whatever set that member before it, a value or a
state: `.font(size: $size)` followed by `.font(.size(20))` leaves the size
at 20 and the state untied, as any later modifier wins over an earlier one
([bindings](../views/bindings.md#a-later-modifier-wins)). A part the later
font does not say keeps its state.

A font with every part always given could not do this: the weight alone would
bring a size with it, and a host could not tell a size said from a size that
came along. The members stay five, because a host reads them apart - a size
stands over a role's size, a weight over a role's weight
(`TextLook.standing`) - and each is tied, animated and inspected by itself.

The standard fonts are the steps of the type ramp (`.display`, `.title`,
`.headline`, `.subtitle`, `.body`, `.caption`) and the platform's two
families (`.system`, `.monospaced`). A part is said over any of them by its
name: `.title.weight(.semibold)`, `.monospaced.size(13)`. A font built from
nothing starts at the part, `.size(13)`, `.weight(.bold)`,
`.family("Inter")`.

Whether words grow with the user's text size is not a part of a font: it is
what the element does with whatever font it has, and stays its own modifier.

## A part from a state

A font is a bundle of several members, and a bundle is set whole by a value:
`.font(.title)`. A member of it that follows a state is named by its label,
`.font(size: $size)`, and stands with the rest by chaining:

```text
  .font(.title.weight(.semibold))      the parts that stand
  .font(size: $size)                   the part that follows a state
```

The labeled forms are the members a state can drive: `size:`, which a
state's channel moves, and `weight:`, `role:` and `attributes:`, which
follow a state's value. They stand on every element shown in a view; a span
of a text, a style and a control state take a font by value alone, as they
take every member. Each ties its one member to the state, exactly as a
single member's modifier does, so the state has one channel and the member
one owner.

A state holding a whole font would have to cross to the host as one value,
and a font is a role, a name, a number, a weight and a set of flags - parts
of different kinds, each present or not. A state's channel carries numbers in
lanes or one text; it has no shape for a record of unlike optional parts.
The label names the member instead, and nothing new crosses.

This is the rule for every bundle of several members: the whole by a value,
one member from a state by its label. A value that is one member of several
numbers - insets, a point, a size - is the other case and keeps its own
rule: the state holds the whole value, and a part of it is the state's
field (`$insets.top`).

## A family

`FontFamily` is one of three things: the font the platform draws its own
words in (`.system`), the platform's font whose letters are all one width
(`.monospaced`), or a family by its name, written in quotes.

The two platform families are meanings, not names. No one name gives letters
of one width on every platform, and a name that exists on one platform falls
back silently on the others. An application that wants code in letters of
one width says `.monospaced` and each host answers with its toolkit's own
(`docs/design/host/tree.md#a-fonts-family`).

`.system` is said to have the platform's font back where something above
names another: a span in the platform's font inside a text set in a named
family, a control state returning to it. Saying no family at all leaves the
family above standing; saying `.system` stands over it.

A family crosses as `.enumeration` for the platform's two, a closed
vocabulary, and as `.name` for one by name, a word an application chose that
repeats across a tree. A name a platform holds no font for is drawn in the
platform's own font.
