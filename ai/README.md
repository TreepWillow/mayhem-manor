# ai/

Everything in this folder was created or modified by an AI assistant (Claude).

## Why this folder exists

Keeping AI output separate from hand-authored work means:

- `obsidian-vault/` stays the **canonical, human-authored** design vault. Nothing in
  here overwrites or competes with it.
- Anything in `ai/` can be deleted, regenerated, or ignored without losing original work.
- Provenance is obvious at a glance in diffs and in the file tree.

## Contents

| Path | What it is |
| --- | --- |
| `notes/` | An Obsidian-compatible note set derived from `obsidian-vault/` and the GDD in `README.md`, plus the design decisions recorded in `notes/Resolved Questions.md` |
| `godot-prototype/` | A standalone, playable Godot 4 project: the body/ghost rotation and the Sanity economy, and nothing else. Has its own README. |

## `notes/` — how to use it

These notes **restructure and consolidate** the existing design; they do not invent
new design decisions. Each note declares its `source` in frontmatter so any claim can
be traced back to the file it came from.

Three kinds of content are kept strictly separate:

- **Derived notes** (`status: derived`) — faithful reorganization of what is already written.
- **Analysis notes** (`status: analysis`) — observations, open questions, and concerns.
  These are *suggestions only*. Nothing in them has been accepted into the design.
- **Decision notes** (`status: derived`, tagged `decisions`) — design calls made by the
  designer in answer to the open questions. `Resolved Questions.md` keeps each answer
  **verbatim** and links to the notes that carry it.

Where the source documents disagree with each other, the conflict is recorded in
`Source Conflicts.md` rather than silently resolved.

### Decisions made here have not been promoted

On 2026-09-28 fourteen open questions were answered directly in
`notes/Open Design Questions.md`, and those answers were propagated through this note
set. **`obsidian-vault/` was not edited** — it is still the hand-authored canon, and it
is now out of date on those points. `Resolved Questions.md` ends with a table of
exactly which vault files are stale and why.

## `godot-prototype/` — how to use it

A separate Godot project, not a modification of `godot-project/`. Nothing in the
hand-authored project was touched.

```bash
godot --path ai/godot-prototype                                  # play it
godot --headless --path ai/godot-prototype scenes/selftest.tscn  # assert the rules
```

It implements the cut described in `notes/Prototype Scope Proposal.md` and no more.
Every tunable number lives in `scripts/tuning.gd`, tagged `GDD` where the design
notes specify it and `GUESS` where nothing did.

### Opening in Obsidian

- Open `ai/notes` as its own vault to browse just this set (all internal links resolve).
- Or open the repo root as the vault to browse these alongside `obsidian-vault/`.
  Note names here were chosen so they do **not** collide with existing note names.

## Regenerating

If `obsidian-vault/` or the GDD changes significantly, this set can be regenerated.
Any hand edits made inside `ai/notes/` would be lost, so promote anything worth
keeping into `obsidian-vault/` first.

> **This now includes real design decisions.** `notes/Resolved Questions.md` holds
> answers that exist nowhere else in the repo. Regenerating before promoting them into
> `obsidian-vault/` would destroy them.
