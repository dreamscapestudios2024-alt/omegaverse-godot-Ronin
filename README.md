# Omegaverse — Godot 2D Prototype

A fast, pastel-coloured, romance-themed top-down 2D prototype. **Godot 4.x / GDScript.**

## Design priorities
1. Playable immediately: one character, one small territory.
2. Collect simple resources, plant/harvest one crop, build a nest.
3. Nest completion percentage drives character happiness; pack happiness is a later, harder-to-achieve system.
4. Nest completion at a configurable threshold unlocks clearly visible scent trails. Higher influence eventually means better scent visibility and longer tracking distance.
5. The character starts **uncategorised**: the virus has left them with no Alpha, Beta, or Omega characteristics.
6. Soft pastel colours, rounded UI, minimal placeholder art; no asset purchasing or complex animation for MVP.

## Scope guardrails
- **No multiplayer, pack AI, romance system, complex virus evolution or full territory expansion in the first playable build.**
- One crop, a few resource types, four territory posts, basic nest progress, scent demonstration trail.
- Keep all thresholds and resource costs in one editable configuration script.
- Use original or openly licensed graphics; default to Godot-generated shapes.

## Confirmed lore
- Alpha 15%, Beta 75%, Omega 10% of population.
- Only Betas can potentially evolve into Alpha or Omega. Initial uncategorised-to-Beta transition is undefined; **do not invent its mechanics**.

## Controls (Stage 1)
WASD / arrows move, **E** interact (gather, plant, harvest, deposit, mark post), **Q** toggle scent (after unlock), **R** restart.
All balance numbers live in `scripts/config.gd` (marked PROVISIONAL).

## Play / deploy
Every push to `main` runs a headless gameplay test (`tests/smoke_test.gd`), exports the Web build and publishes it to GitHub Pages.

## Getting started
Open the folder containing `project.godot` using Godot 4.x and run the main scene. The current starter is intentionally minimal; use `docs/CLAUDE_BUILD_PROMPT.md` to implement Stage 1.

## Source of truth
This GitHub repository is the source of truth for code. The linked Omegaverse Game Design Register Google Sheet is the design reference (especially `INITIAL GAME`, `Basics`, and `Background`). If design details are uncertain, document defaults rather than silently presenting them as established rules.

## Trader (provisional addition)
A shop and trader (top-right of the territory) let you swap spare materials: 5 wood for 1 leaf, 4 grass for 1 leaf (rates in `scripts/config.gd`, `TRADE_OFFERS`). Walk up, press E, then click or press 1 / 2; E or Esc leaves. This is not in the original design docs: it is a provisional Stage 1 addition (direct swaps, unlimited stock, no coins) pending confirmation. A felled tree also drops 1 leaf, even if your wood pack is full.

## Scouts (provisional, version 1)
Visitors ("scouts", female and male) occasionally walk into the territory, approach Ronin and talk. One scout at a time. No combat, no network, no AI service: plain tables and numbers.

- **Attitude** (Hostile / Neutral / Friendly) is worked out from the scout's **mood** (-100..100), **relationship** with Ronin (-100..100) and their usual **personality**. Personality and current attitude are separate, so a friendly scout can turn hostile for a while without changing who they are. All six attitude changes are possible: trades, choices, being ignored and small random mood swings all move the numbers.
- **Choices**: Engage, Trade (accept / negotiate / decline), Dismiss politely, Ignore (keys 1-4, Esc = ignore). A polite dismissal never makes a scout hostile by itself.
- **Trades** use the normal inventory through one atomic function (`try_swap` in `scripts/main.gd`): never negative, never run twice, never over the pack limit.
- **Safety**: every conversation ends (answer, dismiss, ignore, 25 s of silence, or after 5 exchanges), then the scout walks off and Ronin can move again. Gathering and farming carry on while a scout is still walking over.
- **Memory**: scouts met this session remember how the last visit ended (not saved between sessions).
- **Art**: the scout's outfit is their identity and never changes; a small bubble above their head shows the current attitude (red `!` hostile, lavender `?` neutral, green heart friendly).
- **Code**: `scripts/scout.gd` (data and rules), `scripts/scout_dialogue.gd` (all lines), `scripts/scout_visitor.gd` (visit flow), panel in `scripts/hud.gd`. All numbers (visit timing, mood effects, trade pool, swing chance) are provisional values in `scripts/config.gd` (`SCOUT_*`). Test: `tests/scout_test.gd`.
