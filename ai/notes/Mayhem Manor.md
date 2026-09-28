---
tags: [mayhem-manor, moc, ai-generated]
source: README.md, obsidian-vault/, Open Design Questions answers (2026-09-28)
status: derived
---

# Mayhem Manor

> [!info] Derived note
> Consolidated from the Game Design Document in `README.md` and the notes in
> `obsidian-vault/`. This is a map of content — start here.

2–8 player competitive party game. Ghosts fight for control of a single human body
trapped inside a haunted manor.

Each ghost wants to **hold the body long enough to collect their own memory fragments
and walk out the front door**. Everyone who is *not* the body is possessing furniture
and trying to break the current body's mind so control passes to them.

**Engine:** Godot · **Platforms:** PC, Console · **Status:** pre-prototype

> [!success] 2026-09-28 — 14 of 17 open questions answered
> The [[Sanity System|Sanity economy]], fragment persistence and placement, role
> selection, possess range, object contention, the mirror network and the damage-race
> HUD are now specified, and the escape channel has been cut. Every *structural* rule
> is settled — what remains open is two undesigned abilities and two undesigned game
> modes. See [[Resolved Questions]].

---

## The one-sentence design

One body, many ghosts, and the only way to make progress is to take the body away
from whoever currently has it.

---

## Systems

- [[Core Gameplay Loop]] — what a match actually feels like, minute to minute
- [[Player States]] — Body, Ghost, Possessing Object
- [[Sanity System]] — the resource that decides who holds the body
- [[Body Possession System]] — how control transfers between players
- [[Memory Fragment System]] — the win-progress currency
- [[Escape System]] — how a match is actually won
- [[Vision and Information]] — who knows what, and the asymmetry that drives play
- [[Combat and Dodge]] — the body's only defensive verb

## Content

- [[Object System]] — rules governing possessable furniture
- [[Object Catalog]] — all 18 designed objects and their abilities
- [[Ghost Role Catalog]] — Shade, Poltergeist, Wraith, Banshee
- [[Body Role Catalog]] — Cleric, Paranormal Investigator, Little Girl, Medium, Athlete
- [[Game Mode Catalog]] — Classic, Timed, King of the Hill, Hide and Seek, Ghost Hunt, Manor Mayhem
- [[Lobby and Match Settings]] — role selection and the difficulty dials
- [[Manor Design]] — map structure
- [[Parked Ideas]] — designs explicitly marked "do not build yet"

## Production

- [[Controls and HUD]]
- [[Presentation and Audio]]
- [[Technical Design]]
- [[Development Roadmap]]

## Decisions

- [[Resolved Questions]] — design calls made in answer to the open questions, verbatim

## Analysis

> [!warning] Not part of the design
> The notes below are observations, not decisions.

- [[Source Conflicts]] — places where the existing documents contradict each other
- [[Open Design Questions]] — undefined rules that will block implementation
- [[Balance Concerns]] — numbers and interactions that look risky on paper
- [[Prototype Scope Proposal]] — a suggested first playable
