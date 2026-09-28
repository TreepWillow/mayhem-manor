---
tags: [mayhem-manor, analysis, ai-generated]
source: derived from README.md + obsidian-vault/
status: analysis
---

# Open Design Questions

> [!warning] Analysis, not design
> Rules that are undefined and will block implementation.

> [!success] 14 of 17 answered on 2026-09-28
> Everything settled has moved to [[Resolved Questions]], which keeps each answer
> verbatim and links to the notes that carry it.
>
> **Original numbering is preserved** so references to "Q8" still mean the same thing.

**What is left is all content, not systems.** Every structural rule — the
[[Sanity System|Sanity economy]], [[Body Possession System|succession]],
[[Memory Fragment System|fragments]], [[Object System|possession]],
[[Escape System|winning]] — is now specified. The four below are two undesigned
abilities and two undesigned game modes.

---

## Still open

### 8. Exorcise miss behaviour

The Paranormal Investigator clicks an object; if possessed, the ghost is ejected and
stunned for 3 seconds, on a 10s cooldown. **What happens on a miss?** With no penalty
it is free to spam at any suspicious furniture. See [[Balance Concerns]].

This is the most load-bearing number left in the design. Exorcise is the **only** way
anything removes a ghost from an object — possession is otherwise first-come and
uncontestable (see [[Object System]]) — so it is the single counterplay to a ghost
squatting in good furniture. Too cheap and furniture stops being safe for ghosts; too
expensive and the body has no answer at all.

*Needed before: Alpha.*

### 9. Banshee

Shriek and Lullaby have names and nothing else — no effects, no cooldowns.
See [[Ghost Role Catalog]].

The shape is at least constrained now. Every other ghost role is
*Primary on a plain cooldown + Secondary costing [[Sanity System|Sanity]] + a
passive*, and ghosts earn 1 Sanity/sec, so Lullaby has both a template and a price
range to be designed against.

The source file also ends with a blank `Name` template row, so at least one further
role slot was planned and never filled.

*Needed before: Alpha.*

### 15. "Capture" in Ghost Hunt

The Ghost Hunt win condition is "the Ghost is captured". Capture is defined nowhere —
there is no verb in the rest of the game that does anything like it.

See [[Prototype Scope Proposal]] on shelving Ghost Hunt until the base loop is proven;
it shares fewest mechanics with everything else and needs its own design pass, not
just this one number.

*Needed before: Beta, or never, depending on whether the mode survives.*

### 16. Infection in Hide and Seek

An undecided either/or in the source — "swap roles **or** become infected" — where
*infection* is a mechanic that appears in no other document and has no defined
behaviour. See [[Source Conflicts]].

Unlike the others this one is a *fork*, not a gap: picking "swap" needs no new design
at all, and closes the question immediately.

*Needed before: Beta.*

---

## Also unresolved, tracked elsewhere

These are recorded in [[Source Conflicts]] rather than here, since they are document
disagreements rather than missing rules:

- **Body Role passives** — the GDD says Body Roles have them; no Body Role has one
- **Wraith → Chase** has no cooldown listed
- **Lamp → Secondary** has an empty cooldown line
- **`Haunted.md`** opens with "Hunted objects" — a typo

---

## Answered — see [[Resolved Questions]]

| # | Question | Now lives in |
| --- | --- | --- |
| 1 | How does a ghost regain Sanity? | [[Sanity System]] |
| 2 | Do collected fragments persist through ejection? | [[Memory Fragment System]] |
| 3 | Are Body Role and Ghost Role chosen separately? | [[Lobby and Match Settings]] |
| 4 | What is a ghost's Possess range? | [[Object System]] |
| 5 | The escape channel | [[Escape System]] |
| 6 | Does the damage race have a HUD? | [[Controls and HUD]] |
| 7 | Object contention | [[Object System]] |
| 10 | Fragment count | [[Lobby and Match Settings]] |
| 10b | Fragment placement | [[Memory Fragment System]] |
| 11 | Catch-up / lockout | [[Sanity System]] |
| 12 | Player count scaling | [[Lobby and Match Settings]] |
| 13 | Mirror network rules | [[Object Catalog]] |
| 14 | Dust particle stakes | [[Vision and Information]] |
| 17 | Mirror scramble — passive or activated? | [[Object Catalog]] |
