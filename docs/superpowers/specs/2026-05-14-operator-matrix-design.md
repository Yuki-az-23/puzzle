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

### 6.4 Scoring

- **Base score:** Points for each particle that reaches a collection zone (scaled by density and refinement state)
- **Combo multiplier:** 2x (2-chain), 3x (3-chain), 5x (Full Spectrum)
- **Near-miss bonus:** Ending a turn with entropy just barely in equilibrium zone = bonus points
- **Perfect turn:** All particles resolved + entropy in equilibrium = "EQUILIBRIUM" flash + big score
- **Efficiency bonus:** Fewer operators placed = higher bonus
- **Stars per level:** 1-3 stars based on score thresholds (drives replayability)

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

### World 2: Resolution (Levels 6-10) — `[+]` + `[-]`

Introduces the Perfect Loop combo and entropy management.

| Level | Grid | New Mechanic | Challenge |
|-------|------|-------------|-----------|
| 6 | 7x7 | Subtractor basics | Clear junk particles so Adder can focus |
| 7 | 7x7 | Entropy gauge | Balance chaos/order for first time |
| 8 | 8x8 | Wave Collapse combo | Dense clusters collapse into refined units |
| 9 | 8x8 | Near-miss scoring | End turn barely in equilibrium for bonus |
| 10 | 8x8 | Boss: Balance act | Must build mass AND collapse it before overload |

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
| Adder `[+]` | Warm amber | #f59e0b |
| Subtractor `[-]` | Cool cyan | #06b6d4 |
| Multiplier `[*]` | Hot pink | #ec4899 |
| Divider `[/]` | Emerald | #10b981 |
| Particles (Red type) | Coral | #ef4444 |
| Particles (Blue type) | Sky | #3b82f6 |
| Particles (Green type) | Lime | #22c55e |
| Particles (Yellow type) | Gold | #eab308 |
| Equilibrium glow | Mint | #34d399 |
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

### 8.3 UI Layout

```
+---------------------------------------------+
|  **   Level 7: "The Perfect Loop"    12     |
|  +===================================+      |
|  |  .  .  [+]  .  .  .  [-]  .  .  |      |
|  |  .  .  .  .  .  .  .  .  .  .   |      |
|  |  .  [+]  .  .  .  [*]  .  .  .  |      |
|  |  .  .  .  .  .  .  .  .  .  .   |      |
|  |  .  .  .  [-]  .  .  .  .  .  .  |      |
|  |  .  .  .  .  .  .  .  [+]  .  .  |      |
|  +===================================+      |
|                                              |
|  CHAOS  |||||||.....  ORDER                  |
|  Wave preview: (3 red, 2 blue)              |
|                                              |
|  [+] [-] [*] [/]    Score: 1,240  x3 combo   |
|   2   1   0    0     Turn 3/8                |
+---------------------------------------------+
```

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
```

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
│   ├── LevelInfo (HBoxContainer)
│   ├── EntropyGauge (Custom Control)
│   ├── WavePreview (HBoxContainer)
│   ├── OperatorTray (HBoxContainer)
│   └── ScoreDisplay (HBoxContainer)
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
- **PWA:** Enabled — offline caching, landscape orientation lock, install-to-homescreen
- **Audio:** Sample mode (low latency, no effects). Initialize on first user tap to satisfy autoplay policy.
- **Safari:** Show browser recommendation on load. Single-finger-only input. Known WebGL 2.0 issues.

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

### 13.3 Keyboard Navigation

- Arrow keys navigate grid cells (2D layout via `focus_neighbor_*`)
- Tab moves between UI sections (grid, operator tray, HUD)
- Enter/Space selects/activates focused element
- Escape cancels (deselects, closes overlays)
- F1 debug overlay, F2 debug console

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
- Perfect turn (at least one particle collected, none lost, and entropy in the equilibrium zone or entropy disabled): +100.
- End of level: +50 per operator left in stock; +200 near-miss bonus if entropy ends within 5 points of an equilibrium edge.
- A collector's `required` counts **density units** delivered, so merging never hurts progress.
- Stars: completing the level always gives at least 1 star; `2_star` and `3_star` are score thresholds.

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

After the last turn the level is won if every collector met its `required`, every combo in the optional `required_combos` list was triggered, and chaos is within `[equilibrium_min, equilibrium_max]` (when entropy is enabled). Otherwise it fails as Incomplete.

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
| Rotate operator | none | R |
| Remove operator | none | X, Delete, Backspace |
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
- A key triggers at most one action. A key that another action uses is **refused** with a message that names that action ("P is already used by Start pulse. Rotate operator is unchanged."); nothing is swapped silently. The player frees the key first.
- Resetting one action is refused while another action uses one of its default keys; resetting all controls is not.
- Bindings are single keys; there are no key combinations.
- While the settings screen waits for a key, Escape cancels, a refused key keeps it waiting, and a click or tap elsewhere, losing focus, or Back cancels as well. Every step is shown on the status line and announced to screen readers ("Press a key for Rotate operator.", "Rotate operator is now Q.").
- While a text field has the keyboard focus (the debug console), only the fixed keys are in the InputMap, so a letter bound to an action is typed, not acted on.

**Storage.** `user://settings.cfg`, section `controls`: `action id = [physical keycodes]`, only for actions that differ from their defaults. Loading is defensive: an unknown action, a value that is not a list, an entry that is not a key, a reserved key, a key already taken or more than 3 keys is skipped with a warning and the rest loads; an unreadable file gives the defaults.

**Key names on screen.** No text names a key literally. Hints, button labels, tooltips, accessibility descriptions and announcements ask `KeyBindings` for the current name (`KeyBindings.label(&"rotate_operator")` gives "R", `KeyBindings.keys_text(&"remove_operator")` gives "X, Delete or Backspace") and are rewritten when the bindings change. Level `intro` and `hint` texts use the tokens `{key:ACTION}` and `{keys:ACTION}`; a token that names no action is a level warning. On desktop a name is the key printed at that position on the player's layout; in the browser, which cannot tell the layout, it is the US name.

### 15.10 Animated tutorial

Replaces the plain intro paragraph at level start (extends 12 and 14). The format is documented in the header of `src/levels/level_data.gd`; parsing and validation are in `src/levels/tutorial_data.gd`, the demos run in `src/systems/tutorial_demo.gd`, and the overlay is `src/ui/tutorial_player.gd` (with `tutorial_stage.gd` for the picture and `tutorial_caption.gd` for the words).

**Data.** A level may have a `"tutorial"`: a list of at most 8 steps (more is a warning). Each step has a `caption` of a few words, aimed at 2–7 (more than 9 is a warning; the unit tests hold levels 1–20 to 2–7), and either a `demo`, a `point` at a part of the HUD (tray, wave, pulse, gauge, score, collectors, hint), or neither. `intro` stays the full sentence: it is what screen readers hear and what is shown when a level has no tutorial. Captions use `[KIND:words]` for emphasis, `{key:ACTION}` / `{keys:ACTION}` for key names as bound right now (15.9), and `|` to split the caption in two parts; the second part appears when the step's `cue` happens in the demo (auto, start, place, spawn, turn, operate, collect, lost, combo, end).

**Demos are real.** A demo is a miniature level (3×3 to 7×5, at most 3 turns) that `GameSession` resolves with the real rules; the picture replays that event log. A demo never states a result the simulation did not produce: the level verifier fails a level whose demo action cannot be applied or whose cue never happens, and the unit tests fail a caption that names an operator, colour, wall, gauge side, combo or bad outcome that its demo does not show.

**When it shows.** The board shows the tutorial instead of the intro panel when a level starts. It is not shown on Restart or when the level resumes after Settings. The Hint panel has a "Show tutorial" button that opens it again from step 1. It cannot open during a replay.

**Controls.** The player sets the pace; nothing advances on its own (only the second caption part waits for its cue inside a step). Next: the Next button, Confirm on it, Move right, or a tap on the still picture; after the last step it closes. Back: the Back button or Move left. Replay: the Replay button or Move up / Move down. Skip: the Skip button or Back (Escape), which closes the tutorial and stays on the board. A tap on a moving picture shows its end at once. Keys are InputMap actions, so W A S D and rebound keys work, and every button and key cap names the key as bound right now, also when the bindings change while it is open. Closing puts the focus on the grid.

**Accessibility.** Emphasised words carry a picture and an underline as well as a colour. With reduced motion every step is a still picture of the demo's end with the whole caption, and Replay is off; switching it on while a step moves stops the step at once. The screen reader hears the level's intro sentence once per opening, then each step once ("Step 2 of 5: …" with the caption as a sentence and a description of the picture, from the step's `alt` or from what the demo's simulation did). Font scale up to 2.0, high contrast and the colour-blind palettes are followed; at the smallest layout (1280×720 logical) the panel and its buttons stay on screen and left of the HUD, and the caption shrinks to fit at most three lines.
