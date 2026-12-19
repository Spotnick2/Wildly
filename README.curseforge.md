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
which includes some members that can't be read right now. Grey with a `?` means none of them can:
the game hides buff data in combat, and Wildly doesn't guess. Hover over a row to see each member
and whether they're in range, and click any of them to buff just that person.

## One click, no targeting

In a group, left-click on the Mark of the Wild row casts Gift of the Wild, and right-click casts
Mark of the Wild on one member: someone missing it (in range first), or when everyone has it, the
one whose buff ends soonest. Solo, or before you learn Gift of the Wild, both clicks cast Mark of
the Wild, so nothing is wired to a spell you don't have. Thorns has no group spell, so both of its
clicks cast Thorns on one member, chosen the same way.

**You decide when Gift is spent:** whenever you click, only when a set number of members need it,
only when someone is missing it or about to lose it, or never. Waiting until someone needs it covers
the row's own left click: left-clicking a member in the popover can still spend a reagent. Wildly
counts your Wild Berries or Wild Thornroot for the Gift rank you know, and can restock them when you
open a vendor, up to a target you set (off by default, and left to Buffy while Buffy is loaded).

## Thorns where it belongs

Choose who the Thorns row covers: the group's tanks (or you, when there are none), tanks only,
yourself, everyone, or nobody. Everyone can include pets when **Include eligible pets** is on.

## What's new in 1.2.0

- Wildly remembers the buff durations it has learned until the game's Interface version changes,
  instead of relearning them at every client build.
- Its Druid rules (which buffs it tracks, who Thorns covers, the Gift reagent) are now the same
  code Buffy uses, so a fix to one reaches both. Nothing changes in game, and your settings are
  kept.

## Getting started

Install, log in on a druid and join a group: the window opens on its own. `/wildly config` opens
the options, and `/wildly help` lists every command and click.

This edition is for **Forever** (Interface `16001`). For TBC Classic Anniversary, use the archived
**v0.1.1** release.

**The full guide** (commands, options, what `?` means, the limits) is on
[GitHub](https://github.com/Spotnick2/Wildly#readme). Report problems in the
[issue tracker](https://github.com/Spotnick2/Wildly/issues) or the comments here.

Created by **Spotnick**. MIT licensed.
