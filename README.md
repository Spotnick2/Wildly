# Wildly Forever

**Wildly** is a lightweight buff manager for druids, inspired by **PallyPower**. It tracks
*Mark of the Wild* (and *Gift of the Wild*) and *Thorns* across your party or raid and lets you
rebuff with a single click.

This is the **World of Warcraft: Forever** edition (client 1.60.1, Interface `16001`).

> **[Buffy](https://github.com/Spotnick2/Buffy) is the new consolidated version.** It combines
> Magely, Priestly and Wildly in one addon on the same engine, and picks Mage, Priest or Druid
> buffs for the character you log in. It starts with fresh settings rather than importing
> Wildly's, so disable Wildly while you use it, or you get two buff windows.

![Wildly buff window in a group](https://raw.githubusercontent.com/Spotnick2/Wildly/main/docs/screenshots/wildly-screen1.png)

*Example from an earlier build; the current window has additional controls.*

> **Playing TBC Classic Anniversary?** Install **v0.1.1**, the last release for that client. It
> stays available on CurseForge for the Anniversary game version. The Anniversary line is no longer
> being developed.

Wildly shares its engine and window with **Buffy**, **Magely** and **Priestly** through the
[LibGroupBuffs](https://github.com/Spotnick2/LibGroupBuffs) library, and its Druid rules (which
buffs it tracks, who Thorns covers, the Gift reagent) with Buffy, so a fix reaches each addon that
uses it.

---

## Features

* **One row per group, per buff**, colour-coded by how many people are missing it, with the lowest
  remaining timer on the bar.
* **One-click buffing.** In a group, left-click on the Mark of the Wild row casts Gift of the Wild,
  even when everyone already has it, for a reagent each time; solo, it casts Mark of the Wild.
  Right-click casts Mark of the Wild on one member: someone missing it (in range first), or when
  everyone has it, the one whose buff ends soonest. Thorns has no group spell, so both of its
  clicks cast Thorns on one member, chosen the same way. No targeting.
* **You decide when Gift is spent.** In the options, the left click can prefer Gift, use it only
  when a set number of members need it, or never use it. **Skip unnecessary group recasts** makes
  it cast Gift only when someone is missing the buff or has under 10 minutes of it left. It covers
  only the row's own left click: a left click on a member in the popover can still spend a reagent.
* **Out of the reagent, the left click casts Mark of the Wild** instead of a Gift the game refuses,
  and the row's tooltip says why. It casts even when nobody needs the buff, with **Skip unnecessary
  group recasts** on too. In combat the game keeps the spell the button held, so running out then
  changes nothing until the fight ends. Wildly keeps Gift when it can't tell which reagent your rank
  uses, when you haven't learned Mark, or with the Reagent Economy perk (not checked in game yet).
* **Low-level players get a rank they can take.** Mark of the Wild and Thorns are cast at the highest
  rank you know that lands on that player: up to 10 levels above theirs, the classic limit. If the game
  doesn't tell their level, it's your highest rank, and so is Gift of the Wild, always. When only
  players too low for Gift of the Wild are missing the buff, the left click casts Mark on one within
  range, without a reagent. With all of them out of range, it can still cast Gift and spend one, even
  though everyone else has the buff, unless **Skip unnecessary group recasts** is on.
* **Rebuff someone revived in combat.** When a player in a row's group dies and is revived during a
  fight, the row's right click casts Mark of the Wild or Thorns on them, up to two clicks per revival.
  With several players revived, each gets a first click before anyone gets a second, and the row's
  tooltip names who is next. Hunters (Feign Death could look like a death) and pets are left out. Not
  checked in game yet.
* **If you know Gift of the Wild but not Mark of the Wild,** any click that casts on that row or in its
  popover uses Gift, for a reagent: left or right, solo too, and whatever you choose for the left
  click. A player too low for Gift then shows `LOW` and isn't counted as missing.
* **Works before you have Gift of the Wild.** While you only know Mark of the Wild, both clicks
  on its row cast Mark of the Wild. Nothing is wired to a spell you do not have.
* **Thorns where it belongs.** Choose who the Thorns row covers: the group's tanks (or you, if it
  has none), tanks only, yourself, everyone, or nobody. Everyone includes pets when
  **Include eligible pets** is enabled; self and tank modes cover players only.
* **Per-member popover.** Mouse over a row for the full list with range indicators and per-person
  click casting.
* **Group-aware.** It follows party and raid changes, subgroups, and pets.
* **Reagent tracking.** The Wild Berries or Wild Thornroot count, for the Gift of the Wild rank you
  know.
* **Vendor restocking** (off by default). When you open a vendor that sells it, Wildly buys that
  reagent up to a target you set, as your gold, your bag space and the vendor's stock allow. It
  buys nothing while Mark of the Wild isn't tracked, or while Buffy is loaded, even if restocking is
  off in Buffy.
* **Window controls.** Minimize without closing, lock its position, adjust opacity and choose
  which side the member popover opens on.

---

## Usage

Use the header **-** to minimize to the title bar and **+** to restore. Requests in
combat wait until combat ends. Minimized state lasts for this session; `/reload`
or logging in expands the window again. **X** closes the window.

In the popover, **? beside the class icon** means spell range is unknown. When the left click casts
Gift of the Wild, that includes anyone beyond Mark of the Wild's range: the game gives no range for
Gift, which may still reach them.
**? instead of a timer** means the buff can't be read right now, and Wildly has nothing to count from:
it has never read it on that member, and you haven't cast it on them since. A **grey timer** is
estimated from your own cast. A single buff cast on a pet gives it none, so a pet can stay on `?`
after your Thorns.

```
/wildly          toggle the window
/wildly show     force open
/wildly hide     close
/wildly config   open the options panel
/wildly reset    reset the window position
/wildly pos      why the window is where it is
/wildly help     full command and click reference, then the spell names Wildly reads
```

The window opens on its own when you join a group. Wildly does nothing on other classes.
Settings and window position persist between sessions.

**Row colours:** green = everyone has it · yellow = some missing, or some can't be read right now ·
red = nobody has it · grey = no member's buff can be read right now, or nobody is known to be missing
it and some of the times are only estimated, or everybody is dead or too low for any rank you know.
The client hides aura data during combat, so Wildly keeps counting down from its last reading, or from
your own cast since: that time is grey. A grey row with nothing to count from
shows `?`. A muted count or **MISS** comes from the last reading, or from a time that has run out
since.

**The number beside a row's icon** counts the members without the buff: red when they're alive, muted
red when Wildly only remembers it from before combat, grey when they're dead, white when they're
offline. A row where everybody is dead says `DEAD`.

---

## Installation

### CurseForge (recommended)

Install through the CurseForge app and enable it in game.

### GitHub and Wago

Download from [GitHub Releases](https://github.com/Spotnick2/Wildly/releases/latest)
or [Wago Addons](https://addons.wago.io/addons/wildly). Both include the required libraries.
The GitHub release includes `release.json` for compatible addon managers.

### Manual

Download the release zip and extract it so the folder lands at:

```
World of Warcraft/_forever_/Interface/AddOns/Wildly/
```

---

## Good to know

**Pet eligibility:** hunter and warlock pets are excluded from Mark of the Wild
tracking and targeting. Thorns includes tracked pets in Everyone mode.

Wildly uses single-target Mark of the Wild until you learn Gift of the Wild. It learns buff
durations from live auras and keeps them until the game's Interface version changes, not at every
client build. In the default Thorns
mode, if no group member has a tank role or raid main-tank assignment, Wildly tracks Thorns on you.

Vendor restocking, the choices for what the left click casts, casting Mark when you're out of the
reagent, the right click on a revived player and the options page have passed offline tests, but
haven't been checked in game yet. Neither have a grey timer against the real one, the exact level limit
for low-level players, or whether Gift of the Wild lands on somebody too low for its rank.

Restocking spends your gold, so it's off until you turn it on. It buys nothing if
Wildly can't confirm which rank of Gift of the Wild you know.

The window's text uses a font for your client's language, so names on a Korean or Chinese client
show as text. A Korean or Chinese name on an English client still shows as boxes, because the
English client has no font for it.

Forever can hide aura data during combat. Wildly then counts down from its last observation. After you
cast the buff on someone while it can't be read, their timer turns **grey**: it's estimated from your
cast, and the first real reading replaces it. It can be wrong, since a dispel can end the buff sooner,
or the cast may not have reached them. A remembered timer that would outlast your cast keeps counting
down instead. Some bosses keep buffs hidden out of combat too, until the group leaves the dungeon (Mor
Grayhoof in Lower Blackrock Spire), and there the grey timers are all Wildly has.

A single buff cast on a pet gives it no grey timer: the game reports that cast's target by name, and a
pet's name isn't unique. While buffs are hidden, Thorns on a pet Wildly has never read leaves it on `?`, and the Thorns row can keep
aiming at that pet. Pick the next member in the popover instead.

Window movement, closing and minimize/restore requests made during combat take effect after combat
ends.

If the game refuses Mark of the Wild or Thorns with "A more powerful spell is already active" out
of combat, because something stronger is already on that member, and the refused cast was the rank
the row casts on them (a macro's other rank doesn't count), the row's clicks that cast the
single buff skip them for up to 30 seconds. Once you know Mark, that's the right click, and the left
click whenever it casts Mark: before you learn Gift of the Wild, solo, below the minimum you set, or
with single buffs only. A click that casts Gift doesn't skip anyone. Entering combat, or a buff being
removed or updated on them, can end it sooner. Wildly can't tell in advance whose buff is stronger,
so the first cast on that member still fails, and when everyone left has been refused the click casts
nothing. It applies to players only: a refusal on a pet isn't remembered. You can still pick them
yourself from the popover.

---

## Feedback

Open an [issue on GitHub](https://github.com/Spotnick2/Wildly/issues) or leave a comment on
CurseForge. Include whether the problem happened in combat, and the lines `/wildly help` ends
with: your locale, game build, Wildly and library versions, and the spell names Wildly reads, with
any it could not read flagged. Typing
`/console scriptErrors 1` in game shows Lua errors that the client otherwise hides.

## Author

**Spotnick**

## License

MIT - see [LICENSE](https://github.com/Spotnick2/Wildly/blob/main/LICENSE).
