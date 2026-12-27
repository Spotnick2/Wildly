# Wildly Forever — druid buffs, one click away

![Wildly's buff window in a group: one row per group for Mark of the Wild and Thorns, with how many need it and the lowest timer](https://media.forgecdn.net/attachments/1679/191/wildly-screen1-png.png)

*Example from an earlier build; the current window has additional controls.*

**A PallyPower-style buff manager for druids on World of Warcraft: Forever.** Wildly tracks Mark
of the Wild, Gift of the Wild and Thorns for your party or raid, and rebuffs with a click.

> **[Buffy](https://www.curseforge.com/projects/1760483) is the new consolidated version.** It
> combines Magely, Priestly and Wildly in one addon on the same engine, and picks Mage, Priest or
> Druid buffs for the character you log in. It starts with fresh settings rather than importing
> Wildly's, so disable Wildly while you use it, or you get two buff windows.

## Who needs a buff, at a glance

Each buff has a row for every group, with how many are missing it and the lowest time left. Its
colour is the coverage: green when everyone has it, red when nobody does, and yellow in between,
which includes some members that can't be read right now. The number counts the players
without the buff, split by colour: red for alive, muted red when Wildly only remembers it from before
combat, grey for dead, white for offline.

The game hides buff data in combat, so Wildly goes by what it last saw. After your own cast it shows a
**grey timer**, estimated from that cast, and `?` when it has nothing to count from.

Hover over a row to see each member and whether they're in range, and click any of them to buff just
that person.

## One click, no targeting

In a group, left-click on the Mark of the Wild row casts Gift of the Wild, and right-click casts
Mark of the Wild on one member: someone missing it (in range first), or when everyone has it, the
one whose buff ends soonest. Solo, or before you learn Gift of the Wild, both clicks cast Mark of
the Wild, so nothing is wired to a spell you don't have. Thorns has no group spell, so both of its
clicks cast Thorns on one member, chosen the same way.

**You decide when Gift is spent:** whenever you click, only when a set number of members need it,
only when someone is missing it or about to lose it, or never. Waiting until someone needs it covers
the row's own left click: left-clicking a member in the popover can still spend a reagent. If you
know Gift but not Mark of the Wild, any click that casts on that row uses Gift and a reagent: left or
right, solo too, whatever you choose.

Wildly counts your Wild Berries or Wild Thornroot for the Gift rank you know, and can restock them
when you open a vendor, up to a target you set (off by default, and left to Buffy while Buffy is
loaded).

**Out of the reagent**, the left click casts Mark of the Wild instead of a Gift the game refuses. That
needs Mark learned, and Wildly sure of which reagent your Gift rank uses. With the Reagent Economy
perk, it stays on Gift.

**Low-level players** get the highest rank of Mark or Thorns they can take, when the game tells their
level. Gift always goes out at your highest rank. When only players too low for Gift are missing the
buff, the left click casts Mark on one within range, without a reagent. With all of them out of range,
it can still cast Gift and spend one.

**Someone revived in combat** can be rebuffed with the row's right click, up to two clicks per revival.
Hunters and pets are left out.

## Thorns where it belongs

Choose who the Thorns row covers: the group's tanks (or you, when there are none), tanks only,
yourself, everyone, or nobody. Everyone can include pets when **Include eligible pets** is on.

## What's new in 1.4.0

- **Lower ranks for low-level players:** Mark and Thorns, cast on one player, go out at a rank that
  player can take, when the game tells their level.
- **See who is dead:** the count is split by colour, and a row where everybody is dead says `DEAD`.
- **Rebuff someone revived in combat** with a right click on their row.
- **Out of Wild Berries or Wild Thornroot**, the left click casts Mark of the Wild, if you've learned
  it and Wildly can confirm that's the reagent your Gift rank needs.
- **A grey timer** after your own cast while the game hides buffs, instead of `?`.

This release has passed offline tests. Not checked in game yet: the right click on a revived player,
a grey timer against the real one, the exact level limit (Wildly uses the classic one, 10 levels above
the player), whether Gift of the Wild lands on someone too low for it, casting Mark when you're out of
the reagent, and, from 1.3.0, the left-click choices, the options page and vendor restocking.

## Getting started

Install, log in on a druid and join a group: the window opens on its own. `/wildly config` opens
the options, and `/wildly help` lists every command and click.

This edition is for **Forever** (Interface `16001`). For TBC Classic Anniversary, use the archived
**v0.1.1** release.

**The full guide** (commands, options, what `?` means, the limits) is on
[GitHub](https://github.com/Spotnick2/Wildly#readme). Report problems in the
[issue tracker](https://github.com/Spotnick2/Wildly/issues) or the comments here.

Created by **Spotnick**. MIT licensed.
