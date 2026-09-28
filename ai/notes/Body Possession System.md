---
tags: [mayhem-manor, system, ai-generated]
source: README.md (§5, §7), obsidian-vault/Sanity.md, Open Design Questions Q1, Q2, Q6, Q11 (answered 2026-09-28)
status: derived
---

# Body Possession System

How control of the body transfers. This is the competitive core — it is the thing
ghosts are actually fighting over.

## Succession rule

When the body's [[Sanity System|Sanity]] reaches zero, the next body is:

1. **The ghost who dealt the most Sanity damage** during that possession
2. **Tiebreak:** the closest ghost to the body wins

So ghosts are not cooperating to stop the body — they are racing each other to be
the one who lands the most damage on it.

## The race is visible

The [[Controls and HUD|HUD]] shows the standings: **who is currently leading in
damage (and is therefore next in line for the body), plus the next couple of players
behind them.**

This is what makes the race playable rather than a hidden tally. A ghost can see they
are second by a small margin and decide to spend Sanity on a Secondary ability to
close it — or see they are far ahead and hold their resources for the possession
they are about to win.

## You bring your own Sanity in

The incoming body does **not** start at full. They arrive with whatever Sanity they
currently hold as a ghost (see [[Sanity System]]).

This is the payoff-and-price of the race: the abilities you spent to win the damage
race are subtracted from the turn you just won. Winning the seat cheaply is worth
more than winning it decisively.

## Repeat possession is allowed

There is no rotation queue. The same player can take the body many times in a match.

> Player A controls the body.
> Player B steals it.
> Player A deals the most damage to Player B.
> Player A becomes the body again.

This makes holding the body a **skill expression** rather than a turn, and means a
strong player can chain possessions.

The counterweight is catch-up regen: every exchange a player sits out raises their
Sanity income by 1/sec, so a chain-possessing player is steadily arming everyone
they keep beating. See [[Sanity System]].

## Body Ejection

When removed from the body, the ejected ghost is:

- Launched a short distance away, in a direction *away from* the body
- Reset to 100 Sanity
- Left holding every [[Memory Fragment System|fragment]] they collected — progress is
  permanent

The launch is the balancing cost of having just been the body: you are dropped in
open space, unpossessed, while your rivals are already anchored inside furniture.

Note that this interacts with the proximity tiebreak — the ejected player is thrown
clear, so they are unlikely to win a "closest ghost" tie on the very next transfer.

Related: [[Memory Fragment System]], [[Player States]], [[Body Ejection]]
