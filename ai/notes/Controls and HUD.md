---
tags: [mayhem-manor, production, ai-generated]
source: README.md (§16, §17), Open Design Questions Q6 (answered 2026-09-28)
status: derived
---

# Controls and HUD

## Controls

| Action | Keyboard & Mouse | Controller |
| --- | --- | --- |
| Movement | WASD / Arrow Keys | Left Stick |
| Cursor | Mouse | Right Stick |
| Dodge / Possess | Space | A |
| Primary Ability | Left Click | X |
| Secondary Ability | Right Click | Y |

**One button, two meanings.** Space / A is Dodge as the body and Possess as a ghost.
The scheme is deliberately state-dependent rather than adding buttons — the same
four inputs cover all three [[Player States]].

Cursor aiming matters more than usual: most [[Object Catalog|object abilities]] fire
toward the cursor, so controller parity depends on right-stick aiming feeling good.

---

## HUD

### Body HUD
- [[Sanity System|Sanity]] bar
- Current role
- Abilities and cooldowns
- Fragment objectives

### Ghost HUD
- Body location
- Fragment locations
- Possessed object status
- Ability cooldowns
- Own [[Sanity System|Sanity]] bar
- **Damage race standings** — see below

The two HUDs are the [[Vision and Information|information asymmetry]] made visible:
the body's HUD is about *itself*, the ghost's HUD is about *the body*.

---

## Damage race standings

A dedicated HUD element shows the [[Body Possession System|succession]] race:

- **Who is leading** in Sanity damage this possession — i.e. who becomes the next body
  if it ends right now
- **The next couple of players behind them**, so a ghost can see how close they are

This is what turns succession from a hidden tally into something players can act on.
Without it the correct play is to spam abilities blindly; with it, a ghost can read
that they are narrowly second and decide to spend Sanity on a Secondary to close the
gap — or see they are comfortably ahead and bank resources for the possession they
are about to win, since [[Sanity System|you carry your Sanity into the body]].

It is a live scoreboard for a race that resets every possession.
