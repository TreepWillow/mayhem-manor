---
tags: [mayhem-manor, production, ai-generated]
source: README.md (§20, §21)
status: derived
---

# Development Roadmap

## Prototype — built

- ✅ Basic movement
- ✅ Body state
- ✅ Ghost state
- ✅ Object possession
- ✅ [[Sanity System|Sanity]] system
- ✅ One room *(superseded: the build now has a ten-room manor)*
- ✅ Several objects *(4 of 18 types, 23 instances)*

## Alpha — mostly built

- ✅ Multiplayer — online, host-authoritative, up to 8 ([[Implementation Status]])
- ✅ [[Body Role Catalog|Roles]] / [[Ghost Role Catalog|Roles]] — all 9, as numeric
  modifiers rather than abilities
- ✅ Multiple rooms — ten, plus the Gallery
- ✅ [[Memory Fragment System|Memory fragments]] — Classic rules
- ✅ [[Escape System|Escape system]] — the front door only; no Daylight Timer
- ✅ Steam lobbies and invites (not yet played between two accounts)
- ⬜ Difficulty presets, reconnection, host migration

## Beta

- Full manor
- Audio
- Visual polish
- Balance testing

## Release

- More maps
- More roles
- More objects
- Cosmetics

---

## Monetization

**Not currently planned.**

Possible future additions: cosmetic customization, ghost skins, body customization,
manor themes. All cosmetic — no mechanical monetization is contemplated.

---

## Current status

> [!success] The prototype and most of Alpha are built
> See **[[Implementation Status]]** for the full account of what exists, how to run
> it, what is verified, and where the build knowingly differs from these notes.

`ai/godot-prototype/` is a playable third-person 3D Godot 4 project with bots,
online multiplayer, a lobby, roles, two game modes, a ten-room manor, and original
music and sound. 60 rule, 17 visibility and 23 networking checks pass.

`godot-project/` — the hand-authored project — is still two stub scenes with no
scripts. Nothing has been promoted into it.

The designed content still outruns the implementation, but far less than it did:
**4 of 18** [[Object Catalog|objects]], **2 of 6** [[Game Mode Catalog|game modes]],
and all 9 roles present as balance knobs rather than as the abilities the catalogs
describe. Haunting tiers and the Daylight Timer remain untouched.
