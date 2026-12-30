# The Operator Matrix — Game Design Specification

## 1. High-Level Concept

A turn-based grid puzzle game where players place mathematical operator tiles (`[+]`, `[-]`, `[*]`, `[/]`) on a grid to control the flow of information particles from source zones to collection zones. The core tension: manage entropy (chaos vs. order) to achieve equilibrium. Every action produces visible cascading results — chain reactions, combos, and resolution pulses that create a dopamine-driven "one more turn" loop.

**Platform:** Godot 4.6 (GL Compatibility renderer) — **web export target (HTML5)**
**Perspective:** 2D top-down grid
**Genre:** Turn-based puzzle / strategy
**Target:** 25 levels across 5 worlds
**Input:** Mouse + touch + keyboard (all required)
**Accessibility:** godot-aria (web screen reader), keyboard navigation, high contrast, color-blind support, reduced motion

---

## 2. The Grid

- Cell-based grid: 6x6 (early levels) scaling to 10x10+ (later levels)
- **Source zones:** Colored entry points on grid edges that emit particles each turn
- **Collection zones:** Target areas that absorb processed particles for scoring
- **Obstacle cells:** Walls, redirects, and blocks that add spatial constraints per level
- **Empty cells:** Where operators can be placed
- Grid lines rendered in dim blue (#1a1a3a) on dark background (#0a0a1a)

---

## 3. Operators

### 3.1 Operator Definitions

| Operator | Symbol | Color | Behavior | Entropy Effect |
|----------|--------|-------|----------|---------------|
| **Adder** | `[+]` | Amber #f59e0b | Merges adjacent same-type particles. Output density = sum of inputs (capped at 9). If density hits 9, excess is discarded as sparkles (no points). | Lowers entropy (stabilizes) |
| **Subtractor** | `[-]` | Cyan #06b6d4 | Removes particles with density ≤ 2 (they shatter). Collapses density ≥ 5 clusters into one Refined particle (density = ceil(input/2), state = Refined). | Lowers entropy dramatically (resolves) |
| **Multiplier** | `[*]` | Pink #ec4899 | Duplicates: 1 particle in → N particles out where N = ceil(density / 3). Each output has density = ceil(input / N). Total output density ≤ input (conservation). | Raises entropy (creates chaos) |
| **Divider** | `[/]` | Emerald #10b981 | Splits: 1 particle in → N particles out where N = ceil(density / 2). Each output has density 1-2. Output types may differ from input (type-splitting). | Raises entropy initially, enables resolution |

### 3.2 Operator Combo System

Operators chain react. When a particle exits one operator, it can immediately enter the next in the same cascade phase:

- **The Perfect Loop** (`[+]` → `[-]`): Adder builds mass, Subtractor carves the essence. Creates a "resolution pulse" animation. Most satisfying baseline combo.
- **Quantum Collapse** (`[*]` → `[-]`): Multiplier generates many possibilities, Subtractor eliminates all but the optimal one. Visual shockwave + huge score bonus.
- **Fragment-Gather-Resolve** (`[/]` → `[+]` → `[-]`): Divider breaks down, Adder reassembles, Subtractor refines. 3-step chain.
- **Full Spectrum** (`[/]` → `[+]` → `[*]` → `[-]`): All four operators in sequence. Triggers "Equilibrium Wave" — clears the board, maxes score.

Combo multiplier: 2x (2-chain), 3x (3-chain), 5x (Full Spectrum).

### 3.3 Operator Placement

- Limited supply per turn (shown in UI tray)
- Can be placed on any empty cell during Plan phase
- Can be repositioned (pick up, place again) before Pulse
- Once Pulse starts, positions are locked for that turn
- Some levels restrict which operators are available

---

## 4. Particle System

### 4.1 Particle Properties

- **Type:** Color category (Red, Blue, Green, Yellow) — each represents a concept domain
- **Density:** 1-9 — controls size, glow intensity, and how operators interact with it
- **State:** Animation behavior that communicates current processing status

### 4.2 Particle States

| State | Visual | Meaning |
|-------|--------|---------|
| **Drifting** | Slow movement, gentle pulse | Moving through grid, looking for an operator |
| **Excited** | Rapid pulsation, trailing particles | Just passed through `[*]`, duplicated |
| **Dense** | Larger, brighter glow, heavier movement | Merged by `[+]`, high density |
| **Refined** | Clean crystalline shape, cool glow | Processed by `[-]`, ready for collection |
| **Fragmented** | Multiple small pieces, scattered | Split by `[/]`, different types |

### 4.3 Particle Flow

- Particles enter from source zones at the start of each Pulse
- They move in a direction defined by the source zone's `direction` field (right, down, diagonal, radial from center, etc.)
- When they encounter an operator, they are processed according to operator rules
- After processing, they continue moving in the operator's output direction
- Particles that reach collection zones are scored; particles that exit the grid are lost

---

## 5. Turn Structure

### 5.1 Phases

1. **Plan** (unlimited time): See the next wave preview, place/rearrange operators on the grid
   - *Amendment (2026-12-01, 15.36):* every level has a wave countdown (60 s on World 1 down to 45 s on World 4; 90-60 s on World 5, at the Standard setting); the plan is no longer unlimited unless the player sets the Auto-pulse timer to Off (15.14).
2. **Pulse** (player-triggered): Particles enter the grid from source zones
3. **Cascade** (auto-resolves ~0.5s per step): Particles flow through operators, chain-reacting in real time with escalating visual/audio feedback
4. **Score** (2-3s): Summary of what happened — combo multiplier, stars, entropy check

### 5.2 Cascade Resolution Order

Within each cascade step:
1. Particles move one cell in their direction
2. If a particle lands on an operator cell, it is processed immediately
3. Output particles from that operator are placed and may trigger the next operator in the same step
4. This continues until all particles have either been collected, exited the grid, or stalled
5. Each cascade step takes ~0.5s with visual feedback

**Combo detection:** A combo is detected when a particle passes through 2+ operators in a single cascade chain (i.e., its output from one operator enters another within the same turn's cascade). The combo type is determined by the sequence of operators visited (e.g., `[+]` then `[-]` = Perfect Loop).

### 5.3 Wave Preview

Before each turn, the UI shows:
- How many particles are incoming
- Their types (colors)
- Which source zones they'll enter from
- This allows strategic placement before committing

The HUD shows this once, per source: one chip per emitting source with the particle shape in its type colour, the count, the density when above 1, the source number and the travel direction (`src/ui/wave_preview.gd`). Its heading is the wave readout right above it (15.14): "NEXT WAVE 4 of 5" while planning, "THIS WAVE 4 of 5" while that wave's pulse is replayed (the chips then show what was emitted), "WAVES 5 of 5" with "No more waves." once the level is over. The source cells on the grid also show their next count. There is no second, per-type list and no separate turn counter: a turn is a wave.

---

## 6. Entropy System

### 6.1 Waveform Display

A dual-bar gauge replacing the abstract entropy meter:

```
 ██████████████████░░░░░░░░░  CHAOS (red)
 ───────────────────────────
 ░░░░░░░░░░██████████████████ ORDER (blue)
```

- **Equilibrium zone** (green band in the middle) — where you want to be at end of turn
- The gauge shifts in real-time during cascade — chaos rises as particles multiply/fragment, falls as they're collected/collapsed

### 6.2 Entropy Rules

- Each particle on the grid contributes to chaos (more particles = more chaos)
- Adder/Subtractor actions reduce chaos (they consolidate or eliminate)
- Multiplier/Divider actions increase chaos (they create more particles)
- Collection zone absorptions reduce chaos (particles leave the grid)
- Source zone emissions increase chaos (particles enter the grid)

### 6.3 Win/Loss Conditions

- **Level Complete:** All required particles reach collection zones + entropy ends in equilibrium zone
- **Overload (fail):** Chaos side maxes out — too many particles, not enough Subtractors. Visual: screen shake, "SYSTEM BREACH" flash
- **Stagnation (fail):** Order side maxes out — no energy flowing, grid is frozen. Visual: everything grays out, "STASIS" flash
- **Amendment (2026-12-17, owner): exactly the number.** "All required particles reach collection zones" now reads: every Observer gets exactly its number, summed over the level; too few and too many both miss (Incomplete), and a wave after which an Observer has too many ends the try in that wave. See 15.41.

### 6.4 Scoring

- **Base score:** Points for each particle that reaches a collection zone (scaled by density and refinement state)
- **Combo multiplier:** 2x (2-chain), 3x (3-chain), 5x (Full Spectrum)
- **Near-miss bonus:** Ending a turn with entropy just barely in equilibrium zone = bonus points
- **Perfect turn:** All particles resolved + entropy in equilibrium = "EQUILIBRIUM" flash + big score
- **Efficiency bonus:** Fewer operators placed = higher bonus
- **Stars per level:** 1-3 stars based on score thresholds (drives replayability)
- **Amendment (2026-12-17, owner): the exact rule and stars by pieces.** A particle that reaches an Observer still scores past the Observer's number (15.5), but a try that is not won is never celebrated: no "PERFECT WAVE" and no perfect chord (`GameTypes.celebrates()`). On levels 1-10 (`"stars_by": "pieces"`) the stars count the fewest pieces, not the score, and the score is hidden there. See 15.41.

---

## 7. Level Progression — 5 Worlds, ~25 Levels

### World 1: Accumulation (Levels 1-5) — Adder `[+]` only

Introduces particle flow, density, and collection zones.

| Level | Grid | New Mechanic | Challenge |
|-------|------|-------------|-----------|
| 1 | 6x6 | Basic flow + placement | 1 source, 1 collection, place 2 Adders |
| 2 | 6x6 | Multiple sources | 2 colored sources, route to matching zones |
| 3 | 7x7 | Type matching | Adders must merge same-colored particles only |
| 4 | 7x7 | Obstacles (walls) | Navigate around walls to reach zones |
| 5 | 8x8 | Boss: Dense wave | Large wave of mixed particles, tight collection window |

- **Amendment (2026-11-30): World 1 rebuilt.** From the first run, clean board design (`docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md`, Part E). The table above is replaced by this one; Kin only, one idea per level, tiny boards, `"entropy": null`. See 15.38.

  | Level | Grid | New idea (cue) | Solution shape | Kins (stock / par) | Waves |
  |-------|------|----------------|----------------|--------------------|-------|
  | 1 First Pulse | 3x3 | "New: a Kin turns a stream." | L, 1 Kin (guide glow, silent arming) | 1 / 1 | 1 |
  | 2 Turn | 4x4, Barrier at [3,0] | "New: a Kin can face any way." | Z, 2 Kins | 3 / 2 | 2 |
  | 3 Together | 4x4 | "New: two streams can share one Kin." | crossing merge, 1 Kin | 2 / 1 | 2 |
  | 4 Its Own Type | 4x4 | "New: an Observer takes one type." | one cell, turned between waves | 2 / 1 | 2 |
  | 5 At Most Nine | 4x4 | "New: at most 9; the rest is lost." | split: move one Kin, add a second (Rewind taught here) | 3 / 2 | 3 |

- **Amendment (2026-12-17, owner): the first world.** 64 levels: the levels of the table above are now 1, 14, 19, 24 and 29, and level 14 is "On the Clock", the countdown step, on the board and stored solution of "Turn". Before them stand the first stretch (2-10) and the waves step (11-13), in this table; Kin only, `"entropy": null`, no countdown before 14, and stars by fewest pieces on 1-10 (the "best" column). See 15.41.

  | Level | Grid | New idea (cue) | Kins (stock / best) | Waves |
  |-------|------|----------------|---------------------|-------|
  | 1 First Pulse | 3x3 | "New: a Kin turns a stream." | 1 / 1 | 1 |
  | 2 Downstream | 4x3 | "New: tap a Kin to turn it." | 1 / 1 | 1 |
  | 3 Full Circle | 4x4 | "New: after up, a tap takes it away." | 1 / 1 | 1 |
  | 4 Detour | 4x4, a Barrier | "New: a Barrier stops a stream." | 3 / 2 | 1 |
  | 5 Just Enough | 4x4 | "New: exactly the number, no more." | 2 / 1 | 1 |
  | 6 Add Up | 5x3 | "New: two streams can add up." | 3 / 2 | 1 |
  | 7 Shortcut | 4x4, two Barriers | "New: the stock is tight." | 2 / 2 | 1 |
  | 8 Two Homes | 4x4, two Observers | "New: two Observers, two numbers." | 3 / 2 | 1 |
  | 9 Open Field | 6x6, a Barrier, two Observers | "New: a bigger board." | 4 / 3 | 1 |
  | 10 Less Is More | 5x5 | "New: the best uses fewer." | 4 / 2 | 1 |
  | 11 Next Column | 3x3 | "New: each wave comes from elsewhere." | 2 / 1 | 2 |
  | 12 Three Streams | 4x4 | none (practice) | 2 / 1 | 3 |
  | 13 Top Shelf | 5x3 | none (practice) | 2 / 1 | 3 |
  | 14 On the Clock | 4x4, a Barrier | "New: each wave has a clock." | 3 / 2 | 2 |

### World 2: Resolution (Levels 6-10) — `[+]` + `[-]`

Introduces the Perfect Loop combo and entropy management.

| Level | Grid | New Mechanic | Challenge |
|-------|------|-------------|-----------|
| 6 | 7x7 | Subtractor basics | Clear junk particles so Adder can focus |
| 7 | 7x7 | Entropy gauge | Balance chaos/order for first time |
| 8 | 8x8 | Wave Collapse combo | Dense clusters collapse into refined units |
| 9 | 8x8 | Near-miss scoring | End turn barely in equilibrium for bonus |
| 10 | 8x8 | Boss: Balance act | Must build mass AND collapse it before overload |

- **Amendment (2026-11-30): World 2 rebuilt.** From the first run, clean board design (Part E). The table above is replaced by this one; the gauge starts on level 7 (`"entropy": null` on 6). The four rules levels 11-25 rely on stay here: the Perfect Loop and the Tide's halving of density 5 or more (8), the Equilibrium edge bonus (9), a type with no Observer (10). See 15.38.

  | Level | Grid | New idea (cue) | Solution shape | Operators (stock / par) | Waves |
  |-------|------|----------------|----------------|-------------------------|-------|
  | 6 Clean Cut | 4x3 | "New: a Tide shatters small particles." | chain added later: the Tide in wave 2, before the Kin | 1 Kin + 1 Tide (2 / 2) | 2 |
  | 7 Pressure | 5x5, Barrier at [2,1] | "New: too much chaos ends the try." (gauge, Overlord end) | loop: Kin, Tide, Kin | 3 Kins + 1 Tide (4 / 3) | 4 |
  | 8 Wave Collapse | 5x5 | "New: Kin, then Tide: a Perfect Loop." (`required_combos: ["perfect_loop"]`) | Sharpen, moved: the Kin-Tide pair follows the busier stream | 2 Kins + 1 Tide (3 / 2) | 3 |
  | 9 Close Call | 5x5 | "New: too much order ends the try too." (Basis end, the edge bonus) | subtract: the Tide removed in wave 2 | 1 Tide (1 / 1) | 3 |
  | 10 Balance Act | 6x6 | no cue (practice: both gauge ends, the cap, a type with no Observer) | rebuild all in wave 3 | 2 Kins + 1 Tide (3 / 3) | 3 |

### World 3: Multiplication (Levels 11-15) — `[+]` `[-]` + `[*]`

Introduces chaos, superposition particles, and combo chains.

| Level | Grid | New Mechanic | Challenge |
|-------|------|-------------|-----------|
| 11 | 8x8 | Multiplier basics | Creates copies — new puzzle: too many particles |
| 12 | 8x8 | Excited state particles | Duplicated particles move faster, harder to collect |
| 13 | 9x9 | Quantum Collapse combo | `[*]` → `[-]` for big scores |
| 14 | 9x9 | Limited Subtractors | Must strategically place scarce Subtractors |
| 15 | 9x9 | Boss: Controlled explosion | Wave of particles, multiply then collapse strategically |

### World 4: Division (Levels 16-20) — `[+]` `[-]` `[*]` + `[/]`

Introduces fragmentation, type-splitting, and controlled chaos zones.

| Level | Grid | New Mechanic | Challenge |
|-------|------|-------------|-----------|
| 16 | 9x9 | Divider basics | Break dense clusters into manageable pieces |
| 17 | 9x9 | Type conversion | Divider changes particle type — route to new zones |
| 18 | 10x10 | 3-chain combo | `[/]` → `[+]` → `[-]` fragment-gather-resolve |
| 19 | 10x10 | Dual entropy management | Must manage both chaos spikes AND stagnation risks |
| 20 | 10x10 | Boss: Full operator test | All 4 operators needed, entropy management critical |

### World 5: Equilibrium (Levels 21-25) — Full spectrum

All operators available, hardest puzzles.

| Level | Grid | New Mechanic | Challenge |
|-------|------|-------------|-----------|
| 21 | 10x10 | Tight entropy windows | Very narrow equilibrium zone |
| 22 | 10x10 | Large particle waves | Must plan multi-turn strategies |
| 23 | 10x12 | Combo requirements | Must achieve specific combos to pass |
| 24 | 10x12 | Boss rush | 3 consecutive waves with escalating difficulty |
| 25 | 12x12 | Final: The Operator Matrix | Use all 4 operators in Full Spectrum sequence for perfect equilibrium. Grid crystallizes. |

---

## 8. Visual Direction

### 8.1 Color Palette

| Element | Color | Hex |
|---------|-------|-----|
| Background | Deep dark | #0a0a1a |
| Grid lines | Dim blue | #1a1a3a |
| Adder `[+]` | Warm amber | #f59e0b. Since 15.31: orange #ff901f. |
| Subtractor `[-]` | Cool cyan | #06b6d4. Since 15.31: green-teal #13c788. |
| Multiplier `[*]` | Hot pink | #ec4899. Since 15.31: blue #5a76fe. |
| Divider `[/]` | Emerald | #10b981. Since 15.31: pink #f64ca0. |
| Particles (Red type) | Coral | #ef4444 |
| Particles (Blue type) | Sky | #3b82f6 |
| Particles (Green type) | Lime | #22c55e |
| Particles (Yellow type) | Gold | #eab308 |
| Equilibrium glow | Mint | #34d399. The build uses the `status.good` token (lime) instead, because mint is too close to the Divider colour. |
| Overload warning | Red flash | #dc2626 |
| Stasis warning | Gray flash | #6b7280 |

### 8.2 Operator Animations

| Action | Animation |
|--------|-----------|
| **Merge** (Adder) | Particles spiral inward, compress, flash at merge point |
| **Collapse** (Subtractor) | Shockwave ring outward, junk particles shatter into sparkles |
| **Duplicate** (Multiplier) | Particle splits with "ping" effect, copies materialize with shimmer |
| **Fragment** (Divider) | Dense particle crystallizes, then fractures into colored shards |
| **Equilibrium Wave** (perfect turn) | Grid floods with light, all particles crystallize simultaneously |

*Amended by 15.33 (2026-11-27):* the Fragment row is replaced by the prism fan (the particle splits like light through a prism; no crystal first), and each of the four actions is shown on the particle itself. The Equilibrium Wave row stays.

### 8.3 UI Layout

Replaced. The old sketch (title bar on top, operator tray at the bottom) no longer described the game. The visual style and tokens are in 15.15 and the layout rules in 15.16; the screen-by-screen layouts are in `docs/superpowers/specs/2026-11-17-visual-style-design.md`, section 4.

---

## 9. Audio Design

| Event | Sound Direction |
|-------|---------------|
| Place operator | Soft click/thud |
| Particle merge | Warm rising tone |
| Particle collapse | Sharp resolve tone + low rumble decay |
| Particle duplicate | Quick ascending pings (one per copy) |
| Particle fragment | Crystalline shatter |
| Combo trigger | Escalating chord (2-note, 3-note, 5-note for Full Spectrum) |
| Near-miss bonus | Tension + release musical sting |
| Perfect turn | "EQUILIBRIUM" vocal sample + harmonic resolution chord |
| Overload warning | Low distorted hum, rising pitch |
| Stasis warning | Cold wind + single fading tone |
| Level complete | Satisfying musical phrase matching the world's theme |

---

## 10. Debug Tools

### 10.1 Debug Overlay (Toggle with F1)

Accessible at all times during development and testing. Never shipped to production.

| Tool | Description |
|------|-------------|
| **Grid inspector** | Hover any cell to see: particle count, particle types/densities, operator info |
| **Entropy readout** | Numeric display of current chaos/order values (not just the bar) |
| **Particle tracker** | Click a particle to trace its full path through operators this turn |
| **Force spawn** | Spawn any particle type/density at any cell |
| **Force operator** | Place any operator at any cell (ignores supply limits) |
| **Skip turn** | Immediately resolve current turn without watching cascade |
| **God mode** | Disable win/loss conditions for free experimentation |
| **Speed control** | 0.25x, 0.5x, 1x, 2x, 4x cascade playback speed |
| **Level select** | Jump to any level/world instantly |
| **Entropy override** | Manually set chaos/order values to test edge cases |
| **Combo log** | Text log of all combo chains triggered this turn |
| **FPS counter** | Performance monitoring |

### 10.2 Debug Console (Toggle with F2)

Text-based command console for advanced debugging:

```
] spawn red 5 at 3,4      -- spawn red particle density 5 at grid pos
] place multiplier at 2,2  -- force-place operator
] set chaos 80             -- set chaos to 80%
] skip 3                    -- skip 3 turns ahead
] god                       -- toggle god mode
] level 15                  -- jump to level 15
] speed 0.25                -- set cascade speed to 0.25x
] trace on                  -- enable particle path tracing
] entropy                   -- print current entropy values
] combos                    -- list all combos triggered this level
] ranges on                 -- draw operator range circles on the board (ranges off; "ranges" lists them)
] track 3,4                 -- track a particle on that cell (again: the next one)
] track 12                  -- track particle #12 of the last turn
] track off                 -- stop tracking (the panel's Clear button does the same)
```

The particle tracker and the range circles are drawn by the overlay's `Marks` layer in the style's chrome accent tokens (path `accent`, end mark `star.fill`), so they follow high contrast and the colour-blind modes and never read as an operator. With "Click to track" ticked in the panel, a click on a board cell runs `track at x,y`: during a replay it picks the particle on that cell now, otherwise one that passed it in the last turn; a track is dropped when the next turn is resolved.

### 10.3 Visual Debug Aids

- **Particle path lines**: Toggle to show predicted particle paths as dotted lines on the grid
- **Operator range circles**: Show which cells each operator will affect
- **Heatmap mode**: Overlay showing particle density per cell (hot = many particles)
- **Cascade step counter**: Number overlay showing which cascade step is executing
- **Wireframe mode**: Remove all styling, show only grid + type labels for clarity

---

## 11. Technical Architecture

### 11.1 Godot Scene Structure

```
Main (Control)
├── GameBoard (Control)
│   ├── GridContainer
│   │   ├── GridCell (x*N) — each cell is a scene
│   ├── ParticleLayer (Node2D) — particles render here
│   └── OperatorLayer (Control) — operators render here
├── HUD (Control)
│   ├── LevelLabel (Label)
│   ├── ScoreDisplay (HFlowContainer) — score, stars with their score marks
│   ├── ComboGoals (Custom Control) — required combos (15.14)
│   ├── EntropyGauge (Custom Control)
│   ├── WaveIndicator (Custom Control) — the one wave / turn readout (15.14)
│   ├── WavePreview (HBoxContainer) — the wave per source (5.3)
│   ├── ZoneProgress (VBoxContainer) — one row per collector
│   └── OperatorTray (HBoxContainer)
├── CascadeManager (Node) — orchestrates cascade resolution
├── ScoreManager (Node) — tracks scoring, combos, stars
├── LevelManager (Node) — loads levels, manages progression
└── DebugOverlay (CanvasLayer) — toggle with F1
    ├── DebugPanel (Panel)
    └── DebugConsole (Panel)
```

### 11.2 Core Scripts

| Script | Responsibility |
|--------|---------------|
| `grid_manager.gd` | Grid state, cell queries, obstacle placement |
| `particle.gd` | Individual particle: type, density, state, position, movement |
| `particle_spawner.gd` | Creates particles from source zones per wave config |
| `operator_base.gd` | Base class for all operators |
| `adder.gd` | Adder-specific merge logic |
| `subtractor.gd` | Subtractor-specific collapse logic |
| `multiplier.gd` | Multiplier-specific duplication logic |
| `divider.gd` | Divider-specific fragmentation logic |
| `cascade_resolver.gd` | Orchestrates cascade steps, chain reactions, combo detection |
| `entropy_manager.gd` | Tracks chaos/order, triggers win/loss states |
| `score_manager.gd` | Base score, combos, near-miss, efficiency bonuses, stars |
| `level_data.gd` | Level configuration: grid size, sources, zones, obstacles, waves, operator limits |
| `level_manager.gd` | Level loading, progression, world/level unlock state |
| `wave_preview.gd` | Shows incoming particle wave info |
| `debug_overlay.gd` | Debug panel UI and toggle logic |
| `debug_console.gd` | Text console for debug commands |
| `audio_manager.gd` | Sound effect triggers and music |
| `save_manager.gd` | Level progress, high scores, settings |

### 11.3 Data Flow

```
LevelData → LevelManager → GridManager (setup grid)
                         → ParticleSpawner (configure sources)
                         → EntropyManager (set thresholds)

Player → OperatorTray → GridManager (place operator)
      → CascadeResolver (trigger Pulse)

CascadeResolver → Particle movement → Operator processing → Chain reactions
               → EntropyManager (update gauge) → ScoreManager (calculate score)

EntropyManager → Win/Loss check → LevelManager (advance or retry)
```

### 11.4 Level Data Format

Levels are stored as JSON resources:

```json
{
  "id": "level_07",
  "name": "The Perfect Loop",
  "world": 2,
  "grid_size": [7, 7],
  "operators_available": {
    "adder": 3,
    "subtractor": 2,
    "multiplier": 0,
    "divider": 0
  },
  "sources": [
    {"position": [0, 2], "type": "red", "direction": "right", "wave": [1, 1, 2, 1, 3, 1, 2, 1]},
    {"position": [3, 0], "type": "blue", "direction": "down", "wave": [1, 2, 1, 1, 2, 3, 1, 1]}
  ],
  "collection_zones": [
    {"position": [6, 4], "accepts": ["red"], "required": 5},
    {"position": [4, 6], "accepts": ["blue"], "required": 4}
  ],
  "obstacles": [
    {"position": [3, 3], "type": "wall"},
    {"position": [2, 5], "type": "wall"}
  ],
  "entropy": {
    "equilibrium_min": 30,
    "equilibrium_max": 70,
    "overload_threshold": 95,
    "stagnation_threshold": 5
  },
  "turns": 8,
  "_comment_turns": "Number of turns equals the longest wave array length. Sources with fewer wave entries than turns emit nothing on those turns.",
  "stars": {
    "1_star": 500,
    "2_star": 1200,
    "3_star": 2000
  }
}
```

---

## 12. File Structure

```
puzzle/
├── project.godot
├── src/
│   ├── main/
│   │   ├── main.tscn              # Main game scene
│   │   ├── main.gd                # Entry point, scene management
│   │   └── game_board.tscn        # Game board scene
│   ├── autoload/
│   │   ├── audio_init.gd          # Defers audio until first user tap
│   │   └── settings_manager.gd    # Accessibility settings (high contrast, font scale, etc.)
│   ├── grid/
│   │   ├── grid_cell.tscn
│   │   ├── grid_cell.gd
│   │   └── grid_manager.gd
│   ├── particles/
│   │   ├── particle.tscn
│   │   ├── particle.gd
│   │   └── particle_spawner.gd
│   ├── operators/
│   │   ├── operator_base.gd
│   │   ├── adder.gd
│   │   ├── subtractor.gd
│   │   ├── multiplier.gd
│   │   └── divider.gd
│   ├── systems/
│   │   ├── cascade_resolver.gd
│   │   ├── entropy_manager.gd
│   │   ├── score_manager.gd
│   │   └── audio_manager.gd
│   ├── levels/
│   │   ├── level_data.gd
│   │   ├── level_manager.gd
│   │   ├── save_manager.gd
│   │   └── data/                  # JSON level files
│   │       ├── world_1/
│   │       ├── world_2/
│   │       ├── world_3/
│   │       ├── world_4/
│   │       └── world_5/
│   ├── ui/
│   │   ├── hud.tscn
│   │   ├── hud.gd
│   │   ├── entropy_gauge.gd
│   │   ├── wave_preview.gd
│   │   ├── operator_tray.gd
│   │   ├── score_display.gd
│   │   ├── accessibility_settings.tscn
│   │   └── accessibility_settings.gd
│   ├── debug/
│   │   ├── debug_overlay.tscn
│   │   ├── debug_overlay.gd
│   │   └── debug_console.gd
│   └── menus/
│       ├── title_screen.tscn
│       ├── level_select.tscn
│       └── level_complete.tscn
├── assets/
│   ├── sprites/                    # Operator icons, particle sprites
│   ├── audio/                      # SFX and music
│   └── fonts/
└── addons/
    └── godot_mcp/                 # MCP integration (existing)
    └── godot-aria/                # Web screen reader accessibility plugin
```

---

## 13. Web Deployment

### 13.1 Browser Target

- **Renderer:** GL Compatibility (only option for web export)
- **Threading:** Single-threaded (avoids COOP/COEP header requirements)
- **Viewport:** 1280×720, `canvas_items` stretch, `expand` aspect, `fractional` scale
- **PWA:** Enabled, any orientation, install-to-homescreen; nothing is stored for offline play (15.42, build 0.43.3)
- **Audio:** Sample mode (low latency, no effects). Initialize on first user tap to satisfy autoplay policy. On iPhones the game plays even when the phone is on silent; see 15.24.
- **Safari:** Show browser recommendation on load. Single-finger-only input. Known WebGL 2.0 issues. (Amended 2026-12-24, phone audit: the recommendation is one short sentence, "The game works in Safari. It runs more smoothly in Chrome, Firefox or Edge."; on an iPhone or iPad, where every browser is Safari's engine, "The game works here. It runs more smoothly on a computer.". It never covers the menu: where the title has no room for it, it stays away; 15.42.)

### 13.2 Touch Input

| Gesture | Trigger | Action |
|---------|---------|--------|
| Tap | press+release <300ms, <10px move | Select cell |
| Double-tap | two taps <400ms | Activate (place operator) |
| Long-press | hold 500ms no move | Info overlay (replaces right-click) |
| Drag | press+move >20px | Pick up and move operator |
| Drag release | lift on valid cell | Place operator; invalid → snap back |

**Web touch bug workarounds:**
- Only handle `event.index == 0` (avoids iOS Safari #95941)
- Manually compute drag `relative` from position deltas (avoids #94346)
- Filter `InputEventMouseMotion` on `web_android`/`web_ios` (avoids #116465)

**Amendment (2026-12-12, owner): a tap on an Observer pulses.** "The pulse should be an option on the end point to push the pulse"; chosen: "Tap the Observer to pulse", and the Pulse button stays. While a wave is planned and the board can be edited, a tap on an Observer cell (press and release on that cell, no drag; also while an operator type is armed in the tray) fires the pulse exactly as the Pulse button does: the same entry point (`GameBoard.start_pulse()`), the same refusals, the same sound and the same `pulse` event in the action log (15.28; it records no "how", so nothing is added there or on the server). Confirm on a focused Observer cell does the same (13.3). During a replay a tap on it skips the replay and at the end banner it goes on to the result, as Pulse and any tap on the board do; once the level has ended it fires nothing. Nothing else changes: a hold on an Observer does what it did, and Emitters and Barriers are unchanged. Screen readers: the Observer cell's description ends with "Tap it or press Enter to pulse." (the key from the bindings, 15.9; kept while key hints are hidden, because a spoken text never changes with them, 15.23; "Tap it to pulse." only while Confirm has no key); after the tap the status line is the pulse's own. The look and the words that teach it are in 15.30 (the ready line and the Observers' ready halo, amendment of the same day). Tests: `test_board_smoke` (`_test_observer_tap`, and the follow pass).

**Amendment (2026-12-17, owner): the tap cycle; the Observer is the on-screen pulse.** On the board the table above is replaced: a tap on an empty cell (press and release, no drag) places the armed type facing right; each tap on a placed piece turns it clockwise (right, down, left, up), and the tap after up takes it away ("Cell cleared."). There is no select step. A drag still moves a piece and a hold (0.5 s) still removes it, an untaught shortcut. With the stock used up a tap on an empty cell is refused ("No Kin left. After up, a tap takes one away.", the clear taught; final review 2026-12-18: before, "Take one back first."). The line after a placement says "Tap it to turn.", and on a pieces level whose stock is then used up "Tap it to turn; after up, a tap takes it away.". A level with no countdown (1-13) has no Pulse button: a tap on an Observer is the on-screen way to pulse there, also when the board is not ready (a pulse that does not win is a miss); on a level that stars by pieces a tap on an Observer of an empty board says "Place a Kin first." and fires nothing. See 15.41.

- **Amendment (2026-12-22): the phone audit (15.42).** No button lies on a cell any more, the tray gives a piece until it is told twice to take it back, the tap cycle goes on after the clear, and a piece can be slid from its tile onto the board (15.42, A finger's cell).

### 13.3 Keyboard Navigation

- Arrow keys navigate grid cells (2D layout via `focus_neighbor_*`)
- Tab moves between UI sections (grid, operator tray, HUD)
- Enter/Space selects/activates focused element
- Escape cancels (deselects, closes overlays)
- F1 debug overlay, F2 debug console
- **Amendment (2026-12-17, owner): Enter cycles.** Enter (Confirm) on a grid cell is the tap cycle's tap (13.2 as amended): it places facing right, turns clockwise and clears after up; on an Observer it fires the pulse. R turns and wraps from up to right without clearing, X removes, and P pulses on every level, also where no Pulse button shows. See 15.41.

---

## 14. Accessibility

### 14.1 Screen Reader Support (godot-aria)

Godot's built-in AccessKit does **NOT** work on web exports. The game canvas is invisible to browser accessibility trees. The [godot-aria](https://github.com/btzr-io/godot-aria) plugin creates hidden DOM elements with ARIA roles that mirror Control nodes, making them accessible to browser screen readers.

- Requires custom HTML shell: `godot_aria_shell.html`
- Supported: NVDA+Chrome/Firefox (Windows), ORCA+Firefox (Linux), JAWS+Chrome (Windows)
- Not yet supported: VoiceOver+macOS (planned)
- All interactive Controls must have `accessibility_name` and `accessibility_description`

### 14.2 Accessibility Properties

Every interactive element sets:

| Element | accessibility_name example |
|---------|---------------------------|
| Grid cell (empty) | "Empty cell, row 3, column 4" |
| Grid cell (operator) | "Adder operator, row 3, column 4" |
| Grid cell (particle) | "Red circle particle, density 5, drifting" |
| Operator tray button | "Adder operator, 2 remaining. Press to select." |
| Entropy gauge | "Chaos 45 percent, Order 55 percent. Equilibrium zone 30 to 70." |
| Level button | "Level 7, The Perfect Loop, 2 stars" |

### 14.3 Color-Blind Support

Particles are **always** distinguished by shape+pattern first, color second:

*Amended by 15.33 (2026-11-27):* shape first, colour second. The Pattern column is the high contrast drawing; at the other look levels a particle is a glass bead with no fill pattern, and its silhouette carries the type.

| Type | Shape | Pattern | Default Color | Deuteranopia | Protanopia |
|------|-------|---------|---------------|-------------|------------|
| Red | Circle | Solid fill, thick border | #ef4444 | #e6a800 | #e6a800 |
| Blue | Square | Diagonal hatch | #3b82f6 | #3b82f6 | #3b82f6 |
| Green | Triangle | Dots/dashed | #22c55e | #3b82f6 | #3b82f6 |
| Yellow | Diamond | Horizontal stripes | #eab308 | #eab308 | #eab308 |

### 14.4 Settings

| Setting | Type | Default |
|---------|------|---------|
| High Contrast Mode | Toggle | Auto-detect (`prefers-contrast`) |
| Font Scale | Slider 0.8–2.0 | 1.0 |
| Reduced Motion | Toggle | Auto-detect (`prefers-reduced-motion`) |
| Color Blind Mode | Off/Deuteranopia/Protanopia/Tritanopia | Off |
| Screen Reader Announcements | Toggle | On |

### 14.5 Reduced Motion

When enabled (auto-detected or manual):
- Skip all cascade animations — resolve instantly with 0.1s total delay
- Show static state transitions with brief flash
- Replace particle animations with text labels showing state abbreviation
- Audio still plays (reduced motion is visual only)

### 14.6 High Contrast Mode

When enabled:
- Cell borders: 2px white (instead of 1px dim blue)
- Background: #1a1a1a (instead of #0a0a1a)
- Particle outlines: 2px black border
- Operator symbols: 24px bold white with black outline
- Entropy bars: thick outlines + numeric value labels
- Grid lines: 2px #3a3a6a

---

## 15. Implementation Rulings

Sections 1–14 leave several rules open or contradictory. This section settles them and **wins over any earlier section where they disagree**.

### 15.1 Grid and movement

- Coordinates are `[x, y]`: `x` is the column from the left, `y` is the row from the top, both from 0.
- Directions are `up`, `down`, `left`, `right` only. No diagonal or radial movement.
- Cell kinds: empty, wall, source, collector. Operators may be placed only on empty cells.
- Several particles may share a cell and pass through each other.
- No particle survives a turn. The grid holds no particles during the Plan phase.

### 15.2 Operators

- Every operator has a **facing direction**. Everything it outputs leaves in that direction. This is the only way to turn particles.
- The level's `operators_available` is the total stock per type. Placed operators stay on the board between turns and can be moved, rotated or removed during any Plan phase.
- An operator processes, as one group, all particles that arrive on its cell in the same cascade step. Outputs start moving on the next step.

| Operator | Rule | Output state |
|---|---|---|
| Adder | Per particle type in the group: k particles become one with density `min(9, sum)`. A lone particle passes through unchanged (only redirected). | Dense if k ≥ 2 (Refined only if every input was Refined) |
| Subtractor | Per particle: density ≤ 2 shatters (removed, no points); density 3–4 becomes Refined at the same density; density ≥ 5 becomes Refined at `ceil(d / 2)`. An already Refined particle passes unchanged. | Refined |
| Multiplier | Per particle: `N = max(2, ceil(d / 3))` outputs. Density `d` is shared out as evenly as possible, each at least 1 (so density 1 gives two particles of density 1; every other case conserves density). | Excited |
| Divider | Per particle: `N = ceil(d / 2)` outputs of density 2, the last one density 1 when `d` is odd. Outputs at odd index (1, 3, …) change to the next type in the cycle red → blue → green → yellow → red. | Fragmented |

- **Excited** particles move two cells per step. They stop early on the first operator, collector, wall or edge they meet.

### 15.3 Turn and cascade

1. Plan: the player arranges operators.
2. Pulse: each source emits `wave[turn]` particles of its type and its `density` (default 1) as a stack on the source cell, moving in the source direction.
3. Cascade, one step at a time: every particle moves; then operators process arrivals in row-major order.
   - Leaving the grid or hitting a wall: the particle is lost.
   - Entering a collector that accepts its type: collected. A collector that does not accept it: lost.
   - Source cells are passed through.
   - After 200 steps any particle still moving is lost.
4. Score: totals for the turn, then the entropy check.

The level lasts exactly `turns` turns.

### 15.4 Combos

A particle remembers the operators that acted on it (a lone pass through an Adder does not count). When an operator acts on a group, the longest matching suffix of any input's history plus this operator triggers a combo:

| Combo | Sequence | Turn multiplier | Bonus |
|---|---|---|---|
| Perfect Loop | `+ -` | ×2 | 50 |
| Quantum Collapse | `* -` | ×2 | 75 |
| Fragment-Gather-Resolve | `/ + -` | ×3 | 150 |
| Full Spectrum | `/ + * -` | ×5 | 400 |

The turn multiplier is the highest one triggered that turn.

### 15.5 Scoring

- Collected particle: `density × 10`, tripled if Refined.
- Turn score: `collected points × turn multiplier + combo bonuses`.
- Perfect turn (at least one particle collected, none lost, no density destroyed by the cap of 9, and entropy in the equilibrium zone or entropy disabled): +100. **Cap loss is shown (2026-11-25, from player feedback on level 5).** A Kin merge over 9 destroys the surplus without losing a particle, so nothing used to show it and the wave was still called perfect. Now: while planning, the path preview writes "max 9: -5" over that Kin (and its description says "This pulse would destroy 5 density here: a particle holds at most 9."); in the replay the same words rise from the Kin for 1.3 s in `status.warn` (never red; also under reduced motion), with no cue on its cell (the red edge is kept for a refused move, 15.31); the wave banner and the announcement name the destroyed density; the wave earns no perfect bonus and no flood. On the result screen a cap loss of a type that an Observer still short accepts is a win-blocking mistake and comes first; that Observer's card then says the merges destroyed the density instead of advising more merging. All 25 stored solutions keep their 3 stars under the rule.
- End of level: +50 per operator left in stock; +200 near-miss bonus if entropy ends within 5 points of an equilibrium edge.
- A collector's `required` counts **density units** delivered, so merging never hurts progress.
- Stars: completing the level always gives at least 1 star; `2_star` and `3_star` are score thresholds.
- **Amendment (2026-11-30): par is shown, stars stay score-based.** From the first run, clean board design (Part E, owner decided item 5). The scoring formula and the star thresholds' meaning are unchanged. From level 2 the header shows par (operators used against the stored solution's count; display only). A level that shows par should set `3_star` above the stored solution's score less 50, so that three stars and matching par come together; `verify_levels.gd` checks it (a warning on levels 2-10, a note on 11-25, whose stars this programme does not change). See 15.38.
- **Amendment (2026-12-01, owner): stars fit par on levels 2-25.** Levels 11-25 keep their boards and solutions; where their `3_star` sat at or under the stored solution's score less 50 (11-16 and 18-25), it is now that score rounded down to 10, so three stars ask for the stored line's score there too. `1_star` and `2_star` are unchanged. `verify_levels.gd` gives the par gap as a warning on every level that shows par (2-25) and a full run prints none; the "note on 11-25" above and in 15.38 is replaced by this. Build 0.36.1.
- **Amendment (2026-12-17, owner): surplus still scores; stars by pieces on the first stretch.** The formula is unchanged: a particle that reaches an Observer scores also past the Observer's number, although too many now misses the win (15.7 as amended). On a level with `"stars_by": "pieces"` (levels 1-10) the stars follow the pieces on the board at the pulse against the stored solution's count: 3 at the best or fewer, 2 at one over, 1 for any other win (`ScoreManager.stars_for_pieces()`). `"stars"` is optional there; the score is hidden but still computed, saved and sent; and the verifier skips its 3-star and par checks there and proves the best instead (15.12 as amended). Score levels (11 on) keep score stars and the par warning. See 15.41.

### 15.6 Entropy

One value, `chaos`, from 0 to 100; order is `100 − chaos`. It starts at `entropy.start` (default 50). Levels with `"entropy": null` (levels 1–6) have no gauge and no entropy conditions.

| Event | Chaos change |
|---|---|
| Particle emitted | +3 |
| Particle collected | −2 |
| Particle lost | +2 |
| Adder absorbs a particle | −2 each |
| Subtractor shatters / refines / collapses | −3 / −2 / −6 |
| Multiplier, per extra particle | +4 |
| Divider, per extra particle | +3 |

A level may override these in `entropy.weights`. Checked at the end of each turn: `chaos ≥ overload_threshold` fails with Overload; `chaos ≤ stagnation_threshold` fails with Stasis.

### 15.7 Winning

After the last turn the level is won if every collector met its need (its `required`, plus its waiting marks on a waiting Observer, 15.29), every combo in the optional `required_combos` list was triggered, and chaos is within `[equilibrium_min, equilibrium_max]` (when entropy is enabled). Otherwise it fails as Incomplete.
- **Amendment (2026-12-17, owner): exactly.** "Met its need" now means exactly: an Observer that got more than its need (its `required` plus its waiting marks) misses too (`GameTypes.zone_state()`: short, exact, over), and a wave after which any Observer is over ends the level as Incomplete in that wave, before the last one too. See 15.41.

### 15.8 Level file additions

Beyond section 11.4, a level file also has: `number` (1–25), `intro` (text shown at level start), `hint`, per-source `density`, optional `required_combos`, optional `entropy.start` and `entropy.weights`, and `solution` — a verified list of plan actions per turn, used by the automated level verifier.

### 15.9 Keyboard and key bindings

Extends 13.3 and 14.4. The rules live in `src/systems/key_bindings.gd` (pure, unit-tested); `SettingsManager` stores them and `GameEvents` copies them into the InputMap.

**Default keys.** Every key is a *physical* keycode (the position of the key on a US keyboard), so W A S D sit in the same place on every layout.

| Action | Fixed keys (always work) | Default keys (the player can change these) |
|--------|--------------------------|--------------------------------------------|
| Move up / down / left / right | Up / Down / Left / Right arrow | W / S / A / D |
| Confirm | Enter, Keypad Enter, Space | none |
| Back | Escape | none |
| Select Adder / Subtractor / Multiplier / Divider | none | 1 / 2 / 3 / 4 |
| Rotate piece | none | R |
| Remove piece | none | X, Delete, Backspace |
| Start pulse | none | P |
| Show hint | none | H |
| Restart level | none | F5 |

The movement keys are extra keys on the built-in `ui_up`, `ui_down`, `ui_left` and `ui_right` actions, so W A S D move wherever the arrows move: the grid cursor, the menus, the settings, the level select and the level complete screen.

**Lockout safety.** The player can never make the game unusable:

- The fixed keys cannot be removed and cannot be given to another action.
- Reserved, never bindable: every fixed key, Tab (focus order between the grid, the tray and the HUD), F1 and F2 (debug overlay and console; reserved in release builds too, so a binding never depends on the build), and the modifier and lock keys on their own (Shift, Ctrl, Alt, Meta, Caps Lock, Num Lock, Scroll Lock).
- Every action other than movement, Confirm and Back also has a button on screen, so an action without a key is still reachable by keyboard (Tab to the button, Enter) and by pointer.
- "Reset all controls" always works.

**Rebinding rules.**

- An action has up to 3 keys of its own, besides its fixed keys. *Change* replaces them with one key, *Add* adds one, *Clear* removes them, *Reset* restores the action's defaults.
- A key triggers at most one action. A key that another action uses is **refused** with a message that names that action ("P is already used by Start pulse. Rotate piece is unchanged."); nothing is swapped silently. The player frees the key first.
- Resetting one action is refused while another action uses one of its default keys; resetting all controls is not.
- Bindings are single keys; there are no key combinations.
- While the settings screen waits for a key, Escape cancels, a refused key keeps it waiting, and a click or tap elsewhere, losing focus, or Back cancels as well. Every step is shown on the status line and announced to screen readers ("Press a key for Rotate piece.", "Rotate piece is now Q.").
- While a text field has the keyboard focus (the debug console), only the fixed keys are in the InputMap, so a letter bound to an action is typed, not acted on.

**Storage.** `user://settings.cfg`, section `controls`: `action id = [physical keycodes]`, only for actions that differ from their defaults. Loading is defensive: an unknown action, a value that is not a list, an entry that is not a key, a reserved key, a key already taken or more than 3 keys is skipped with a warning and the rest loads; an unreadable file gives the defaults.

**Key names on screen.** No text names a key literally. Hints, button labels, tooltips, accessibility descriptions and announcements ask `KeyBindings` for the current name (`KeyBindings.label(&"rotate_operator")` gives "R", `KeyBindings.keys_text(&"remove_operator")` gives "X, Delete or Backspace") and are rewritten when the bindings change. Level `intro` and `hint` texts use the tokens `{key:ACTION}` and `{keys:ACTION}`; a token that names no action is a level warning. On desktop a name is the key printed at that position on the player's layout; in the browser, which cannot tell the layout, it is the US name.
- **Amendment (2026-12-17, owner): keys under the tap cycle.** The table is unchanged. Confirm on a cell is the tap cycle's tap (13.3 as amended): it places facing right, turns clockwise and clears after up. Rotate piece (R) wraps from up to right and never clears, so a keyboard player always has a turn that cannot take a piece away, and Rotate no longer turns an armed type before it is placed (every placement faces right). Start pulse (P) works on every level; where no Pulse button shows (levels 1-13) its on-screen control is the Observer, reached on the grid and fired with Confirm. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** Rotate and Remove have their keys and no button; the key line names them. The table is unchanged.

### 15.10 Animated tutorial

Replaces the plain intro paragraph at level start (extends 12 and 14). The format is documented in the header of `src/levels/level_data.gd`; parsing and validation are in `src/levels/tutorial_data.gd`, the demos run in `src/systems/tutorial_demo.gd`, and the overlay is `src/ui/tutorial_player.gd` (with `tutorial_stage.gd` for the picture and `tutorial_caption.gd` for the words).

**Data.** A level may have a `"tutorial"`: a list of at most 8 steps (more is a warning). Each step has a `caption` of a few words, aimed at 2–7 (more than 9 is a warning; the unit tests hold levels 1–20 to 2–7), and either a `demo`, a `point` at a part of the HUD (tray, wave, pulse, gauge, score, collectors, hint), or neither. `intro` stays the full sentence: it is what screen readers hear and what is shown when a level has no tutorial. Captions use `[KIND:words]` for emphasis, `{key:ACTION}` / `{keys:ACTION}` for key names as bound right now (15.9), and `|` to split the caption in two parts; the second part appears when the step's `cue` happens in the demo (auto, start, place, spawn, turn, operate, collect, lost, combo, end).

**Demos are real.** A demo is a miniature level (3×3 to 7×5, at most 3 turns) that `GameSession` resolves with the real rules; the picture replays that event log. A demo never states a result the simulation did not produce: the level verifier fails a level whose demo action cannot be applied or whose cue never happens, and the unit tests fail a caption that names an operator, colour, wall, gauge side, combo or bad outcome that its demo does not show.

**When it shows.** *Superseded by 15.30 (tutorials closed by default): what follows held before that ruling.* The board showed the tutorial instead of the intro panel when a level started. It was not shown on Restart or when the level resumed after Settings. The Hint panel has a "Show tutorial" button that opens it again from step 1. It cannot open during a replay.

**Controls.** The player sets the pace; nothing advances on its own (only the second caption part waits for its cue inside a step). Next: the Next button, Confirm on it, Move right, or a tap on the still picture; after the last step it closes. Back: the Back button or Move left. Replay: the Replay button or Move up / Move down. Skip: the Skip button or Back (Escape), which closes the tutorial and stays on the board. A tap on a moving picture shows its end at once. Keys are InputMap actions, so W A S D and rebound keys work, and every button and key cap names the key as bound right now, also when the bindings change while it is open. Closing puts the focus on the grid.

**Accessibility.** Emphasised words carry a picture and an underline as well as a colour. With reduced motion every step is a still picture of the demo's end with the whole caption, and Replay is off; switching it on while a step moves stops the step at once. The screen reader hears the level's intro sentence once per opening, then each step once ("Step 2 of 5: …" with the caption as a sentence and a description of the picture, from the step's `alt` or from what the demo's simulation did). Font scale up to 2.0, high contrast and the colour-blind palettes are followed; at the smallest layout (1280×720 logical) the panel and its buttons stay on screen and left of the HUD, and the caption shrinks to fit at most three lines.

- **Amendment (2026-12-22): the phone audit (15.42).** The card and its picture are laid out by `TutorialLayout` and `TutorialPicture`: the picture's cell keeps its size, the card stands aside of the control a step points at, one verdict per Observer, no word on anything else; two columns sideways; caption marks `[pulse:...]` and `[gauge:...]` (15.42, The lesson card).

### 15.11 What went wrong

Extends 12 and 14. Every result that is not a full score (a failure, or a win with fewer than 3 stars) explains the mistakes of *this* attempt, so the player knows what to change on Retry. The analysis is `src/systems/attempt_analysis.gd` (pure, unit-tested); the result screen is `src/menus/level_complete.gd`; the board markers are in `src/main/game_board.gd`, with a toggle in `src/ui/hud.gd` and the pictograms in `src/ui/mistake_pictogram.gd`.

**The attempt record.** `GameSession` keeps a plain digest of every committed turn (`turn_records`): the arrangement of operators, the score and its parts, particles lost grouped by reason and cell, density destroyed by the cap of 9, the operator history of every particle that was collected or lost, combos triggered, delivery per collector, and chaos before and after. It is a digest, not the event log, so memory stays bounded. Previews are not recorded. `get_attempt_record()` returns it with the outcome, so the analysis needs no scene tree.

**Mistakes.** The analysis compares the record with the level's rules and with the stored solution played headlessly as the best known play. The kinds: collector short, required combo missing, overload, stasis, chaos out of balance, hit a wall, left the grid, wrong collector, timed out, spilled over a collector's cap, combo left half done (one operator of a chain short), optional combo missed, perfect bonus missed, near miss, more operators than needed, operator never used. Each mistake carries its turn(s), the cells it happened on (when it has any), an estimated cost in points, what happened and what to try.

**Ranking.** Mistakes that cost the win come first, then by estimated cost, then by turn, kind and cell, so the same attempt always gives the same list. Repeats of one mistake on one cell are merged ("on turns 1-3"). At most 6 are listed; the rest are counted ("And 2 more smaller mistakes."). A line says how far the score is from the next star, and another names the turns that scored less than the best known play.

**No spoilers.** The stored solution is used only for numbers (scores per turn, stock left) and for which combos and operator types are reachable. Its placements, directions and cells never appear: every cell named comes from the attempt itself or from the level's collectors. A half-done combo may name the operator type that completes it, which the public combo table already tells.

**Result screen.** A "What went wrong" section replaces the generic failure reasons (they remain the fallback when nothing specific is found). Each mistake is a row with a pictogram (a distinct shape per kind, never colour alone), a heading ("Turn 2 - Hit a wall - About 60 points"), what happened and "Try: …". The "Try: …" advice is shown only after the player opens that row: each row is a card, closed by default, that a click, a tap or Confirm on the focused card opens and the same again closes (cards open independently; a chevron, "Show what to try" / "Hide what to try" and the Confirm keycap show the state, never colour alone; the advice fades in briefly, at once under reduced motion). The "Pattern you missed" block (15.17) follows the same rule for its kind of change, keeping its name and points visible. The section scrolls, fits at font scale 2.0 with every card open and follows high contrast. Every row takes the keyboard focus (Move up / Move down through the rows, then down to the buttons), is at least 44 px tall and is read when focused ("Mistake 1 of 3. …", then "Closed" with the keys that open it, or "Open" with the advice); opening a card announces its advice. The screen announcement lists the titles most costly first, reads no advice and says that each card opens for what to try. A 3-star win shows only "No mistakes."

**Ruling: the cards flip, and key hints dissolve for the pointer.** A card has two faces. The front is the closed card (pictogram, heading, what happened, "Show what to try"). The back keeps the pictogram and the heading, shows the advice in the place of "what happened", and says "Hide what to try". The back face has another panel shape (two large cut corners and a heavier edge), so the faces never differ by colour alone. Opening or closing turns the card around its horizontal middle axis: the vertical scale goes from 1 to a thin edge (never 0), the face changes there, and the scale returns to exactly 1, in 2 x `MOTION_FAST`, eased. Nothing fades or changes brightness. Under reduced motion the face changes at once. A second press during a flip turns the card back from where it is; it always ends on the face asked for. The announcement and the accessible description change at the press, as before. The page scrolls to an opened card after it has turned, never while it is edge-on.
The face changes exactly edge-on at every frame rate: the frame that would pass the middle of the turn is drawn at the middle. A turning card keeps its whole place for the pointer, so a second click or tap during a flip reaches it wherever it lands. A turning card changes its height only edge-on, with its face, and when the turn has ended; the "what happened" line that the focus or the pointer asks for is not shown or hidden in between. When a face is shorter than the one before and the page is scrolled to its end, the page does not jump: it keeps its height at the edge and glides to its new end over the second half of the turn (at once under reduced motion).
While the pointer is in use, the result screen fades out what only a keyboard or gamepad player needs: the Confirm keycap in each cue, the "Ctrl Tab switch tabs" hint and the focus rings of cards, tabs and buttons (`MOTION_FAST`; at once under reduced motion). Real mouse movement, a mouse button or a touch counts as the pointer; zero motion, jitter and a page that scrolls under a resting pointer do not. Mouse movement is real when the movements of the last half second add up, as a vector, to more than 6 px; older movements are dropped, so a sensor that drifts a pixel now and then never adds up. The next key, gamepad button or stick brings everything back at once, and that key still does its normal action. A gamepad axis counts once, at the moment it is pushed past half way, and again only after it came back; an axis that rests off-centre and sends noise (a throttle, a pedal, a held trigger) says nothing. For half a second after a key, and while a key or gamepad button is held (at most 2.5 s after its last event), the pointer cannot take the mode over. So a held key with a moving mouse cannot make the hints go on and off: they can alternate at most twice a second, with or without reduced motion, which is no flash. The screen opens in the mode the player is already in (Main tells one shared `InputMode` about every input event): a mouse or touch player sees no key hints and no focus ring on entry. The focus owner, the layout and every screen-reader text are unchanged; the card under the pointer still shows what happened. High contrast behaves the same. The rule is `src/ui/input_mode.gd` (pure, unit-tested) and applies to the result screen only for now.

**Retry and show my mistakes.** When a mistake has cells, a button next to Retry restarts the level with markers on those cells: a dashed outline and the mistake's pictogram on a badge, drawn on the Overlay. A marker tied to a turn shows only while that turn is being planned. The HUD gets a "Show mistakes" / "Hide mistakes" toggle. A marked cell's accessibility description, and the keyboard cursor when it moves there, add the mistake ("Last attempt: hit a wall here on turn 2."). Markers follow high contrast and the colour-blind palettes, never animate (so reduced motion changes nothing), are hidden during a replay and after the level ends, survive Restart and resuming after Settings, and are dropped when the player goes to another level or leaves the board. Plain Retry starts without markers.
- **Amendment (2026-11-30): words of relief.** From the first run, clean board design (`docs/superpowers/specs/2026-11-30-first-run-clean-board-design.md`, Part F). The result tab is "What happened", its entries are notes, not mistakes, the missed pattern is "A pattern to try", the retry is "Retry with notes on the board", and an unfinished level is "Not yet". See 15.39.
- **Amendment (2026-12-17, owner): too many; no result screen for a first-stretch miss.** "Spilled over a collector's cap" is no longer harmless: a new note (kind `too_many`) names an Observer that got more than it asks ("O1 got 5 of 4: one more than it asks.", advice "Send one less."), costs the win like a short Observer and is said calmly; the board's incomplete reason and the verifier's `why_not_won` say the same. On a level that stars by pieces (1-10) a miss opens no result screen: the board plans again with the pieces kept and the miss line on the status line, so "What happened" and Retry with notes start at level 11. See 15.41.
- **Amendment (final review 2026-12-18): three analysis rules under the exact rule.** (1) A win below 3 stars on a level that stars by pieces (1-10) names nothing: the result screen shows the Summary only (the stars and "You used N; best is M."), with no What happened tab, no point text and no Retry with notes; a 3-star win there is "Nothing to note." as everywhere. (2) A won attempt lists no loss rows: every Observer is exact, so a stream that left the board, hit a Barrier, reached the wrong type or never arrived is not a note. (3) An early end (an Observer got too many before the last wave, which ends the try at once) lists only the `too_many` rows: no short Observer whose waves never came, no required combo of an unplayed wave, no chaos reason of a middle wave; the lead is "The try ended on turn N of M: an Observer got too many.", and the board's "Not yet." line names only the Observer that got too many. The opening sentence of this section ("a win with fewer than 3 stars explains the mistakes") holds for score levels only. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** The notes say what happened in whole sentences with the numbers in them, no score table shows on levels 1-10, and "Retry with notes" explains its frames on the board (15.42, Results).

### 15.12 Escalation and auto-pulse

Extends 7 and 15.8. Every pulse round of a level must ask more than the round before it, so the round-1 arrangement cannot win the whole level. Across levels the curve climbs more steeply, and each level still teaches its section 7 mechanic. The measurement is in `tests/level_verifier.gd` (pure, unit-tested) and printed by `tests/verify_levels.gd`.

**Demand of a round.** The demand of a round is the number of particles in its wave, their total density, the sources that emit, and the colours that emit. When entropy is on, it also includes the chaos after that round's pulse in the stored solution's run. Each round after the first gets one verdict:

- *new*: a source or colour emits for the first time.
- *more*: no total is lower and at least one is higher.
- *shifted*: the totals are the same and some source emits more.
- *tighter*: the wave is the same and the chaos after the pulse is higher.
- *flat*: anything else, including any lower total. A flat round is a **warning**.

**Static play.** The verifier replays the stored solution's round-1 arrangement, unchanged, for every round. If that reaches 3 stars, the level **fails**. Only a level with `"allow_static": true` is exempt, and only level 1 may set it; on a later level it is a warning. A static win below 3 stars is a warning. So is any other arrangement from the solution that reaches 3 stars when held from round 1. The report also counts how many rounds of the solution change the arrangement. This check uses the solution's own arrangements only; it does not search every possible static arrangement.
- **Amendment (2026-11-28): static play up to level 3.** From the simpler start (`docs/superpowers/specs/2026-11-27-simpler-start-design.md`, Pacing). `LAST_LEVEL_ALLOWED_STATIC` goes from 1 to 3: levels 1, 2 and 3 may set `"allow_static": true` and be won with one arrangement; re-planning is the limit level 4 brings, so the escalation rule starts there. Levels 4 and later may not set it (a warning).
- **Amendment (2026-11-30): levels 1-10 rebuilt, `allow_static` unchanged.** From the first run, clean board design (Part E). The rebuilt levels 1, 2 and 3 set `"allow_static": true` (level 1 has one wave; 2 and 3 can be won with one arrangement held); levels 4-10 do not, and each of their stored solutions re-plans at least once. `LAST_LEVEL_ALLOWED_STATIC` stays 3. See 15.38.
- **Amendment (2026-12-02): every wave asks for a move.** Owner: a wave in which the player only presses Pulse again "should not even be"; such waves are changed, not removed. The verifier fails a level when, for any round after the first, holding the round before's arrangement for that one round (every other round as the stored solution plays it) still reaches 3 stars (`idle_rounds()` in `tests/level_verifier.gd`; printed "every wave asks for a move: yes" or "no, idle r2", and "idle N" in the summary). A move the solution makes but the 3-star line does not need counts as no move. There is no exception: `allow_static` excuses only static play, and only level 1 (one wave) may set it again, so `LAST_LEVEL_ALLOWED_STATIC` goes back from 3 to 1. A later wave asks for its move through the level's own idea, in a way the player can see while planning (a new Emitter count, a new stream or side, a type that needs another Observer, a count over 9, density, the gauge), never by an operator nudged a cell for no visible reason.
- **Amendment (2026-12-17, owner): one-wave levels and the fewest-pieces proof.** Static play is not measured on a level with one wave (`"turns": 1`): there the round-1 arrangement is the solution, so `"allow_static"` changes nothing (`report["static_skipped"]`; level 1 keeps the key). On a level that stars by pieces (1-10) the verifier proves that the stored solution's piece count is the fewest: every layout of fewer pieces is played and none wins (`tests/piece_prover.gd`, at most 60 s a level); and no Kin of the stored line is reached by two Emitters' streams. See 15.41.


**The solution is the best play.** A level's stored `solution` must be the best play found for every turn, not just a winning one. The on-board hints and the result screen's comparison (15.11) are computed from it.

**Auto-pulse.** A level may set `"auto_pulse": {"plan_seconds": N}`, where N is an integer from 10 to 300. When it is set, the pulse fires by itself N seconds after planning starts, if the player has not fired it. Null or missing means the player always fires the pulse. N is the time at the Standard timer setting. A player setting must scale it longer or turn it off (14; WCAG 2.2.1 Timing Adjustable), and the countdown is shown and announced. The simulation and the verifier ignore time completely: a solution is verified the same with or without auto-pulse. Auto-pulse is for World 5 and, at most, the end of World 4. It starts generous and tightens gently.
- **Amendment (2026-12-01): a countdown on every level** (from level 14 since the amendment of 2026-12-17 below)**.** From the first run, clean board design (Part D). The sentence "Auto-pulse is for World 5 and, at most, the end of World 4" no longer holds: every level sets `"auto_pulse"` (60 s on levels 1-5, 55 on 6-10, 50 on 11-15, 45 on 16-20, and 90, 85, 80, 70, 60 on 21-25). Within worlds 1-4 the seconds never rise; World 5 starts above World 4 on purpose, because its boards are the biggest. `test_level_progression_format::test_shipped_levels_auto_pulse_schedule` checks the table. See 15.36.
- **Amendment (2026-12-17, owner): the countdown from the countdown step.** Levels 1-13 set `"auto_pulse": null` again: level 1, the first stretch (2-10) and the waves step (11-13) have no countdown, so the player always fires there. From level 14 (`GameTypes.FIRST_COUNTDOWN_LEVEL`, the countdown step) every level keeps its countdown (15.36 as amended). See 15.41.

### 15.13 Chaos atmosphere and music

Extends 6.1, 9 and 14. On a level with entropy the background, the reverb and the gauge tell the player how close chaos is to balance. The mapping is `src/systems/entropy_mood.gd` (pure, unit-tested); the background is `src/ui/entropy_backdrop.gd`, the reverb and music are in `src/systems/audio_manager.gd` and `src/systems/audio_synth.gd`, and the key schedule is `src/systems/music_key_cycle.gd`.

**Mood position.** Chaos maps to one value from −1 to 1: −1 at or below the stagnation threshold, ±0.25 at the edges of the equilibrium band, 0 in its middle, +1 at or above the overload threshold, linear in between. A level without entropy is always 0 (neutral).

**Background.** One shader on a ColorRect behind the board, hidden on levels without entropy. Order shows a still, rigid lattice in a cool tint; balance shows soft concentric rings that breathe on a 6 second cycle; chaos shows warped, drifting contour lines over a fixed grain in a warm tint. Each state has its own pattern, so it never relies on hue. It is dim (a few percent of luminance), changes well below one cycle per second and never flashes (WCAG 2.3.1). While planning it shows the predicted chaos after this pulse; during the replay it follows the replayed chaos, gliding. Reduced motion: a still image of the current value. High contrast: muted and desaturated. Colour-blind modes: desaturated tints and thicker pattern lines. Grid cells and HUD panels are opaque above it.

*Amended 2026-12-29 (self audit, my call, reversible):* in high contrast the patterns are not drawn at all. The setting's own help promises "a plain dark background", and since the Dark Stage HUD has no panels the readouts of the side wings stand on this ground itself; a viewer of the pictures saw the muted rings behind the text. The gauge and the spoken texts carry the chaos there.

**Reverb.** All sound goes Master ← Reverb ← SFX / Music, and the Reverb bus has an `AudioEffectReverb` made in code: dry and tight towards order, moderate in balance, wide and washy towards chaos (wet 0.03 / 0.09 / 0.26). It follows the replayed chaos and glides at 0.5 mood units per second, so it never jumps. Volume settings apply before it.

**Balance indicator.** The HUD's gauge shows the band, the current value (a line with a solid arrow head), the predicted value after this pulse (a hollow diamond and "next n%"), and an advice row: a left arrow and "more order" above the band, a right arrow and "more chaos" below it, "=" and "in balance" inside. The screen reader hears when the current or the predicted value leaves or re-enters the band and which way to push, once the value has settled for 0.6 s.

**Music in two keys.** The music flows between C major and F major (I ↔ IV). The drone, the pad and one bell layer exist in C (root C, B natural) and in F (root F, B flat) with the same lengths and swell times; the other bell layer uses only notes common to both keys and always plays. The two keys sit on the MusicC and MusicF buses and crossfade with an equal-power curve over 8 seconds: hold C, fade to F, hold F, fade to C, forever. A hold lasts 2 to 4 phrases of 8 seconds. In balance and order C, the home key, is held 4 phrases and F 2; as chaos rises the split tilts towards F. Both keys are always heard. The collect pluck uses the current key's major pentatonic (C D E G A or F G A C D), and the combo, perfect-turn, near-miss and level-complete chords are raised a fourth in F, so the effects stay consonant.

- **Amendment (2026-12-22): the phone audit (15.42).** The HUD gauge is one lying thermometer, cold at the left and hot at the right, with its three names always written; "more order" and "more chaos" and the words "top edge" and "bottom edge" are gone (15.42, The gauge).

### 15.14 Waves, time and the auto-pulse countdown

Extends 8, 14 and 15.12. The rules are `src/systems/wave_clock.gd` (pure, unit-tested); the board's driver is `src/main/wave_pacer.gd`, and the HUD parts are `src/ui/wave_indicator.gd` and `src/ui/pulse_timer.gd`. Time is UI state only: `GameSession`, the cascade and the verifier never see it.

**Wave indicator.** The HUD's one wave / turn readout is a single line: a heading, the wave number and one pip per wave ("NEXT WAVE 4 of 5" and five pips while planning, "THIS WAVE 4 of 5" while its pulse is replayed, "WAVES 5 of 5" at the end; amended 2026-12-02, the readout no longer says "all done"). The heading titles the per-source wave list right under it (5.3); the indicator itself lists no particles. Pips differ by shape, never by colour alone: a done wave is a filled circle with a tick, the current wave a wide outlined pill (with a play arrow while it is replayed), an upcoming wave a hollow ring; they wrap onto a row of their own only when the panel is too narrow. The indicator is focusable; its accessibility name says the wave, whether it is next or running, how many are done and to come, and the timer ("Wave 4 of 5, next to pulse. 3 done, 1 to come. Planning time 12 seconds."); the wave list reads the particles per source. When a replay ends, the board makes one announcement: the turn result followed by the next wave ("Next: wave 3 of 4, 4 red circles and 3 blue squares."), so the next wave never replaces the turn result in the live region.

**HUD fit.** At font scale 1.0 everything the player needs while playing (level name, score with the star marks, required combos, entropy gauge, wave readout and list, collectors, status line, operator tray, Rotate / Remove, timer, Pulse and the button row) fits a 1280x720 screen on every level without scrolling (`tests/ui/test_hud_layout_smoke.gd`). The info part of the panel scrolls only with a larger font scale or a shorter window; the controls under it never scroll. Under each of the three stars beside the score its mark is written small: "win" for the first star, then the 2-star and 3-star scores. A level with `required_combos` shows them under the score ("NEEDS" and each combo's name), each with a hollow ring until it has been triggered and a filled disc with a tick once done (`src/ui/combo_goals.gd`); the tooltip and the accessible description give the operator order of each combo.

**Timing metric.** For each wave the board measures planning time (from the moment planning starts to the pulse) and replay time (from the pulse to the end of the replay). The clock stops while the game is held: the pause or Settings menu, the tutorial, a visible hint, any board dialog, the debug console, and a hidden or paused board. The HUD shows the running planning time small, beside a stopwatch pictogram ("Planning 0:12"). The replay banner adds a line with the wave's times. The times travel in the `timing` param to the result screen, which shows a "Time" section with one row per wave ("0:12 planning + 0:04 replay = 0:16", marked "(auto-pulse)" when the countdown fired it) and a total. They also travel in the board's resume state, so Settings does not reset them. Times are whole seconds when shown and spoken.
- ~~**Amendment (2026-11-28): the timer only on auto-pulse levels.**~~ *Withdrawn 2026-12-01 (15.36): every level is an auto-pulse level, and `HudReveal` shows the countdown on every level while the player's timer setting is not Off.* From the simpler start (`docs/superpowers/specs/2026-11-27-simpler-start-design.md`, HUD reveal). The HUD shows the running planning time (and the countdown) only on a level with `"auto_pulse"` (levels 21-25), through `HudReveal` (the level's data, never the player's timer setting). The planning and replay times are still measured on every level and still go to the result screen, and the replay banner keeps its line.


**Auto-pulse countdown.** On a level with `"auto_pulse"` (15.12), each wave starts with a 2 second visible break ("Next wave in 2"), then the countdown runs. The HUD shows one line, as tall as the quiet planning line: a ring that empties with a pulse pictogram in its middle (a warning triangle in the last 10 seconds), and beside the ring the seconds left as the number in the text "Auto-pulse in 0:23" / "Pulse in 0:08!". The ring is sized to the height of that line, so its size follows the font scale and the layout. By design the seconds are shown only in the text beside the ring, never inside it, at every size and font scale, even where the ring could hold two digits: the ring is a pictogram, and the text is the one place to read the number. On the full-width HUD the timer setting follows in small print ("Standard timer") when the row has room for it beside the text, as it has at font scale 1.0 on a 1280x720 screen; at larger font scales it gives way rather than wrap or cut, and the compact HUD (one row beside Pulse) never shows it. It is always shown in Settings ("Auto-pulse timer"). With reduced motion the ring is replaced by the pulse pictogram, the same text with the number, and a static bar under the text that steps in whole seconds; the bar is 6 px tall, its empty track framed by a 2 px `line.control` outline (`UiStyle.BORDER_CONTROL`), so the track meets 3:1 against the panel in every mode, high contrast included, and it fits under the text without making the line taller. The screen reader hears the countdown when the first wave starts and at 10 and 5 seconds left; the last 3 seconds play a soft rising tick through `AudioManager.play_pitched` (the `countdown_tick` sound if it exists, else `ui_focus`). At zero the board calls its own `start_pulse()` exactly once; the clock leaves the planning phase on the first pulse, so a later tick, a pulse the player pressed in the same frame, or a resumed board cannot fire again. The player may always pulse early. The countdown pauses for every hold listed above and never runs during the tutorial. After a resume the countdown restarts with at least 10 seconds left.

**Timer setting (WCAG 2.2.1).** Settings has "Auto-pulse timer": Standard (x1, the default), Long (x2), Very long (x4) and Off (I pulse myself). It is stored as `auto_pulse_timer` in the `accessibility` section of `settings.cfg`; an unknown value falls back to Standard with a warning. A change applies at once: the countdown gets its new length and keeps the time already counted. With Off, an auto-pulse level plays exactly like a normal level: no countdown, no break, and the plain planning clock.

**Lifetime.** The pacer is a child of the board and is freed with it; leaving the level stops every timer.

- **Amendment (2026-12-01): a countdown on every level; its place; no break before wave 1** (the countdown from level 14 since the amendment of 2026-12-17 below)**.** From the first run, clean board design (Part D). Every level has a countdown (15.36), and the HUD shows it on every level unless the player's "Auto-pulse timer" setting is Off (`HudReveal`'s `&"PulseTimer"` id, with `timer_off`); the amendment of 2026-11-28 is withdrawn. The countdown's place is the Pulse button itself (`src/ui/pulse_face.gd`, `PulseFace`; replaces the separate timer line and its ring, `PulseTimer`): the pill keeps its icon and word and adds the time left ("0:42", mono) and a thin line along its bottom edge that drains. In the last 10 s a warning triangle and "!" ("0:08!") with a heavier line, shape only, in Pulse's own ink (the `warn` colour on `stage.fill` is under 3:1); while held, "‖" and the time; under reduced motion the line steps in whole seconds; in high contrast the line's empty track has a 2 px outline (`line.control`, or Pulse's own ink `on.stage` where that would not reach 3:1, `PulseFace.outline_color()`); during the replay the face is "Skip" with no time; at Off no time and no line. Narrow phones drop the word before the time. Pulse's accessible name carries no changing seconds; the countdown is spoken as before (when wave 1 starts, and at 10 and 5 s), and the first countdown of a save adds "Settings can give more time." once. **Wave 1 starts with no break**: `WaveClock.begin_wave(0)` and `rewind_to(0)` go straight to planning; the 2 s break ("Next wave in 2") stays before wave 2 and every later wave. On level 1 only (`"guide": true`), wave 1's countdown starts at the first placement: the board's guide hold (`WavePacer.HOLD_GUIDE`) holds the clock from the load until then, Pulse shows "‖" and the full time, and once released the hold does not return in that visit (a restart or a new load holds again; it travels in the resume state as `"guide_hold"`). See 15.36.

- **Amendment (2026-12-06): the game away, and one frame's time at most.** Found by the audit of 2026-12-03. Two more things hold the clock, the countdown included. (1) **The game away** (`WavePacer.HOLD_AWAY`, `is_away()`): the application lost the focus or was paused (`NOTIFICATION_APPLICATION_FOCUS_OUT` / `APPLICATION_PAUSED`; the matching focus-in or resume ends it). A window focus-out alone is not away off the web, because an embedded popup (the HUD language popup) takes the window's focus. On the web the canvas's blur counts only when the page itself lost the focus (`document.hasFocus()` false, or the page hidden), because the focus also moves to the screen reader's elements and the virtual keyboard's input; while away the pacer asks the page again every `WavePacer.AWAY_POLL_SEC` (0.5 s). Pulse shows "‖" while away, as for every hold. (2) **One frame's time at most**: the frame loop moves the clock by at most `WavePacer.MAX_FRAME_SEC` (0.25 s) per frame (`frame_step()`), so a hidden tab or a locked phone, which runs no frames, never eats the countdown in the one long frame on its return. `step()` itself is not capped (tests move the clock in whole seconds with it), and `WaveClock` stays pure. Pinned by `tests/ui/test_wave_timing_smoke.gd` (`_test_away`).

- **Amendment (2026-11-30): the clean board.** From the first run, clean board design (Part B). The "HUD fit" list and the per-source wave list (`WavePreview`) are replaced: the board screen has a header, a thin gauge and one control row, or the two wings, placed by one pure plan (`BoardLayout`); the wave readout speaks the whole next wave and the Emitter plates show the counts. See 15.34.

- **Amendment (2026-12-17, owner): the countdown from level 14; rows by data.** The countdown, and the Pulse button that carries it, show only on a level with `"auto_pulse"` (from level 14); the wave readout only on a level with more than one wave. Both are data rows of `HudReveal`, which "Show all controls" never brings back. On level 14, not level 1, wave 1's countdown waits for the first placement (`WavePacer.HOLD_GUIDE`), and the once-per-save "Settings can give more time." first plays there. A level may give a cue and an intro for the timer setting Off (`"cue_timer_off"`, `"intro_timer_off"`) and tutorial steps for one mode only (`"timer": "on"` / `"off"`). See 15.41.

### 15.15 Visual style and tokens

Approved 2026-11-17: direction C, "Synth Console" (dark console panels, chamfered corners, violet accent, lime signal). Full detail, values and contrast tables: `docs/superpowers/specs/2026-11-17-visual-style-design.md`, section 3 and 5.1.

- **One source.** `src/ui/ui_style.gd` holds every colour token (`color(token)` for the current settings, `color_for(token, high_contrast, color_blind_mode)` for any mode), the type scale, spacing, sizes, chamfer cuts, borders and motion values, the box builders and the Theme. Main assigns `UiStyle.theme()` to itself and the window and rebuilds it when high contrast, font scale or colour-blind mode change. `ThemePalette` and the Shell kit in `main.gd` read from it. A new colour role is a new token there, never a literal in a screen. An unknown token draws magenta and logs a warning.
- **Fonts.** Space Grotesk (UI text) and JetBrains Mono (numbers, timers, badges, keycaps), bundled variable fonts under `assets/fonts/` with their OFL texts, used on every platform including the web. Weights are `FontVariation`s (400 / 500 / 600 / 700) keyed by the integer `wght` tag.
- **Type scale.** caption 14, body 16, label 18, heading 22, title 32, display 52; numeric 16 / 22 and keycap 14 in mono. Every size is multiplied by the font scale (0.8–2.0) and never drawn under 12 px.
- **Shapes.** Panels, buttons, chips, keycaps and focus rings are `src/ui/chamfer_stylebox.gd`: 45° cuts of 4 (chips, keycaps), 6 (buttons, rows, tabs) or 12 px (panels, cards). Control edges 2 px, decorative edges 1 px, focus ring 3 px (4 in high contrast) outside the control with a 2 px dark gap.
- **Contrast.** Text ≥ 4.5:1, control edges, focus rings and graphics ≥ 3:1, in every mode; every pair is listed in `UiStyle.CONTRAST_PAIRS` and computed by `tests/unit/test_ui_style.gd`.
- **Chrome never looks like the board.** The accent (#b17cff) and signal (#a8f04a) are at least ΔE 20 from every operator and particle colour in every colour-vision mode (unit-tested). Every saturated chrome colour is also at least 30° of hue from every board colour. Under protanopia and deuteranopia they become #88d070 and #ddff99. Pulse and "good" use the signal lime; "warn" is orchid #f0a6ff (#c86818 under protanopia / deuteranopia, #e818f0 under tritanopia); stars are pale gold #fff1c2. High contrast has its own values (14.6 kept: #1a1a1a screen, black panels, white edges, yellow #ffe14d focus); its primary button is white with black text.
- **No flashing.** Glow breathes once per 4 s between alpha 0.10 and 0.22. Scanlines (alpha 0.035, every 3 px) are static. Under reduced motion and in high contrast there is no glow and no scanlines at all. Both are plain geometry, no shader.
- **The board is the hero.** Cells, operators (8.1), particles (14.3), sources, collectors and the chaos backdrop (15.13) keep their own colours and drawing; the style changes only the framing around them.

### 15.16 Layout rules

Detail and sketches: `docs/superpowers/specs/2026-11-17-visual-style-design.md`, sections 4, 5.4 and 7.1.

- **Base size 1280×720** in landscape (the portrait base is in 15.25), `canvas_items` stretch. At font scale 1.0 no screen scrolls as a page. Only lists that can grow scroll, inside their own region: the level grid, the HUD info block, a result tab page, a Settings tab page, the Controls list.
- **Font scale 0.8–2.0** must not clip text or cause horizontal scrolling on any screen. The HUD rail is 392 px wide at 1.0 and grows to at most 480 px; past that its buttons wrap. Buttons grow with their text and are never under 44 px (primary buttons 56 px).
- **Spacing** follows the 4 px grid: 4, 8, 12, 16, 24, 32, 48. Menu content is at most 960 px wide.
- **Settings** has one tab per category: Display, Motion & time, Sound, Screen reader, Controls, Progress. It fits 1280×720; only Controls scrolls inside its tab. Ctrl+Tab / Ctrl+Shift+Tab switch tabs from anywhere on the screen, Left / Right switch them on the tab bar, and every tab has a screen-reader name ("Display, tab 1 of 6").
- **Result screen** keeps the outcome, stars, score and buttons in a left column that never scrolls, and puts "Summary" (breakdown, time) and "What went wrong" (mistakes, pattern; 15.11) in two tabs on the right, with the same keys and names as Settings. A 3-star win opens on Summary, anything else on What went wrong. The screen fits 720 px.
- **HUD**, in landscape, stays a right-hand rail beside the board and keeps both its Menu and Settings buttons. Held upright it is an info strip above the board and a control panel below it (15.25).
- **Compact layout, 960×540 up to 1280×720.** Main sets the window's logical size with `UiStyle.content_base_size()`, measuring the window in points (device pixels divided by `DisplayServer.screen_get_scale()`, so a Retina Mac or a high-DPR browser behaves like any other screen): 1280×720 scaled up on larger windows, the window itself at scale 1 from 960×540 up to 1280×720, 960×540 scaled down below that. A screen is compact when `UiStyle.is_compact()` (below 1280×720 in either direction); compact gaps come from `UiStyle.compact_or()` and the `UiStyle.COMPACT_*` constants. Every screen fits without clipping or overlap: title, level select (its grid scrolls), the Settings tabs (Controls scrolls), the board and HUD on all 25 levels, the tutorial and the result tabs. Touch targets stay at least 44 px (primary buttons 44 px instead of 56) and no text goes below 12 px. The grid cells keep 44 px at every font scale: in the compact layout the rail does not grow with the font scale (it does above 1280×720), so a 12×12 grid keeps 44 px cells at 960×540 and font scale 2.0, and the HUD's info block scrolls instead (it follows the focus and always shows at least two lines). The HUD needs no scrolling for its primary information at font scale 1.0: a compact rail (`PANEL_RAIL_COMPACT`, at least 400 px, so a 12×12 grid keeps 44 px cells), compact score, combos, gauge and wave chips, a tray that shows the count beside the tile with the shortcut keycap under the count (never over the tile), a one-line timer beside Pulse, the mistakes toggle in the Rotate / Remove row, and a status line that takes a second line when its text needs one and the info block still fits, cut with "…" past that (full text in its tooltip and accessible name). The hint chip stays inside the board's area: it puts its buttons on a second row, then one per row, rather than run under the rail. The tutorial panel tightens its spacing when it would not fit, then may cover the HUD for width, and at large font scales drops its title line and wraps its words to two lines. The result screen uses smaller page margins and the title heading step; at large font scales its outcome column narrows, its heading's type shrinks until the longest word fits, the [label, value] rows wrap their labels rather than break a word or number, and the tabs may cut their names with "…". The title screen shrinks its title's type to keep the panel inside the window's width.
- Status: built. The tokens, fonts, Theme and its widget variations (the HUD and board use them instead of per-control overrides), the Settings tabs, the result tabs, the HUD rail and the compact layout are in place (visual style document, section 7). `tests/ui/test_hud_layout_smoke.gd` checks every level and every tutorial step at 960×540; the menus, Settings and result smoke tests have a 960×540 pass.
- **Amendment (2026-11-22): tablets held sideways.** From testing on iPads. A sideways window taller than 16:9 (height at least 0.6 × width, `UiStyle.is_tall_landscape()`: 4:3 tablets, 1280×800) is laid out at its real shape: `content_base_size()` keeps the window's own aspect and scales it so the width is between 960 and 1280 (1024×768, 1180×820 and 1194×834 at scale 1; 1366×1024 becomes 1280×960). On such a screen (a) the grid is centred in the free area between the window's left edge and the rail, and keeps 0.45 cell free on every side (`GameBoard.LOST_MARK_REACH`), so the Emitter tags and the lost particles' crosses at its edge stay inside the window and clear of the rail; its cell may grow with the height past 720 (104 px × height / 720 at most); (b) the layout uses the real shape, not a 16:9 slice; (c) the rail is as tall as its parts and centred on the height, so there is no hollow band between the info block and the controls; the info block keeps the tallest height it needed in the level (nothing moves in a replay), and when the parts do not fit the rail is full height and the info block scrolls, as before; a window resized from such a shape to 16:9 gets the 16:9 rail back exactly (its one-line compact status line too). **Unchanged:** 1280×720, 960×540, every 16:9 or wider window and landscape phones (844×390 and smaller) are laid out exactly as before. Tests: `tests/unit/test_ui_style.gd` (base sizes), the tall sideways pass of `tests/ui/test_hud_layout_smoke.gd` (1024×768, 1180×820, 1194×834, 1280×960; levels 1, 7, 13, 21, 25: fit, clearance, centring, no hollow band; a resize from 1024×768 to 1024×576 at font scale 1.0 and 2.0) and `screens/shots.gd -- --size` at each tablet size.
- **Amendment (2026-11-30): refusals name the next step.** From the first run, clean board design (Part F). Text that refuses a move or ends a try says what happened and how to go on, never blame; "lost" stays a particle term. See 15.39.

- **Amendment (2026-11-30): the clean board, phones old to new.** From the first run, clean board design (Parts B and C). The rail, the tall rail and the compact rail are gone: every form is laid out by `BoardLayout` (stacked or wings) at the window's own size, sideways phones included, with the give-way order of 15.34 and the cell floors of 15.35. See 15.34 and 15.35.

### 15.17 Hints are visual, tiered by distance, free

Replaces the hint dialog of 12 and extends 15.11. The planner is `src/systems/hint_planner.gd` and the missed-pattern finder is `src/systems/missed_pattern.gd` (both pure, deterministic, unit-tested); the drawing is `src/ui/hint_overlay.gd`, driven by `src/main/game_board.gd`; the result block is in `src/menus/level_complete.gd`.

**Planner.** For the turn being planned the planner compares the board with the stored solution's arrangement for that turn and lists the corrections: place a missing operator, remove an extra one, move one to another cell, replace its type, or turn it. Each correction is applied to a copy and previewed through `GameSession.preview_pulse()`; the wave's moves come first (the fewest changes that make the goal, the ones follow me plays: a piece on a wrong cell goes to a free one before a new piece comes from stock; other ways to the same cell are listed and never named), of them those on a stream that runs now, then those that add more points (then by the order of the solution, kind and cell, so the order is stable). The distance to full score is the number of corrections plus the gap between the current preview and the solution's turn score. The search is bounded (a fixed number of previews, a few milliseconds on the largest level) and never changes the session.

**Tiers.** BROAD shows the region where the best correction lies and the path of the particle it would fix, dotted, with a cross where it is lost or a ring where it is collected. CELL marks the cell (glow, dashed outline) and shows a ghost of the operator type. EXACT adds the direction arrow (and, for a move, an arrow from the operator's current cell). SOLVED is a check on the board when the arrangement already scores like the solution. The first press shows the tier that matches the distance (BROAD when several corrections are needed or the preview is far below the solution's turn score, CELL when it is close); each later press goes one tier further; a press after EXACT moves the keyboard cursor to the hinted cell. An edit recomputes the hint at the same tier. Escape, a pulse, the tutorial and the end of the level hide it.

**Free.** Hints never change score, stars or saves. `GameSession.hints_used` counts presses and is in `get_summary()`. While a hint is visible the board's `hint_visible` is true, which holds the planning clock and the auto-pulse countdown (15.14). *(Amended 2026-12-11: the follow-me demo of levels 1-4, 15.30, is not a hint. It never raises `hints_used`, never sets `hint_visible` and never ranks corrections (`HintPlanner.plan()` is not called for it); it reads the stored arrangement (`HintPlanner.target_arrangement()`) and asks `line_wins()` once at a wave's start. A visible hint hides the demo's marks and notes. Our call.)*

**No text.** The hint is never a paragraph. A small chip shows "Hint", one pip per tier, a Hide keycap and a Tutorial button. The level's `"hint"` string is only the screen-reader description of the Hint button and of the overlay *(15.42 writes it on the waves it is about; since 0.43.3 the button's description has it only while a first press would write it)*. Each hint is announced briefly from the planner ("Hint: look along row 3.", "Hint: row 3, column 5, an Adder facing right."), and the hinted cell's description adds it.

**Accessibility.** Shapes and outlines carry the meaning, never colour alone. The glow breathes slowly; with reduced motion everything is still. High contrast thickens every line; colour-blind palettes and font scale 2.0 are followed, and the chip stays on screen on the side away from the hinted cell.

**Pattern you missed.** Every result below 3 stars adds a block under the mistakes: the operators of the pattern in order as pictograms (no arrows), its name (a combo name, or "Adder then Multiplier"), the points it would have added ("About 260 more points") and the kind of change in plain words ("Same operators, new order", "After the Multiplier, send the red circles through a Subtractor"). It is found by playing the stored solution headlessly and comparing the combos and operator chains of its collected particles with the attempt's. A chain belongs to the wave whose source emitted the particle (a particle an Adder merges from several waves belongs to the wave whose history it keeps; a combo names a wave only when one wave triggered it): the same operators on the red and on the blue wave are two patterns, and the attempt's particles count only for their own wave, so the block names the wave that actually fell short. When the attempt found every combo and chain that would have added points, the block names what else the best known play did better, in this order: a **Perfect turn** (it earned the perfect-turn bonus on a turn where the attempt did not: "Make turn 3 perfect: collect at least one particle, lose no particle or density and keep chaos in the equilibrium zone, for +100 each. The best known play does; this attempt lost particles."), **Denser particles** (more collected value on a turn with the same patterns: "Same patterns, less density: on turn 3 the best known play brings 18 density into the collectors, this attempt 15.", plus one sentence from the turn records, such as a re-plan the attempt skipped), then the larger end bonus of a win: **Fewer operators** (more left in stock) or **Near miss** (the best known play ends within 5 points of an edge of the equilibrium zone and the attempt does not; level 7's stored line gives up a few points on turn 3 to earn it). These show one pattern pictogram (a magnifier, used by no mistake row) instead of the operator strip; when a mistake row above already gives the same advice (perfect turn, extra operators, near miss, chaos out of balance), the block keeps its name and points and its change says "Mistake 2 above is this pattern: fix that one first.", so nothing is said twice. Only the turns the attempt played are compared, for every kind, so the block never names a turn the player did not see; the points are capped at the attempt's whole deficit to the best known play, so they never exceed the "Points behind the best known play" row. So every win below 3 stars has a pattern with points. A failure that outscored the best known play on the turns it played can get a pattern with no points (no "About" line); a failure with nothing to compare on its played turns gets a pattern of the turns it never reached ("The level ended too early: ...", no turn number, no points); if the best known play completes no pattern on those turns either but the failure played every turn and ended the last one with chaos outside the equilibrium zone where the best known play ends it inside, the block is **Chaos in balance** (no points, "Finish turn 4 with chaos inside the equilibrium zone of 30% to 70%: the best known play does, this attempt ended it above the zone.", pointing at the "Chaos out of balance" row when it is shown); it has none only when even that does not apply. It names no cell, row, column or direction. It is focusable, read when focused, and in the screen announcement. A 3-star result has none.
- **Amendment (2026-12-17, owner): hints and the exact rule.** Hints keep their rules (free, tiered; a star after a hint counts). The planner judges a wave by the session's own win, so by the exact rule; a broad hint whose path ends in an Observer this wave would take past its number says that Observer would get too many, never that more would score. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** Hints have a text again, but no box: the help sentence says them, the bulb shows how many presses there are, and one more press after the last hides them (15.42, Hints speak). "No text" and the chip above are replaced; the tiers, the ranking, "Free" and the spoken sentences stay.

### 15.18 As-built rulings

These record where the build deliberately differs from sections 1-14. Each one was a choice, not a gap.

- **Sources inside the grid.** Section 1 says sources sit on grid edges. A source may sit on any cell (levels 12, 18 and 20 use interior sources to split a wave in two). The level format already allows it, the verifier plays those levels, and a source inside the grid is drawn and described exactly like one on an edge.
- **Cascade step time.** 5.1 and 5.2 say about 0.5 s per step. A step takes 0.35 s at speed 1 (`game_board.gd` `STEP_SECONDS`), and a whole replay is capped at 14 s (`MAX_REPLAY_SECONDS`), so long cascades step faster. At 0.5 s a 40-step turn would take 20 s to watch on every pulse. The debug console's speed command changes it for testing; players have no speed setting.
- **Reduced motion.** 14.5 says reduced motion resolves with a 0.1 s total delay. The replay still walks every step, at most 0.1 s each, with no tweens, flashes or shakes. Skipping the steps would hide what happened to each particle; a whole replay with reduced motion is short (a 40-step cascade is 4 s).
- **Touch.** 13.2's tap / double-tap table is replaced by one rule: a tap selects a cell and, if an operator is armed, places it; a tap on the selected operator turns it; a drag moves it. A 300-400 ms double-tap window delayed every placement and was easy to trigger by accident. A long press (500 ms, under 10 px of movement) does what right-click does (13.1): it removes the operator under the finger; on any other cell it shows and announces the cell's description in the status line, which is the info view.
- **Scene structure (11.1-11.3).** The simulation is pure `RefCounted` code owned by `GameSession` (the cascade resolver, score and entropy managers), not nodes under Main, so tests and the verifier run headless. `LevelManager` is an autoload; the HUD is a child of the board, which owns the turn; the debug overlay's children are `Marks` (`debug_marks.gd`: operator range circles and the tracked particle's path, drawn over the board, never taking the mouse), `Panel` and `Console`. Particle emission happens in `CascadeResolver` step 0; `particle_spawner.gd` is the board's visual particle layer; win and loss are decided in `GameSession`; unlock state lives in `SaveManager`. CLAUDE.md's Architecture section is the current map.
- **Perfect-turn vocal.** The game ships no audio files (section 9 and 15.13 synthesise every sound), so the "EQUILIBRIUM" vocal is a synthesised vowel-like swell over the resolution chord, and the word itself is the on-screen flash and the screen-reader announcement.
- **Equilibrium Wave.** Section 3.2 says Full Spectrum triggers the Equilibrium Wave and clears the board; 8.2 ties the wave to a perfect turn. The build follows 8.2 and 15 (Full Spectrum is a x5 combo worth 400, nothing more): the wave plays after the replay of a perfect turn, and not on a last wave that ends the level without a win. By then the turn's particles have been collected or lost, so "all particles crystallize" is drawn as a crystal on every cell where one was collected, over the grid's flood of `status.good` light (only the flood under reduced motion).
- **Vibration (an addition; sections 1-14 do not have it).** A phone and a game controller (Xbox, PlayStation and others) give short, soft pulses, and the player chooses Off, Soft (the default) or Strong in Settings, Motion & time, "Vibration", with a Test button where something can vibrate. Soft: the pulse fired is one pulse (25 ms on a phone; on a controller the light motor at 0.25 for 0.08 s), a collected particle a tick (10 ms; 0.12 for 0.04 s) at most once per 120 ms, a combo slightly longer (35 ms; 0.3 light and 0.1 heavy for 0.12 s) at most once per 300 ms, a perfect turn two pulses 0.09 s apart, a won level one warm pulse (40 ms; 0.3 light and 0.25 heavy for 0.16 s). Strong multiplies amplitude and length by 1.5; nothing exceeds 0.6 on either motor, 60 ms on a phone or 0.3 s. A phone pulse has the strength 0.35 at Soft and 0.525 at Strong (at most 0.6), passed to `Input.vibrate_handheld()` so the device's own default strength is never used; a browser's `navigator.vibrate` has no strength. A lost particle, an overload, a stasis and a level that was not won give nothing, and neither does a perfect last wave of a level that is lost: a bad result is never felt in the body. While one pattern plays, further pulses, ticks and combos are dropped, and a perfect turn or a win waits for it to end, so patterns never pile up (reduced motion replays a turn in one frame). Vibration is its own setting; reduced motion does not turn it off. Rules: `src/systems/haptics_plan.gd`; driver: `src/systems/haptics.gd`. The controller has no dedicated buttons for the game's own actions yet: it moves the focus and confirms through Godot's built-in `ui_*` actions.
  - **Amendment 2026-12-03 (owner: yes): the web's lengths, and saying so when a browser cannot vibrate.** Found by the audit of 2026-12-03, by reading the code and the web documentation; no real device was used. (1) A browser's `navigator.vibrate` takes a length and no strength, and many Android phones do not produce a pulse of 10-40 ms at all. So for the web's `navigator.vibrate` only, the 60 ms cap above is replaced: the driver sends `HapticsPlan.web_ms(ms)` = twice the phone length, never under 30 ms and never over 120 ms (`clampi(ms * 2, 30, 120)`; 0 stays 0). Soft sends 30 ms (collect), 40 (rewind), 50 (pulse, and each pulse of a perfect turn), 70 (combo) and 80 (win); Strong sends 30, 60, 76, 106 and 120. A whole pattern on the web is at most its pulses times 120 ms, 240 ms of vibration, still under the 0.3 s cap, and every web pulse ends inside its pattern's own controller length, so patterns still never pile up. Native phones (`Input.vibrate_handheld()` with its strength) and controllers keep every number above; the rate limits (one tick per 120 ms, one combo per 300 ms) and the events that never vibrate are the same everywhere. The numbers were not tuned on a phone. (2) No browser on an iPhone or iPad has `navigator.vibrate`, so the web build can send nothing there; the hidden-switch trick of Safari is not used. On a phone or tablet whose browser has no `navigator.vibrate`, with no controller connected (`Haptics.browser_cannot_vibrate()`; a desktop browser without it keeps the usual help text, which names the game controller; what counts as a phone or tablet on the web: see the amendment of 2026-12-06 below), the Vibration option stays as it is, never disabled or hidden, and the row's help text, the option's accessible description and tooltip read "This device's browser cannot vibrate. iPhone and iPad browsers have no vibration."; choosing Soft or Strong there reports "Vibration: Soft. This device's browser cannot vibrate.". (3) The Test button's status is "Vibration test sent. If you felt nothing, check the device's silent mode and vibration setting.", because the game cannot know that anything moved (a phone in silent mode, or a browser that accepts the call and does nothing; amended 2026-12-06, below: Firefox for Android is no longer the example).
  - **Amendment 2026-12-06: a phone or tablet on the web; Firefox.** Found by the audit of 2026-12-03, by reading the code; no real device was used. (1) On the web a phone or tablet is a touch screen AND a coarse primary pointer (`Haptics.Platform.is_handheld_web()`: `has_touch()` and matchMedia `(pointer: coarse)`, each asked once). Only such a device gets `navigator.vibrate` pulses (`can_handheld()`), and only such a device without `navigator.vibrate` gets the "cannot vibrate" text of point (2) above (`browser_cannot_vibrate()`). A touch laptop or a Chromebook (touch screen, fine primary pointer) gets neither: no `navigator.vibrate` pulses and the usual help text, which names the game controller; a controller still vibrates there. Only the primary pointer is asked, so a phone with a Bluetooth mouse keeps vibrating. (2) Firefox removed `navigator.vibrate` (Firefox for Android too), so it is no longer the example of point (3) and the driver's comment (`Haptics.Platform.has_web_vibrate()`) says the same: on an Android phone Firefox is a browser without it, so the Vibration row there says the browser cannot vibrate, as on an iPhone; Chrome, Edge and Samsung Internet on Android have it. Point (3)'s "a browser that accepts the call and does nothing" stays for any browser that does so; it names none.

### 15.19 Rewind and stamina

An addition; sections 1-14 do not have it. The rules are `src/systems/rewind_stamina.gd` (pure, unit-tested); the board does the rewind (`src/main/game_board.gd`, `rewind()`); the buttons are `src/ui/rewind_control.gd` in the HUD; the look is `src/ui/rewind_effect.gd`.

**Rewind.** While planning a wave, and only then (not during the replay, not after the level ended, not under the tutorial or a dialog), the player can go back.

- **Tap** (a press of the Rewind button or of the rewind key released at any time before the hold completes, that is before 0.7 s): back ONE wave. There is no "released early, nothing happened" zone: a press on the button or the key that is released always does something, so a player who presses slowly (tremor, a switch, a mouth stick) is never told that nothing was rewound. The board, the operators, the stock, the score, the stars, chaos, the collectors, the combos, the wave number, the hint state (hints used, the tier reached) and the attempt record are exactly what they were while the player planned the previous wave, at the moment its pulse was fired, with the operators as they were then. Not available while planning wave 1.
- **Hold** (the button or the key kept down for 0.7 s): back to the planning of WAVE 1, with the operators as they were when wave 1 was fired. This is not Restart, which clears the board and starts a new attempt. From 0.3 s on a bar fills along the bottom of the button, so the player sees the hold coming; releasing before it is full is a tap (one wave back).
- **Cancelling.** A pointer press is cancelled the way every button's is, by sliding off: the hold counts only while the press is still inside the button (its time starts again when the pointer comes back), the tap is taken from the button's own `pressed`, which exists only for a release inside, and a release outside does nothing. Focus leaving the Rewind button during Enter / Space on it cancels too. A release that gets lost must never turn into "to wave 1": the hold is cancelled when the window or the application loses focus, and a press of the rewind key is dropped as soon as the action is no longer pressed (`Input.is_action_pressed`) although no release arrived. A cancelled press rewinds nothing and says nothing.
- **Wave 2.** While wave 2 is planned, wave 1 IS one wave back. The tap, the hold and To wave 1 then do the same thing and cost the same 1; the cost on the To wave 1 button, both descriptions and the refusal text say 1 there.
- **Without holding.** Holding is never the only way: the neighbouring **To wave 1** button does the same with one activation, and is enabled whenever going to wave 1 is possible. Both buttons are at least 44 x 44 px. An activation that arrives without a press (a screen reader's click) counts as a tap.
- **Touch.** A long press on the Rewind button is its hold. The press belongs to the button and never reaches the grid, so it cannot start the board's own long press (remove operator, describe cell).

**Stamina.** A whole number from 0 to 3, kept in memory for as long as the game runs: it is not saved and not reset per level, and a new launch starts at 3. One wave back costs 1; back to wave 1 costs 2 (1 from wave 2, see above). With too little stamina the control is disabled and its description and tooltip say why ("Not enough stamina: a rewind costs 1, 0 of 3 left. ..."); the rewind key says the same on the status line, and so does a disabled button that is clicked, tapped or activated with Enter / Space (status line and announcer: touch has no tooltip). Stamina comes back by +1, up to 3, each time the player resolves a wave that is further than any wave of THAT LEVEL resolved before in this launch. The "furthest wave reached" mark is kept per level for the whole launch (a Dictionary in `RewindStamina`: level number -> furthest wave; never saved), so a given wave of a given level gives stamina back only once per launch. Stamina therefore cannot be farmed: rewinding and playing the same wave again gives nothing, restarting the level and playing its first waves again gives nothing, and leaving for another level and coming back gives nothing; only getting further than before on some level does. A wave reached with full stamina still counts as reached (nothing is banked). A restart or another level starts a new attempt, which only starts the count of rewinds for the result screen again: the stamina stays and the level's mark stays. Coming back from Settings continues the attempt. The live instance is `LevelManager.rewind_stamina`: an autoload that already exists outlives every board, and nothing writes it to disk.

**Mechanism.** The simulation stays pure and deterministic and knows nothing of the rewind. The board keeps the operator layout of every wave it fired (`_history`, the same record the Settings resume uses). A rewind to wave N builds a NEW `GameSession`, resolves the first N-1 recorded layouts on it without animation, puts the layout of wave N on the grid and swaps the new session in for the old one (`GameEvents.current_session` too). Nothing earned in an undone wave can survive, because the session that held it is discarded: score, stars, collected density, combos and the attempt record are rebuilt from the waves that still count. The hint state of each fired wave is recorded beside its layout and put back. Every view is then refreshed from the new session (score, star marks, combo goals, gauge and backdrop, wave readout and wave list, collectors, tray stock, path preview, cell descriptions, mistake markers), and the result banner of the undone wave is hidden. A perfect turn's flood of light that is still on the grid fades out over 0.2 s (`CrystalField.fade_out()`; the wave stands still while it fades, so the light only gets weaker) instead of being cut in one frame; under reduced motion and in high contrast, where the flood has no fill, it is removed at once. Time: the wave clock drops the records of the undone waves, the planning time of the wave returned to starts at 0, and on levels 21-25 its auto-pulse countdown starts again with its break and its full time. *(Amended 2026-12-01, 15.36: every level has the countdown, and it starts again with its full time; a wave returned to after wave 1 starts with its break, and a rewind to wave 1 has no break, as wave 1 never has one.)* The board refuses a rewind when its record does not match the session (the debug console resolved turns itself). The level verifier and the hint player do not use the board and are unchanged.

**Result screen.** The Breakdown shows "Rewinds used" with the number for the attempt when it is above 0 (`rewinds_used` in the navigate params, plain data). Rewinds change no score rule and no star.

**Look and sound.** For 0.5 s (the limit is 0.6 s) the outlines of the board plate and of every piece on it are drawn twice, shifted a few pixels left in the `accent` token and right in the `signal` token, faint, the shift and the alpha easing out to nothing, with four thin 1 px lines drifting up the board once. Only thin lines: no flash, no strobe, no full-screen colour, no shake, and no large area changes brightness. Under reduced motion and in high contrast there is no effect at all, only the state change and the announcement. The sound is a soft falling glide with a breath of band noise (`rewind` in `src/systems/audio_synth.gd`, 0.44 s, a glide and not a note, so it has no key), played at -17 dB against the pulse's -9 dB. Vibration (15.18): the event `rewind` is one soft pulse (20 ms on a phone; the light motor at 0.2 for 0.07 s), under the same caps and the same Off / Soft / Strong setting.

**Controls.** The HUD's rewind buttons cost the rail no height: they sit left of the Pulse button (1280x720 at every font scale, and the compact layout whenever the timer is above the Pulse button) or, at 960x540 at font scale 1.0 where the timer shares the Pulse button's row, in the button row before Settings, whose four text buttons then use 6 px side padding and 4 px gaps so the row stays one row. The stamina is ON the Rewind button: three pips (filled = a point of stamina, hollow with a rim = spent, never colour alone) and the number ("2 of 3"). Where the row has room (1280x720 at font scales up to 1.5) the button also shows the word "Rewind" and the rewind key as a keycap; elsewhere a rewind pictogram, with the key in the tooltip (as a keycap) and in the description. The To wave 1 button shows a skip-to-start pictogram and, under it, its cost: one stamina pip and the number (2; 1 while wave 2 is planned), so the price is on the button itself and is a shape and a digit, never colour alone. The rewind key is a rebindable action (`rewind_wave`, default B) and is listed with the others in Settings, Controls. Names and descriptions: "Rewind" / "Rewind one wave. Costs 1 stamina, 2 of 3 left. Hold, or use To wave 1, to go back to the first wave for 2." and "To wave 1" / "Goes back to the planning of wave 1 ... Costs 2 stamina, 2 of 3 left."; a disabled button starts its description with the reason, and says it on the status line and through the announcer when it is clicked or tapped. Every rewind is announced ("Rewound to wave 2 of 5. Stamina 1 of 3.") and written on the status line; stamina that comes back is announced with the wave's result ("Stamina back: 2 of 3."). `tests/ui/test_hud_layout_smoke.gd` checks the buttons on every level at 1280x720 and 960x540, at font scale 2.0, at 1024x600 and with the mistakes toggle. The debug console has `stamina [0-3]`.
- **Amendment (2026-11-28): icon rewind buttons.** From the simpler start (`docs/superpowers/specs/2026-11-27-simpler-start-design.md`, Icon buttons). This replaces the parts of **Controls** above that put a number and a keycap on the buttons. The Rewind button carries the rewind icon and the three stamina pips (filled against hollow, never colour alone), with the word "Rewind" (over the pips in the narrow form, beside the icon in the wide form); it draws no number and no keycap: the count ("2 of 3 left") and the key are in its tooltip (the key as a keycap) and its accessible description. The To wave 1 button is its icon alone: its cost (2; 1 while wave 2 is planned) is in its tooltip and accessible description, and a refused press says why on the status line and through the announcer. A touch player has no tooltip, so the price of To wave 1 is not on screen before the press; the pips on Rewind show what is left, and a press with too little stamina is refused and explained, never charged.

- **Amendment (2026-11-30): rewind placement.** From the first run, clean board design (Part B). The rewind control sits in the one control row (stacked) or the right wing's row (wings), after the tray; its press rules are unchanged. See 15.34.

### 15.20 Display names

An addition; it overrides every name in sections 1-15.19 wherever the PLAYER reads or hears it. The source of the names is the landing page (`docs/landing/index.html`). The rest of this document keeps the working names, which are now internal names only.

| Concept | Internal name (unchanged) | What the player reads and hears |
|---|---|---|
| The game | The Operator Matrix (this spec's file name, comments) | **Equilibrium**; subtitle "Quantum Equilibrium State of Notion" |
| Operator `+` | `adder`, `OpType.ADDER`, `adder.gd` | **Kin** (spoken "Kin, plus") |
| Operator `-` | `subtractor`, `OpType.SUBTRACTOR` | **Tide** ("Tide, minus") |
| Operator `*` | `multiplier`, `OpType.MULTIPLIER` | **Echo** ("Echo, times") |
| Operator `/` | `divider`, `OpType.DIVIDER` | **Prism** ("Prism, division") |
| Low end of the gauge | outcome `&"stasis"`, `stagnation_threshold` | **Basis**: the board is all order, and the level ends |
| High end of the gauge | outcome `&"overload"`, `overload_threshold` | **Overlord**: chaos rules, and the level ends |
| The middle band | `equilibrium_min` / `equilibrium_max` | **Equilibrium**: hold it to win |
| Worlds 1-5 | world index 1-5 | Superseded by 15.27: **Hum, Surge, Feedback, Undertow, Stillness** (`Names.WORLDS`). The earlier "Resonance" (World 3) and "Refraction" (World 4) are gone; "Resonance" is now a particle name. |

- **One source.** `src/systems/names.gd` (`Names`, pure, preloads only `I18n`) holds the title, the subtitle, the four operator names with their plurals ("Kin", "Tides", "Echoes", "Prisms"), signs and sign words, the three gauge names and the two ending clauses. `GameTypes.op_name()` and `OperatorBase.get_display_name()` ask it; a text that needs an article or the sign asks `Names.with_article()` / `signed()` / `signed_with_article()`; the middle band in a sentence is written in that sentence's own template around `Names.EQUILIBRIUM` ("above the %s zone"), so "zone" is translated with its sentence (15.22), and the two thresholds are `Names.gauge_ends()`. No other script spells a name in a string, and the guard test fails one that does.
- **Internal ids keep the working names.** File names, script paths, `GameTypes.OpType`, the level-file keys and `"type"` values (`adder`, `subtractor`, `multiplier`, `divider`), the outcomes `&"overload"` and `&"stasis"`, entropy keys, signals, save and settings keys, sound names and the debug console (its commands AND its output, through `GameTypes.op_id_name()` / `OperatorBase.get_id_name()`) do not change. Saves, settings and level files load as before. A display name is never used to build an id or a node name (the tray buttons are still `AdderButton` ...).
- **The sign stays.** Tray buttons, cells and the title screen keep the `+ - * /` pictograms. Written text that introduces or lists an operator keeps the sign in brackets ("Kin [+]", `Names.signed()`): the level intro that first names an operator, the tray tooltip, the Controls list ("Select Kin [+]"), the required-combo recipe and the advice on the result screen. Screen readers hear ONE scheme, the name and the sign as a word ("Kin, plus", "Tide, minus", "Echo, times", "Prism, division"; `Names.spoken()`): on the things that are operators (a tray button, a cell that holds one, `OperatorBase.describe()`), in the Controls rows (`KeyBindings.action_spoken_name()`, "Select Kin, plus") and in the required-combo description (`ComboGoals.recipe_spoken()`). A bracket or a bare sign is never handed to a screen reader: the announcer passes every announcement through `Names.spoken_text()` ("A Kin [+] sends" is heard as "A Kin, plus, sends"), and a description built from a written text (an opened result card) does the same. Announcements of an action use the name alone ("Kin placed on row 3, column 4").
- **Grammar.** Kin, Tide, Echo, Prism, Basis, Overlord and Equilibrium are names and always capitalised. Basis and Overlord name a state of the gauge: they are never verbs ("the grid overloads" is gone) and never a character (no "the Overlord"). The two endings that end a try are worded "Chaos reached Overlord" and "Order fell into Basis" (`Names.ENDING_OVERLORD`, `ENDING_BASIS`); the banners read the same clauses in capitals, "CHAOS REACHED OVERLORD" and "ORDER FELL INTO BASIS", never the bare name, which would read like someone arriving (the old "SYSTEM BREACH" is gone: nothing reads as an alarm). The plate's text is made smaller until it fits the board. The spoken reason of an unfinished level is one sentence with one capital ("Collector 1 got 0 of 3, combo Fragment-Gather-Resolve was not triggered, chaos ended outside the Equilibrium zone."; superseded by 15.27: it now starts "Observer 1 got 0 of 3, ...", the piece being an Observer). Articles follow the name: "a Kin", "a Tide", "an Echo", "a Prism".
- **Level files.** JSON texts (`name`, `intro`, `hint`, tutorial `caption`) cannot call `Names` and hold the names as written. In a caption the kind before the colon stays the id and the words after it are the display text: `[adder:Kin]`. Level 25 is named "Hold Equilibrium" (not the bare name: the game, world 5 and the band already carry it; superseded by 15.27: world 5 is now Stillness), and level 22 "High Water" (it was "Flood Tide", which now read as the operator). A level may carry an operator's name only when it is exactly that name and the level is about that operator (level 11, "Echo").
- **Where the gauge names are taught.** Overlord and Basis can end a level from level 7 on, so level 7's intro, where the gauge is introduced, names all three ("... inside the green band, Equilibrium. The two ends of the gauge lose the level at once: Overlord at the top, where chaos rules, and Basis at the bottom, where the board is all order."). Superseded by 15.27 and again by 15.39 (2026-12-01): level 7's intro now reads "End in Equilibrium: Overlord above and Basis below end the try." The quote above is kept as history; no player sees it. Level 19, where both ends come close, says so. A level that teaches the narrow band (21) speaks of ending above or below the band, not of the ends. The gauge's tooltip and its description give the three names with their numbers; the bars carry no labels (no room in the HUD rail at 960x540 and font scale 2.0), only the ticks.
- **Captions name the operator.** A combo caption lists the operators by name as the intro does ("[divider:Prism], [adder:Kin], [subtractor:Tide]: | combo x3"), and a text never points at an operator by the verb of its working name ("divide", "subtract") alone.
- **Worlds.** Superseded by 15.27 (2026-11-20): the world names are Hum, Surge, Feedback, Undertow and Stillness, and the text below is history. Worlds 3 and 4 were named after the working names' arithmetic; they are "Resonance" (what an Echo does) and "Refraction" (what a Prism does). Worlds 1, 2 and 5 keep "Accumulation", "Resolution" and "Equilibrium". The landing page names no worlds, so these two are a choice made here and easy to change (`LevelManager.WORLD_NAMES`).
- **The user folder.** Godot names the folder behind `user://` after `application/config/name`, so the rename moved it on desktop builds. `src/systems/legacy_user_data.gd` copies `save.cfg` and `settings.cfg` from the folder of the working name once, at startup, when the new folder has none (a copy, never an overwrite; nothing on the web and nothing in a headless run). The formats and keys are unchanged.
- **Guard.** `tests/unit/test_display_names.gd` fails on a working name (Adder, Subtractor, Multiplier, Divider, overload, stasis, Operator Matrix; whole words, any case) in the `Names` table, in every display-name function, in every text field of every level file, and in every sentence of the scripts under `src/` (not the debug tools and not the level-file validators, whose messages name the file keys for the level's author; the lower-case common noun "combo multiplier" of the score is allowed in scripts), and in every one-word string there that is written as a display form (a capital first letter, such as a heading or a banner; ids are lower-case). The old title is found across any separator ("Operator-Matrix"). It fails a script other than `names.gd` that types a display name in a string, a world named after the working names' arithmetic, a level name that repeats "Equilibrium" or misuses an operator's name, and a first gauge level whose intro does not name Overlord, Basis and Equilibrium. It also pins the internal ids above. `tests/unit/test_legacy_user_data.gd` covers the user folder.

### 15.21 Privacy and play data

An addition. The web version, hosted next to the early-tester landing page on one origin, can send how each attempt went to a test server, so the levels can be tuned from real play. It is opt-in, small, and can be deleted.

- **Only on the web, only after the question is answered.** Desktop builds never send, queue or write anything (`PlayTelemetry.is_web()`). The setting `SettingsManager.share_play_data` has four levels, in this order (`PlayReport.DETAIL_LEVELS`): `off` (the default), `counts` ("Level counts only"), `anonymous` ("Results only") and `detailed`; nothing is recorded or sent while it is `off`. Off is chosen only in Settings, Progress. On the web the title screen asks once, before anything is sent (`src/ui/play_data_consent.gd`): "Help test Equilibrium?", a short plain text that lists what each answer sends, field by field as `play_report.gd` sends it and the server stores it (level counts only: one anonymous count per finished level, with no id; results only: each level's result, stars, score, chaos, losses, waves, tries, hints, rewinds, times and date, the game version and the browser type, under a random number, never linked; detailed adds each wave's operators, where and which way, and what the wave collected and lost, linked to a landing page sign-up made in this browser), and three buttons of the same kind, size and weight, from least to most data: "Level counts only", "Share results only", "Share detailed play". None is drawn as the main one; the focus starts on "Level counts only", the least data, and Escape / back is "Level counts only". While it is open the title menu under it is disabled, out of the focus chain, and its handlers do nothing (godot-aria's HTML copy of a button can still emit `pressed` on the web). Every answer sets `play_data_asked`, so the question never returns; the setting stays in Settings, Progress ("Share play data": Off / Level counts only / Results only / Detailed). The dialog is a modal panel over the title: the focus stays among its three buttons, it announces itself, every button has a name and a description, and it fits 960x540 and 1280x720 at font scales 0.8-2.0 in both contrast modes without scrolling (`test_shell_smoke`, `screens/shots.gd` shot `title_consent`). Every text of this section (the question, its buttons and their descriptions, the Settings rows, help texts and status lines) is translated like any other (15.22); the game's title in the question stays as it is. A translation says exactly what the English says about what is sent, no more and no less, and must fit the same screens in every language (`screens/shots.gd -- --lang CODE`).
- **No identity.** The player is a random tester id (UUID v4, `SettingsManager.get_tester_id()`, made the first time it is needed and kept in `settings.cfg`, section `play_data`). Nothing else identifies the player: no name, no address, no free text. The server keeps, besides the attempts, the platform, a coarse browser family with a mobile flag (`user_agent_family`, for example "safari mobile"; never the full user agent, never the IP address) and the first and last time each tester id was seen; the dialog and the Settings text name the browser type. Reset progress gives a new tester id. Only "Share detailed play" links: when the landing page's sign-up left a token in this browser (`localStorage["equilibrium.signup_token"]`, so only a sign-up made in the same browser on the same origin), the game links the tester id to that sign-up once (`POST /api/testers/link`, which also stores the tester id in the sign-up row, so the admin view shows the contact next to that id's play data); that is the only link to a person, and the dialog, the Settings text and the landing page say so. "Results only" is never linked, not even later: turning sharing up to Detailed while the tester id is unlinked and has sent (or queued) attempts gives a new tester id before any link, and the queued results-only attempts keep the old, unlinked id; turning sharing down from Detailed while the id is linked gives a new tester id (queued attempts move to it). After "Delete my play data" the game does not link again until the player picks Detailed again, and the Delete text and its status line say so.
- **Level counts** (`counts` and above). At every level except `off`, each finished level sends one count as a keepalive `POST /api/events/count` on the page's own origin: exactly `{level (1-25), outcome (win / overload / stasis / incomplete), stars (0-3), first_win (bool), build}`. The server adds the UTC day and keeps only an aggregate (table `level_counts(day, build, level, outcome, stars, first_win, n)`); it never keeps a row per count, an address or a time finer than the day. The body has no tester id, no time and no browser type, and the endpoint answers 204 behind the edge secret. A count is never queued and never retried, and only the web build sends it. At `counts` no attempt is queued or sent and nothing is linked; moving down to `counts` empties the queue and unlinks. Counts carry no number, so they cannot be found or deleted, and "Delete my play data" does not touch them; the dialog, the Settings text and the landing page say so. The admin reads them with `GET /admin/counts?build=&from=&to=` and `scripts/report.mjs counts`. The hosting services (Cloudflare, Railway) keep their usual short-lived request logs; the landing page says so.
- **What one attempt holds** (`src/systems/play_report.gd`, pure): a client id, the level, the attempt number on that level (`SaveManager.note_attempt()`, counted on every finish, cleared by Reset progress), the outcome (`win`, `overload`, `stasis`, `incomplete`; the internal ids), stars, score, turns played and total, final chaos (null without entropy), hints and rewinds used, particles lost, total / planning / replay times (rounded to 0.01 s) and the finish time. "Detailed" adds per wave: the layout (operator type, cell, direction index), collected, lost, chaos after the wave and the losses merged by reason and cell, capped (40 waves, 64 placements, 30 loss rows). "Results only" never carries the per-wave part.
- **Sending** (`src/systems/play_telemetry.gd`, a child "PlayTelemetry" of Main): each finished attempt (`GameEvents.level_finished`) joins a queue of at most 50 in `user://telemetry_queue.json` and is sent with `fetch(..., {keepalive})` to `POST /api/events/attempt` on the page's own origin, at most 20 per request and well under the server's 256 KB cap. A 200 removes them; a 413, or a 400 for one attempt, drops it; a 400 for a batch sends each of its attempts again on its own, so one bad attempt cannot throw away the rest; anything else keeps them for the next start of a level or the next launch. Turning sharing off empties the queue; turning it down to Results only strips the per-wave part from what is queued; a batch already on its way still arrives, and the status line says so. Every tester id that went to the server is remembered in the queue file, so a delete reaches ids from before a Reset progress. Each batch names its build: `application/config/version` in project.godot, raised for each test build. The simulation knows nothing of this.
- **Delete my play data.** Settings, Progress has a "Delete my play data" button. It asks first (the same in-place question as Reset progress: "Yes, delete it" / Cancel, the focus on Cancel, Escape cancels). On the web it empties the queue, gives a new tester id at once (an attempt finished meanwhile goes under the new id), and sends `DELETE /api/testers/<id>` for every tester id this browser sent; an id is forgotten on 2xx and kept for the next try otherwise. A request for a deleted id that answers or times out after the DELETE (a batch already on its way) triggers the DELETE again, so it cannot bring the tester back. The status line reports the answer and that sharing goes on as chosen, and the focus moves to the Share option. The button is there on every platform; off the web it is disabled and its row says that only the web version collects play data.
- **Extended by 15.28.** At "Detailed" under the Detailed text version 2 an attempt also carries the path of the attempt (every board action with its time, the interface context, per-wave times, `first_win`); Results only and Detailed need a "Yes" to "Are you 16 or older?"; play data under a tester number is kept 3 months, then deleted, and Detailed play under the new text is first added to public totals. 15.28 overrides this section where they differ.
- **Tests.** `tests/unit/test_play_report.gd` and `tests/unit/test_play_telemetry.gd` (a recorder platform: no test sends anything); `test_settings_tabs_smoke` covers the Progress rows and the delete flow (web behaviour forced with `PlayTelemetry.web_override = 1`), `test_shell_smoke` the question.
- **Amendment (2026-11-30): "Not now" and the attempt number.** From the first run, clean board design (Part A, items 6 and 7). The title's card gains a fourth equal button, "Not now", which has the focus and answers Escape; it stores nothing but its own counter, sharing stays `off` and nothing is sent. The question therefore no longer "never returns": it returns on the next launch, at most twice; after that it is only in Settings, Progress. The attempt number (`SaveManager.note_attempt()`) is game state, not sent at `off`, and is counted on every finish, also before the answer. See 15.37.

### 15.22 Languages

An addition; sections 1-14 assume English only. The game can be played in seven languages. The rules are `src/systems/i18n.gd` (`I18n`, pure, works without the scene tree); the picker is `src/ui/language_picker.gd`, its flags `src/ui/language_flags.gd`; the catalogs are `locale/<code>.json`.

- **The languages.** In the picker's order (the author's, 2026-11-19): Romansh (`rm`, Rumantsch Grischun), Dutch (`nl`), Polish (`pl`), Ukrainian (`uk`), English (`en`), Hebrew (`he`), Russian (`ru`). Ukrainian was added on 2026-11-20 between Polish and English (the author's ruling). `I18n.LANGUAGES` holds that order; it decides nothing else (a new player still gets English or the browser's language). Each language is named in its own language ("Nederlands", "עברית", "Українська", "Rumantsch") wherever it is offered, whatever language is active, so a speaker finds their own.
- **Flags.** Each language is shown as a flag, drawn in code (polygons clipped to the tile, 3:2): no emoji, no font glyph, no image, so it looks the same on every platform and on the web. English: the United Kingdom; Dutch: the Netherlands; Hebrew: Israel; Russian: Russia; Polish: Poland; Ukrainian: Ukraine (blue over yellow); Romansh: Switzerland (Romansh is a national language of Switzerland and has no flag of its own; the red field fills the tile and the cross keeps the proportions of the square flag). Flag colours are the countries' official colours. They are picture content like the operator colours, not UI tokens, and do not change in high contrast or a colour-blind mode. A flag never carries meaning alone: its button's accessible name is "Language: " in the active language followed by the language's own name ("Taal: Русский"), so a screen reader says what the button is for and which language it offers; its tooltip is the language's own name, and its description says whether it is the active language. The picker itself is named "Language". The active flag has a thicker `text.primary` rim and a lit LED bar under it, a shape and not only a colour. Every flag is a real button of at least 44 x 44 px, reached with Tab and the arrow keys and pressed with Confirm.
- **Where the picker is.** Three places, the same seven flags:
  - **Title screen:** a language bar centred at the bottom edge, outside the menu panel, one row, flags at least 44 x 44. Folded it is one button, the active flag with a small upward mark; a tap, click or Confirm opens the seven flags in place (not a popup), with the focus on the active flag; picking a flag switches the language and the title comes back with the bar folded and the focus on it. It opens by itself on the first title of a launch and folds after 4 seconds (once per launch, a static flag; the title reopening after a language change, Settings or level select starts folded). The 4 seconds wait while a bar button has the focus or the pointer, so a fold never pulls the focus from a keyboard or screen-reader player; folding by itself leaves the focus where it is. Opening fades in over `MOTION_FAST`, not under reduced motion or high contrast; folding is immediate. Down from the bottom of the menu (Quit, the secondary row, or the browser note's Dismiss) reaches the bar, Up from the bar goes back; Escape folds an open bar. The panel's bottom margin and the browser note keep above the bar, so both fit 960x540 at font scale 2.0, open or folded; all seven flags of the open bar also fit an upright phone window (390x664). The bar keeps its order in Hebrew too. The play data question (15.21) blocks it with the menu, folded or open, and the 4 seconds wait while it is open (on the web the question comes on the first title of a launch, over the open bar; amended by 15.37), so the player still sees the seven flags after answering.
  - **Game HUD:** one flag button (the active language, with a small chevron) at the right end of the title row, beside the level title and the score, so its 44 px target makes the info block no taller (`TitleRow` holds `TitleColumn`, title over score, and the button). It opens a popup with the seven flags, the focus on the active one. Escape or a click outside closes it without a change and puts the focus back on the button.
  - **Settings, Display tab:** the "Language" row ("The language of every text and announcement."), the seven flags in a row. Each flag is a focus stop with its own ring; Left/Right walk the flags (wrapping; Right moves to the flag drawn on the right, see "Right to left"), Up/Down leave the row from any flag, Tab passes all seven; the active flag is the row's stop. The Display tab keeps the compact layout's fit (15.16) with the row in it.
- **What a change does.** Choosing a flag calls `SettingsManager.set_language()`, which applies the language at once (`I18n.apply()`) and saves it. Texts that equal a catalog key change by themselves (the engine translates them), but composed texts were made in the old language, so Main opens the current screen again with the same params (`main.gd`, `_reload_for_language()`). A screen that holds state it would lose gives its own params (`reload_params()`): the board gives its resume state, as for Settings (15.19), so the level comes back on the same wave with the same placed operators, score and stamina; a replay running at that moment is skipped to its end first. The mistake markers of "Retry and show my mistakes" (15.11) come back too, and their notes are written again in the new language: the result screen hands the board the attempt record with the markers, and the board analyses it again when the language of the notes is not the active one. When the level has ended (a change during the last wave's replay, or while the end banner shows), the attempt is already over and recorded, so the board does not come back: `reload_params()` returns `{"screen": &"level_complete", "params": ...}` and Main opens that attempt's result screen in the new language. While the HUD's popup is open the wave's time stands still (`WavePacer.HOLD_LANGUAGE`, 15.14), so choosing a language never costs time. Then the focus goes back on the picker the player used (`focus_language_picker()`: the title's active flag, the HUD's button, Settings on the Display tab with the focus on the new active flag), and the change is announced in the new language ("Language: Nederlands"). Choosing the active language again reloads nothing, but it counts as a choice and is stored.
- **Default.** Until the player picks a language, the game follows the system: the browser's language on the web (`navigator.language`), the OS locale in an exported build (`I18n.language_for_locale()`: "nl_BE" is Dutch, "iw" is the old code for Hebrew). Once the player picks one it is stored in `settings.cfg` (section `accessibility`, key `language`) and the system is no longer asked. The editor binary, which runs the tests, always starts in English, so no test depends on the machine.
- **English is the key.** The game is written in English and the English text is the catalog key: a catalog maps an English text to its translation. A text with no translation stays English, so a language with gaps still shows every screen, and a missing or broken catalog leaves that language in English with a warning, never an error. Code and tests keep English literals. A text reaches the screen translated one of two ways: a static control `text` that keeps the English source and is drawn translated by the engine (auto translate), or a text the code translates with `I18n.t()` before it assigns it (every composed text). The engine also runs over an already translated text; that is harmless as long as no translation is itself another key with a different translation, and the catalog test fails a catalog where one is.
- **Templates before filling.** Code that composes a text translates the template first and fills it afterwards: `I18n.t("Wave %d of %d") % [n, total]`. A filled text ("Wave 3 of 5") is never a key. The same for key tokens: the template with `{key:ACTION}` is translated, then expanded. A sentence is one key, never glued from fragments, so every language can build it its own way. Lists ("Red, Blue and Green", "X, Delete or Backspace") are joined in one place, `I18n.join_list()`, with the templates "%s and %s" / "%s or %s". A key with no words ("%s, %s", "%s: %s") is not allowed, because one translation would serve every use of it: two uses that share an English text but may need different words or punctuation get keys of their own, with a note in brackets at the end ("%s, %s (list of reasons)", "%s, %s (operator name, sign word)"), shown with `I18n.t_noted()`, which falls back to the English text without the note. Numbers the player reads are grouped the language's way (`I18n.group_digits()`: "1,240", "1.240" in Dutch, "1 240" with a no-break space in Russian, Polish and Ukrainian, "1'240" in Romansh).
- **Plurals.** A text with a count uses `I18n.tn(singular, plural, n) % n`. The catalog key is the English plural; its value is a list of the language's plural forms (CLDR integer rules, `I18n.plural_index()`): two for Dutch, Hebrew and Romansh (one, other), three for Russian, Polish and Ukrainian (one, few, many: 1, 2-4, 5 and more, with the teens and Polish's "only 1 is one" rules; Ukrainian follows the Russian rule).
- **Level texts.** A level's `name`, `intro`, `hint` and each tutorial step's `caption` and `alt` are catalog keys too, read from the level files. Code shows them with `I18n.t_data()`, the same lookup under a separate name so that the catalog tool reads those texts from the level files and not from the call.
- **What stays untranslated.** The display names of 15.20 are proper names and stay in every language: Kin, Tide, Echo, Prism, Basis, Overlord, Equilibrium, the game title and subtitle (a language may add a grammatical prefix: Hebrew writes ב־Kin). Words around them are translated, among them "the Equilibrium zone" as one phrase. Key legends printed on the key itself (Enter, Tab, Escape, Shift, Ctrl, F5, letters and digits) stay as they are; keys that are described rather than printed (Up arrow, Space, Comma, Keypad 3) are words of the language (`KeyBindings.KEY_NAMES` and `KEY_WORDS`). Tokens (`{key:ACTION}`, `[KIND:words]`), format placeholders (`%d`, `%s`, `%.1f`, `%%`) and BBCode tags must survive a translation unchanged; the catalog test fails one that loses or adds any. The debug tools stay English. Internal ids never change (15.20).
- **Right to left.** Hebrew is written right to left. The window's root follows the locale, so menus, settings, the result screen, the HUD rail's content, the banner and the flash, the dialog panels and the tutorial's panel mirror. Some things are pinned left to right because their order is meaning, not reading: the board itself (the grid stays left, the HUD rail right, rows and columns keep their numbers), the tutorial's demo stage, the operator tray (operators keep their key order 1 to 4), the title's operator tiles, and the title's language bar. The arrow keys follow what is drawn, not the order in the code: in a mirrored row Right moves to the control on the right (the previous one in the row's order), on the level select cards, the tab bars of Settings and the result screen, the Settings flags, the HUD popup's flags and every row Main links (`Main.link_row()`); Godot does not swap explicit focus neighbours by itself.
- **Fonts.** Space Grotesk has no Cyrillic and neither of the two fonts has Hebrew, so the text font has two Noto Sans fallbacks, cut down to those scripts, variable on the weight axis (`UiStyle.FONT_FALLBACK_PATHS`; OFL texts beside them), so a fallback glyph has the weight of the text around it. The Cyrillic fallback covers Ukrainian's own letters (і, ї, є, ґ and the apostrophe) as well as Russian's. Their vertical metrics are set to Space Grotesk's (ascent 984, descent 292 per 1000): a font's line height is the largest of its fallbacks', and Noto's taller ascent would make every line in every language 1-2 px taller and break the fits of 15.16.
- **Drafts.** Every non-English catalog was drafted by machine and carries `"_status": "draft: ..."` at the top until a native speaker has checked it; `_language`, `_notes` and `_glossary` keys (all `_`-prefixed keys are comments, as in level files) record the choices made (formal or informal address, how names take grammar). The draft mark changes nothing in the game. The play data texts (15.21) are translated like the rest; their drafts were held to the English sentence by sentence (what each level sends, that level counts carry no number and cannot be traced or deleted, that only Detailed is linked), and a change to what is sent changes the English and every catalog together.
- **Tools and tests.** `tests/i18n_catalog.gd` finds every text the game translates: the literal of each `I18n.t()` / `t_noted()` / `tn()` call, every string of a `const` named in the call (also through a preloaded alias), and the level files' texts; a call it cannot resolve is reported with its file and line. `tests/i18n_extract.gd` prints the counts, the unresolved calls and, per language, what is missing, stale or broken (`--write` writes the key list `locale/_template.json`, `--todo CODE` the missing keys as `locale/_todo_CODE.json`, `--prune` drops stale keys; the `_` files are git-ignored). `tests/unit/test_i18n.gd` fails an unresolved call, a catalog that misses a key or breaks a token, a translation that is another key with another translation, a key with no words, and plural lists of the wrong length. `tests/i18n_pseudo.gd` turns every key K into "‹K›", switches the game to it through the title's picker and walks about 73 states (menus, every settings tab, levels on the board with tutorials, hints, replay and rewind, the HUD popup, results), reporting every visible or spoken text with English outside ‹ ›; `--rtl` does the same in Hebrew's direction, `--size 960x540` in the compact layout. `tests/ui/test_language_smoke.gd` drives the three pickers with the keyboard through the real Main. `screens/shots.gd -- --lang CODE` measures (and draws) every screen in a language.
- **Screen readers on the web.** The page's language follows the game's (`<html lang>`, set by `I18n.apply()`), and the live region of the announcer carries the language of each announcement, so a screen reader reads Hebrew or Russian with the right voice.
- **Web export.** The catalogs are JSON, which Godot does not export by itself: the Web preset's include filter names `locale/*.json` (beside the level files) and its exclude filter leaves out `locale/_*` (the tool output).
- **Known limits.** GDScript's `%` fills placeholders in the English order, so a translation cannot reorder the slots of a template. The particle phrase is therefore not a template: each type has its own key ("Red circle", "Blue square", "Green triangle", "Yellow diamond"), so every language writes colour and shape in its own order and agreement. Positional placeholders could be added by a later change. A system language that is not one of the seven falls back to English (a Ukrainian system or browser, `uk` / `uk-UA`, now gets Ukrainian); whether some should map to a neighbour (Belarusian, Swiss German, Yiddish) is open (a TODO in `I18n.language_for_locale()` awaits the author's decision).
- **Amendment (2026-11-30): the language bar's first show.** From the first run, clean board design (Part A, item 9). A save with no star goes to level 1 before the title, so the bar's first show, and the play data question, come on the first title of a launch (after level 1 for a new player). See 15.37.

### 15.23 Key hints on touch-only devices

An addition. On a phone or tablet with no keyboard, keycaps and "press R" texts name keys the player does not have. They are hidden there until the player presses a key.

- **One rule, one place.** `src/ui/key_hints.gd` (`KeyHints`, pure `RefCounted`, `KeyHints.shared()` is the one instance) decides. Key hints are hidden only while the device is touch-only and no physical key has been pressed in this launch. Touch-only on the web: the media query `(any-pointer: fine)` does not match and `(pointer: coarse)` matches (a tablet with a trackpad or a mouse is not touch-only). Natively: `OS.has_feature("mobile")`. Main asks once at start and feeds every input event, from a node kept as the root's last child so that a key a screen consumes in its own `_input()` (the tutorial's arrows, Ctrl+Tab) still counts: a physical key press (not an echo; a key with no keycode, as some virtual keyboards send, does not count) or a gamepad button press shows the hints for the rest of the launch and emits `changed` once. Tests force the device with the static `KeyHints.touch_override` (1 touch-only, 0 not) and put it back to -1.
- **What hides.** Every keycap: a button's cap (`Keycap.set_button_key()` keeps the meta and gives no icon), drawn caps (`Keycap.draw_cap()` draws nothing; the operator tray draws no number), caps in rich text (`Keycap.fill_rich_text()` writes the words only), and the "Shortcut: ..." sentence of a tooltip (Keycap shows the plain tooltip as the caller gave it, so each caller leaves that sentence out of the plain text while `Keycap.hints_shown()` is false: the HUD, the tray, the rewind control, the tutorial; a settings tab's tooltip is its name). The title's key hint line, the settings key hint line, the result screen's Ctrl+Tab hint and its cue keycaps (it opens at key hint strength 0 whatever the input mode), and the settings Controls tab (its button; Ctrl+Tab and the arrows skip it; a remembered Controls tab opens Display). The board's status texts are written in their key-free forms ("Tap an empty cell to place it." without "(R turns it)"); the status line's accessible name keeps the keyed form. Intro and hint dialogs keep their text and show no cap.
- **Tutorial captions.** A tutorial step whose caption names a key gives a `caption_touch`: the same picture in words with no key token and the same number of `|` parts ("Tap a cell" for "Tap a cell, or {key:ui_accept}"). It is shown instead of the caption while key hints are hidden; the caption is still what the step says aloud. `TutorialData` warns when a keyed caption has none and fails one that names a key or has another number of parts; `test_tutorial.gd` checks it against its demo like the caption, and it is a catalog key like the caption (15.22).
- **Touch help on the board** (2026-11-19). The gestures are unchanged (tap an operator to select it, tap it again to turn it, hold 0.5 s to remove it, drag to move it); what was missing was saying so. While key hints are hidden, a selected operator's status reads "%s selected. Tap again to turn, hold to remove, drag to move." (all five catalogs). While a finger holds an operator, a ring around its cell (`GameBoard.hold_ring_progress()`, drawn on the Overlay: a `line.control` track and a `text.primary` arc from the top, no glow) appears after `HOLD_RING_DELAY` (0.15 s, so a quick tap shows nothing) and fills over the rest of the 0.5 s, eased out; under reduced motion it still fills, linearly (it is progress, not decoration). It is gone on release, after the drag threshold or `TAP_SLOP`, on an empty cell, outside planning and once the hold has removed the operator. A level-1 tutorial step and a one-time touch overlay were considered and left out: the status line is read on every selection, and the ring teaches the hold by being seen.
- **What stays.** Every screen-reader text (accessible names and descriptions, announcements, the spoken status and hint) still names the keys: a screen-reader user on a phone may have a keyboard, and the words cost nothing on screen. Two follow from hiding: the title's hidden key hint line is said at the end of the title's entry announcement instead, and the settings tab names count the shown tabs ("Progress, tab 5 of 5" while Controls is hidden), as does the tab readout. The desktop and the layout with keys are unchanged; the simulation knows nothing of this.
- **Coming back.** On `KeyHints.changed` every cap restores itself (each button's cap holds a weak reference to its button), and the HUD, the tray, the board status, the title, settings, the tutorial and the result screen refresh their texts.
- **Tests.** `tests/unit/test_key_hints.gd`, `test_keycap.gd`, `test_tutorial.gd`; `tests/ui/test_touch_hints_smoke.gd` (the HUD, tray, tutorial, title, settings, result screen and splash with the override on, at 1280x720 and 960x540, and a real key press bringing the hints back on each of them without reopening it, including a key the screen consumes; and the touch status line and the hold ring on level 1, driven through the board's `_process(delta)`); `screens/shots.gd -- --touch` measures every screen that way.
- **Amendment (2026-12-17, owner): touch help under the tap cycle.** The gestures are the tap cycle (13.2 as amended). A current piece's status line on a touch phone reads "Tap to turn. After up, a tap takes it away. Drag to move." (with key hints: "Tap or press R to turn. After up, a tap takes it away. Drag to move, X to remove."); the hold still removes and its ring still fills over the hold, but no line teaches it. Spoken texts keep their keys: a ready Observer's name ends "ready: tap or press Enter to pulse.", and "No Kin left. After up, a tap takes one away." adds the remove key when spoken. Level 14 carries the touch caption that `test_touch_hints_smoke` opens. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** Touch only is `(pointer: coarse)` alone: a phone with a pen is a touch phone. The touch line about turning and dragging is replaced by the planning line (15.42, Touch only; What the board writes).

### 15.24 Sound on phones

An addition (2026-11-19, from testing on an iPhone). iOS Safari plays Web Audio as "ambient" sound, which the ring/silent switch mutes, so on a phone set to silent the game made no sound at all.

- **Ruling.** The game plays on silent. The Web preset's `html/head_include` (export_presets.cfg; the godot-aria shell is an addon and is not edited) carries one inline script that sets `navigator.audioSession.type = "playback"` when the browser has `navigator.audioSession` (Safari 16.4 and later; every other browser lacks it and is left alone). It runs in the page head, before the engine makes its AudioContext, inside try/catch, so it can never stop the game loading. The site's `/play/` policy allows inline scripts.
- **Cost.** Playback audio pauses other audio the player has playing (a music app) once the game's sound starts.
- **Left out.** A silent looping `<audio>` element started on the first touch also works on iOS older than 16.4, but it puts media controls on the lock screen and adds a media element to a page that has none. Revisit only if a tester on old iOS reports silence. Setting the session from GDScript through `JavaScriptBridge` was left out too: it runs after the AudioContext exists and outside the touch.
- **Tests.** `tests/unit/test_web_preset.gd` reads the preset and fails when the guarded line is missing. The effect itself needs a real iPhone; a tester checks it after each change here.

### 15.25 Portrait layout

An addition (2026-11-19, from testing on an iPhone held upright). Full design: `docs/superpowers/specs/2026-11-19-portrait-layout-design.md`; sizes and sketch: visual style document, section 7.2. Landscape (15.16) is unchanged.

- **The form.** A window is portrait when its height is at least 1.15 times its width (`UiStyle.PORTRAIT_ENTER_RATIO`), and landscape again when its width is at least its height; in between it keeps the form it has (`UiStyle.is_portrait(view, was_portrait)`), so Safari's sliding toolbar or a near-square desktop window never flips it. Main keeps the form and publishes it as `UiStyle.portrait_form()`. Upright the window is laid out at its own width in points (1 logical px = 1 CSS px) from 360 to 600 wide; narrower than 360 or shorter than 560 it is scaled down to at least 360×560, wider than 600 scaled up from a 600-wide base (`content_base_size(..., portrait)`). `is_compact()` is true upright. The PWA orientation is "any".
- **A flip reopens the screen.** When the form changes, Main reopens the current screen with its `reload_params()` (the contract of a language change, 15.22) and then calls its `focus_default()`. A size change within one form only re-fits: no reload, the focus stays. A flip waits while the board replays a turn, shows its end banner, or a pointer press, hold, drag or rewind hold is down (`GameBoard.layout_flip_blocked()`); the old form's base keeps re-fitting meanwhile, and the flip happens once it is over, so a replay is never skipped and a hold never removes or rewinds half-way. The rewind control does not move between HUD rows while it is pressed; it moves on release. Kept: the board's resume state (waves, layouts, timers, hint marks, mistake markers) plus the open tutorial step, the result screen's open tab, the Settings tab, the play data question until it is answered. Closed: confirmations, the hint panel, the HUD language popup, flipped mistake cards.
- **Board screen.** An info strip on top (`HUD/InfoStrip`, scrolls inside itself), the board, and a control panel at the bottom (`HUD/ControlPanel`: status line, tray, edit row with rewind, buttons, Pulse the largest at the bottom right, bottom left in right to left). The board stays left to right and the vertical split is never mirrored. Give-way order: the strip shrinks to two lines and scrolls; the board narrows (cell `floor(min(w / cols, h / rows))`, floor `PORTRAIT_MIN_CELL` 24 px); only at font scales above 1.0 the whole board screen scrolls as one page (`PageScroll`). Pulse and the tray are never in a region that scrolls on its own. The gauge (levels 7+) is one thin bar with the prediction diamond and the arrow (`EntropyGauge.thin`), same announcements. The banner sits over the board; dialogs and popups are at most the window width less 32 px; the tutorial panel may cover the strip and the panel (`top_margin` / `bottom_margin`), and at large font scales its buttons drop their keycaps and a step without a demo gets a shorter name tag.
- **Menus.** The title menu is at most 360 px wide and the language bar fits; the play data question's body scrolls; level select shows as many card columns as fit (2 at 390); Settings puts a row's control under its text and wraps the tab bar to two lines; the result screen stacks the outcome above the tabs, the main button full width. Every wrapped row moves by visual line with Up / Down and along the line with Left / Right, mirrored in right to left (`Main.link_lines()`). *Amended 2026-12-29:* the Settings tab bar is the one exception: for the keys it is one row however it is drawn (`Main.link_row()`), because its spoken help says "Left arrow and Right arrow move along the tabs. Down arrow or Tab enters the page."
- **Required.** At font scale 1.0 no page scroll at 360×560 and up; targets at least 44 px and text at least 12 px; cells at least 44 px on levels 1-12 and 28 px on all levels at 390×664. Screen-reader texts never change with the form.
- **Tests.** Portrait sizes 390×664, 360×560, 430×740 and 768×1024. `tests/unit/test_ui_style.gd` (hysteresis, base size), the portrait passes of the HUD layout, menus, settings, result, splash, language, touch hints, hint and atmosphere smokes, `screens/shots.gd -- --size` at each portrait size (also `--touch` and `--lang he`), `i18n_pseudo.gd -- --size 390x664` (also `--rtl`), and `tests/ui/test_rotation_smoke.gd` (flips mid-wave, during a replay, the end banner, a held operator and a held rewind, on the result screen, in Settings, in a tutorial step and on the play data question; a toolbar slide that does not reload).
- **Amendment (2026-11-21): the info strip shows all of itself.** From testing on a phone: the two-line strip hid the wave readout's detail, the score and the goals, and "scrolls inside itself" could not be seen. Supersedes the first step of the give-way order above (and give-way item 1 of the portrait design document). At font scale 1.0 the strip shows ALL of its content with no inner scrolling and nothing cut (the level line, the wave readout, the wave list, the score with its star marks, the thin gauge on levels 7+, the combo goals, the Observers' progress and the language button), and **the board gives way instead**, within floors: cells of at least 44 px on levels 1-12 and 28 px on all levels at 390×664 and larger phones; `PORTRAIT_MIN_CELL` 24 px on phones smaller than 375×640 (360×560). The board's top and bottom margins go first. Only where the whole strip would still push the cell under its floor do the strip's last lines scroll inside it (the fallback, its bar shown); above font scale 1.0 the page scroll stays the last step. Targets stay 44 px, text 12 px. Measured at font scale 1.0 (levels 1, 7, 13, 21 and 25; English, Romansh, Russian, Hebrew; with key hints and as on a touch phone; `tests/ui/test_hud_layout_smoke.gd` prints the list): 32 of the 160 cases fall back (49 before the HUD's round icon buttons of the simpler start, 2026-11-30, made the control panel shorter). At 430×740 everything fits. At 402×679 and 390×664 level 25 falls back; at 360×560 levels 21 and 25. Level 1 fits everywhere. The status line's second line (the touch help "Tap again to turn, hold to remove, drag to move" needs it) never costs a whole strip a line: on a touch phone the board gives way for it down to its floor on levels 1-12 (44 px, a touch target) and down to 24 px on later levels, and a strip that already scrolls gives it one more line; with key hints it is taken only where it costs no cell. **Order, by meaning and width:** the first line is the level line over the wave readout with the language button beside both (where the player is); then, in a flow where short parts share a line, the wave list (what comes next), the score with its star marks (how it goes), the thin gauge, the combo goals and the Observers' rows (the goals). The readout beside the level line saves a line on every level; in the flow it is 250-270 px wide and shares no line. **Look:** the strip is the first slice of Dark Stage Phase 2 (style doc section 8): no bordered rail box behind it, a calm backing (`UiStyle.calm_box()`, a `CalmShadeBox`: a soft dark shade whose edge and round corners fade out within its padding, never bordered), the language button a black-glass pill (`UiStyle.pill_box()`), wave pips, star marks and LEDs lit in `light.solus`, and focus the `focus.ring` ring with a `focus.gap`, drawn only for keyboard focus (a tap leaves no ring and never scrolls the strip). The landscape rail takes the same colours; its layout and its fit at 1280×720 and 960×540 do not change.
- **Amendment (2026-11-22): upright tablets, "board first".** From testing on iPads. Supersedes "wider than 600 scaled up from a 600-wide base" in *The form*. An upright window wider than 600 points is laid out at its real width with the scale capped at 1.15 (`UiStyle.PORTRAIT_TABLET_SCALE`, `UiStyle.portrait_scale()`): 768×1024 is laid out at 668×890, 820×1180 at 713×1026, 834×1194 at 725×1038, 1024×1366 at 890×1188 (601×900 stays 600 wide, 700×1000 is 609×870). The info strip spreads across the width as it is (its parts share lines). The control panel uses the width to be shorter: the tray and the edit row share one line where they fit, and the rewind buttons move to the last row before Settings when that alone makes them fit and the last row still fits beside Pulse; the last row keeps Pulse at the bottom right, at most 220 points wide (`Hud.TABLET_PULSE_MAX`; 253 px at 1024×1366; a longer label keeps its own width), and its other buttons share the room left. The shared line follows the reading direction (right to left: the tray on the right, the edit row on the left, as Pulse moves to the left). The mistakes toggle goes to the strip's top line when that makes the panel shorter with the shared line counted, so showing it does not cost the shared line. The board comes first: its cell grows with the width (104 px × width / 600 at most) and the grid keeps 0.45 cell free on each side for its edge marks. **Unchanged:** phones (portrait width 360-600) are laid out exactly as before, `STRIP_FALLBACKS` and every portrait phone test stay as they are. Tests: `tests/unit/test_ui_style.gd` (bases and edges), the upright tablet pass of `tests/ui/test_hud_layout_smoke.gd` (the bases of 768×1024, 820×1180, 834×1194, 1024×1366, 601×900, 700×1000; levels 1, 7, 13, 21, 25: every portrait rule, the shared line, the clearance, Pulse's width; at 768×1024 also with the mistakes toggle and in Hebrew) and `screens/shots.gd -- --size` at each size.
- **Amendment (2026-11-28): Pulse is one row on phones.** From the simpler start (`docs/superpowers/specs/2026-11-27-simpler-start-design.md`, Icon buttons). On a phone (portrait width 360-600) Pulse is one row high at its own minimum height, not the height of its row (up to 272 px at font scale 2.0), and is at most `Hud.TABLET_PULSE_MAX` wide like a tablet's; its label is the play icon with "Pulse", the icon alone on phones narrower than 400 points. Menu, Restart, Settings, Hint, Tutorial, Rotate and Remove are round 44 px icon buttons, which makes the control panel shorter (`STRIP_FALLBACKS`: 32 cases, measured again). Tablets and the landscape rail keep their layout.

- **Amendment (2026-11-30): phones old to new.** From the first run, clean board design (Part C). The info strip, the control panel, the tablet panel and their fallbacks (`STRIP_FALLBACKS`, `CUE_CUT`) are gone: upright is the stacked arrangement of 15.34 from 320 wide, with the floors and the small-phone rule of 15.35, and a phone held sideways is its own form. See 15.34 and 15.35.
- **Amendment (2026-12-01): no page scroll on levels 18, 23 and 25 (owner, "Allow 24-25 px cells").** Upright, after the cell has given way to its floor, six rescue steps come before the page scrolls: the bare tray tiles beside Pulse (tiles down to 53 px wide, their own 8 px gap, Pulse at least 96 px), the score's gain under the score, 6 px line and row gaps, the combo goals in the corner row (after Levels in the Tab order), a 10 px gauge line (no words; the bar 5 px, the prediction diamond on it, all inside the line) with 8 px top and bottom edges, and last, on levels 13-25 only, the cell down to 24 px. They are kept only when together they end the scroll; otherwise the layout is as before. At font scale 1.0 this ends the page scroll of level 25 at 390x664 and 402x679, levels 18, 23 and 25 at 360x664, and levels 11, 18, 23 and 25 at 375x635 (also level 13 at 360x560 and 375x553, levels 23 and 25 at 360x712, and level 13 at 768x1024 at font scale 2.0). Targets stay 44 px, text 12 px; nothing is hidden. Full text: the clean board design, B.2 and B.4 (amended 2026-12-01).
- **Amendment (2026-12-22): the phone audit (15.42).** What is pressed never scrolls and never leaves the window; the RESCUE steps that moved the tray and thinned the gauge are replaced by the order in `BoardLayout`'s header (15.42, The controls).

### 15.26 The game's look: "Dark Stage"

An addition (2026-11-20). Full design: `docs/superpowers/specs/2026-11-20-game-look-design.md`; tokens and boxes: visual style document, section 9. **Numbering:** 15.25 is "Portrait layout", this ruling is 15.26 and "Story" is 15.27 (it was 15.25 on its own branch until the branches were merged).

- **The look.** The landing page's dark stage replaces the Synth Console look: a near-black stage with grain and a floor, every control a glass pill, focus a pill filled with warm light, no bordered boxes. A warm "paper" look may replace it later, by tokens only.
- **Light belongs to play.** An operator a particle passes through fills with its colour and shows its kind's aura (Kin gathers, Tide draws back, Echo rings, Prism rays); a particle carries a core, a halo and a short trail; an Emitter breathes; an Observer's ring fills with light as it collects, so a solved board ends glowing; the board reflects on the floor where the layout has room.
- **Unchanged.** Rules, levels, simulation, layouts, focus order and every screen-reader text. Particles keep their shapes and patterns (14.3), operators their symbols, direction arrows and the game's colours.
- **Safety.** No light rises or falls faster than 0.5 s; nothing flashes. Glow, auras, trails, grain and the reflection are off in high contrast and under reduced motion. Imbalance is never shown in red.
- **Phones.** Auras and halos are additive quads with small gradient textures; the static stage is part of the one backdrop shader. No per-pixel light loops, no second viewport, no screen-reading shader.
- **Order.** The board first, then the HUD and backdrop, then the menus.

### 15.27 Story

An addition (2026-11-20). The game gets a story: a mostly wordless mirror of guilt and grief, told through the board, the music, rest stops between worlds and a final waking. The whole ruling, with its build phases, is `2026-11-20-narrative-design.md`. It overrides 15.20 for world names (Hum, Surge, Feedback, Undertow, Stillness), particle names (Amplitude, Frequency, Resonance, Decay) and board-piece names (Emitter, Observer, Barrier), the loss flash, 15.12 / 15.14 auto-pulse on new days and 15.21 for the optional email at the end; its section A.13 lists every override. Its safety rules (A.11) outrank the rest of this spec where a story text or effect is concerned.

### 15.28 Action recording

An addition (2026-11-20) that extends 15.21. The whole design, with the owner's decisions, is `2026-11-20-action-recording-design.md`; the build is `docs/superpowers/plans/2026-11-20-action-recording.md`, and its "Decisions made in this plan" and "Rulings after the owner's answers" are part of this ruling.

- **The log.** At "Detailed", each attempt carries the path of the attempt: every board action as a timed event. `src/systems/action_log.gd` (`ActionLog`, pure) holds it; its header is the event table (24 codes in `KINDS`, the keys of each in `SHAPES`, the fixed word lists `VIAS`, `WHYS`, `ONS`, ...), word for word the server's `schemas.js`. An event has `k`, `t` (seconds since the log began, in steps of 0.5 s, at most a day), `w` (the wave, from 1, as `turns[].wave`; `rewind.to` too; `tut_step.step` is the tutorial's own index from 0), `via` (`touch`, `mouse`, `key`: the last input the board saw) and its kind's keys. Every refused edit has a reason code where it is decided (`locked`, `dialog`, `outside`, `occupied`, `blocked`, `no_stock`, `unavailable`, `nothing_selected`, `no_operator`, `other`). No free text, no pointer path, no menu or Settings action.
- **Lifetime.** One log is one visit to a level, from a fresh load to its end or the player's leaving. A restart and a rewind are events in it; nothing is cut. It travels in the board's resume state (`"action_log"`) through Settings, a language change and a flip, which add `leave`, `lang` and `flip` events; a resume whose log cannot be read starts a new log with one `plan`, and so does a resume after the player agreed to the log's sending in Settings during the level (Detailed, terms 2, "Yes" to the age question; the resume state's `"action_log_agreed"`), so an attempt never carries actions made before that yes. A hint on screen is closed in the log (`hint_close` {by: auto}) before the board is given up for Settings, because the board that comes back shows none; through a language change or a flip it goes on, with no event of its own (2026-12-25, 15.42 "After the release"). The board feeds it with one-line `_log_*` calls; the simulation never sees it and no rule reads it.
- **Limits.** 2,000 events per log (more are counted per code); at most 40,000 bytes of events per attempt, the oldest events other than `plan`, `pulse`, `rewind` and `restart` dropped first and counted in `dropped`, so an attempt always fits; `PlayReport.MAX_TURNS` 20.
- **What is sent, and when.** Only at `detailed` and under the Detailed text version 2 (`play_data_terms >= PlayReport.TERMS_VERSION`) does an attempt gain `events`, `dropped`, `context` (`lang`, `form`, `compact`, `font_scale`, `touch_only`, `reduced_motion`, `timer`, `tutorial`), `waves` (`{wave, plan, replay, auto}`) and `first_win`. Under terms 1 a Detailed attempt is exactly what 15.21 says; Level counts only and Results only are unchanged. Going down from Detailed strips the five keys from the queue with `turns`. An attempt with events over 30,000 bytes travels alone, and a batch that holds events stays under the 60,000-byte keepalive limit. The events of a queued attempt are kept in a file of their own (`user://telemetry_events/`), so the queue file stays small.
- **Leaving a level.** A level left for the menu after at least one player action (`ActionLog.has_player_action()`) is sent as `incomplete` through `GameEvents.level_left`, at Detailed under terms 2 only. It is not counted in the save and sends no anonymous count; a closed tab sends nothing.
- **Consent.** Old Detailed players are asked once on the title: "Share everything, with the new data" (terms 2) or "Keep what I share now" (final; `play_data_terms_seen`). Only the title's cards and Settings, Progress store terms 2.
- **Age: 16 and over.** Results only and Detailed are asked "Are you 16 or older?" first (focus and Escape on "No"); the answer stays on the device (`play_data_age_ok`) and is never sent. While sharing is Results only or Detailed and the answer is not "Yes", nothing is sent, queued or linked under a number. "No" moves the player to Level counts only and runs the "Delete my play data" path. The answer can be given again: in Settings, Progress, the two options stay enabled after "No" (the row's help says "For players aged 16 and over"), and picking one asks once more; on the title's card they are disabled, with that sentence on the card. A delete the server does not confirm is kept in the queue file (`delete_pending`) and sent again at each launch and each level start.
- **Retention and totals** (server, `src/retention.js`). Play data under a tester number lives 3 calendar months (UTC, the server's `created_at`), then is deleted day by day. A calendar month is summed once, on the day its first day turns 3 months old, into public totals keyed by month, level, build, language, input kind and form; a key with fewer than 5 testers is folded (language, then input kind, then form become `other`) or dropped. Only attempts with an action row (Detailed, terms 2) created on or after `RETENTION_START` are summed; nothing is summed or deleted until the owner sets that switch. `pulses_to_first_win` in the totals is a within-month sum; the three-month value is in the measures export (`scripts/measures.mjs`). The totals are published as CC0 at `/api/public/totals.json` and `.csv`. `DELETE /signup` also deletes the linked play data.
- **Order of release.** The server first (it drops keys it does not know and still answers 200), then the game and the landing page's Privacy text together, with `RETENTION_START` set that day. The site build refuses a game text without the Privacy text, and a Privacy text with an unfilled `[[DATA ...]]` placeholder (none is left: the holder's contact address was supplied on 2026-11-24). A second blocker for the game's release: the queue write measured on a phone in a debug web build (`telemetry fill` in the debug console, under 16 ms; plan, "Release order and blockers" item 5). Task 7b was needed and is built (the events of a queued attempt in a file of their own; on a desktop Mac 2.7-3.0 ms per queued attempt, was 41-44 ms); the phone run is still to be made.
- **Amendment (2026-12-11): the follow-me demo records nothing** (our call). The demo of levels 1-4 (15.30) adds no event code, no `why` code and no key to `ActionLog`, and no field to `PlayReport`, the count body or the server's schema; no consent text changes. The moves the player makes while repeating it are the usual `place`, `move`, `rotate` and `remove` events. Whether its picture was already shown travels in the board's resume state as `"follow_shown"`, beside the log and not in it.

### 15.29 Waiting Observers

An addition (2026-11-22). The whole design, with the owner's rulings, is `2026-11-22-observer-waiting-design.md`; the build is `docs/superpowers/plans/2026-11-22-observer-waiting.md`. One feeling for the player: **care for whoever has waited longest**. No fish or other being appears; the narrative's solitude rule (narrative spec A.2) stands.

- **Opt in.** A collection zone may set `"waiting": true` (a bool; anything else is an error). A level with a waiting Observer must have at least 2 Observers and at least 3 turns (errors in `LevelData`, tutorial demos too). `CollectorDef.waiting`; `required` keeps meaning the base amount. Levels without the key play exactly as before.
- **The rule** (only in `GameSession`, pure). A waiting Observer holds 0 to `GameTypes.WAITING_CAP` (3) **waiting marks**; its **need** is `required + marks`. At the end of every wave **except the last**: fed (at least 1 accepted density unit this wave) takes one mark off; not fed, while a particle of a type it accepts was emitted this wave (from the wave's spawns, before any operator; "accepts any" counts every particle) and it has not yet received its need, adds one; otherwise nothing changes. A met Observer never gains a mark. The last wave never changes marks, and neither does a wave that ends the level by overload or stasis, so the bar is never raised at the moment it is judged. 15.7 asks for the need.
- **Care refund.** Each mark gained takes `GameTypes.CARE_POINTS` (50) off that wave's score, each mark lost gives 50 back, after the turn multiplier like a combo bonus; the score line reads "Waiting: -50" or "Care: +50". Over a level the sum is never above 0: serving on time is always the best score and waiting can never be farmed. The score may dip below 0 during a level; only the final shown and saved score is floored at 0 (`GameSession.score` once the level has ended, and the ending turn's `score_after`).
- **What the player sees.** Marks change on screen only after the wave's replay (`_finish_replay()`), never mid-cascade. The Observer ring fills against the need and eases down when the need rises (`UiStyle.LIGHT_EASE_MIN`), never in one frame. Each mark is a small "◔" (a `stage.muted` ring with a `light.solus` quarter wedge, cut out of the rings by a `board.bg` rim): up to three under the count on a cell of at least 48 px, always in the HUD Observer row, which reserves `required + 3` and three marks from the level's start, so the info strip never widens mid-level (15.25's fallback list is unchanged). Shape, not colour alone; no red, no shake, no vibration, no new sound; a negative wave score is never drawn in the danger colour.
- **Words.** Allowed: wait, waited, waiting, asks for, came back, care. Never: hungry, starving, neglected, ignored, abandoned, should, failed, punished, debt. The row's description and the cell say "O2 has waited 2 waves; it now asks for 6."; a wave that changes marks adds "O2 waits for you; it now asks for 6." or "You came back to O2; it now asks for 4." to its announcement. Every text in all seven languages.
- **Readers.** The board, the result screen (fail reasons, density row), "What went wrong" (when the shortfall is no larger than the marks, it names the player's own waves only, never the stored solution's schedule, 15.11), the debug status and inspector, the verifier, the level slack tool and the hint planner (its session fork copies the marks) all read the need. Rewind, resume, a language change and a flip rebuild the session from its history, so the marks follow.
- **Levels (owner's ruling, 2026-11-22).** Waiting Observers are on **levels 19** (the Amplitude Observer) **and 20** (the Frequency Observer) only. Level 16 is left out: its full Barrier row gives marks the player cannot avoid. Level 21 is not used. No wave schedule, Emitter or star threshold changes. Every wave of both levels brings the waiting Observer's type, so a mark is always avoidable. The stored solutions never leave a waiting Observer with a mark, so the rule is pressure on a player who leaves it out (measured: on 19, the Echo held back from wave 1 costs "Waiting: -50" and wave 2 gives "Care: +50" back, still 3 stars); the verifier therefore prints an informational **note** for each such Observer ("collector N is waiting but never holds a waiting mark in the solution"), never a warning, and no exit code changes. Level 19 teaches the rule with one tutorial step (a 3-turn demo where a mark comes and goes; the still picture shows the trail of marks).
- **Not sent, not saved.** Nothing new in `PlayReport`, `ActionLog` or `SaveManager`; the marks stay on the device and no consent text changes.
- **Tests.** The unit tests named in the design's section 10; on the real board `test_board_smoke` (marks after the replay), `test_hud_layout_smoke` (levels 19 and 20 with an unfed wave at 1280x720 and 960x540, font scales 1.0 and 2.0, and upright at both phone sizes, plus a starved first wave), `test_rewind_smoke` (a rewind restores marks and need on the HUD and the cell), `screens/shots.gd` (`board_waiting`) and `i18n_pseudo.gd` (`game_waiting_unfed`, `game_waiting_back`).

- **Amendment (2026-11-30): the HUD row.** From the first run, clean board design (Part B). The Observers readout with its waiting marks sits in the header's count line (or the left wing), not in a strip row. See 15.34.

- **Amendment (2026-12-17, owner): waiting Observers and exact.** A waiting Observer needs exactly `required + marks` at the end. A fed Observer never gains a mark, and loses one only down to what it already holds over its required amount: marks after = max(marks - 1, min(marks, delivered - required)), within 0 to `WAITING_CAP` (`GameSession.next_waiting()`), so catching up exactly in a middle wave never drops the need below the delivery. An Observer that is over gains no mark, fed or not, so it stays over, and over ends the try (15.7 as amended; final review 2026-12-18: the earlier formula max(marks - 1, delivered - required) raised the marks of an overfed Observer, which was never meant). The waiting levels are now 57, 58 and 59; their stored lines hold no mark and are unchanged. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** The full green ring means exactly the number asked, waiting marks included; the forecast is an arc and the number it will be, never the full ring (15.42, What the board draws).

### 15.30 Tutorials closed by default

An addition (2026-11-24; owner-approved design, plan `docs/superpowers/plans/2026-11-24-tutorial-closed.md`). **Overrides 15.10's "When it shows"**: the animated tutorial no longer opens at every level start, so the player learns by playing and the tutorial comes when it helps. The tutorials' own content (15.10's data, demos, controls and accessibility) is unchanged.

- **The pure rule.** `src/systems/tutorial_policy.gd` (`TutorialPolicy.at_start(level, seen, fails, popped, has_tutorial, has_cue)`) answers tutorial, cue or none for a **fresh start** (the level select, Retry, the next level). The board asks it once in `load_level()`; the facts come from `SaveManager` and the level file.
- **Levels 1 and 2: the first visit only.** *(Superseded 2026-11-28: no level opens its tutorial on the first visit; see the amendment below. "Seen" is still saved.)* They opened the tutorial when it had not been seen on that level. "Seen" is saved as `tutorial/seen_<n>` in `save.cfg` and set by every opening, by any route; a save from before this ruling reads a level already finished once as seen. Retry, Restart and later visits open straight onto the board.
- **Level 3 on: no tutorial at start.** The seven levels that bring something new show a **cue**, a one-line text on the status line: 6 (Tide), 7 (the gauge, Basis and Overlord), 11 (Echo), 16 (Prism), 17 (notes), 19 (Waiting Observers, 15.29) and 21 (the timer on every wave, 15.14; *removed 2026-12-01, 15.36: level 21 no longer introduces the timer and has no cue*). It is the level file's optional `"cue"` (English source, at most 40 characters, no key tokens; translated with `I18n.t_data()`), and the board adds how to see more: "Press T for the tutorial." with the key as bound (15.9), or "The Tutorial button shows how it works." while key hints are hidden (15.23); screen readers hear the form with the key. The cue holds nothing (the wave clock runs, 15.14), goes at the first board action (any other status line replaces it too) and is written again after a flip or a language change (it travels in the resume state as `"cue"`). Every other level opens straight onto the board. *Amendment 2026-11-25 (owner):* upright (15.25) the cue may take more than the status line's one line, so the whole cue reads: beside the timer or above it, whichever needs less height. While the cue is shown the wave timer takes a narrower slot (sized for what planning shows, "Planning 0:12" or "Auto-pulse in 0:23", not for the "(paused)" forms; the same 12 px text and line height; while held in that slot it keeps its line without "(paused)", which its tooltip keeps). The board gives way for the cue, its margins first, never the strip, and never under its floor (`Hud.portrait_floor()`, or the cell it already had; above font scale 1.0 the page scrolls instead). Where the whole cue cannot get its lines, a shorter touch ending is tried the same way: "%s Tap Tutorial." (`GameBoard.cue_short_text()`, key hints hidden only). Never smaller cells: where neither form fits, the board is already at its floor with the whole strip and a one-line status, and the line shows the whole cue cut with "..." beside the narrower timer, so the cue's own words come first (its tooltip and the screen reader text stay whole). Measured in English and Hebrew on 390x664, 402x679, 360x560 and 768x1024 at font scale 1.0 and 2.0 with key hints hidden (`test_hud_layout_smoke` `CUE_CUT`): 100 of 112 cases show the whole cue, 4 of them in the short form (level 16 at 360x560, en and he; levels 7 and 21 at 402x679, en), and 8 cut, all at font scale 1.0 on phones: levels 7, 19 and 21 at 390x664, and level 17 at 360x560, in both languages. In each of them the cue's own words fit the one line beside the narrower timer, but even "Tap Tutorial." needs a second line, which the board at its floor (44 px on level 7, 28 px on 19 and 21, 24 px at 360x560) cannot give, even with its margins at 0. On an auto-pulse level the narrower slot also fits the break line before wave 1 ("Next wave in 2"), which shows while the cue is up. *(Amended 2026-12-01, 15.36: wave 1 has no break, so no "Next wave in 2" shows under a start cue; the countdown starts at once, and on level 1 at the first placement.)* After the first action the status line and the timer are back to the normal rule (one line, a second only by `Hud.status_second_line()`), with the strip and the board as they are without a cue. Landscape is unchanged.
- **Amendment (2026-11-28): no auto-open; cue on levels 1-5 without the suffix.** From the simpler start (`docs/superpowers/specs/2026-11-27-simpler-start-design.md`, owner answers). No level opens its tutorial on the first visit: `TutorialPolicy.AUTO_LEVELS = []`, so "Levels 1 and 2: the first visit only" above no longer holds, `REASON_FIRST_VISIT` is gone, and the after-two-tries opening, the Tutorial key and the Tutorial pill are unchanged. Levels 1-5 each carry a cue that starts with "New: " (at most 40 characters, prefix included), and the board adds no tutorial sentence to it on levels 1-5 (`GameBoard.cue_has_suffix()`): the Tutorial pill is on screen, and the suffix would bring the tutorial back to level 1. Levels 6 and later keep the suffix. The cue levels are `CUE_LEVELS` = 1, 2, 3, 4, 5, 6, 7, 11, 14, 16, 17, 19, 21 (14: Resonance; `test_level_progression_format::test_cue_levels`). Levels 1-5 start guided: a level that offers one operator type arms it silently, and level 1 (`"guide": true`) glows the cell of the solution's first placement until the first placement. "Reset progress" no longer re-opens any tutorial by itself.
- **After two tries that were not won.** A finished try that ends in an overload, a stasis or a goal not met counts (`SaveManager.note_fail()`, `progress/fails_<n>`, saved across sessions); a win and leaving for the menu do not. At two or more, the next fresh start opens the tutorial **once per level** (`tutorial/popped_<n>`), with "Here is how this level works." on the status line behind it; not once the level has a star (2026-12-25, 15.42 "After the release"). ~~The first visit of levels 1-2 wins over this route.~~ (Superseded 2026-11-28: no level opens on the first visit; see the amendment below.)
- **On demand.** A new rebindable action, the **Tutorial key** (`KeyBindings.TUTORIAL`, `open_tutorial`, default T, which no other action used and which is not reserved; it is in the Controls list), and a **Tutorial pill** in the HUD next to Hint (a black-glass pill, Dark Stage Phase 2, with the key as a keycap and "Shortcut: T." in its description; no keycap on a touch phone). Both go through `GameBoard.request_tutorial()`. They work while a wave is planned; during a replay the status line says "The tutorial opens while you plan a wave." (also announced), and once the level is ending or over the status line keeps the outcome and only screen readers hear "You can open the tutorial on your next try.". The pill is disabled outside planning like Hint, and a click or a tap on it while disabled still says why. It is shown on every level that has tutorial steps or an intro (all 25 today); a level with only an intro opens the intro panel. It fits in every HUD form: the landscape rail at 1280x720 and 960x540, tall landscape, upright phones and tablets, Hebrew, font scale 2.0, high contrast. The hint chip's Tutorial button and the Hint panel's "Show tutorial" stay. Level 19's Waiting Observers step (5 of 6) is reached from the pill like every other step.
- **Restart and resume.** Restart (F5) shows nothing new. A resume (Settings, a language change, a layout flip, 15.25) shows nothing new either, and a tutorial that was open reopens at its step.
- **Reset progress** forgets the fail counts and every seen and popped mark. ~~so levels 1 and 2 open their tutorials again.~~ *(Superseded 2026-11-28: Reset progress re-opens no tutorial by itself.)*
- **Words.** Gentle, never blame: no "failed", "wrong", "mistake" or "should" in any of these texts. Every text is in all seven languages.
- **Play data (15.21, 15.28).** No new event, no server change, no consent text change. `tut_open`'s `again` now means "opened by the player, or opened before in this visit": with tutorials closed the first opening of a visit is usually the player's, and `ActionLog.has_player_action()` must count it, so a level left right after reading the tutorial is still sent as `incomplete` at Detailed. The automatic openings (first visit, after two tries, a resume) keep `again` false. The wire shape (`again: boolean`) is unchanged and the server reads no meaning from it.
- **Tests.** `tests/unit/test_tutorial_policy.gd` (every branch), `test_save_manager` (fails, seen and popped saved, reloaded and reset; an older save), `test_level_data::test_cue_parses_and_warns`, `test_level_progression_format::test_cue_levels`, `test_key_bindings` (T is the default and free), `test_action_log`; on the real board `test_board_smoke` (`_test_start_policy`, `_test_tutorial_pill`, the tutorials opened with the key), `test_hud_layout_smoke` (the pill right after Hint in every layout and the tutorial fit passes, `_test_tutorial_fit`, `_test_portrait_tutorial`, `_test_sideways_tutorial`), `test_wave_timing_smoke` (`_test_cue_holds_nothing`), `test_touch_hints_smoke` (`_test_cue`: no key on a touch phone), `test_rotation_smoke` (`_test_cue_flip`, `_test_tutorial_step`), `test_full_game`; `screens/shots.gd` (`board_cue`, `board_tutorial_pill`) and `i18n_pseudo.gd` (`game_level_NN_cue`, `game_level_NN_tutorial_pill`).

- **Amendment (2026-11-30): the pill's place.** From the first run, clean board design (Part B). The Tutorial pill stands right after Hint in the one control row or the right wing; the start cue is the help sentence of the header (cut with "..." to one line only as a `LAYOUT_FALLBACKS` step). See 15.34.

- **Amendment (2026-11-30): the cue list after levels 1-10 were rebuilt.** From the first run, clean board design (Part E). Levels 1-9 each carry a "New: ..." cue (8 joins with the Perfect Loop, 9 with the Basis end; 10, the practice level, has none). The cue levels are `CUE_LEVELS` = 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 14, 16, 17, 19 and 21; level 21 leaves the list when it no longer introduces the timer (15.36, release 4). *Done 2026-12-01: level 21 has no cue and no timer sentence in its intro; `CUE_LEVELS` = 1-9, 11, 14, 16, 17, 19.* The "New: " prefix is now on levels 1-9; the suffix rule (`GameBoard.cue_has_suffix()`: none on levels 1-5) is unchanged. See 15.38.

- **Amendment (2026-12-11, owner): "follow me" on levels 1-4.** A player who did not win one of the first levels is shown the moves on the real board and repeats them. Design: the plan "Follow-me demo, levels 1-4" of 2026-12-11. Nothing above changes: no level opens its tutorial on the first visit, the cue, the after-two-tries opening, the Tutorial key and the Tutorial pill are as they were.
  - **When (owner).** On levels 1-4 only; level 5 never (there the player works it out alone and tries Rewind). A start of the level shows it when the level has at least one finished try that was not won (`progress/fails_<n>` >= 1, the count of "After two tries that were not won" above: an overload, a stasis or a goal not met; a win and leaving for the menu do not count) and has no star yet. Never on a first visit, and never again after the first win. The pure rule is `TutorialPolicy.follow_at_start(level, fails, stars, has_solution)` (`FOLLOW_LAST_LEVEL` = 4, `FAILS_TO_FOLLOW` = 1); the board asks it once in `load_level()` from `SaveManager`, on every load. Nothing new is saved: the facts cannot change inside a visit, so a Restart, a resume, a flip and a language change all agree.
  - **What it does (owner).** At the start of the planning of every wave the board itself plays that wave's moves of the stored solution: a ghost of the operator appears on its cell, slides to its new cell when the move is a move, with the move arrow beside the pieces, and a tap ring shows each turn. Then the player repeats them. The wave's countdown runs as usual while the player repeats (15.36).
  - **After two tries (our call).** The tutorial of "After two tries that were not won" opens first, as before; the demo starts when it closes.
  - **The still marks (our call).** After the animation a faint still mark stays on each target cell the board does not match yet: a ghost pill with its facing on an empty cell, the round turn sign and an outlined head on an operator that faces another way, a dim dashed edge on an operator the wave does not need. A mark goes when its cell matches. The marks alone, with no animation, are the whole demo under reduced motion (`LookLevel.follow_motion()`); in high contrast the ghost is an outline (`LookLevel.follow_ghost()`). The colour is `light.solus`, the guide glow's, never the hint's accent and never red; no text is drawn in a cell.
  - **Fewest taps (our call).** The steps come in the order that costs the fewest presses, not the file's order (level 2, wave 1: [2,2] first, then [2,0]; 3 presses, not 6). The pure model is `src/systems/follow_plan.gd` (`FollowPlan`: `steps()`, `marks()`, `matches()`, `on_line()`, `pose_at()`); the target is `HintPlanner.target_arrangement(level, turn)`. No light in it rises or falls faster than `UiStyle.LIGHT_EASE_MIN`: each ghost eases in over its appear and the picture eases down to the still marks over its settle, in the glass form and in the high-contrast outline alike (`test_follow_marks` and `test_follow_plan` measure both over the real timeline). The one stated exception is the tap ring (our call): it is a pointer mark in the focus colour, the tutorial stage's own picture of a tap, not a light, like the cursor ring; it is whole at the tap and gone within its beat (`FollowPlan.TAP_SEC`), one ring per turn and at most three in a row, only over a ghost that is already whole, and it is part of the animation only, so it is never shown under reduced motion. A wave's animation is under 6 s (about 2-4 s on the shipped levels).
  - **When it starts (our call).** The demo of a wave starts when the board can be edited, the wave banner is gone, no hint shows, neither the HUD's language popup nor the debug console is open, and the game has announced nothing for `GameBoard.FOLLOW_QUIET_SEC` (0.3 s): the web's live region has no queue, so the level's entry line and cue, the countdown's line, the tutorial's closing line and a rewind's line are heard first and "Follow me." replaces none of them. A demo that plays behind the language popup or the console stands still until it is closed. One frame moves the animation on by at most `GameBoard.FOLLOW_MAX_FRAME_SEC` (the wave clock's `MAX_FRAME_SEC`, 15.14), so a hidden tab or a locked phone coming back does not end a demo nobody saw.
  - **Input is never held back (our call).** The first board action ends the animation and still counts. A pulse takes the still marks, the cells' notes and the ready cue away. There is no replay control: a Restart plays wave 1's demo again and a rewind plays the demo of the wave gone back to. After a flip, a language change or Settings only the marks come back, with no second animation and no second announcement.
  - **Ready (our call).** When the board matches the wave's arrangement the status line says "Now Pulse." (the guided start's text; announced after the edit's own text) and the Pulse button's glow lifts (`Hud.set_pulse_ready()`; no size changes, and in high contrast, where the glow is off, the words are the cue).
  - **Off the line (our call).** When an earlier wave was fired with another arrangement and the stored line no longer wins from there, the demo is quiet for that wave. This is worked out again at each wave's start, so a rewind or a Restart brings it back.
  - **Not a hint (our call).** `hints_used` does not rise, score and stars are untouched, `GameSession` knows nothing of it, and nothing is recorded or sent (15.17, 15.28). A visible hint hides the marks and their notes. Level 1's guide glow on the first visit is unchanged; on a later visit that qualifies, level 1 shows the glow and the demo on the same cell. No new level key, setting, save key or button.
  - **Screen readers (our call).** One announcement when a demo starts: "Follow me." and one whole sentence per step ("Place the Kin on row 3, column 3, facing right.", "Take the Kin from row 3, column 3 and place it on row 4, column 4.", "Turn the Kin on row 2, column 3 to face right."). A marked cell's description adds its note ("Follow me: place the Kin here, facing down."). The sentences name no key and no device, so the written and the spoken forms are the same; a move has no keyboard path of its own, so its sentence fits a drag as well as remove-then-place. On a qualifying start the keyboard cursor begins on the first step's cell. Every text is in all seven languages.
  - **Time.** The wave clock is held only while the animation itself plays (`WavePacer.HOLD_FOLLOW`); see 15.36.
  - **Tests.** `test_tutorial_policy` (`follow_at_start`), `test_follow_plan` (the steps and presses of every wave of levels 1-4 from the level files), `test_look_level`; on the real board `test_board_smoke` (`_test_follow_me`), `test_wave_timing_smoke` (`_test_follow_hold`), `test_rewind_smoke`, `test_rotation_smoke`, `test_language_smoke`; `screens/shots.gd` (`board_follow`, `board_follow_move`) and `i18n_pseudo.gd` (`game_level_02_follow`, `game_level_02_follow_ready`, `game_level_02_follow_wave_2`).

- **Amendment (2026-12-12, owner): the demo on the first visit of levels 1-3 and every teaching level.** The owner played on a phone and found that a first-time player gets no guidance on the board: the tutorial explains, but nothing shows where to place. "Never on a first visit" above no longer holds for these levels.
  - **When (owner).** On levels 1, 2 and 3 and on every teaching level (a level file with a `"cue"`: 4, 7, 10, 13, 16, 19, 22, 25, 29, 32, 35, 38, 41, 15.40), the demo plays at the start of **every** wave while the level has no finished try yet. The levels are derived from the level file's cue, so a new teaching level needs no list change; levels 1-3 are `TutorialPolicy.FIRST_VISIT_PLAIN_LAST` = 3. Practice levels (5, 6, 8, ...) and level 28 never have it on a first visit. The rule of 2026-12-11 stays as it is (levels 1-12, 15.40, after one finished try that was not won, until the first star).
  - **"First visit" (our call).** It is keyed on `progress/attempts_<n>` (`SaveManager.get_attempts()`, every finished try, won or not), not on the tutorial's `seen`: the first-visit tutorial marks `seen` as soon as it opens, so a Restart of the same visit would lose the demo. So the demo plays through every wave, every Restart, every resume, and every later visit that was left for the menu before an end; it stops at the first finished try. Then the 2026-12-11 rule alone decides: levels 1-12 after a try not won, nothing past 12. A star turns it off as well. Nothing new is saved. The pure rules are `TutorialPolicy.follow_first_visit(level, attempts, stars, has_solution, has_cue)` and `follow_on()` (either rule), which the board asks on every load.
  - **The tutorial first (15.40).** The first-visit tutorial opens first, as before; the demo starts when it closes (the same wait as the after-two-tries case). Level 1 keeps its guide glow and guide hold; the glow and the demo's first step are on one cell, and the guide hold is asked before the demo's hold.
  - **Removals (our call).** A teaching level's stored solution can remove an operator; the demo shows a removal as a ghost over the operator and the hold ring filling, then fading (`FollowPlan.KIND_REMOVE`), and says "Remove the %s on %s: hold it, or press %s.".
  - **The guide line (owner, 2026-12-12; rewritten the same day after the phone screenshots: "a first-time player is not shown where to place").** On a phone the step sentences were only heard. While the marks show and the board is not the stored wave, the status line writes the NEXT step from the board as it stands, in words a finger can act on: the gesture (tap, hold, drag), the operator as its tray tile shows it ("Kin [+]", `Names.signed()`; in the written line name and sign are joined by a no-break space, so a wrap never leaves "[+]" alone on the next line, as it did in Hebrew, and set in a left-to-right isolate, without which a Hebrew line drew "[+] Kin"), and ONE cell, "the framed cell": the now frame (below). "Framed", not "ringed" (our call): the Emitters and Observers are drawn as rings, a later placement or move is its ghost alone, and the now frame is the only solid, lit rounded frame on the board. The lines:
    - a place whose type is not armed: "Follow me: tap Kin [+], then tap the framed cell.";
    - a place, armed: "Follow me: tap the framed cell to place Kin [+].";
    - a move: "Follow me: drag the framed Kin [+] along its arrow." (the mark's arrow; with no side free for one: "... to the dashed one.");
    - a turn: "Follow me: tap the framed Kin [+] until it faces up.";
    - a removal: "Follow me: hold the framed Kin [+] to remove it.";
    with "or press R" / "or press X" while key hints show (15.23). Its spoken form is "Follow me." and the step's whole sentence with the cell named and the key kept. Where the whole line would be cut, the help sentence shows its short form (no "Follow me:", no key: "Hold the framed Kin [+] to remove it."), and where that is cut too its tiny form, which still says where: "Tap the frame." (an armed place, a turn), "Drag from the frame.", "Hold the frame.". The one tiny form without the frame is "Tap Kin [+] first." for a place whose type is not armed (our call): that tap goes to the tray tile it names, and the next line says "Tap the frame."; no form with both fits one line on 320x460 at font 2.0. In Russian, Ukrainian, Polish and Romansh "first" and a verb do not both fit 360x560 at font 2.0 with the name kept whole, so there it is "First Kin [+]." ("Сначала Kin [+].", "Спершу ...", "Najpierw ...", "L'emprim ..."): "first" is what the line is for. A probe over levels 1, 4, 13, 19, 25 and 41, 390x664, 360x560, 320x460, 752x290 and 960x540, font 1.0 and 2.0, keys and touch, every operator and facing, in all seven languages, finds no guide or ready line cut.
  - **The now frame (owner, 2026-12-12, after phone screenshots; our design).** The frame the guide line names was the keyboard cursor, which is drawn only while a cell has the focus: after a tap on Pulse (which takes the focus), on wave 2 and later, or after a resume, the line said "the framed cell" and no frame was drawn. The framed cell now has a frame of its own, the now frame, drawn whatever has the focus, on the NEXT step's cell (a move's source) as the board stands: after an edit, a refused tap, a tap on an Emitter, Observer or Barrier, a pick of another operator from the tray, a hint closed, a rewind, a restart and a resume (`GameBoard.follow_frame_cell()`). It lies on the keyboard cursor's own line inside the cell's glass square but is thicker, so where the cursor is on the same cell the two are one frame, and elsewhere they differ by shape, never by colour alone: a `light.solus` line with a soft glow band (no glow under reduced motion); in high contrast a `focus.ring` line with a second, inner line. No red. It rises from nothing over `UiStyle.LIGHT_EASE_MIN`, glides to the next cell at full strength in 0.2 s (jumps under reduced motion), and leaves at once with the marks it belongs to (a ready board, a pulse, a hint): a pointer mark like the cursor ring, so it is never drawn on a board that is the stored wave. It is never drawn while the demo is off, and not while the animation plays (the ghost has the board then). On its cell the marks leave out their dashed edge, and level 1's high-contrast guide edge is not drawn: one frame a cell. On a touch phone with no key pressed yet (15.23), the keyboard cursor ring and its halo are not drawn while the now frame shows, so a finger player sees one frame, the one the line names; with a key pressed the cursor is drawn as before. A later placement or move stays its ghost alone; the word stays "framed" (our call: with one solid, lit frame on the board the word is unambiguous, and the dashed marks are not frames). The keyboard cursor is the player's: it starts on the first step's cell when the demo starts and otherwise moves only with the player.
  - **Keep off the frame (our call).** A stream's count plate ("x3", THE STREAM, 15.32) moves on along the stream to the first edge whose two cells are clear of the now frame's cell and of every cell a follow mark is drawn on, as long as the stream runs straight there with no operator; where there is none it is left out (the Emitter's own plate still says the count). A lost cross steps off the now frame's glass square. Both only while the follow marks show.
  - **The cue first (our call).** On a teaching level whose "New: ..." cue is on the status line, the cue stays while the animation plays and the guide line replaces it when the animation ends (with no animation, under reduced motion, after 3 s); the cue was announced when it was written, and a board action ends it sooner, as before. The demo's start writes the guide line otherwise (not over the upright line), and so does every edit, whose own sentence is still announced; a line of its own (a refusal, a pick from the tray) stays 3 s (`GameBoard.FOLLOW_GUIDE_BACK_SEC`), then the guide line comes back.
  - **The ready line (our call; amended below, 2026-12-12: it names the Observer).** "Now Pulse." where the Pulse button shows its word. On narrow phones the button shows only the play triangle and the time, so the written line is "Now tap the play button." (short form "Tap the triangle."; the text fonts have no triangle glyph to write), spoken "Now Pulse." (the button's name); it is rewritten when the word comes or goes. Level 1's guided ready line is the same.
  - **The context buttons (our call, an old fault).** Turn and Remove beside a selected operator never cover a part of the HUD (`Hud.context_keep_off()`): with no free side on the board they used to go above the operator clamped into the whole view, which on level 19 upright put them over the help sentence and hid the guide line. Now such a pair takes the first side clear of the HUD's parts, or a place inside the board that covers the fewest other operators and pieces.
  - **The swap cell (our call).** Where the stored wave wants type B on a cell that still holds an operator A that must go, the still picture shows A leaving first (its removal's dim edge, or the frame and the arrow of its move) and B's place mark only once the cell is empty (`FollowPlan` marks' `waits`); the cell's note says "Follow me: remove this Tide first, then place the Kin here, facing down." (or "this Tide goes to ... first"). Two types trading cells (level 41 wave 4) would wait for each other in a ring: the diff unties it as the steps do (the first stuck move becomes a removal of its source and a place on its target), so the steps, the marks, the guide line and the notes all say remove, move, place. The end of the animation eases onto the still picture (`FollowMarks.hand_over()`), so no mark is cut.
  - **Still a look.** No `hints_used`, no ActionLog event, no play data, no score, as above.
  - **Amendment (2026-12-12, owner): the Observer is a Pulse button too (13.2).** A tap on an Observer pulses, so the ready moment names it. THE READY LINE is now "Now Pulse, or tap the Observer." where Pulse shows its word ("an Observer" on a level with more than one; short form "Now Pulse."), and "Now tap the Observer to pulse." where Pulse shows only its triangle (short "Tap the Observer.", tiny "Tap the triangle."); spoken always "Now Pulse, or tap the Observer.", which also ends the announcement of the edit that made the board ready. It is rewritten when Pulse's word comes or goes. Level 1's guided ready line is the same, so the first placement of the first level teaches it once; nothing more is added (no new tutorial caption, key line or touch line). On a ready board every Observer gets Pulse's ready halo (`Hud.observer_ready_halo()`: the same colour and reach, eased at Pulse's pace, drawn outside the cell's glass square, so no size change; none in high contrast or under reduced motion; no red), so the end point reads as the button. Measured with the fit probe (levels 1, 4, 13, 19, 25, 41 in the 48-level numbering, now 1, 5, 20, 26, 32, 48, x 390x664, 360x560, 320x460, 752x290, 960x540 x font 1.0 / 2.0 x keys / touch x seven languages): no ready or guide line is cut.
  - **Leftovers of the guide (2026-12-12, our calls after the phone screenshots and the review; level numbers in the 48-level numbering: levels 4, 13, 19 and 25 here are now 5, 20, 26 and 32).** (1) On a touch phone with no key pressed, the keyboard cursor ring and its halo are hidden whenever the follow marks, the now frame or a ready board show, not only with the frame: on a ready board a white ring on the last cell tapped read as "the frame". (2) The now frame is drawn under the operator pills (at the end of the path layer): its dark backing on the Overlay had cut the facing chevron of a Kin facing left ("[ +", level 19 wave 2). (3) Keep off: a count plate moved on along a stream never lies on or touches an Emitter, Observer or Barrier cell; where no clear edge is left it is left out (level 13 wave 1 and level 25 had put it on an Observer's ring). (4) One frame a cell is handed over with eased alphas: the mark's dashed edge on the framed cell, and level 1's high-contrast guide edge, fall over `UiStyle.LIGHT_EASE_MIN` while the frame rises (after a glide, once it stands there; `FollowMarks.frame_edge_share()`), never in one frame. (5) The tiny form "Tap Kin [+] first." keeps its verb in every language: where "first" and a verb do not both fit 360x560 at font 2.0, "first" goes (ru «Коснитесь %s.», uk «Торкніться %s.», pl "Dotknij %s." (the catalog's own verb for tap), rm "Tutga %s."); ru "Tap the triangle." is «Коснитесь треугольника.», in the register of the other ru lines. (6) The stream's preview line stops on an Observer's collect ring and starts again past it (`GameBoard.stream_line_ends()`, `OBSERVER_STREAM_STOP` 0.46 of a cell), so no dash runs over the count in the Observer's middle (level 25's line from E2 had cut through "0/36"; levels 1, 4 and 13 grazed theirs). (7) On a touch phone with no key pressed the cursor ring and its halo are not drawn during a replay or the end banner either: an Observer tapped to pulse takes the focus, and a white square appeared on it for the whole replay. (8) The Observers' ready halo is not held lit while it is hidden (a dialog, the tutorial, a replay, high contrast, reduced motion): it falls to 0 and rises again over Pulse's ease when it may show, never in one frame (`LIGHT_EASE_MIN`; the Observer has no planning halo under it).
  - **Tests.** `test_tutorial_policy` (`follow_first_visit`, `follow_on`, every level file), `test_follow_plan` (following wins levels 1-3 and every teaching level), `test_board_smoke` (`_test_follow_first_visit`: levels 1, 2, 13 and 19 on a fresh save, tutorial, demo, followed wave by wave to "Now Pulse.", the guide line before each step, won with no hint; level 5 with no demo; level 19 after its finished try with none; `_test_follow_swap`: level 16's swap cell, its note, the guide line with and without keys, its short form, a refusal and the guide line's return), `test_follow_marks` (a waiting mark, the hand-over, one frame a cell, a framed swap cell, the now frame's rise, glide and leave, its shape against the cursor), `test_board_marks` (the ring on the cursor's line, the solid frame's lines), `test_stream_badges` (keep off the frame), and in `test_board_smoke` the now frame on each step's cell with Pulse focused from wave 2 on, no count plate on it, none during the replay, the frame on the next step after a refusal, and level 16's framed swap cell with nothing of the Kin drawn over the Tide.

- **Amendment (2026-12-17, owner): the first stretch, the tap cycle, and the clash settled.** Level numbers here are the 64-level ones (15.41).
  - **The first stretch (my call (a) under the owner's "finish the task", design section 7, Q1).** Levels 2-10 open straight onto the board with their "New:" cue: no first-visit tutorial and no first-visit demo; the Tutorial pill and key still open the tutorial. After two misses in one visit the board plays the demo once, and the after-a-miss demo at a fresh start needs two finished misses there (`TutorialPolicy.FAILS_TO_FOLLOW_STRETCH`). The demo plays the stored best line, so on a first visit it would hand over the 3-star answer before the player tries. Every other level opens its tutorial on its first visit, as amended 2026-12-12.
  - **Which levels.** The first-visit demo plays on levels 1, 11, 12 and 13 (`TutorialPolicy.FIRST_VISIT_PLAIN`; `FIRST_VISIT_PLAIN_LAST` is gone) and on every cue level above the first stretch (14, 19, 24, 29, 32, 35, 38, 41, 45, 48, 51, 54 and 57); the demo after a try not won runs on levels 1-28 (`FOLLOW_LAST_LEVEL`). This settles the clash between this section's amendment of 2026-12-12 (a demo on the first visit) and 15.38's of the same day ("never runs on a first visit"): the first-visit demo stands, on these levels.
  - **Under the tap cycle.** The demo counts taps: a place, then one tap per turn from right; a turn through up is the taps to up, the clear, a fresh place and the turns from right; a removal is the taps that clear its cell, shown with tap rings, not the hold ring, and its guide line is "Follow me: tap the framed Kin [+] until it is gone.". Every order of the steps costs the same taps, so they keep the stored order as far as their dependencies allow: "Fewest taps" above no longer decides the order.
  - **Ready.** Ready now means the whole board's forecast wins (15.41); the Observers' triangle and breath show only then, and the demo's wave moment on a wave before the last keeps its halos with no triangle. Where no Pulse shows (levels 1-13) the ready line is "Now tap the Observer." (short "Tap the Observer."; spoken "Now tap the Observer, or press Enter on it."), and the wave moment "Now tap the Observer to send this wave.".
  - **The guide hold** is level 14's (15.36 as amended); level 1 has no countdown. See 15.41.

- **Amendment (2026-12-22): the phone audit (15.42).** While the demo plays, and from the wave's first moment while it is due, the line says "Watch the moves, then make them." (before, it asked for the pulse while the wave banner stood); the now frame is one thin line; the context buttons and their keep-off rule are gone; levels 46, 55 and 58 also show their moves on the first visit, 47 does not (one wave would run too long) (15.42, The ladder).

### 15.31 Look port

An addition (2026-11-24). The landing page's look, proven in the separate showcase scene (`screens/look_showcase/`), moves onto the game's board and its pieces. The whole design, with the owner's answers and the controller's calls (its section 10), is `2026-11-20-landing-look-port-design.md`; the build is `docs/superpowers/plans/2026-11-24-look-port.md`. It overrides 8.1 and the look spec's (`2026-11-20-game-look-design.md`) decision 2 for the operator colours, and that spec's no-red rule for the one refused-move signal.

- **Operator colours.** The page's set everywhere (board, tray, tutorial, HUD, result screen, title), each moved to the nearest value in its hue family that passes `test_ui_style`: Kin `#ff901f`, Tide `#13c788`, Echo `#5a76fe`, Prism `#f64ca0` (`GameTypes.OP_COLORS`; the page's are `#ff7838`, `#0fdb9e`, `#6b78ff`, `#ff5cad`). In colour-blind modes each colour-blind mode has its own set, like the particles (`OP_COLORS_DEUTERANOPIA` / `_PROTANOPIA` / `_TRITANOPIA`, `op_color(op, mode)`): deuteranopia Kin `#ffa24e`, Echo `#998afc`; protanopia Kin `#ff7851`, Echo `#9f99ff`; tritanopia Tide `#21e4a5`; the others as in normal vision. Each of those is the nearest value within 15° of hue of the page's colour that keeps it ΔE 15 from every particle colour of that mode, as that colour vision sees both (the normal-vision set put Echo at ΔE 6.3 from the Frequency particle under deuteranopia and protanopia, Kin at 3.1 / 6.4 from Amplitude, Tide at 8.8 from Frequency under tritanopia). The aura shaders keep the page's own light colours. `test_operator_colours_from_the_page` holds each within 15° of hue of the page's and ΔE 20 of it in normal vision (25 in a colour-blind mode), 4.5:1 as text on `bg.base` and `surface.panel` and 3:1 on `board.bg`, in both contrast modes; `test_operators_are_far_from_particles_in_every_vision_mode` holds each ΔE 15 from every particle and every other operator in every colour vision.
- **Graphics.** A player setting, Full (the default on every device) or Light, with a one-time switch to Light after sustained slow frames at Full, said in the status line and to screen readers; it never switches back by itself.
- **Refused move.** The rose-red edge `#ff4d6a` on the refused cell's own rounded square, eased through `StageLight`, never a dot, no shake; reduced motion keeps a still edge for 1.3 s, high contrast a wider edge with a white inner line.
- **Reduced motion.** The grain stays visible but still. A rotated operator's aura turns with its pill.

### 15.32 The wave on the stream

Players did not connect the HUD's wave list with the board (feedback, 2026-11-25). While a wave is planned the board now says it where it will happen:

- **The stream.** Each Emitter's predicted path is a dotted line 3 px wide (4 px in high contrast) in its particle's colour at alpha 0.9, over a dark line, so it reads on glass cells and on the entropy patterns.
- **The badge.** A stream that runs straight for two cells or more, with no operator in either, carries the wave's count ("x3") on the edge between its first and second cell: light text on a dark plate with an edge in the particle's colour. The number is the news, never the colour alone. A stream that is turned or ends in its first cell has no badge.
- **The Emitter.** Its own count sits on a dark plate, and an Emitter that emits nothing this wave shows a dim "x0". Once the level is over no count is drawn.
- The badges are drawn with the path lines only: not during a replay, at the end, or with the paths switched off. Screen-reader texts do not change; the Emitter's description already says what it emits.

The same change settles two things left open by 15.30. Level 2's tutorial also shows how to remove an operator (the step of level 6), so a keyboard player sees the Remove key next to "Drag a Kin to move it". In the landscape rail the Tutorial pill keeps its keycap after Hint only when it shares Hint's line; on another line it goes without it, because the keycap would make that line taller (Russian at font scale 2.0 on 960x540). The title's text column is never narrower than at font scale 1.0.

- **Amendment (2026-12-22): the phone audit (15.42).** Streams on one line run side by side, a line starts after its Emitter's particle, and counts and crosses keep off every number and frame (15.42, What the board draws).

### 15.33 Particles and what operators show

An addition (2026-11-27). The owner approved the mock `.superpowers/mocks/2026-11-26/particles.html` (its "Flow" section, design A with design C's rings). It changes how a particle is drawn and how an operator's action is shown. It changes no rule: `GameSession`, `CascadeResolver`, the operators, the score, chaos, sounds, vibration, screen-reader texts, the action log and play data stay as they are. It overrides 8.2 (the Fragment row), 14.3 (the patterns) and the look spec's (`2026-11-20-game-look-design.md`) particle paragraph and Light budget, which are amended with it.

- **Glass beads.** At the Full, Light and reduced motion look levels a particle is a glass bead in its type's shape (circle, square, triangle, diamond, with rounded corners) and colour: a shaded body, a sheen, a thin rim. It has no fill pattern and no Solus core (the sheen is the bead's light). 14.3 becomes "shape first, colour second": the silhouette carries the type, also in every colour-blind mode. In high contrast the particle is drawn as before this ruling: the flat shape, its fill pattern, the thick outline and the core. Size and place do not change (`Particle.radius_for()`).
- **The digit stays, also at density 1.** White with a black outline, as before; a density 1 particle shows "1" (the mock shows none; the owner chose to keep it). The outline, not the body, is what makes the digit readable on every type.
- **States.** Excited: two small droplets behind the bead, in place of the trail of halo copies. Dense: a wider rim round a darker body, with the halo as before. Refined: facet lines and a pale outer edge. Fragmented: the bead in four parted quarters. Under reduced motion the state letters ("EX", "DN", "RE", "FR") are written as before; high contrast keeps its present state marks.
- **Rings.** A lead particle sends out thin rings of light in its colour, slowly (one every 3 s; Excited 1.7 s; Dense 4.2 s): up to 3 at Full, 1 at Light, none under reduced motion, in high contrast or on an icon. Only the lead of a stack has rings; a bead under 9 px has at most 1 and under 6 px none; with more than 20 particles on the board the count falls to 2 and with more than 36 to 1. A ring rises and falls over at least 0.5 s and starts dark on a new bead. A ring never leaves its own cell by more than a third.
- **Small sizes.** Under 12 px of radius the bead uses a smaller picture; under 9 px it keeps the sheen and at most 1 ring; under 6 px only the body and a 1 px rim. The digit keeps its 8 px floor.
- **Icons.** Every small particle icon (the Emitter's type, the Observer's accepted types on the board and in the HUD, the wave list, tutorial captions and settled pictures, the colour-blind preview in Settings) is the same bead, with no rings. The hint path's start mark stays a flat shape: it is a mark on a diagram.
- **Operators change the particle.** What an operator did is shown on the particle, not only next to it. On the way in the bead goes "into the glass" of the pill: it fits inside the pill, is drawn at alpha 0.55 with a tint of the operator's colour, and the pill's sign is drawn again on top of it, because the sign is the operator's cue that is not colour. Then:
  - Kin (merge): one bead grows from the size of the largest input to its own, and its digit counts up through the real partial sums.
  - Tide: shatter, the bead is gone and a faint ghost with no digit drifts on a third of a cell and fades; refine, the facets grow in and a thin ring slips off behind like a shed skin; collapse, the bead shrinks, its digit counts down one by one, and a ghost of the lost half drifts back and fades.
  - Echo (duplicate): the copies appear on the pill, each with its real share as its digit, and peel apart along the stream.
  - Prism (fragment): the outputs fan out sideways and come back onto the stream line, each in its own type and colour, with one ray of light per output. This replaces "crystallizes, then fractures into colored shards" of 8.2: Prism divides like light through a prism. The perfect turn's crystal (the Equilibrium Wave) stays.
  - A particle that only passes shows nothing.

  The digit on screen is the real one at the landing and from 0.6 step after it, and any number shown in between is a real partial sum. Everything that reads a particle (screen readers, the cell inspector, collection) reads the real data the whole time.
- **Times, and no longer replay.** The operator's light is a spawner effect that starts with the pill's own light, peaks on the particle's arrival and lives 1.5 s (rise 0.5 s, hold 0.5 s, fall 0.5 s). The bead itself changes over 0.52 s at the standard step of 0.35 s when it runs free afterwards. When it enters another operator on the very next step it changes over 0.40 s: the owner accepted this shorter change (2026-11-27) so that no step gets longer and the replay, the wave times and the auto-pulse keep their lengths. What Tide leaves behind fades on real seconds (0.8 s) at any replay speed.
- **Reduced motion and high contrast.** Under reduced motion the board lands at once and writes the action word as before: no bead change, nothing left behind, no light. In high contrast the bead changes size, digit and place only (no alpha, no tint, no light), what is left behind is a fading outline, and the sign is still redrawn.
- **One baseline.** Particles that share a cell sit along their own travel axis, centred on the cell, the lead in front; they no longer fan out on a ring round the centre. Up to 4 on an axis are spaced `min(0.3, 0.8 / count)` cell and each shows its digit. 5 and more (an Emitter's wave travels stacked; the stored solutions reach 12) are a string of beads 0.8 cell long, drawn from the back, with the number on the lead and on a bead behind only when its density differs from the bead in front and there is room for it (the owner's choice, 2026-11-27, over keeping the ring fan or one bead with "x8"). The count and every density stay in the cell's accessible text and the cell inspector. Off the line on purpose: Prism's fan while it plays, floating words, the E1 / O1 tags and the Emitter's own count plate in its corner (15.32).
- **Meetings are a look, never a rule.** When two particles of different types pass near each other or travel together, each takes a little of the other's colour for about a second: at Full a soft thread of light between them, a lean of their rings towards the other's colour and a faint halo; at Light the halo only; nothing under reduced motion or in high contrast. Each pair meets once in a replay; at most 6 at a time at Full and 3 at Light; one over the cap is left out. A meeting never changes a digit, shape, type, score, chaos, sound, vibration, announcement, action-log event or play-data field, and it is never an error cue: only the two particles' own colours, no white flash, no `board.refused`, no shake. The bead's body, shape and digit are never recoloured.
- **Cost.** No shader, no shader loop, no SubViewport and no screen texture is added: beads, rings, halos and what operators leave behind are textured quads from one committed picture (`assets/look/beads.png`), coloured by vertex colour so the colour-blind modes need no second picture. The amended Light budget is in the look spec, section 7.
- **Amendment (2026-12-22): the phone audit (15.42).** In a replay a number or a word is at least 12 px high and stands free, or it is not drawn; the perfect wave's pattern lies under the pieces (15.42, What the board draws).

### 15.34 The clean board

An addition (2026-11-30, design `2026-11-30-first-run-clean-board-design.md`,
Part B). Overrides 15.16's rail sentences, 15.25's strip and panel, 15.14's
"HUD fit" list, 15.19's rewind placement, 15.29's HUD row and 15.30's pill
place.

Amends 5.3 and 15.14 (owner decided, item 3, 2026-12-01): the per-source
wave chips (`WavePreview`) are gone. The Emitter plates show the counts (15.32)
and the wave readout speaks the whole wave: its accessible description reads
"Next wave: 3 Amplitude circle particles from Emitter 1, moving down; ..." while
planning, "This wave: ..." during the replay and "No more waves." once the level
is over (`WaveIndicator.set_wave_particles()`, `next_wave_spoken()`). The
tutorial's `wave` point highlights the readout. Nothing about the wave is lost
to a keyboard or screen-reader player.

The board screen has no side panel, strip or panel box. A header (level line;
count line with wave readout and pips, score, three star marks with written
targets, the Observers readout, combo goals where the level asks for them;
one help sentence of at most two lines) sits above a thin board-wide gauge
over the board; one control row (tray, Rewind and To wave 1, Hint, Tutorial,
Restart, Notes when present, Pulse with the countdown) sits under it; Levels
is top left, the flag and Settings top right; a key line built from the
bindings sits at the bottom edge except on touch. Turn and Remove are 44 px
buttons beside the selected operator. When the stacked form would put the
cell under the level's floor and the side form gives a larger cell, the header
and the controls move to the two sides ("wings"). One pure plan decides every
size. Every readout the panel had stays reachable by keyboard and spoken in
full. The wave list leaves the screen; the Emitter
plates (15.32) show the counts and the wave readout speaks the whole next wave
(amends 5.3 and 15.14). From level 2 the count line also shows par (15.38).

Amendment (owner 2026-12-02: help sentence and level title lead; the same
day, the count and combo lines too). The level line, the count line, the
combo line and the help sentence start at the leading edge (left in left to right,
right in Hebrew), never centred, in every form. Stacked they share the
board's leading edge, so the text lines up with the board and the gauge; a
line wider than the board centres the whole block of lines on the screen
instead (equal margins on both sides; owner, the same day). The count line
reads wave readout, Observers, par chip, then the stars and the score last,
so the room the score keeps for a four-digit score and its gain sits at the
line's trailing end, not as a gap in the middle. Only their horizontal place changes: widths, heights and
the give-way order stay as above. A count or combo line that wraps starts
each line at the leading edge too. The control rows stay centred. The tutorial's caption words and its step line
("Step 2 of 5" with its pips) lead the same way (amends 15.10); its picture
stays centred and its buttons stay where they are.

Amendment (owner 2026-12-03, after the HUD audit; replaces the stacked part
of the amendment above). Stacked (landscape and upright), the level line,
the count line, the combo line and the help sentence are each centred on the
screen's middle, rect and text alike, so the header, the gauge, the board
and the control row share one axis (the leading column gave the screen three
left edges). In the wings the lines still lead from the wing's leading edge,
and the tutorial's caption and step line still lead. The order on the count
line is unchanged. On the count line the wave readout, the Observers
readout, the par chip and the score stand on one text baseline (the
score's); the three stars stand an equal distance apart, each mark centred
under its star. A count line on one line is centred by what is seen: the
score keeps room at its end for a longer score and the gain, and the line
moves by half of that room toward its end (never past the screen's edge), so
its ink, not its box, is on the axis. The help sentence's two lines have no extra line spacing, so
both fit the two line heights the plan reserves. In the landscape stacked
control row every gap is 8: between the two rewind buttons, between the
buttons, and before Pulse. The context buttons (Turn, Remove) also keep off
Emitter, Observer and Barrier cells where a side allows it (trailing,
leading, above, then below; the pieces give way before another operator
does), and stand on an opaque ground so the stream is not seen through them.

Amendment (owner's yes, 2026-12-03, after the HUD audit: the side layout on
tablets). It replaces the sentence above "When the stacked form would put
the cell under the level's floor and the side form gives a larger cell".
In the landscape form the plan takes the wings whenever they give the larger
cell and the stacked plan is cramped, which means any one of: its cell is
under the level's floor (as before); it took a give-way step past "gaps"
(the level line in the corners, one line of help, ...); or its cell is under
0.8 of the wings cell (`BoardLayout.prefers_wings()`, `WINGS_CELL_SHARE`,
`WINGS_AFTER_STEPS`). A tie stays stacked. Before, stacked was kept whenever
its cell reached 44 px: level 13 at 1024x768 had a 45 px board where the
wings give 62, level 18 45 against 56. `WINGS_MIDDLE_MIN` and the step
`wings_refused` stay; upright never takes the wings; the sideways phone form
is unchanged (always wings, the same wing widths and cells).

Settled the same day to the owner's words, "use the side layout when the
board comes out clearly larger": a step past "gaps" sends the plan to the
wings only when the wings cell is at least 1.15 times the stacked cell
(`WINGS_STEP_GAIN`). The floor and the 0.8 share are unchanged and need no
gain beyond theirs (a stacked cell under the floor still takes the wings
for any larger cell: 1024x768 at font 1.5, levels 13-17, 41 against 42).
After a step, a smaller gain never takes the wings: the first reading
also flipped on a 1 px gain (level 11 at 1024x768, font 1.5: 46 against
45), and the wings never show the key line and cut the cue's "Press T for
the tutorial." Against that reading, 1024x768 levels 23 and 24 (45 against
48) and, at font 1.5, levels 11 and 12 (45 against 46) are stacked again;
every other level at 960x540, 1024x600, 1024x768, 1280x720, 1366x1024 and
1180x820, at font 1.0 and 1.5, keeps its arrangement (most of them are
wings by the 0.8 share alone, levels 7-10 at 1280x720 among them).

The same day, the wing itself:
- The level line may take two lines in a landscape wing, when even its short
  form ("Lv 25: ...") would be cut at the wing's width. It gives the second
  line back first when the wing is too tall: the new first wings step
  `level_one_line`. A sideways phone keeps one line and never takes the step.
- The wave readout no longer wraps its pips one by one. Too narrow for one
  line it drops its heading ("NEXT WAVE"; the accessible name keeps it, the
  current pip's play arrow still tells a replay); narrower still, the heading
  stays and all the pips go under the text together. This holds in every
  form; on a phone held sideways the count line is a row shorter, so some
  wings take fewer give-way steps (never more).
- A landscape left wing grows into the width the board does not use (up to
  300 at scale 1; `BoardLayout.wings_spare()`): never when that would cost a
  pixel of cell, a give-way step, or the par chip. A sideways wing never
  widens.
- The par chip may take a line of its own, in its widest form that fits, in
  two cases: in a wing, when that costs the board nothing (the same cell, no
  new give-way step); and wherever the wave readout dropped its heading and
  no form of the chip fits on the other parts' lines, where the chip takes
  the row that saved (it stood beside the Observers readout under the wrapped
  pips before). A form that fits on the other parts' lines always comes
  before a line of its own. Otherwise it never adds a line (15.38).
- A required combo whose name is too wide to stand beside "Needs:" goes
  under it, so it stays inside the wing.

- **Amendment (2026-12-17, owner): the control row without Pulse.** On a level with no countdown (1-13) there is no Pulse button (15.41): the control row is the tray, Hint, Tutorial and Restart (Rewind joins from level 29), measured at the whole inner width (`BoardLayout`, NO PULSE); upright and in the wings the other parts take Pulse's room, and the measured right wing is kept. Pulse still carries the countdown from level 14. The rows decided by data (Pulse, the wave readout, the score and par chip of a pieces level) never come back through "Show all controls". The `LAYOUT_FALLBACKS` lines were measured again. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** The controls stand in one place each and never scroll, the help sentence is never cut, the wave banner has no times and covers no cell; Rotate, Remove and the context buttons are gone; the give-way steps are those of `BoardLayout`'s header (15.42, The controls; What the board writes).

### 15.35 Phones, old to new

An addition (2026-11-30, Part C). Amends 15.16 and 15.25.

The reference devices are the table in Part C.1, sized by the browser's
visible area with its bars shown, and include the Galaxy S20 (about 360x664 /
360x712 upright, 752x290 sideways) and the iPhone 13 (390x664 upright,
750x340 sideways). Upright windows are laid out at their own size from 320x540
(was 360x560). A landscape window under 540 points tall on a touch-only
device is a sideways phone (left again at 560 tall; entering or leaving it is
a flip as in 15.25; a short desktop window stays landscape): it is laid out
at its own size down to 280 tall, in the wings arrangement, and offers "Turn your phone upright for a bigger board." when the cell falls
under the level's floor (once per visit of a level, key-free, ended by any
board action); the orientation is never locked. A board whose rows do not fit
at 24 px there takes the cell that fits, never below 22 px unless the width
binds (ruling F7, amended 2026-12-01; step `cell_to_fit`). Where the width
binds, a board too wide for the column between the wings keeps the width's
cell, which may be under 22 px (step `cell_to_width`; ratified 2026-12-01:
12-wide boards get about 21 px at 667x325 and 15-18 px at 568x270, because a
board that scrolls sideways would be worse); the board never runs under a
wing. Wings that would leave the board's column under
`BoardLayout.WINGS_MIDDLE_MIN` (128 px times the font scale) are refused in
every form: at font 2.0 a phone held sideways is laid out stacked (step
`wings_refused`), its page scrolls and the upright line offers the bigger
board. Every step past "gaps" that a reference size takes is listed with its
reason in `test_hud_layout_smoke`'s `LAYOUT_FALLBACKS`. Every screen uses
the sideways size (amendment of 2026-12-03 below). Below 280 tall it
scales evenly; the iPhone SE 1st gen held sideways (~270) is the one named
case under 44 px targets and 12 px text. A phone is "small"
(cell floor 24) when it is under 360 wide or 600 tall. The page behind the
canvas is the stage's colour; the canvas stays inside the safe area.

- **Amendment (2026-12-03, owner's yes; design audit B9/D3): the menus
  sideways.** The menus no longer keep the landscape base on a phone held
  sideways: the creator splash, the title and its play data cards, level
  select, Settings and the result screen are laid out at the phone's own
  size, at scale 1 down to 280 tall (scaled evenly below, as the board), with
  44 px targets and 12 px text. The Synth Console and Dark Stage looks are
  unchanged; only the layout is new. The splash keeps its upright build
  (Continue in a footer under the scrolling note). The title takes its
  TitleLayout candidates: the stage band beside the column (SIDE) where it
  fits, on 844x390 and 870x350 at font 1.0, otherwise the column alone
  (QUIET), and the page may scroll; the play data cards set their buttons in
  equal widths, two a row where needed, with the text scrolling inside the
  card. Level select keeps its worlds in rows of five cards where they fit
  (fewer on 568x270 and at large font scales), its list scrolls and Back
  stays on screen. Settings keeps its tab row, one line of every shown tab,
  over a page that scrolls, and its footer. The result screen keeps its
  fixed footer, one line of buttons, and its own scrolling tab page; the
  outcome column stands beside the tabs and scrolls inside itself (at most
  half the width, a win's score fitted to it). The result screen's THREE
  LINES floor (upright, owner 2026-12-03) does not apply sideways: three
  lines of body text do not fit beside the outcome in 280-390 px, so the
  page keeps at least 44 px and only the short label ("Retry with notes")
  gives way before the type is squeezed. A flip
  between upright and sideways still reopens the screen with its params
  (15.25). Tests: the sideways passes of `test_menus_smoke`,
  `test_settings_tabs_smoke`, `test_result_tabs_smoke` and
  `test_splash_smoke` (568x270, 667x325, 752x290, 844x390, 870x350 on touch,
  font 1.0, 1.5 and 2.0, Hebrew at 844x390; shared checks in
  `tests/ui/sideways_menus.gd`), and the phones of
  `test_title_fit_sweep`'s `PHONE_SIZES`.
- **Amendment (2026-12-04): one full row sideways.** The rules above passed
  every check and still failed players: at 568x270, font 2.0, level select's
  header and readout left about 15 px for the cards; Settings showed about
  25 px of page there and about one row at 752x290, font 1.5; at 844x390,
  font 2.0, a win's heading filled the outcome column and its stars and
  score were below the fold. The rule now: nothing a player needs is hidden
  without a visible way to reach it, and a fixed header that leaves the
  list or page less than one full row (one card row; the open tab's first
  row) has failed. Level select and Settings give way in a fixed order, one
  step a frame and only while the row does not fit, again from the start
  after a resize or a change of font scale or contrast: tighten the gaps;
  put the header on one line and shrink the heading (never under 12 px text
  or 44 px targets); then let the header scroll. Back stays reachable
  either fixed alone (level select: Back and the readout stay, the title
  and the star total lead the list; Settings, while the tabs still fit
  beside Back: Back on the tab line, the title and readout lead the page)
  or with the whole header leading a page that starts at its top with Back
  in view (Settings, last step). Settings also hides its empty status line
  before the header scrolls. Level select's cards give way last: at large
  font scales a card stacks its stars over its best score, and with best
  scores saved it is taller than a 280 px window (277 px at font 2.0), so
  while the list is still short the cards stop stacking and take the width
  of their stars and best score on one line, in fewer columns. On the result screen a win's stars and score
  must lie inside the outcome column on entry: after the short label the
  heading takes a step down and the score goes on one line beside the
  stars. Each button on the result footer's one line is as tall as the main
  button. In landscape the main button stays taller (`SIZE_BUTTON_PRIMARY`,
  style spec) and upright it has a line of its own, both by design.
  Upright, landscape and tablet layouts are unchanged. Tests: the
  `row_problems()` and `outcome_problems()` checks of
  `tests/ui/sideways_menus.gd` in the sideways passes (each smoke runs them
  alone with `-- --sideways`).
- **Amendment (2026-12-04, review): the give-way rule, measured on entry.**
  "One full row" is measured where the row is drawn as the screen opens,
  not against the scroll area's height: a header part that scrolls with the
  list or page counts against it. The give-way order is now, for level
  select: gaps, one line (smaller heading), the cards (stop stacking, fewer
  columns), and only then the header scrolls (the title keeps the smaller
  type of the one-line step); for Settings: gaps, one line, no empty status
  line (and no gap above an empty footer), the title and readout scroll as
  one small line over the page while Back stays fixed (at the start of the
  tab line, where Left from the first tab reaches it, mirrored right to
  left) and the page then opens at its first row, the title's line just
  above the fold; last the whole header leads the page. That last step is
  the one stated exception: nothing is fixed any more, the page opens at its
  top with Back in view and holds its first row whole once the header has
  scrolled away (Screen reader at 568x270, font 2.0, is a 248 px row in a
  280 px window). The steps are driven by one shared helper
  (`src/ui/give_way.gd`). A change of font scale or contrast starts the
  steps again; a resize within the sideways form (a browser toolbar) keeps
  the steps, the scroll and the focus and only adds steps while short,
  unless the view grew by more than 15 %. The result screen applies the
  outcome rule to failures too (the score inside the outcome column on
  entry), its tab page keeps at least one full line of body text sideways
  at every font scale, and its rescue steps (the short label first) run at
  font scale 1.0 too. Level select sideways keeps whole words: no card is
  narrower than the longest word of a level name, and a locked card's
  caption ends after a whole word with "…" or is hidden (the lock stays;
  the sentence is in the readout and the accessible name). The play data
  card shows at least two whole lines of its text (buttons on one row where
  that is lower, at the caption step, smaller still in the tight pass,
  never under 12 px). The creator splash keeps the smallest drawing beside
  the note when the note scrolls, at its top, and leaves it out when even
  then the heading and the first line would not show on entry. Tests:
  `row_problems()` (now at the entry scroll), `outcome_problems()` (wins and
  failures), `page_problems()`, `card_problems()`, `consent_problems()` and
  `splash_problems()` of `tests/ui/sideways_menus.gd`, at font 1.0, 1.5 and
  2.0; the footer heights and the Back links of the sideways passes; a
  toolbar resize in `test_settings_tabs_smoke` and `test_rotation_smoke`.

- **Amendment (2026-12-17, owner): phones without Pulse.** Upright, sideways and in the wings, a level with no Pulse (1-13) lays out its rows without it, the other parts taking Pulse's room (`BoardLayout` NO PULSE; a plan with no Pulse ignores `row_alone`). The HUD layout matrix now includes a first stretch board and a waves step board (`test_hud_layout_smoke`: levels 1, 9 and 11 show no Pulse). See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** Sideways the operator tiles stand in the trailing wing with the other controls and the leading wing holds information only; only its readouts scroll. Level select and Settings keep their first rows whole under a one-line head (15.42, The controls; Results).

### 15.36 A countdown on every level (from level 14 since the amendment of 2026-12-17 below)

An addition (2026-11-30, design `2026-11-30-first-run-clean-board-design.md`, Part D; values decided by the owner 2026-12-01, items 1 and 2). Overrides 5.1's "unlimited time", 15.12's "auto-pulse is for World 5 and, at most, the end of World 4", and 15.14's amendment of 2026-11-28 (withdrawn). Amends 15.30 (level 21's cue) and narrative A.8 (`2026-11-20-narrative-design.md`: the new days shorten the day-1 table below, x 0.85^(N-1) on day N, floor 30 s).

Every level has a wave countdown (`"auto_pulse": {"plan_seconds": N}`), at the Standard setting:

| Levels | Seconds per wave |
|---|---|
| 1-5 (World 1) | 60 |
| 6-10 (World 2) | 55 |
| 11-15 (World 3) | 50 |
| 16-20 (World 4) | 45 |
| 21, 22, 23, 24, 25 (World 5) | 90, 85, 80, 70, 60 |

Within each world the seconds never rise; World 5 starts above World 4 on purpose (the biggest boards; a careful first plan of level 21 takes about a minute). Pulse can be pressed at any time; at 0:00 the pulse fires by itself, once. Wave 1 starts with no break; the 2 s break ("Next wave in 2") stays before every later wave, and a rewind to wave 1 has none either. The countdown is on the Pulse button (15.14 as amended 2026-12-01): the time and a line that drains, a warning shape in the last 10 s (never colour alone, no pulsing or flashing), a held state ("‖"), a whole-second step under reduced motion, an outlined track in high contrast, "Skip" with no time during the replay. Pulse's accessible name carries no changing seconds; the countdown is spoken when wave 1 starts and at 10 and 5 s, and the first countdown of a save adds "Settings can give more time." once. The "Auto-pulse timer" setting keeps Standard, Long x2, Very long x4 and Off (WCAG 2.2.1); Off removes the countdown, its break and its line, and Pulse shows its word only. On level 1 only, wave 1's countdown starts at the first placement; until then the clock is held (`WavePacer.HOLD_GUIDE`), and the hold does not return in that visit. Level 21 no longer introduces the timer: its cue and its intro sentence about it are gone, and it left `CUE_LEVELS`. The simulation and the verifier still ignore time. Play data: `timing.waves[].auto` and the action log's `pulse.auto` are true on many more levels; no schema change, and the build number (0.36.0) splits before and after.

**Tests.** `test_level_progression_format::test_shipped_levels_auto_pulse_schedule` (the table), `test_hud_reveal` (the countdown on every level, hidden at Off), `test_wave_clock` (wave 1 starts in planning, the break from wave 2), `test_pulse_face`, `test_wave_timing_smoke` (level 1 at 60 s, Off, the Pulse face states, `HOLD_GUIDE`), `test_board_smoke` (the guided start with a running clock).

**Amendment (2026-12-11): a hold for the follow-me demo.** From 15.30's amendment of the same day. A new hold reason, `WavePacer.HOLD_FOLLOW`: on a start of levels 1-4 that shows the demo, the wave clock (the planning time and the countdown) stands still while the board's own animation of the wave's moves plays, about 2-4 s per wave, and only then (our call). It ends with the animation or at the player's first board action, whichever comes first. The hold starts with the animation, not with the wave: the clock runs for the short quiet time before it (`GameBoard.FOLLOW_QUIET_SEC`, 0.3 s on wave 1; 15.30). The clock is **not** held while the player repeats the moves (owner): the countdown runs as on any other wave. Under reduced motion there is no animation, so there is no hold. `HOLD_GUIDE` is unchanged and is asked first: level 1's wave 1 still waits for the first placement, also on a visit that shows the demo. The hold is driven from the board's `_process`, so a board that is not processing never holds the clock. Tests: `test_wave_timing_smoke` (`_test_follow_hold`), `test_board_smoke` (`_test_follow_me`).

**Amendment (2026-12-17, owner): a countdown from the countdown step.** "Every level has a wave countdown" now reads: every level from 14 (`GameTypes.FIRST_COUNTDOWN_LEVEL`, the countdown step, cue "New: each wave has a clock.", at the timer setting Off "New: Pulse sends each wave.") has one. Levels 1-13 set `"auto_pulse": null`: the countdown is removed in the data, not hidden in the HUD, so `WavePacer` cannot fire a countdown nobody sees, and `test_shipped_levels_auto_pulse_schedule` exempts them. The table in the 64-level numbering: 60 s on 14-31 (Hum), 55 on 32-44 (Surge), 50 on 45-50 (Feedback), 45 on 51-59 (Undertow), and 90, 85, 80, 70, 60 on 60-64 (Stillness). "On level 1 only, wave 1's countdown starts at the first placement" moves to level 14 (`WavePacer.HOLD_GUIDE`), where "Settings can give more time." first plays; level 1 keeps its guide glow and has no countdown. The narrative's new days (A.8) shorten only the levels that have a countdown. See 15.41.

### 15.37 First run

An addition (2026-11-30, design `2026-11-30-first-run-clean-board-design.md`, Part A). Amends 15.21 and 15.22.

On a save with no star, the creator splash's Continue opens level 1, not the title. The title, its play data question and its language bar are first shown after level 1. Nothing is sent before the player answers; the first win of a player routed this way is not counted. A player with no star is routed to level 1 on every launch. 15.30's tutorial rule is unchanged for this start. 15.22's sentence on the language bar's first show and the question "on the first launch, over the open bar" now reads "on the first title of a launch".

The play data card gains a fourth button of the same size, "Not now", which has the focus and answers Escape (Escape was Level counts only). "Not now" stores nothing but its own counter; sharing stays off and nothing is sent. The card asks again on the next launch, at most twice; after that the question is only in Settings, Progress (amends 15.21, where the question never returned). The attempt number is game state, counted on every finish, also before the answer (amends 15.21).

### 15.38 Levels 1-10

An addition (2026-11-30, design `2026-11-30-first-run-clean-board-design.md`, Part E; owner decided items 5, 8 and 13, 2026-12-01). Amends section 7's World 1 and World 2 tables, 15.5, 15.12's note on `allow_static`, 15.30's cue list and the simpler-start design's level table (`2026-11-27-simpler-start-design.md`, Pacing).

**The levels.** Levels 1-10 are replaced in place (25 levels in all; levels 11-25 keep their boards and solutions). Each teaches one idea, said in one sentence by its "New: ..." cue (at most 40 characters, no keys, no device-specific verbs), on a board of 3x3 to 6x6: Kin (1), facing (2), merging (3), one type per Observer (4), the cap of 9 and Rewind (5), Tide (6), the gauge and its Overlord end (7), the Perfect Loop and the Tide's halving of density 5 or more (8), the Basis end and the Equilibrium edge bonus (9), then a practice level with both gauge ends, the cap and a type that has no Observer (10, no cue). The tables are in section 7's amendments. From level 2 the obvious move is wrong and the path preview shows why before the pulse; each level's `_design` records its solution's shape, and no two stored solutions share a shape. Level 1 has one wave and keeps `"guide": true` (guide glow, silent arming, facing right). `"entropy": null` on 1-6; the gauge from 7. `allow_static` stays on 1-3 only (15.12; since 2026-12-02 level 1 only, and every later wave asks for a move). `required_combos: ["perfect_loop"]` stays on level 8, so combo goals show on 8, 18, 23 and 25. Level 5 teaches Rewind with a tutorial step and its hint; `HudReveal` is unchanged (Rotate from 2, score from 3, Remove and Rewind from 5). On levels 1-5 the intro is at most 15 words and the hint at most 20. Every tutorial plays the obvious move first, then the fix.

**Level 1 stays 3x3** at the 104 px cell cap (owner decided, item 13). A 3x3 board at that cap may look empty; it is watched in the playtests (Part G) and the cap is lowered only if players say so.

**Cues.** The cue levels are 1-9, 11, 14, 16, 17 and 19 (`CUE_LEVELS` in `test_level_progression_format`); 21 left the list in release 4, when it no longer introduced the timer (15.36). Levels 1-9 start with "New: "; the board adds the tutorial sentence on levels 6 and later only (15.30).

**Par** (owner decided, item 5). From level 2 the header's count line shows par: the operators used and the stored solution's count, "Kin 2 · best 1" (the level's one operator type by its display name, "Operators" on a level that offers two or more). The rules are the pure `src/systems/par_count.gd` (`ParCount`); the view is `src/ui/par_chip.gd`, node and `HudReveal` id `&"ParChip"`, shown from level 2 (ruling F11: the design's id `par` is this id; "Show all controls" shows it on level 1 too). Par is display only: no rule, score, star, sound, action-log event or play data field reads it, and there is no new level key.

- **"Used" is the peak:** the most operators on the board at once in any wave of the try, counted the same way for the player and for the stored solution (`ParCount.of_solution()`). While a wave is planned it is the peak so far: the finished waves' peaks and the most on the board in the wave being planned. A move or a turn costs nothing, an operator placed and removed still counts, and a rewind gives back the count of the wave it returns to.
- **Fit.** The chip sits in the count line where the other parts leave room (just before the stars and score, which close the line, or after an earlier part where that keeps the line count; never before the wave readout; amended 2026-12-02). Where there is too little it drops the name ("2 · best 1"), then the words ("2/1"). It never adds a header line: where the other parts fill one whole line, the chip is put away at that size, hidden and no Tab stop, and the result screen's Summary still gives the count (upright tablets and font 2.0; never a phone at font 1.0; each case pinned in `test_hud_layout_smoke`'s `PAR_CHIP_AWAY`).
- **Screen readers.** Its accessible name and tooltip are always the whole sentence ("2 operators used; the best solution uses 1."), and it is a Tab stop in the count line's drawn order, before the combo goals.
- **Result screen.** The Summary adds "You used 2; best is 2." It never names a cell, place or direction of the solution.
- **Stars stay score-based** (amends 15.5). A level that shows par usually gives one spare operator (levels 6, 9 and 10 give none by design: par = stock) and sets its 3-star score above the stored solution's score less 50, so three stars and matching par come together. `verify_levels.gd` warns when a level 2-10 sets its 3-star score at or under the solution's score less 50; on levels 11-25, whose stars this programme does not change, it prints the same gap as a note (raising them is the owner's call). *(Amended 2026-12-01, owner: the stars of 11-25 were raised to fit par, and the gap is a warning on 2-25; see 15.5.)*

**Old saves** (owner decided, item 8). Testers' stars on levels 1-10 now sit on new puzzles; that is accepted for test builds. The build number is raised (0.35.0). On the first load of a save from before the new levels (`SaveManager`'s `meta/levels_version` below `LEVELS_VERSION` = 2) that has any progress, the tutorial facts and fail counts of levels 1-10 (`tutorial/seen_<n>`, `tutorial/popped_<n>`, `progress/fails_<n>`) are reset once (`migrate_levels()`); stars, best scores, unlocks and every level 11-25 fact are never wiped. The version is then stored, so it never runs again.

**Tests.** `test_level_progression_format` (`CUE_LEVELS`, the "New: " prefix, level 1's one wave, the shapes), `test_par_count`, `test_level_verifier` (the par gap warning and note), `test_save_manager` (old saves: stars kept, flags of 1-10 reset once, 11-25 untouched), `test_hud_reveal`, `test_tutorial`, `test_display_names`, `test_i18n`, `test_ru_glossary`; `verify_levels.gd`, `hint_player.gd` (also `--scramble` and `--late 1`), `test_full_game`, `test_board_smoke` (guided start) and `test_hud_layout_smoke` (the chip's fit and `PAR_CHIP_AWAY`).

**Amendment (2026-12-11, owner): the trap is for the first try.** From 15.30's amendment of the same day. "From level 2 the obvious move is wrong and the path preview shows why before the pulse" holds for the first try of a level only. On levels 1-4, after one finished try that was not won and until the first win, the board plays each wave's moves of the stored solution and the player repeats them, so from the second try the trap of levels 2-4 no longer has to be found alone. Besides level 1's guide glow, this is the one place where the game shows the stored solution's cells and facings unasked; the hint (15.17) and "What happened" (15.11) are unchanged. Level 5 is never shown: there the player works it out alone and tries Rewind, and levels 6-10 are never shown either. No level file changes: no new key, and the boards, solutions, cues, tutorials, par and stars of levels 1-10 are as above. Level 1's guide glow on the first visit is unchanged.

- **Amendment (2026-12-12, owner): every tutorial is shown on the first visit.** "All tutorials should be shown." A fresh start of a level whose tutorial was never seen opens it, on every level that has one (practice levels included, 15.40). This replaces "No level opens its tutorial on the first visit" (the 2026-11-28 amendment above) and the title of this section. Unchanged: the after-two-tries opening, the Tutorial key and pill, Restart and resume showing nothing new, the cue on a teaching level when the tutorial does not open, and the follow-me demo, which still needs a try that was not won and so never runs on a first visit. The numbers in this section and in the follow-me amendment are the old ones; 15.40 gives the new numbers (follow-me now runs on levels 1-12).
- **Amendment (2026-12-17, owner): par is a star rule on the first stretch; the first boards.** Level numbers here are the 64-level ones. Nine new boards (2-10, the first stretch) now stand after level 1, and the levels this section rebuilt are 1, 14, 19, 24, 29, 32, 35, 38, 41 and 44 (14, old "Turn", is now "On the Clock", the countdown step). On levels 1-10 (`"stars_by": "pieces"`) par is not display only: "used", now the most pieces on the board at any pulse (a piece placed and taken back before the pulse does not count), is the star rule against the stored line's count; the score is hidden there and the par chip shows only once the level has been won. On score levels the chip shows from 14 and "Stars stay score-based" holds. `allow_static` stays on level 1 only, and the static-play check is skipped on a one-wave level. The demo does run on a first visit (15.30 as amended 2026-12-17), which settles this section's "never runs on a first visit" of 2026-12-12. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** The texts of the first levels are rewritten and the control reveals moved; the boards, solutions and stars are unchanged (15.42, The ladder).

### 15.39 Words of relief

An addition (2026-11-30, Part F). Amends 15.11 and 15.16.

Text that ends a try or refuses a move names what happened and the next step, never blame. The result tab is "What happened", its entries are notes, the missed pattern is "A pattern to try", the retry is "Retry with notes on the board", an unfinished level is "Not yet", and a refusal says how to go on. "Lost" stays a particle term only.

- **Amendment (2026-12-17, owner): the miss words.** A miss says what an Observer got against what it asks, calmly, never red: "0 of 2: 2 short.", "5 of 4: one too many." (too many is drawn in `light.solus`); on the first stretch the board adds the next step, "Change the board, then tap the Observer.". The result screen's note says "O1 got 5 of 4: one more than it asks." with "Send one less.". A placement with the stock used up names the next step: "No Kin left. After up, a tap takes one away."; a pulse from an empty first-stretch board: "Place a Kin first.". See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** A refusal says what to do instead and goes with the next action (15.42, What the board writes).

### 15.40 Practice levels

An addition (2026-12-12, owner). Amends 15.12, 15.14, 15.30, 15.36 and 15.38.

The owner's words (Russian, paraphrased): after every level that teaches something, add a couple more levels so the player can consolidate what was shown, and only then a new level with the next idea; until now every level was harder than the last and players did not understand how to play. Asked where: "the whole game". And: "all tutorials should be shown" (15.30 amendment of the same date).

- **The order.** Every level that brings something new (it carries a "New: ..." cue) is followed by two practice levels: the same idea on a new board, no new rule, no cue. The first is about as hard as the teaching level, the second a little harder, and neither needs the next idea. Where a no-new-rule level already followed a teaching level, it counts as one of its practice levels.
- **48 levels.** The teaching levels were 1-9, 11, 14, 16, 17 and 19 of 25; 23 practice levels were added, for 48. Old -> new numbers: 1->1, 2->4, 3->7, 4->10, 5->13, 6->16, 7->19, 8->22, 9->25, 10->28, 11->29, 12->30, 13->31, 14->32, 15->33, 16->35, 17->38, 18->39, 19->41, 20->42, 21-25->44-48. The new practice levels are 2, 3, 5, 6, 8, 9, 11, 12, 14, 15, 17, 18, 20, 21, 23, 24, 26, 27, 34, 36, 37, 40 and 43. The teaching levels are now 1, 4, 7, 10, 13, 16, 19, 22, 25, 29, 32, 35, 38 and 41 (`CUE_LEVELS`).
- **Worlds keep their themes (our call).** Five worlds of uneven size, `GameTypes.WORLD_SIZES` = 15, 13, 6, 9, 5: Hum 1-15, Surge 16-28, Feedback 29-34, Undertow 35-43, Stillness 44-48. The story's five worlds (15.27) and what each teaches stay together; level select shows the worlds one after another and scrolls.
- **Rules that follow a level number** move with the level they meant: the Rotate button and the par chip from 4, the score from 7, Remove and Rewind from 13 (`HudReveal`); the cue's tutorial sentence from 16; the follow-me demo on levels 1-12 after a try not won (the teaching levels 1, 4, 7, 10 and their practice levels; our call), and on the first visit of levels 1-3 and every teaching level (15.30 amendment of 2026-12-12, owner); no gauge on 1-18; the countdown by world (Hum 60 s, Surge 55, Feedback 50, Undertow 45; 44-48 keep 90, 85, 80, 70, 60); Waiting Observers on 41 and 42 (and 43); `"guide"` and `"allow_static"` on level 1 only. Every practice level meets 15.12 (every wave asks for a move) and 15.38 (3_star from its stored solution's score).
- **Tutorials.** Every level has one; a practice level's is a short recap (one or two steps) of the idea it practises. Every level opens its tutorial on its first visit (15.30 amendment).
- **Old saves.** `SaveManager.LEVELS_VERSION` = 3: a save from 25 levels moves every per-level key (stars, best score, attempts, fails, tutorial seen and popped) to the level's new number once (`RENUMBER_V3`), and keeps the player's reach as `progress/unlocked_through`, so every level they had opened stays open; the practice levels before it are open but unplayed.
- **Play data (15.21, 15.28).** The `level` field now runs 1-48 and the server accepts that range. A level number in play data sent before this build means the old numbering.

**Amendment (2026-12-12, owner): the first rules get more levels.** (55-level numbering of its day: the 64 levels, worlds, thresholds and server range that replace its numbers are in the amendment of 2026-12-17 below and in 15.41.) The first rule (an Observer, a Kin turns a stream) has four levels and rules 2-4 (turning, merging, one type per Observer) five each: one teaching level and four practice levels. 55 levels in all. Seven practice levels were added in Hum. Old (48-level) -> new numbers: 1-3 stay; 4-6 -> 5-7; 7-9 -> 10-12; 10-12 -> 15-17; 13-48 -> 20-55 (+7) (`SaveManager.RENUMBER_V4`). The new levels are 4 "Top Shelf" (rule 1), 8 "Upstream" and 9 "Side Door" (rule 2: turning), 13 "After the Turn" and 14 "Head On" (rule 3: merging), 18 "The Fork" and 19 "Swap Sides" (rule 4: one type per Observer). The teaching levels are now 1, 5, 10, 15, 20, 23, 26, 29, 32, 36, 39, 42, 45 and 48 (`CUE_LEVELS`). In the 55-level numbering:

- **Worlds.** `GameTypes.WORLD_SIZES` = 22, 13, 6, 9, 5: Hum 1-22, Surge 23-35, Feedback 36-41, Undertow 42-50, Stillness 51-55. Level select keeps rows of five; Hum has 22 cards and the list scrolls.
- **Rules that follow a level number** move with their level: Rotate and the par chip from 5, the score from 10, Remove and Rewind from 20 (`HudReveal`); the cue's tutorial sentence from 23 (`GameBoard.CUE_SUFFIX_FROM`); the follow-me demo after a try not won on levels 1-19 (`TutorialPolicy.FOLLOW_LAST_LEVEL`; the teaching levels 1, 5, 10, 15 and their practice levels), and on the first visit of levels 1-3 (`FIRST_VISIT_PLAIN_LAST` stays 3) and every teaching level; no gauge on 1-25 (`LAST_LEVEL_WITHOUT_ENTROPY`); the upright cell floor 44 on levels 1-37 (`BoardLayout.FLOOR_LAST_EARLY`) and `cell_to_least` from 38; Waiting Observers on 48, 49 and 50; the countdown by world (Hum 60 s, Surge 55, Feedback 50, Undertow 45; 51-55 keep 90, 85, 80, 70, 60); `"guide"` and `"allow_static"` on level 1 only.
- **Old saves.** `LEVELS_VERSION` = 4: a save from 48 levels moves every per-level key to its new number once (`RENUMBER_V4`, applied after `RENUMBER_V3`, so a 25-level save gets both in order) and keeps the player's reach; the new practice levels before it are open but unplayed.
- **Play data.** The `level` field runs 1-55 (server migration 007). A level number sent before build 0.41.0 is in the 48-level numbering, and one sent before 0.39.0 in the 25-level numbering. So that "sent under build X" means "played on build X", every queued attempt keeps the build that queued it and goes out under that build, in a batch of that build only (`PlayTelemetry`, THE BUILD THAT PLAYED IT; before, a batch carried the build that sent it, so an attempt queued offline on 0.40.0 and sent by 0.41.0 would have been read in the wrong numbering). An attempt still queued from a build before 0.41.0 carries no build and is dropped at load with its events file (our call: its numbering cannot be told apart). The anonymous count is never queued, so it always carries its own build.
- **Numbers in this document.** Every section and amendment written before this amendment cites levels in the numbering of its own time, and that includes the amendments dated 2026-12-12 itself that came before it: 15.40 and its first-visit, Observer-tap and "Leftovers of the guide" amendments to 15.30 (and their fit probe, "levels 1, 4, 13, 19, 25, 41") use the 48-level numbering (`RENUMBER_V4` gives the new number: 4 -> 5, 13 -> 20, 16 -> 23, 19 -> 26, 25 -> 32, 41 -> 48). Only this amendment and what follows it use the 55-level numbers. A level number in a level file's `"_design"` text dated before this amendment is in an older numbering too.
- **The first boards on a phone (2026-12-12, our calls after the 55-level screenshots at 390x664, touch).** (1) A FINGER'S OWN CELL: on a touch phone with no key pressed yet, the keyboard cursor ring, its halo and the placement ghost under the cursor are not drawn until a finger has pressed a cell of the board in that visit (`GameBoard._touch_cursor_hidden()`): a practice level's first visit (no demo) opened with a white ring and a ghost Kin on a cell the player never chose (level 19's was not the solution's first cell), which read as a suggestion. The focus, the cell names and every spoken text are unchanged. (2) The path preview's "collected here" ring on an Observer is drawn inside the cell's glass square, with a gap where it would cross the cell's "O1" tag (`BoardMarks.collect_ring()`; it was a circle of 0.46 of a cell over the glass edge and the tag, level 19). (3) An Emitter's "E1" tag keeps off the emitted particle's bead: it moves toward its corner of the glass square by the least step that clears the bead, or is not drawn (`GridCell.emitter_labels()`; on a phone's cell it lay half under the bead). (4) Upright level select: every locked card's caption takes the height of the tallest one, so a caption that wraps one more line ("on level 20 to unlock it.") does not move its card's name (`level_select.gd`, EVEN CAPTIONS). (5) The first-visit demo stays on levels 1-3 and the teaching levels (`FIRST_VISIT_PLAIN_LAST` stays 3, owner rule of 2026-12-12): level 4, a practice level now, has it only after a try not won, like every practice level of 1-19.
- **Amendment (2026-12-15, owner): level 4 has the first-visit demo too.** Level 4 (Top Shelf) is the last level of rule 1, so the first-visit demo covers all of rule 1: `TutorialPolicy.FIRST_VISIT_PLAIN_LAST` = 4. This replaces point (5) above. The practice levels from 6 on still have it only after a try not won (levels up to 19). Tests: `test_tutorial_policy` (the constant, level 4 on the list), `test_board_smoke` `_test_follow_first_visit` (level 4 followed to a win on a fresh save).
- **Amendment (2026-12-17, owner): 64 levels, the first stretch first.** Nine new boards, levels 2-10 (the first stretch), stand after level 1, and every level from old 2 on moves up by 9 (`SaveManager.RENUMBER_V5`, `LEVELS_VERSION` 5: 1 stays, n -> n + 9). 64 levels: `GameTypes.WORLD_SIZES` = 31, 13, 6, 9, 5 (Hum 1-31, Surge 32-44, Feedback 45-50, Undertow 51-59, Stillness 60-64). The cue levels are 1-11, 14, 19, 24, 29, 32, 35, 38, 41, 45, 48, 51, 54 and 57 (`CUE_LEVELS`): each first-stretch board brings one idea and has no practice level of its own; 11 is the waves step (12 and 13 its practice) and 14 the countdown step. The rules that follow a level number move up by 9. Play data: `level` runs 1-64 (server migration 008); a level number sent before build 0.42.0 is in the 55-level numbering. "Numbers in this document" continues in 15.41. See 15.41.
- **Amendment (2026-12-22): the phone audit (15.42).** The practice levels 46, 47, 55 and 58 have a cue of their own, because each asks for something not shown before; the score shows from 12, the count of pieces from 15, Rewind from 30 (15.42, The ladder).

### 15.41 The first world

An addition (2026-12-17, owner; design `2026-12-17-first-world-design.md`, plan `docs/superpowers/plans/2026-12-17-first-world.md`, boards `2026-12-17-first-stretch-boards.md`). Amends 6.3, 6.4, section 7's World 1 table, 13.2, 13.3, 15.5, 15.7, 15.9, 15.11, 15.12, 15.14, 15.17, 15.23, 15.29, 15.30, 15.34, 15.35, 15.36, 15.38, 15.39 and 15.40, and the narrative design's A.8. Level numbers here are the 64-level ones; "old N" is the 55-level number of 15.40.

The owner's decisions (2026-12-16, design section 7): the first boards use only verbs the player can match to what they see (place, turn, straight flight, Barriers, the Observer's number, stock), one wave a board, with no countdown, gauge, score line or wave readout; the board shows the result live while the player places; tapping the Observer fires the pulse as the payoff; every other idea comes later, one at a time, each with a "New:" line. Waves come in as their own step. Stars on the first stretch count the fewest pieces. The hands are the tap cycle. An Observer needs exactly its number, on every level. Build approach 2: a new first stretch before the old levels, which move up.

- **The order (64 levels).**

  | Levels | What | From |
  |---|---|---|
  | 1 First Pulse | kept (its hands and stars change, below) | old 1 |
  | 2-10 | the first stretch: nine new one-wave boards | new |
  | 11 Next Column | the waves step, cue "New: each wave comes from elsewhere." | old 2 |
  | 12 Three Streams, 13 Top Shelf | waves practice, no cue | old 3, 4 |
  | 14 On the Clock | the countdown step, cue "New: each wave has a clock." | old 5 Turn (board and stored solution kept; cue and tutorial rewritten) |
  | 15-64 | as before | old 6-55, plus 9 |

  `GameTypes.WORLD_SIZES` = 31, 13, 6, 9, 5: Hum 1-31, Surge 32-44, Feedback 45-50, Undertow 51-59, Stillness 60-64 (`GameTypes.LEVEL_COUNT` 64). The boundaries are `GameTypes.FIRST_STRETCH_LAST` (10) and `GameTypes.FIRST_COUNTDOWN_LEVEL` (14); code asks them, never a literal (`LEVEL_OFFSET_V5` = 9 only documents the shift).
- **The first stretch (2-10).** Kin only, one wave, `"entropy": null`, no combos, no waiting Observers, `"auto_pulse": null` and `"stars_by": "pieces"`, on grids of 3x3 to 6x6, each with one cue: 2 Downstream "New: tap a Kin to turn it.", 3 Full Circle "New: after up, a tap takes it away.", 4 Detour "New: a Barrier stops a stream.", 5 Just Enough "New: exactly the number, no more.", 6 Add Up "New: two streams can add up.", 7 Shortcut "New: the stock is tight.", 8 Two Homes "New: two Observers, two numbers.", 9 Open Field "New: a bigger board.", 10 Less Is More "New: the best uses fewer.". Level 1 stars by pieces too and keeps its board, its one wave, its cue, `"guide": true` (now the glow only, see the countdown below) and `"allow_static"`. Every stored solution of 1-13 places facing right and taps round to its facing (the verifier's `RIGHT_ONLY_LAST` = 13), and no stored line of the first stretch uses a Kin that two Emitters' streams reach (sharing one Kin stays level 19's lesson, "Together"; the verifier's SHARED KINS check).
- **Rules that follow a level number** move up by 9: Rotate and the par chip of a score level from 14, the score from 19, Remove and Rewind from 29 (`HudReveal`); the cue's tutorial sentence from 32 (`GameBoard.CUE_SUFFIX_FROM`); no gauge on 1-34, the gauge from 35 Pressure; the upright cell floor 44 on 1-46 (`BoardLayout.FLOOR_LAST_EARLY`) and `cell_to_least` from 47; the follow-me demo after a try not won on 1-28 (`TutorialPolicy.FOLLOW_LAST_LEVEL`); Waiting Observers on 57, 58 and 59. The cue levels are 1-11, 14, 19, 24, 29, 32, 35, 38, 41, 45, 48, 51, 54 and 57 (`CUE_LEVELS`). The practice levels with no cue are 12-13, 15-18, 20-23, 25-28, 30-31, 33-34, 36-37, 39-40, 42-44 (44 Balance Act), 46-47, 49-50, 52-53, 55-56, 58-59 and 60-64.
- **The exact rule (the whole game).** An Observer needs exactly its number (its `required` plus its waiting marks, 15.29), summed over the level: too few and too many both miss (`GameTypes.zone_state()`: short, exact or over; `GameSession.zone_progress()`'s `met` means exact). The outcome of a miss stays `incomplete`, so play data, the server enum and the vibration are untouched. Delivery only grows, so the try ends in the wave after which any Observer is over, before the last wave too, and the replay shows it at once. On 22 levels (38-64) an Observer's stored solution delivered more than its number; each such number was set to what the stored line delivers (`exact_rule` in those levels' `_design`; their redesign is project 2's), and every text that named a changed number changed in all seven languages. Tutorial demos are held to it: the verifier fails a demo that ends with an Observer over its `required`. A pulse that ends a try without a win adds no "PERFECT WAVE" and plays no perfect chord (`GameTypes.celebrates()`); the score formula is unchanged.
- **The board says the result before the pulse (the whole game).** While a wave is planned each Observer shows what it will hold once this pulse has played (`GameSession.fill_after()` on the board's preview): the count shows the forecast ("3/4") in `stage.muted` while it differs from what the Observer holds now, the fill draws it as a ghost arc, and too many spills in `collector.fill`, clear of the ring, never red and never in a good colour (high contrast: outlines; `LookLevel.observer_ghost()`, `observer_spill()`). The ghost and the spill are lights (up over 0.5 s, down over 0.8 s; they jump under reduced motion); the count text changes at once, and a small cell reserves the wider count so it never changes form in the middle of an edit. An edit's announcement ends with the forecast of each Observer whose forecast changed ("Observer: 2 of 2 after the pulse."). The tutorial and title stages draw no forecast.
- **Ready (the whole game).** The board is ready when its forecast wins (`GameSession.would_win()`, `GameBoard.board_ready()`; one meaning, for the whole board: an exact Observer beside a short one looks full but calm). Then every Observer shows the `HudIcons` play triangle and breathes in its own `light.solus` halo (`LookLevel.observer_breath()`: not under reduced motion or in high contrast, where the triangle alone says it), its accessible name ends "ready: tap or press Enter to pulse." (the key from the bindings, 15.9), the edit that made it ready says where the key goes, since Enter on the piece just edited turns it (the tap cycle): "Ready: tap the Observer, or press Enter on it." ("Ready: tap an Observer, or press Enter on one." with more than one) where no Pulse shows, and "Ready: Pulse, or tap the Observer." where Pulse shows (final review 2026-12-18), and Pulse's ready halo lights where Pulse shows. Follow me keeps its own "wave copied" moment on a wave before the last, with no triangle and no breath.
- **The tap cycle (the whole game).** A tap on an empty cell (or Enter on it) places the armed type facing right, always (no remembered facing; R no longer turns an armed type); each tap on a placed piece turns it clockwise, right, down, left, up, and the tap after up takes it away. There is no select step: the piece last placed, tapped, turned or dragged is the current one, which R, X and the Turn and Remove buttons act on. A turn by tap is said "Kin facing down."; the tap after up "Cell cleared.". R and the Turn button wrap from up to right and never clear. A hold still removes (an untaught shortcut; its ring still draws while the hold runs) and a drag still moves. With the stock used up the type stays armed and a tap on an empty cell is refused with the red refused edge and "No Kin left. After up, a tap takes one away." (no placement ghost is drawn then). The touch status line for the current piece is "Tap to turn. After up, a tap takes it away. Drag to move." Play data: a turn by tap is `rotate`; a clear by the cycle is `remove` with the how word `cycle` (`ActionLog.REMOVE_HOWS`, the server's `schemas.js`); the Detailed text already says "turn or remove", so this is not new terms.
- **The Observer is the button.** With no Pulse button (below), a tap on an Observer, Enter on it, or P fires the pulse (13.2's amendment of 2026-12-12). It fires when the board is not ready too: a pulse that does not win is a miss, counted as a finished try that was not won (outcome `incomplete`). One exception: on a level that stars by pieces, a pulse from an empty board (an Observer tap, the Pulse button or the Pulse key) does not fire and says "Place a Kin first." calmly (no red, no try, nothing logged).
- **Stars by fewest pieces** (`"stars_by": "pieces"`, levels 1-10). The count is the pieces on the board at each pulse, the most over the try's pulses (`GameSession.pieces_at_pulse`, `pieces_used()`); a piece placed and taken back before a pulse does not count. The best is the stored line's count (`ParCount.of_solution()`, `GameSession.par_best`). A win at the best or fewer is 3 stars, one over 2, any other win 1 (`ScoreManager.stars_for_pieces()`). The verifier proves the best is the fewest: every layout of fewer pieces is played and none wins (`tests/piece_prover.gd`, at most 60 s a level). The score is hidden there (no score line, no points in the status line, announcements or result screen; level select shows stars only) but still computed, saved and sent; `SaveManager` also keeps the fewest pieces of a win (`fewest_<n>`). The par chip shows on such a level only after its first win. The debug console's `win` sets stars by pieces there.
- **A miss on the first stretch** (stars by pieces). The try is counted and reported as any other, and its end banner reads as before; then the board goes straight back to planning on a new session with the pieces kept, and no result screen: the board is the try again, and only a win goes to the result screen. The status line says how it missed and what to do ("0 of 2: 2 short. Change the board, then tap the Observer."; "one short", "one too many", "3 too many"; tagged "O2: ..." with more Observers), calmly, until the next edit; each missed Observer's cell says its own part. It is not a fresh start, so no tutorial opens. The second miss of a visit plays the follow-me demo once. A flip, a language change or Settings after a miss reopens the board with the pieces and the miss line. "What happened" and Retry with notes start at level 11.
- **The HUD by data.** `HudReveal`'s ALWAYS list is Hint, Tutorial, Restart, Menu and Settings; Pulse shows only on a level with a countdown, the wave readout only with more than one wave, the score only on a level that stars by score, and the par chip of a pieces level only once it has been won. "Show all controls" never brings these back. With no Pulse the control row is the tray, Hint, Tutorial and Restart (`BoardLayout`'s NO PULSE). P stays an untaught shortcut and the key line keeps "P pulse". The lines that named Pulse have Pulse-free forms: "Place a Kin, then tap the Observer.", "Tap the Observer to send this wave." (a wave before the last), the ready line "Now tap the Observer." (short "Tap the Observer."; spoken "Now tap the Observer, or press Enter on it."); "Tap the triangle." stays only where Pulse shows. One-wave boards drop "Wave 1 of 1" from spoken texts, and since 2026-12-25 name no wave at all (15.42 "After the release").
- **The countdown from the countdown step.** Levels 1-13 set `"auto_pulse": null` (removed in the data, so `WavePacer` cannot fire a countdown nobody sees); from 14 on every level keeps the 15.36 schedule: 60 s on 14-31, 55 on 32-44, 50 on 45-50, 45 on 51-59, and 90, 85, 80, 70, 60 on 60-64. The guide hold moves with it: on level 14 (`FIRST_COUNTDOWN_LEVEL`) wave 1's countdown starts at the first edit (`WavePacer.HOLD_GUIDE`), and "Settings can give more time." first plays there; level 1's `"guide"` is its glow only. A level may give a cue and an intro for the timer setting Off (`"cue_timer_off"`, `"intro_timer_off"`) and a tutorial step for one mode only (`"timer": "on"` / `"off"`): level 14 says "New: Pulse sends each wave." at Off, where Pulse shows its word and no time.
- **Teaching (Q1, my call (a) under the owner's "finish the task", 2026-12-17; easy to reverse in `TutorialPolicy`).** Levels 2-10 open straight onto the board with their "New:" cue: no first-visit tutorial and no first-visit demo (the Tutorial pill and key still open the tutorial). After two misses in one visit the board plays the demo once, and at a fresh start the after-a-miss demo there needs two finished misses (`TutorialPolicy.FAILS_TO_FOLLOW_STRETCH` = 2). Every other level opens its tutorial on its first visit (15.40). The first-visit demo plays on levels 1, 11, 12 and 13 (`TutorialPolicy.FIRST_VISIT_PLAIN`) and on every cue level above the first stretch; after a try not won on 1-28 (one finished try not won, `FAILS_TO_FOLLOW` = 1; two on 2-10). The demo plays the stored best line, so a star after it can be 3; there is no second stored line. This also settles the clash between the 15.30 and 15.38 amendments of 2026-12-12: the demo does run on a first visit, on the levels named here (15.30's amendment holds; 15.38's "never runs on a first visit" does not).
- **Follow me under the cycle.** `FollowPlan` counts taps by the cycle: a place is the tap that places and the turns from right; a turn that crosses up is the taps to up, the clear, a fresh place and the turns from right; a removal is the taps that clear its cell, shown with tap rings (no hold ring: `BoardMarks.hold_ring()` has no caller now). The steps keep the stored order as far as their dependencies allow (every order costs the same taps), no longer the order of fewest presses. The removal's guide line is "Follow me: tap the framed Kin [+] until it is gone.". The tempo is the same block; `MIN_TEMPO` stays 0.6 and `MAX_SEC` went from 6.0 to 6.5 (the controller's ruling of 2026-12-17: level 45 wave 3 lasts 6.31 s at `MIN_TEMPO`; owner to confirm or retune).
- **Old saves.** `SaveManager.LEVELS_VERSION` 5: level 1 stays and every per-level key of a level n >= 2 moves to n + 9 once (`RENUMBER_V5`, after V3 and V4); `progress/unlocked_through` keeps the reach, so 2-10 open below it. The tutorial facts and fail counts of 11 and 14 are forgotten once, so their new cues and tutorials open. Old stars on level 1 stay. A save with progress gets the first stretch lead (`progress/first_stretch_lead`): while it is set and some level of 2-10 has no star, the title's Play and the splash's Continue lead to the lowest such level; it clears when all of 2-10 have a star or the player picks a level in level select.
- **Play data and server.** The `level` field runs 1-64 (server migration `008_levels_64.sql`, `LEVEL_COUNT` 64) and the server accepts the how word `cycle`; the server is deployed before the game build. Build 0.42.0; attempts go out under the build that played them, so the numberings never mix in the public totals. The landing page says 64 levels and "exactly".
- **The verifier.** The static-play check is skipped on a one-wave level (there the round-1 arrangement is the solution; `report["static_skipped"]`). On a pieces level the 3-star score check and the par warning are skipped, and the fewest-pieces proof (check 10) and SHARED KINS (check 11) hold instead. Check 9 fails a tutorial demo that ends with an Observer over its number.
- **Numbers in this document.** Every section and amendment before this one cites levels in the numbering of its own time; the amendments dated 2026-12-17 below their sections use the 64-level numbers. `RENUMBER_V5` gives the new number of a 55-level number: 1 stays, n -> n + 9 from 2 on. A level file's `"_design"` text dated before 2026-12-17 is in an older numbering too.
- **Tests.** `test_game_types` (`zone_state`, `celebrates`, the boundaries), `test_session` (exact, over ends the try, `fill_after`, `would_win`, `pieces_used`), `test_par_count`, `test_piece_prover`, `test_level_verifier` (static skipped, the proof, shared kins, exact demos), `test_hud_reveal`, `test_board_layout` (the plans without Pulse), `test_tutorial_policy`, `test_follow_plan` (the cycle's taps and the pinned waves of 1-28 and the teaching levels), `test_save_manager` (V5, the lead), `test_level_progression_format` (`CUE_LEVELS`, the first stretch boards, the schedule), `test_action_log` (`cycle`), `test_attempt_analysis` (the too-many note), `test_look_level`; on the real board `test_board_smoke` (`-- --retry`, the follow and first-visit passes, the first stretch pass on level 3), `test_hud_layout_smoke` (levels 1, 9 and 11 with no Pulse), `test_wave_timing_smoke` (the countdown from 14, the guide hold on 14), `test_full_game` (every level; the failure pass on level 12), `test_menus_smoke` (the lead's subline); `verify_levels.gd`, `hint_player.gd`, `i18n_pseudo.gd` (the first world states on 9 and 11).
- **Amendment (2026-12-22): the phone audit (15.42).** The tap cycle goes on after the clear; the count of pieces shows on level 10 from the first visit; the score shows from 12, the count from 15, Rewind from 30; the cue levels are those of 15.42 (The ladder).

### 15.42 The phone audit

An addition (2026-12-22, owner: "make audit on all design, UI and effects and interactives on mobile, each stage and state, and optimise"; hints and tutorials "have been broken", "UI sometimes so small you can't even understand the buttons", "all should be responsive"). What was found and the rules that repair it, with their numbers, are `docs/superpowers/specs/2026-12-22-mobile-audit-design.md` (sections A to I); where an older section disagrees, that document and this section win. Amends 13.2, 15.9, 15.10, 15.11, 15.13, 15.17, 15.23, 15.25, 15.30, 15.34, 15.35, 15.38, 15.39, 15.40 and 15.41. The rules of the game, the boards, the stored solutions, scores, stars, saves, play data and the server are unchanged. Build 0.43.0.

- **A finger's cell (A; amends 13.2, 15.23, 15.30, 15.34).** No button lies on a cell while a wave is planned: the round Turn and Remove buttons beside the current piece are gone in every form (`context_buttons.gd` is deleted), and so are Rotate and Remove as HUD controls. They stood on neighbour cells and took the taps meant for them (level 18's best line could not be played by hand). R and X stay as keys, and the key line names them (`HudReveal.KEY_WORD_IDS`: `&"TurnKey"` from 14, `&"RemoveKey"` from 30); they act on the piece the keys have moved the cursor onto, for as long as the player stays there, else on the framed one, else on the one on the focused cell of the board, and on no other (amended in 0.43.3, after X on a ready Observer took a Kin two cells away: never the piece touched last on another cell; on a cell with no piece and with the focus off the board the keys act on the framed piece only; with none they do nothing and say why; a click that places, a drag and a slide from the tray take the cursor to their piece; a line names the turn or the remove key for a piece only while the key acts on it, and speaks of one piece, "Tap the Kin to turn it.", only while that one is marked or stands alone) (THE KEYS' PIECE in `game_board.gd`). **The tray gives:** a tap on the tile of the type in hand puts it back only as the second tap in a row, and never on a level with one type; an empty tile says so. "In a row" means with no other act since: a placement, a turn, a move, a removal and a refusal each end it. **The tap cycle goes on:** right, down, left, up, empty, right: the tap right after a clear, on the same cell, places the same piece again ("Kin taken back. Tap again to place it."); any other act ends that, and where a hint or Follow me asks for the type in hand on the framed cell, that tap places the type in hand. **A piece slides from its tile:** it is drawn under the finger with the cell it would stand on, the release places it, off the board it goes back. **One finger, one act:** while a piece slides a second finger does nothing and no demonstration starts, and a press that rolls less than 10 points over its cell's edge still counts for that cell. A tap on an Emitter or a Barrier says what it is; it is refused only while a piece is in hand that could be placed. A drag on the board, a hold and the Observer tap are as before. **A double tap does what one tap does** (`src/ui/tap_guard.gd`, `TapGuard`, pure; Main asks it about every pointer press before any screen sees it): after something new came under the finger (another screen, a lesson's step, opening or closing, Pulse turned Skip or back, a question of the play data card or in Settings, the title's row of flags) a press does nothing for 0.25 s anywhere and for 0.3 s within 44 points of the last lift, counted from the first frame that shows it; after a tap that a second one would undo (a tray tile, a result card, Notes) only the 0.3 s at that place. Keys are never held back; the tap cycle on a cell is not touched. **A press ends when its button changes:** a finger that rests on Pulse or Skip while the wave ends sends nothing; before, the lift after the change sent the unchanged board again. **The board's list of languages** opens over the finger that pressed the flag, stays open when that finger taps twice, moves under a swipe, and a tap beside it only closes it. Play data: no new event and no new word (`button` stays in `ActionLog.REMOVE_HOWS` for older builds).
- **Touch only (B; amends 15.23).** The main pointer alone decides: `(pointer: coarse)`. A phone with a pen also reports a fine pointer and got the desktop layout before; a tablet with a trackpad and a laptop with a touch screen have a fine main pointer and stay as they were.
- **The lesson card (C; amends 15.10).** `src/ui/tutorial_layout.gd` (`TutorialLayout`, pure) places the card and says what gives way: at font scale 1.0 the picture's cell has at least 44 points upright and 36 sideways (40 at 375x553, 30 at 320x460, 28 at 568x270), at any font scale and in any language at least 24; the caption's size, the level's name and the buttons' text give way before it. Sideways the card has two columns. A step that points at a control stands aside of it, with a frame round the control that is whole, inside the window and off the card; with no room for that the card shows the control's small picture. `src/ui/tutorial_picture.gd` (`TutorialPicture`, pure) places everything in the still picture: the frame goes round the piece the step is about; one verdict per Observer (the tick only at exactly its number); a word (merge, split, copy, lost) stands beside its own piece and covers nothing, or is left out. The arrow of a moved piece is the board's own (`BoardMarks.move_arrow()`): one straight line beside the pieces, from a side of the old cell to the same side of the new one, else no arrow. A waiting Observer shows the numbers it asked for on its own line. In high contrast a word in the picture has a plate. Lines from the caption to the picture are drawn on wide windows only, never across a word; every named piece has one or none has. A long name breaks after its hyphen. Two lines of buttons stand 10 points apart, the focus ring included. A tap on the control a step frames answers the step like its main button; the control itself is not pressed. Caption marks `[pulse:words]` and `[gauge:words]`; two more things a step can point at, `"point": "rewind"` and `"point": "pieces"` (the count of pieces). The gauge under a picture is the board's own gauge with the demo's limits; a demo of a level with chaos gives its level's own limits. 122 steps in all, 104 of them with a picture that plays. A picture names nothing that a later level teaches: the two streams of level 19 reach their Kin one after the other, because "merge" is the word of level 20.
- **Hints speak (D; replaces "No text" and the chip of 15.17).** The hint's box is gone from the board. A press on the bulb lights it (`LitMark`), shows a pip per press there is (`HintPips`), and the help sentence says the hint in finger words, longest form that fits; the line that stood there comes back afterwards. Press 1 lights the whole stream that the cell of press 2 lies on and the cross that is there (`HintStream`: one mark for one fact), goes all round every piece in it where the words speak of one that stands there ("turn a Kin in the lit stream"), and says the level's own hint, on the waves whose moves it describes, or what to do with that stream (levels 1 to 32: the own hint is short enough for two lines on a phone 390 points wide, in every language; on a narrower one it gets a line more where there is room, or letters down to 85%, before the general line stands in for it); where the piece to move stands on no stream it lights the stream the piece goes into ("A piece stands where no stream runs. Move it into the lit stream."), so every wave of all 64 levels has a light; a board that wins as it stands says so first ("This board wins already. Press Pulse, or tap the bulb for more points.", short "This board wins already. Tap the bulb for more points.", tiny its first sentence; the pips are those of the presses to come, none lit yet) and the next press goes on to the best play, without the level's own hint, which tells how to win; press 2 what goes in the framed cell, press 3 which way it faces, said in taps ("Hint: tap the framed cell until Kin [+] faces left."), and one more press hides the hint. Where the piece is not in hand yet, the words name its tile first ("Hint: tap Tide [-], then tap the framed cell.") and the tile wears the same frame as the cell until it is in hand; Follow me does the same. "Ready" says how to send the wave; where the hint finds no way to win the sentence says just that ("The hint sees no way to win from here."; it knows the stored line and the board as it stands), names Rewind or Restart, and that button is lit; a shorter line keeps the reason ("Can't be won now. Tap Restart."). Tiers and "free" are as in 15.17; the hint names only the wave's moves, the ones follow me plays, and of them one on a running stream first.
- **The controls (E; amends 15.25, 15.34, 15.35).** What you press never scrolls and never leaves the window, on every level, in every wave, form and font scale; only readouts scroll, and on an upright phone up to two points of a small cell are given first, so that they stand still or show whole lines (an iPhone SE in Safari, levels 55 to 64). With larger text the help sentence has one line; a sentence that needs a second takes what is free over the board and borrows the rest from them while it stands (THE SENTENCE BORROWS in `board_layout.gd`). Sideways the operator tiles stand in the trailing wing with everything else that is pressed; the leading wing holds information only, the help sentence under the level's name. The help sentence is never cut: every line the board writes has a whole, a short and a tiny form. The level's name, the needed combos and the gauge's three names are always written. A small word stands under a round button's icon where the row has room and is the first thing to go, also before a line of the readouts. The count of pieces never reads as a limit: "Used 2 · best 1", short "2 · best 1". The header counts the Observers only on a level with more than one: beside a single ring "0/3" a second count "0/1" was read as the same thing. The row with the stars and the score stands centred under the level's name. At a font scale over 1.0 the controls grow with the text only while nothing else gives way for it. The language popup lists the languages by name. `BoardLayout`'s steps and inputs are in its header; `LAYOUT_FALLBACKS`, `PAR_CHIP_*` and `RESCUE_STEPS` of 15.34 and 15.35 follow it.
- **What the board draws (F; amends 15.29, 15.32, 15.33).** An Observer's full green ring means exactly its number; a stream that reaches it is the ghost arc and the number it will have; too many is a spill clear of the ring and an exclamation mark in the type marks' place, in the ring's own light, never green. The number is never dimmed. One outline at most on a cell, and while the now frame stands on the board no piece has a line of its own; the now frame is one thin line; a placed piece keeps its colour's rim. The arrow of a move across rows and columns points straight at the new cell and starts clear of its own piece; it is short rather than over a cell between them. A refusal never hides what a cell says: on an Observer the red is the side of its ring where the particle came in, on an Emitter the red square and the cursor's ring open at its count, and a lost particle stops at its cross, which stands on its stream's line or touches it, never on the gauge or under a piece's frame; beside an empty cell that waits for a piece there is none. An Emitter's tag is never drawn, an Observer's only where two Observers ask for the same number; a ghost of a piece to place has a dashed edge and an arrow head in outline (a solid head belongs to a piece that stands). Under 34 points a cell drops what is said elsewhere (the tag, the Emitter's count while its stream carries it, the Observer's type dots). Two streams against each other run side by side, types that share a lane take turns, and no dash runs over an Emitter's particle. The perfect wave's pattern lies under the pieces and is gone when planning opens. The note of a full Kin ("9 at most: 3 lost") touches its cell or has a thin tail to it. In a replay a number or a word is at least 12 px and on a free place, or it is not drawn.
- **What the board writes (G; amends 13.2, 15.30, 15.34, 15.39, 15.41).** `src/systems/plan_lines.gd` (`PlanLines`, pure): the planning line says the next useful act for the board as it is, and once a piece stands how to send the wave ("Tap the Kin to turn it. All set? Press Pulse."). **The outlook:** a line offers the pulse only while it is not sure to lose the try. Where the pulse would end the try without a win, or leave one that cannot be won, the line says instead what the board gives, in the number the Observer's ring or the gauge shows: "The Observer gets 1 of 3 so far." (the last wave), "Like this, the Observer ends with 2 of 3 at best." (the Emitters have too little left after it), "... 22 of 19: too many.", "Chaos ends at 70%: too much." or "too little.", "A combo is missing.". When the Emitters have too little left whatever the player does (for one Observer, or for two that share what is sent), the line says "This try can't be won any more." with the way back, Rewind or Restart, and that button is lit without a hint; a restart out of such a try counts as a try not won for the help of 15.30 (no attempt, no result, nothing sent). A later wave whose board is still the last wave's asks for a change before it names the pulse ("Add a Kin [+], or move a piece. All set? Press Pulse."), because every later wave needs one (15.12). No line says that a board is right; the ready line alone does. No written line has rows, columns or the word "armed"; the spoken line keeps all of it. A refusal says what to do instead and goes with the next action. While a hold fills its ring the line says what it will do. In English the player places a "piece" (was "operator"), a pulse has "steps" (was "cascade"), a round is a "wave" (was "turn"), and a Prism breaks a particle into "parts"; code, ids, the translations and the approved privacy text keep their words. The wave banner carries the score, "PERFECT WAVE" and the combo, no times, and stands where it hides the least, never on a cell and never on half a line (`src/ui/banner_place.gd`, `BannerPlace`); the end plate stands off the Observers that explain it. Its box is opaque while its words can be read and goes with the last of them. A written line names an Observer by its tag only where the board draws the tag; else it says "The Observer", "One Observer", "The Observers got 0 of 16 and 0 of 14.", or "This Observer" after a tap on it. What is spoken keeps the tag. The header counts the Observers whose ring is green, and a try that ended early keeps its wave ("WAVE 3 of 4") with a mark of its own.
- **Results, level select, Settings (amends 15.11, 15.25, 15.35).** **Results of 1-10** show the stars, "You used 3 pieces. The best is 2." and one line for the next star; no score, no table, no times. **From 11** a table of points that adds up (`src/systems/score_parts.gd`, `ScoreParts`: what the Observers got, counted as their rings count it ("3 collected", "30 Refined collected"), the combos, the perfect waves, the pieces left over, the edge bonus) stands over the total. **What happened:** the first note is whole on screen when the tab opens, sideways too; its title is a sentence a newcomer understands, what it cost is a quiet second line, the advice is on the back as before. No note asks for more than the best play does: nothing about the edge bonus where the best play earns none, nothing about a wave that leaves the zone where the best play's wave does so on the same side; "Send them to an Observer that takes them" only where one does, else "turn them another way". A combo that was made but not counted says what it lacks. **Retry with notes:** the line says "Red frames: notes from your last try. Tap one to read it."; the first tap on a framed cell only reads its note and says what the next tap does ("Tap again to place Kin [+]."), the second does it; on a board that wins a tap acts at once; a framed Observer reads its note before a tap on it sends the wave ("One more tap sends the wave."), in every wave, after a restart and after the notes were hidden and shown again; a hold reads the note; the frames go while a hint shows and once the board is ready, and Follow me waits while they show. **Level select:** names are whole on two lines, a locked card says "Win level 6 first" in the stars' place, the cards of a row are equally high. **Settings** sideways: Back, the title and all tabs on one line of 48 px, the page opens at its first row, long texts stand under their control, option lists have lines of 44 px, and the header stands still while the tabs change. A finger scrolls level select and Settings from anywhere on them, also from a card or a button, and along a slider it moves the value (`src/ui/finger_scroll.gd`, `FingerScroll`); a touch that stops a gliding page, or lands within 0.15 s after it came to rest, presses nothing, on the result screen's cards too. A tap that shakes by up to 8 px is still a tap; where the page shows whole there is nothing to swipe, and the finger may wander as far as the button goes. A page does not move under a press, and it runs exactly as far as the finger: the web page drops the browser's copy of a finger's movement (`html/head_include`), which the engine would add to it, and a second finger on the screen changes nothing. A touch that the phone takes away (a call, the swipe that leaves the browser) is no tap: it sends no wave and opens no level. The second tap of a double tap chooses no line of a list that has just opened. The lesson card goes on with a tap, not with a swipe over it. **One full row** of levels (15.35) holds upright too: on a small phone with large text the title moves into the list before the list gets less than a row. **The title:** a column taller than its room scrolls in a page that ends above the footer; the browser note gives way to the menu (13.1). The play data question shows one paragraph per sentence where the card then fits; its words are unchanged.
- **The gauge (H7; amends 15.13).** One thermometer everywhere: cold and blue at the left (Basis), the zone green (Equilibrium), hot and red at the right (Overlord). A dot is now, a hollow diamond is after the pulse, the numbers beside the bar say both ("47% → 54%") while a wave is planned. During a pulse the gauge does not pass a line that does not end the try. The arrow is left to the lessons' captions. The words are "too cold" and "too hot", and an edge of the zone is its "cold edge" or "hot edge"; the texts of 15.13 "more order" / "more chaos" are gone. The scale never turns round in a right-to-left language.
- **The ladder (H; amends 15.30, 15.38, 15.40, 15.41).** One new idea per level, a new control on the level whose lesson points at it: the score from 12 (was 19), Pulse and the clock on 14, the piece count from 15 (was 14; its lesson says "Each Kin left over earns 50 points") and on 10 at once (`HudReveal.BEST_TAUGHT`), Rewind from 30 (was 29; its lesson says "Each dot on Rewind takes back one wave", and the written refusal counts in the same word: "Rewind has too few dots left. They come back when you get further than before."). No lesson repeats an earlier picture but the recaps of 44 and 62; a level's own hint is true in every wave and written only on the waves whose moves it describes (`HintPlanner.TEXT_WAVES`). A lesson about the gauge shows the gauge where the words put it (42 and 43 end just inside the edge they speak of). Four more levels carry a cue: 46, 47, 55 and 58, so `CUE_LEVELS` = 1-11, 14, 19, 24, 29, 32, 35, 38, 41, 45, 46, 47, 48, 51, 54, 55, 57 and 58; a cue brings Follow me on the first visit, but not where one wave's demonstration would run longer than `FollowPlan.MAX_SEC` (`TutorialPolicy.DEMO_TOO_LONG` = 47). A new piece or type is introduced by name first. Level texts and the scripts' sentences say what a finger or an eye can check: no "density", "dense", "cluster" or "note" (`test_display_names`). Follow me says "Watch the moves, then make them." while it plays, and "the framed cell" only while the frame is on the board; its marks, notes and frame go once the board wins as it stands. The whole ladder, the jumps found and what needs new boards are in the audit's report.
- **Speed (I).** `src/main/screen_warmer.gd` (`ScreenWarmer`, a child of Main) loads the scripts of the next screen in small steps while a screen stands still (`calm_now()`, `next_screen()`, optional methods of a screen; not while a finger scrolls or a text still glides) and draws each light once out of sight, so no first tap waits and no program is built during a pulse. `src/ui/look/line_mesh.gd` (`LineMesh`): one drawn thing is one triangle list, because the renderer cannot join polygons and lines. The page draws at most 2 pixels a point (`html/head_include`). Making the sounds takes 6 ms of a frame, 1.5 ms while a pulse plays. The film grain has 16 steps. The site stores the engine and the package as Brotli with gzip as the fallback (`deploy/site/scripts/pack.mjs`).
- **After the release (2026-12-25, build 0.43.1; owner: "Prepare 0.43.1").** Four repairs of what AI testers found in the published 0.43.0, and the screen-reader repair that waited for the next build:
  - **A tried level is not "Not played yet." (level select).** The card of an open level (description and tooltip) and the line about the chosen level say one of four things: not played yet; "Not won yet." once a try has ended without a star (an attempt or a noted fail, `SaveManager`); its stars on a level that counts pieces; its stars and best score (`level_select.gd`, PROGRESS, `progress_of()`).
  - **A won level owes no lesson (amends 15.30).** The tutorial that opens after two tries that were not won is help for who is stuck, so it opens only while the level has no star (`TutorialPolicy.at_start()`'s `stars`). On the first stretch the misses and the win come in one visit; the lesson then opened on a Retry of a level just won.
  - **A board with one wave names none (amends 15.17, 15.41).** Waves are taught on level 11, so on levels 1 to 10 no text says the word, written or spoken: "Hint: the board is ready. Tap the Observer."; "The Emitter sends 2 Amplitude particles."; "NOTHING LOST" where a wave says "PERFECT WAVE" ("PERFECT" alone, beside one star, would read as the best play); spoken "Pulse finished. 2 collected, 0 lost.", with no time; Rewind's key says "There is nothing to rewind on this level." The one exception: "Show all controls" brings the Rewind buttons to every level, and "To wave 1" keeps its name. In Russian and Ukrainian the pulse itself is «волна» / «хвиля» (the glossary); what the player sends keeps that name. `test_board_words_smoke -- --one-wave` reads every text of these levels in all seven languages.
  - **A hint on screen stays when the phone turns or the language changes (amends 15.17, 15.28).** The reopened board shows the same press of the same hint (`"hint"` in the resume state, `GameBoard._resume_hint()`), counts none, logs none and says it to no screen reader again. Before, it closed without a word and the next press began at the first one. What was said of the last try's notes stays said, whichever line the board comes back with (`_resume_notes_said()`). Settings still puts the hint away.
  - **Screen readers on the web.** godot-aria mirrors only buttons, sliders and labels, so a browser's screen reader said nothing when the keyboard cursor moved over the grid. The board now says the cell the cursor comes to (`src/ui/cursor_speech.gd`, on the web only); and a control that moves to another parent keeps its one addon node (`AriaSupport.move_subtree()`). With two of them the result screen's buttons stood on the page twice, and in Settings upright the language flags and the key hint wrote engine errors into the browser's console at every change of the window (70 on opening, 742 after four changes).
- **What a screen reader hears (build 0.43.2; owner 2026-12-25: "Yes" to "Fix the seven screen-reader gaps for the next build?"; amends 14.1, 14.2, 15.30, 15.39, 15.41).** The gaps were found by AI testers who played 0.43.1 with nothing but the words a browser hands to a screen reader; no person and no real screen reader has tried it yet. No level, rule, score or saved progress changes, and four written lines: the help of the setting "Show announcements as text", which works another way now (Captions, below); the help sentence of a wave that has lost the try, which the line about the last try's notes hid (that line itself is right again after a lesson and a restart out of one); the key line, whose pick keys are those of the level's pieces ("1 pick", "1-2 pick", "1 4 pick"); and, where the sentence names the keys that pick a piece, only those of the pieces that are left are ("Tap a piece (keys 1 or 3), then an empty cell."; "Tap Kin [+] (key 1), then an empty cell." where one type is left).
  - **A cell's name is enough to play by.** On the web nothing else says a cell (`cursor_speech.gd`), so the name alone has all that a move needs, and the description, which a look (Confirm on the cell) says after it, repeats none of it: a piece says which way it faces ("Kin, plus, piece facing down, row 2, column 2"); an Observer says the number its ring shows, "2 of 2 after the pulse" while the planned board changes what it holds ("3 of 2 after the pulse: one too many"), else "0 of 2 delivered"; every name has the row and the column, a ready Observer's too: "Observer for Amplitude, 2 of 2 after the pulse, row 2, column 3. Ready: tap or press Enter to pulse."
  - **The place line.** Where the game itself gives a cell the focus (a level or a wave opens, the lesson closes, a hint or the demo goes to its cell), the web hears where that is: "You are here: Empty cell, row 2, column 2.", after what else the moment says. Not after a pointer. A board opened again (Settings, a turn of the window, another language) has the cursor on the cell where the player left it (`"cursor"`, `"cursor_walked"` in the resume state), also with a hint on screen; where the focus goes back to the flag instead (a language picked there), no cell is named.
  - **The goal.** A level that opens says once what it asks for: "Goal: Observer for Amplitude, row 3, column 3, needs 3 in total." ("Goals: O1: ...; O2: ..." with more than one), the combo it requires and, on a level with the gauge, "Chaos must end in the Equilibrium zone, 30 to 80 percent."; after its name, its cue and its countdown (behind the goal the countdown's number would be some twenty seconds old), or as the lesson goes where that comes first, by its own Close, a restart or a pulse; not again on a restart or a resume. After a rewind and on a board that opens again the countdown is said too, on a later wave what is left of it ("Auto-pulse in 22 seconds."), and with a hint on screen, for which the clock waits, when that has gone. After a wave the next countdown's length is said, not when it starts ("Its countdown is 50 seconds long."): what is said before it takes some twenty seconds. The spoken cue ends with "Press T for the tutorial." on every level: a listener does not see the pill. The written cue is as before.
  - **A key that does nothing says why.** Turn and Remove with no piece, Enter on an Emitter or a Barrier, or with no piece left: what the line writes is also said, with the cell's own name. A click on the page's own element of Rewind while it is off says why as well. A cell the cursor has just reached is said before it. An empty cell with nothing in hand names the keys of the pieces that are left, not all four; with none left, as at the start of a third of the later waves, it says that and how to take one back. In a lesson Up says the step again, under reduced motion too, where Replay is off, and the lesson's first words name that key.
  - **A pulse's numbers balance** (`src/systems/pulse_words.gd`, `PulseWords`). "Pulse started. 3 particles enter the grid." / "Pulse finished. 1 particle collected, worth 3 in all. Nothing was lost.": particles that meet go on as one, so what was collected and lost is said with its worth, and what enters too where a particle is worth more than 1. What the pieces change on the way is said as well: "A particle holds at most 9, so 3 is destroyed." (then not "Nothing was lost."), "Echo added 6.", "Tide took away 12." Of the lost it says how many an Observer turned away: "It ran into an Observer that does not take its type.", "2 of them ran into ..."; and "Nothing was collected." then, for something did reach an Observer. A wave that has lost the try says so and how to go on ("This try can't be won any more. Tap Restart."), as the help sentence does, with no hint used; so do a rewind to a wave where it is lost all the same and a board that opens again there. With the last try's notes on the board that comes first, written and said; what their frames are waits for a wave that can be won, also where the Notes button brings the frames back. "Your notes start at wave 2." is said again when a lesson over it closes, also in a window that has turned meanwhile, but not where it had gone before; either line comes after a restart out of the lesson that opened first, and neither hides that a board is ready. The advice to turn a phone held sideways does not come in a try that is lost. The points it names are those of the wave alone: what a waiting Observer cost or gave back is said beside them, so that they add up to the score.
  - **The page follows the game** (`src/ui/aria_support.gd`, KEPT FRESH). The add-on copies a control once, as it enters the tree; the page then had a level called "Level", an empty help sentence, tabs with none pressed, yesterday's count on a tile and a slider rounded to another value. Now a few controls a frame are compared with what was last written, and only a difference is written; after a press or a change of a slider the state is written again at the end of the frame, for the add-on writes its own idea of it. A click on the page's own element of a tile or a Settings tab does what a tap on the drawn one does. **One text a moment** (`sr_announcer.gd`): the page's live region has no queue, so what is said within two frames goes there as one text, each line with a full stop. **Captions** (the setting "Show announcements as text") are subtitles of the same moments: at most two lines at a time, a longer text in parts, each as long as it takes to read; what is said meanwhile waits its turn. What is over is not shown any more: all that was said before a pulse and before a screen opens, also the same one in a window that has turned. The board then says itself anew, and its goal once more where that caption was not read to its end. The countdown's last seconds come at once or not at all. A press takes away what shows and what waits; a held key's repeats are no new press. A tap on the box does only that, for nobody can see what lies under it, and so do the second tap of a double tap and one that comes just as the box goes by itself; each finger counts for itself, so one that rests on the box or slides off it takes no tap from a cell. The box stands at the end of the window where it covers less of what can be pressed: on a phone held upright that is the top, over Levels, the flag and Settings, and in Settings the bottom. At the top it ends within 6 points of that row, so with text at its normal size the help sentence under it stays free, on a phone held upright or sideways and in a window.
  - **Still open:** the add-on mirrors buttons, sliders, check boxes and texts only, so the HUD's drawn readouts (score, waves, Observers, gauge, best count) can be heard as they change but not looked up.
- **What is said is true, and what is shown is whole (build 0.43.3; owner 2026-12-26: "Repair them", and 2026-12-29: finish it and audit the whole design for honesty and appearance).** The report's section 11 has the list in plain words. The rules that came out of it:
  - **A line claims only what the board knows.** "The hint has a change." instead of "This wave needs a change." (another layout one wave later may win as well), and only where neither the board as it stands nor the stored line after it wins. Rewind is named as the way back only where the wave before can still be won. "This cost the win." only where that loss covers what was missing. "best N" never stands beside a smaller number of the player's own. The Hint button's description has the level's own hint only while a first press would write it.
  - **The keys act on a marked piece** (THE KEYS' PIECE in `game_board.gd`): on the piece under the cursor, else on the one the now frame stands on; never on a piece that nothing marks. A line speaks of one piece only while it is marked or stands alone.
  - **Times add up.** Every total is the sum of the shown parts, and the last one the real time in whole seconds (`WaveClock.shown_times()`).
  - **Play data.** Only a 2xx answer confirms a delete; a number only asked for is never called deleted data; "Show all controls" says that it brings the controls that come by level.
  - **After the UX audit of 2026-12-30 (0.43.5).** Pulse is an outline while its press would lose the try (the outlook of the line above the board), filled otherwise. The second miss's reason stands 2.5 s before the demo. "Watch the pulse. Tap to skip." where no Skip shows. "Turn your phone upright for a bigger board." only where the phone's screen really gives larger cells (`GameBoard.upright_is_bigger()`). The gauge's lines say "too hot" and "too cold". The lessons' small Observer and Emitter are the board's pale ring with a bead.
  - **Captions** (CAPTIONS in `sr_announcer.gd`): a place where nothing pressed is covered, where there is one; two lines, more only in a wing in large type; the help sentence covered whole or not at all; a slider's newest value replaces its older one; a cut goal comes back.
  - **High contrast is plain:** no pattern behind the board, plain colour under a particle's number, no frame round the board on any level (every cell has its own white outline), the selected tab with the strongest edge.
  - **Tab stays in the game** on every screen; the Settings tabs are one stop of the Tab walk.
  - **Offline.** The installed game opens a page that says it cannot be reached; nothing is stored for offline play.
- **Calls for the owner to confirm (ours):** the levels on which the score, the piece count and Rewind first show; the four new cues; the three finger rules; the thermometer; 2 pixels a point; the 16 steps of the grain.
- **Tests.** New unit tests: what the board writes (`test_plan_lines`, `test_joined_words`, `test_banner_place`), double taps (`test_tap_guard`), hints (`test_hint_words`, `test_hint_stream`, `test_hint_pips`, `test_hint_overlay`), the lesson card (`test_tutorial_layout`, `test_tutorial_picture`, `test_tutorial_caption`, `test_tutorial_stage`), the controls (`test_layout_wings`, `test_control_sizes`, `test_language_list`, `test_readout_types`, `test_line_breaks`), what the board draws (`test_small_cells`, `test_observer_ring`, `test_observer_states`, `test_one_outline`, `test_pill_rim`, `test_refused_cell`, `test_refused_edge`, `test_lost_slide`, `test_stream_paths`, `test_bead_numbers`, `test_note_marks`, `test_crystal_field`), results and menus (`test_score_parts`, `test_result_pieces`, `test_result_small_parts`, `test_note_titles`, `test_level_cards`, `test_settings_tab_line`, `test_finger_scroll`, `test_play_data_paragraphs`) and speed (`test_one_mesh`, `test_screen_warmer`). New smoke tests on the real board: `test_tap_guard_smoke` (a finger that taps twice, through the whole game), `test_controls_in_reach` (every control of all 64 levels whole, 44 px, uncovered and in the window, the help sentence whole), `test_board_look_smoke` (what the board draws, every level, wave and size), `test_board_words_smoke` (what it writes, the banner, and on every wave of all 64 levels that no line offers a pulse that loses the try), `test_tutorial_card_smoke` (every lesson card on twelve phones, in seven languages), `test_notes_smoke` (Retry with notes); new parts of older ones: `test_board_smoke -- --tap` and `-- --finger` (real touches), `test_hint_smoke`, `test_settings_tabs_smoke -- --finger`, `test_result_tabs_smoke -- --finger`, `test_menus_smoke -- --finger`, `-- --row` and `-- --note`, `test_hud_layout_smoke -- --help-whole`, `-- --words`, `-- --waiting` and `-- --whole-lines`. The site: `deploy/site/test/game-head.test.ts` and the packed files.
