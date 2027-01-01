---
tags: [mayhem-manor, analysis, ai-generated]
source: derived from README.md + obsidian-vault/ + Open Design Questions answers (2026-09-28)
status: analysis
---

# Balance Concerns

> [!warning] Analysis, not design
> Numbers and interactions that look risky on paper. None of this is playtested —
> paper balance is guesswork, and some of these may be fine in motion.

---

## Structural

### ~~The Sanity economy has no faucet~~ — resolved

> [!success] Answered 2026-09-28
> One 0–100 bar per player. Ghosts regen 1/sec (+1 per body exchange sat out),
> ejection resets to 100, and you carry your ghost Sanity into the body.
> See [[Sanity System]].

The lockout failure mode this section was written about is directly addressed by the
catch-up regen. What follows are the *new* things worth watching in the economy as
defined.

### Catch-up regen may scale hard at 8 players

Rate is *1 + E*/sec, where E is exchanges sat out. At 8 players the body changes hands
often, so a ghost who sits out five exchanges is earning **6 Sanity/sec** and refills
the entire 100 in under 17 seconds.

At that point Secondary abilities are effectively free for everyone except the player
currently winning — which is the intent, but it means the *ceiling* on regen is doing
a lot of unexamined work. Worth a cap on E, or a softer curve than linear.

### The just-ejected player is the richest ghost in the room

Ejection resets you to **100**, instantly and unconditionally. Everyone still hunting
has been spending. So the moment you lose the body you become the best-funded ghost on
the map, able to immediately buy a Secondary and start the race for it back.

Three things push the other way — the ejection launch, the proximity tiebreak you
now lose, and your own E resetting to zero — so this may balance out. But
[[Body Possession System|repeat possession is explicitly allowed]], and this is the
rule that makes chaining easiest. It is the first number to watch in playtest.

### Spending is only ever punished if you win soon after

Because the pool refills and resets, the *only* real cost of spending Sanity is
entering the body shortly afterwards with a short fuse. When you are clearly losing
the damage race, spending is close to free.

The [[Controls and HUD|damage race HUD]] makes this readable, which is good — "am I
about to win this seat?" becomes the actual question behind every Secondary. Just note
that the resulting optimal play is *spend freely when behind, bank when leading*, and
that behaviour should be checked for whether it feels right.

### "Temporary cooperation" is actually a damage race

The GDD pitches ghosts as briefly cooperating to stop the body. But
[[Body Possession System|succession]] rewards **most damage dealt**, so the optimal
play is to open fire immediately and never hold back. Nobody sets up, nobody waits
for a better window — everyone bursts.

At 8 players the body may last seconds.

The [[Controls and HUD|standings HUD]] softens this — a ghost who can see they are
comfortably leading has a reason to stop firing and bank Sanity for the turn they are
about to inherit. That is a real brake, and it only exists because the race is
visible.

It does not fully solve it: at the *start* of a possession the standings are empty and
everyone's correct move is still to burst for an early lead. Worth watching whether
possessions open with an alpha strike every time.

---

## Body kit

### 5-second failed-dodge cooldown

[[Combat and Dodge|Dodge]] gives 0.5s of invulnerability with a 1s cooldown on a
successful block and **5s on a miss**. In a room containing several possessed
objects on 1–3 second cooldowns, one misread leaves the body defenceless through
multiple attack cycles.

**Suggested:** ~2s. Keep the asymmetry, lose the death spiral.

### Exorcise has no miss penalty

Paranormal Investigator: click an object, eject and stun the ghost for 3 seconds,
10s cooldown. No cost is defined for clicking an empty object, so it is free to fire
on cooldown at any suspicious furniture.

**Suggested:** a much longer cooldown on a miss, making it a read rather than a spray.

It is also the *only* ability in the game that punishes a ghost directly, which makes
it both the most necessary and the most dangerous number in the design.

### Little Girl has ~66% stealth uptime

Sneak is 10 seconds of invisibility on a 15-second cooldown. Ghost map-wide vision is
the ghosts' foundational advantage ([[Vision and Information]]), and this negates it
two-thirds of the time.

**Suggested:** shorten the duration or lengthen the cooldown considerably.

### Athlete is a second Dodge

Every body already has a directional dodge-roll. "Dash in a direction" on 5s adds no
new verb. Every other [[Body Role Catalog|Body Role]] introduces a distinct idea —
immunity, exorcism, stealth, information. Athlete does not.

### Cleric vs. the rest

25-second cooldown for 5 seconds of immunity is 20% uptime on the bluntest effect,
against Medium and PI at 10s. Likely fine given raw power, but worth watching.

---

## Ghost kit

### Shade's drain now has a number to beat

The Shade has slow walking speed, a Sanity-costing clone, **and** passive Sanity
drain for being near the body while unpossessed.

With ghost income fixed at 1/sec, that drain is the only effect in the game competing
head-on with the faucet, and its value decides the whole role:

- **Below 1/sec** — the passive does nothing; the Shade still nets positive while
  stalking.
- **At 1/sec** — stalking freezes the Shade's economy. Probably the intended feel.
- **Well above 1/sec** — the Shade genuinely cannot loiter, which reads as the design
  intent but stacks badly with catch-up regen: a Shade sitting out exchanges earns
  *more* per second, so the same drain punishes a winning Shade far more than a
  losing one.

That last interaction is the real one to check. Teleport on 3s partially offsets the
slow walk, but the drain now needs a concrete value.

### Poltergeist can hold a permanent minefield

The passive — haunted objects do not tick down near a Poltergeist — means a
Poltergeist standing in a room keeps every trap in it armed indefinitely. Combined
with 3 charges regenerating every 10s, one player can permanently deny a room.

That may be exactly the intent (it is the role's identity), but it needs a bound.

### Wraith's Chase has no cooldown listed

Unbounded speed boost, as written. See [[Source Conflicts]].

---

## Objects

### ~~Mirror disable is permanent denial~~ — resolved

> [!success] Answered 2026-09-28
> A possessed mirror no longer *denies* travel; it sends the body to a **random other
> mirror**. Links are fixed and colour-coded, and no ghost can hold both ends.
> See [[Object Catalog]].

This removes the 100%-uptime denial problem outright, and the **visible tell** added
in Q17 bounds the rest of it: a possessed mirror announces itself, so an attentive
body just avoids it. What is left to watch:

- **A scramble can help the body.** A random destination sometimes lands the body
  closer to its next fragment. This is the same objection raised below about Painting
  portals, and it now applies to two objects. It bites hardest here, because
  fragments are spread **one per room** — a random hop is quite likely to land nearer
  *something* the body wanted.
- **The Mirror may now be too weak, rather than too strong.** It is the only object
  with no ability at all, it advertises itself, and the counterplay is "walk around
  it". A ghost sitting in a mirror has taken themselves out of the damage race
  entirely — and the damage race is how you win the body. Watch whether anyone ever
  chooses to possess one.

That inversion is worth stating plainly: this object went from *always correct* to
*possibly never correct* in one change. The honest fix, if it turns out nobody uses
it, is to give the ghost some reason to be there — a small Sanity tick on a scrambled
exit, say — rather than to take the tell away.

### Painting portals are random

The Secondary teleports the body to a **random** other painting. Random long-distance
displacement away from an objective is the kind of thing that reads as unfair rather
than as counterplay — and it is not even reliably good for the ghost, who may
accidentally send the body toward its next fragment.

**Suggested:** ghost-chosen destination, or nearest painting, or at minimum a
telegraph the body can dodge.

### Dresser is a Bookshelf reskin

Identical structure, identical cooldowns, different projectile art. Fine as content,
but it should not count as a second design.

### Clock slows everything, including allies

The time aura slows players, objects **and projectiles** — including other ghosts'
attacks. A Clock user can accidentally save the body by neutering a teammate's
incoming Piano shockwave. Probably intentional chaos, worth confirming.

---

## Accidental good news

**One-use objects disarm the manor.** Candle, Window, Silverware, and the fall
abilities on Bookshelf and Dresser are all consumed. Over a long match the manor runs
out of weapons and tilts toward the body — a built-in pacing mechanism that stops
matches stalling forever.

*No longer so since 2026-12-31: they return after 30 s. In 24 bot matches each way, possessions
lasted as long as before and nothing stalled.*

This is currently incidental. It is worth making it deliberate and tuning it, because
it is doing real work.

Related: [[Open Design Questions]], [[Prototype Scope Proposal]]
