---
tags: [mayhem-manor, analysis, ai-generated]
source: README.md, obsidian-vault/, Open Design Questions answers (2026-09-28)
status: analysis
---

# Source Conflicts

> [!warning] Analysis, not design
> Places where the existing documents disagree. Recorded rather than silently
> resolved — the call is yours.

---

## 1. What wins Classic Mode

| Source | Claim |
| --- | --- |
| `obsidian-vault/Game Modes.md` | "The game ends when the first player gathers all of their memory fragments. The player who gathered all of their fragments wins" |
| `README.md` §15 | Fragments unlock the door; you must reach it and complete an escape channel |
| `obsidian-vault/Memory Fragments.md` | "Once a player collects all of their memory fragments **and leave the house** they win" |

> [!success] Resolved 2026-09-28
> **Collect → travel → touch the door → win.** Fragments unlock the exit, reaching
> the front door ends the match immediately, and **the escape channel is cut.**
> See [[Escape System]].

So `Memory Fragments.md` was right, `Game Modes.md` was nearly right (it omitted the
trip to the door), and the README's channel was the part that went.

These notes previously guessed the opposite — that the channel was the better design
because it gave the match a stationary climax. The call went the other way: the
drama already exists the moment the last fragment is collected and every ghost learns
your destination. Adding a cast bar on top only creates a door-camping problem that
now does not exist.

---

## 2. Can ghosts see the body's fragments?

| Source | Claim |
| --- | --- |
| `obsidian-vault/Memory Fragments.md` | Fragments are "only visible to them" (the owner) |
| `README.md` §14 | Ghosts can "see the body's memory fragment locations" |

These are reconcilable and probably both intended:

- A ghost cannot see **their own** future fragments while a ghost
- A ghost **can** see the **current body's** fragments — which is what lets them
  pre-position on the route

That reading makes the mechanic work. Worth stating explicitly, because as written
it reads as a contradiction. See [[Vision and Information]].

---

## 3. Do Body Roles have passives?

| Source | Claim |
| --- | --- |
| `README.md` §13 | Body Roles provide "passive bonuses **and** active abilities" |
| `obsidian-vault/Body Roles.md` | All five roles have an activated ability only — no passives |

Every [[Ghost Role Catalog|Ghost Role]] has an "Other" passive section; no
[[Body Role Catalog|Body Role]] does. Either the GDD is aspirational or the passives
were never written.

---

## 4. Hide and Seek — swap or infect?

`obsidian-vault/Game Modes.md`: "they will swap roles **or** Become infected".

Written as an unresolved either/or. *Infection* appears in no other document and has
no defined behaviour. See [[Game Mode Catalog]].

---

## 5. Spelling / typo

`obsidian-vault/Haunted.md` opens with "**Hunted** objects show particles" — should
read "Haunted".

---

## 6. Undefined cooldowns

- **Wraith → Chase** lists no cooldown (`Ghost Roles.md`)
- **Banshee → Shriek / Lullaby** list "Cool down: None" with no effects at all
- **Lamp → Secondary** has an empty "Cool down:" line (`Object.md`)

"None" is ambiguous in these notes — it is used both for *no cooldown* and for
*no ability*.
