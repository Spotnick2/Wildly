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

Each buff has a row for every group, coloured by how many are missing it: green when everyone has
it, yellow when some don't, red when nobody does. The bar shows the lowest time left. Hover over a
row to see each member, whether they're in range, and click any of them to buff just that person.

## One click, no targeting

Left-click casts Gift of the Wild on the group. Right-click buffs the first person who needs it.
Before you learn Gift of the Wild, left-click casts Mark of the Wild on whoever needs it, so nothing
is wired to a spell you don't have. Wildly counts your Wild Berries or Wild Thornroot for the Gift
rank you know.

## Thorns where it belongs

Choose who the Thorns row covers: the group's tanks (or you, when there are none), tanks only,
yourself, everyone, or nobody. Everyone can include pets when **Track pets** is on.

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
