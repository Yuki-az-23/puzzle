extends Control
## One cell of the board (scene: grid_cell.tscn, a child of the board's
## GridContainer). Draws the cell itself: empty, wall, source (arrow in the
## source direction, particle shape in its type colour, how many it emits on
## the upcoming turn) or collector (accepted types, delivered / need and, for
## a waiting Observer, its waiting marks; spec 15.29).
## On the board the cells' ground and glass (and a Barrier's whole picture)
## are not the cell's: the board sets `glass_by_grid`, and the GridContainer
## draws them for every cell at once (src/grid/grid_glass.gd, GridGlass), so
## an empty cell or a Barrier draws nothing in _draw() and an Emitter or
## Observer only its Glow, Content and Refused children. The tutorial's
## cells (and wireframe) still draw all of it here; GridGlass follows the
## shapes and tokens of LOOK below, so a change to them goes in both.
## Operators and particles are drawn by other layers on top.
##
## The cell is the keyboard cursor: it takes focus, the movement keys (ui_up
## / ui_down / ui_left / ui_right: the arrows plus W A S D or whatever the
## player bound) move between cells through focus neighbours (set by the
## board) and Confirm (ui_accept: Enter / Space) emits `activated`. Pointer
## input is handled by the board, so the cell ignores the mouse. The board
## keeps accessibility_name / accessibility_description up to date through
## set_accessibility(); describe_kind() names the cell and describe_role()
## says what a wall, source or collector does (spec 14.1).
##
##     const GridCell := preload("res://src/grid/grid_cell.gd")
##
## LOOK (Dark Stage, docs/superpowers/specs/2026-11-20-game-look-design.md)
##   The landing page's sample board (look port T4). The ground, glass and
##   Barrier below are drawn by GridGlass on the board and by this cell
##   only where `glass_by_grid` is false. Every cell has board.bg
##   under it and, inset by GLASS_INSET of the cell, a rounded square
##   (radius GLASS_RADIUS of the cell; glass_rect(), rounded_points()): a
##   cell.glass fill (white 5 %), a 1 px cell.edge (7 %) and a 1 px cell.top
##   light along its top corners (12 %). High contrast: an opaque #26262b
##   fill and a 2 px white edge. A Barrier is the same shape in wall.fill
##   (ink 10 %; #7a7a80 in high contrast, 3:1 against the cell) with a 2 px brick hatch in wall.hatch (30 %) and
##   a 2 px wall.edge (40 %; both white in high contrast). An Emitter is a
##   still orb (ORB_RADIUS of the cell) in its particle's colour with the
##   bead it emits and a white arrow head on its rim, its halo breathing; an
##   Observer is a ring with its number inside (WHAT AN OBSERVER SAYS). The
##   orb with its arrow is one triangle list (LineMesh), and so is an
##   Observer's ring with all its arcs. Debug wireframe: the flat cell, its
##   border and the text label only.
##
## WHAT AN OBSERVER SAYS (phone audit F1, F2)
##   One of four things at a glance, by shape first and colour second. While
##   planning it speaks of the forecast (what it will hold after the pulse),
##   during the replay and on the tutorial's stage of what it holds now, in
##   the same words (shown_state(), observer_ops(); tests:
##   test_observer_states):
##     nothing reaches it   a thin quiet ring (collector.ring) and "0/3" in
##                 text.primary
##     short       the quiet ring with an OPEN arc from the top, clockwise:
##                 what it holds in collector.fill (light.solus; #ffe14d in
##                 high contrast) at the ring's full width, up to
##                 observer_light(), and the forecast's part after it, the
##                 ghost, thinner and a little paler (its two edges in high
##                 contrast). An open arc is never under ARC_LEAST nor over
##                 ARC_MOST of a turn (arc_share()), so it cannot be taken for
##                 "nothing" or for "full"
##     exactly its number   ONE closed ring at the full width in status.good,
##                 over a faint green wash, and the number in status.good
##     too many    ONE closed ring in its own light (collector.fill) and in
##                 the same light, clear outside it with a dark gap one can
##                 see, the spill (spill_band(); on a small cell, whose ring
##                 is on the cell's edge, the ring draws in to make that gap)
##                 and an exclamation mark where the types' marks were; the
##                 number in light.solus; never green
##   The number is never dimmed for being a forecast. The green ring, the
##   ghost and the spill are held lights (StageLight.toward(): up over 0.5 s,
##   down over 0.8 s; at once under reduced motion). The ring's shape is
##   ObserverRing's: one ring under ROOMY_EXTENT px, which moves out to the
##   cell's edge and flattens as the cell gets smaller, so a digit never
##   touches it; two circles above that (the arcs on the outer one).
##
## SMALL CELLS (owner, 2026-12-03; phone audit F6)
##   No text in a cell is drawn under UiStyle.MIN_TEXT_PX (12 px), and no
##   two parts of a cell overlap. The pure rules are emitter_labels() and
##   observer_layout(); drawn_labels() lists the texts a cell draws now
##   (tests: test_cell_labels, and test_small_cells for every level's cells).
##   - An Emitter's count ("x3") stands in the corner behind its arrow, off
##     the orb. Where the corner is too small for that, the whole picture
##     (orb, bead and arrow) moves forward along its own lane and gets a
##     little smaller. Its tag ("E2") is never drawn: no written line says
##     one, and new players asked what it was (2026-12-22).
##   - Under SMALL_UNDER px an Emitter drops the count that its stream
##     carries anyway (`stream_plate`; the "x0" of a silent one stays, in a
##     row of its own under or behind the orb). An Observer
##     whose ring has no room for its type shapes (under about 35 px) drops
##     them. There, and where they are small (TYPE_ICON_PLAIN), its quiet
##     ring takes the types' colours, one arc for each on the side of its
##     shape; one type alone is four pieces (type_arcs()), for a closed ring
##     in one colour means exactly its number. Where the light of its share
##     covers an arc, the middle of it keeps the type's colour (type_spots()),
##     so a ring says what it takes however full it is.
##     The bead grows towards the orb's size, so its shape still shows round
##     a density digit at the floor.
##   - An Observer's count is on one line where the ring leaves the room,
##     else delivered over need with the fraction's line between them. Its
##     types are shapes above the count or at its sides ("any type": the word
##     where it fits, else all four shapes), as large as the count and the
##     ring leave them room (TYPE_ICON_SHARE). Its tag ("O2") is drawn only on
##     a level where two Observers ask for the same number (names_needed()),
##     and where the corner of the cell clears the ring (from about 68 px):
##     else the numbers tell them apart. Only a count of
##     three digits on the smallest cells still stands on a dark plate over
##     its ring (FORM_PLATE; no level reaches one).
##   - Under 22 px (a late board on a small phone held sideways: 15 to 21 px)
##     two rows of digits are higher than the cell: an Observer's ring stops
##     getting smaller and stands a little over the cell's edge, whole round
##     its number (ObserverRing). An Emitter's arrow may reach ARROW_OVER_PX
##     over it to make room for the density digit; where the digit would still
##     lie on the count, the count alone is drawn.
##   - In high contrast the cell's edge is a thick white line, as bright as
##     the texts: a solid dark patch (text_patches()) takes it away under
##     each text in a corner.
##   The tag is never lost: tagged_kind() puts it in front of the cell's
##   accessible name and of what is spoken for a tap, a hold or Confirm on
##   the cell ("E2: Frequency Emitter facing down, ...").
##
## WAITING (spec 15.29)
##   An Observer counts against its `need` (required + waiting marks), which
##   the board gives with set_need(need, marks) after each wave's replay;
##   set_collector() starts it at `required` with no marks. A rise in need
##   lowers the ring's target, and the ring eases down to it like any other
##   change (LIGHT below), never in one frame. The marks (waiting_marks(),
##   0..GameTypes.WAITING_CAP) are drawn as up to three small calm rings with
##   a quarter wedge (a "◔"), MARK_* below, set into the bottom of the
##   ring, which leaves a window for them: a stage.muted ring and a
##   light.solus wedge, shapes so they never rest on
##   colour alone, never red. They are drawn only when the cell is at least
##   MARKS_MIN_EXTENT px (marks_shown(); the HUD row always shows them), in
##   every contrast and motion mode. The descriptions name the need and, with marks,
##   say how long it waited ("O2 has waited 2 waves; it now asks for 6.").
##
## LIGHT
##   `observer_light()` is the Observer's shown fill. It eases towards
##   StageLight.observer_fill(delivered, need) at no more than
##   1 / UiStyle.LIGHT_EASE_MIN per second (real seconds of _process, both
##   ways, so a rewind never cuts it), and jumps there under reduced motion.
##   set_collector() shows the fill of a freshly built Observer at once.
##   Only an Observer that HOLDS exactly its number (GameTypes.zone_state())
##   gets the full halo and the "Done" sentence; the good colour also shows a
##   forecast of exactly its number. Too many stays calm (never red) and
##   says "9 of 7: 2 more than it asks".
##   `collected()` (a particle arrived) only nudges that easing; there is no
##   flash. `refused()` is the "not here" cue (look port design section 7,
##   owner answer 3): a rose-red edge (board.refused, #ff4d6a) on the cell's
##   own rounded glass square, never a dot or a fill (the Amplitude particle
##   is red too), and never a shake. Its level is a StageLight: it rises
##   over StageLight.RISE_SECONDS (0.5 s) and falls over FALL_SECONDS (0.8 s),
##   real seconds. A soft glow of fainter lines just inside and outside the
##   edge (at most REFUSED_GLOW_MAX, 40 % of an additive halo) goes with it,
##   not in high contrast or under reduced motion. Reduced motion: a still
##   edge, shown at once, for REFUSED_STILL_SECONDS (1.3 s), no glow (a 3 px
##   line on one cell, not a light). High contrast: a wider edge with a
##   white line inside it, no glow. `refused_level()` is that cue's strength
##   0..1. (The grey cross of a lost particle is the ParticleSpawner's and
##   stays grey.)
##   ON AN OBSERVER the edge is its ring, not the square (phone audit
##   2026-12-22, F1: the square lay on the ring and by the number, so "2/2"
##   was green and red at once): refused(from) with the side a particle came
##   from colours that quarter of the ring alone, where the particle's cross
##   stands too; the rest of the ring and the number go on saying how full it
##   is. Without a side (a refused edit) the edge runs all round. Either way it
##   takes the ring's own band and grows outward only
##   (refused_ring_lines()), so it is never nearer to the number than the
##   ring, and in high contrast its white line is outside it. Each side has a
##   light of its own (RefusedEdge, `refused_sides()`): two particles turned
##   away on two sides never cut each other's light. ON AN EMITTER the square
##   opens where its "x2" stands (open_at_texts()), as the board's cursor
##   ring does.
##   An Emitter breathes: a child Node2D "Glow" (additive
##   LightTextures.halo(), GLOW_SCALE of the cell) in the
##   particle colour at alpha emitter_glow_alpha(t) = 0.25 + 0.15 *
##   StageLight.breath(t); its cell processes for as long as it exists. A
##   full Observer gets the same halo in light.solus at OBSERVER_GLOW_ALPHA,
##   eased in and out over LIGHT_EASE_MIN. `glow_shown()`: never in high
##   contrast, under reduced motion or in wireframe (the breath then stops);
##   the Observer's fill stays in every mode.
##
## FORECAST AND READY (first world, Parts D and E; the board only)
##   `forecast_shown` (false by default, so the tutorial's and the title's
##   Observers are drawn as before; the board sets it) lets the board feed a
##   planned Observer what the planned pulse leaves it with:
##   set_forecast(delivered_after, need_after, state) after every preview
##   (-1 clears it), and set_ready(on), the whole board's forecast win
##   (GameBoard.board_ready()). Pure rules: observer_layout(), count_reserve(),
##   forecast_ops(); the looks per level: LookLevel.observer_ghost(),
##   observer_spill(), observer_breath().
##   - The count shows the forecast ("3/4") at once, as strong as a count of
##     now (count_token()), while it differs from what the Observer
##     holds or asks for now (forecast_differs(); a waiting Observer compares
##     against its need after this wave). Its layout reserves the widest
##     count the forecast can take (count_reserve(): two digits over the
##     need at least), so the count keeps one form and one size for the whole
##     plan, "9/9" to "10/9" included (SMALL CELLS above).
##   - The ghost arc runs on the ring from the fill now to the forecast's
##     share, in collector.fill: GHOST_WIDTH of the delivered arc's width at
##     GHOST_ALPHA in the glass style, its two edges and ends in high
##     contrast (outline). Its light is held and its end eases at the fill's
##     pace; under reduced motion both jump. An exact forecast lights the
##     green ring instead, and one of too many the spill (spill_band(): from
##     the top, SPILL_MIN_SHARE to a whole turn of how far over it is, never a
##     good or red token), with softer arcs round it (glow, where there is
##     room), alone (plain, reduced motion) or as its two edges (outline, high
##     contrast). All of it stays on the cell, or on a small one on the dark
##     rim between two cells' glass, and skips the waiting marks' window.
##   - Too many, now or after the pulse: an exclamation mark in the ring's
##     light takes the type icons' place as the triangle does (`over` of
##     observer_layout(); a bar and a dot, over_strokes()), so 76 of 64 is not
##     read as almost full. It comes and goes with the spill's light. A cell
##     with no room for one that stands free (under about 29 px) has none, and
##     keeps its icons: the number never gets smaller for it.
##   - Ready: HudIcons' play triangle in light.solus takes the type icons'
##     place (they fade out as it comes in, over the held light; at once under
##     reduced motion): above the count, or beside two rows of digits;
##     observer_layout()'s `play`. A cell with no room for a triangle of
##     PLAY_MIN_SIDE px (under about 38 px) has none, for the number never
##     gets smaller for it: the green ring, the board's ready line and the
##     cell's name carry it. At Full and Light the
##     Observer also breathes: its own Glow child in light.solus, alpha
##     OBSERVER_GLOW_ALPHA x (READY_BREATH_BASE + READY_BREATH_SWING x
##     StageLight.breath()), a 6 s period, never above a full Observer's halo;
##     none under reduced motion or in high contrast, where the triangle
##     stays. These parts change with the plan, so they are the Content
##     child's, not GridGlass's (which draws only what never changes).
##
## DRAW ORDER (Emitter and Observer cells)
##   The cell's _draw() paints board.bg and the glass (on the board the
##   GridContainer paints them for all cells at once, under the cells:
##   `glass_by_grid`, GridGlass); then the "Glow" child
##   adds the halo; then the last child, "Content" (CellContent), draws the
##   orb, the rings, the arrow, the icons and the counts through
##   _draw_content(), so the light sits behind them. Content redraws whenever
##   the cell does (the cell's `draw` signal). Both children are Node2Ds:
##   they take no input and change no layout. Wireframe draws everything in
##   the cell itself and Content draws nothing. A cell that was refused()
##   gets one more Node2D, "Refused", kept as its very last child, so the
##   edge stands over the content.

## Enter / Space was pressed while this cell had keyboard focus.
signal activated(pos: Vector2i)

const GameTypes := preload("res://src/systems/game_types.gd")
const ThemePalette := preload("res://src/ui/theme_palette.gd")
const Particle := preload("res://src/particles/particle.gd")
const I18n := preload("res://src/systems/i18n.gd")
const Names := preload("res://src/systems/names.gd")
const UiStyle := preload("res://src/ui/ui_style.gd")
const StageLight := preload("res://src/ui/stage_light.gd")
const LightTextures := preload("res://src/ui/light_textures.gd")
const LookLevel := preload("res://src/ui/look/look_level.gd")
const LineMesh := preload("res://src/ui/look/line_mesh.gd")
const ObserverRing := preload("res://src/grid/observer_ring.gd")
const HudIcons := preload("res://src/ui/hud_icons.gd")

## describe_kind(): no number after the pulse to say (an Observer whose number
## stays, any other cell).
const NO_FORECAST: Vector2i = Vector2i(-1, 0)
## The glass square's inset and corner radius as shares of the cell.
const GLASS_INSET: float = 0.07
const GLASS_RADIUS: float = 0.16
## A cell smaller than this (points on a phone) drops, in this order, an
## Emitter's tag and the count its stream already carries (SMALL CELLS in
## the header; phone audit F6).
const SMALL_UNDER: float = 34.0
## The Emitter's picture (emitter_labels()) as shares of its size: the orb,
## the arrow's tip, length and width, the bead. The px are the least an
## arrow and a bead are drawn at on a small cell; BEAD_MOST caps the bead.
const ORB_RADIUS: float = 0.3
const ARROW_TIP: float = 0.4
const ARROW_LENGTH: float = 0.18
const ARROW_WIDTH: float = 0.3
const ARROW_OUT_LEAST: float = 2.2
const ARROW_LENGTH_LEAST: float = 3.4
const ARROW_WIDTH_LEAST: float = 7.0
## The same under about 18 px, as a share of the cell and in px: beside a
## count there is less room.
const ARROW_WIDTH_SMALL: float = 0.4
const ARROW_WIDTH_SMALLEST: float = 6.0
const BEAD_RADIUS: float = 0.17
const BEAD_MOST: float = 0.27
const BEAD_DIGIT_PX: float = 6.2
const BEAD_PLAIN_PX: float = 4.6
## The dark gap between the orb and a text beside it, how far inside the
## cell a corner text stays, the same two for a count in a row of its own,
## and the steps from a text's old place to the corner.
const ORB_CLEAR_PX: float = 0.8
const EDGE_PX: float = 0.5
const ROW_CLEAR_PX: float = 0.5
const ROW_EDGE_PX: float = 0.25
const CORNER_STEPS: int = 8
## A cell under about 22 px (a late board on a small phone held sideways):
## how far an arrow that points up or down may reach over the cell's edge, so
## that the density digit fits between it and the count, and the gap between
## that digit and the arrow.
const ARROW_OVER_PX: float = 1.5
const DIGIT_CLEAR_PX: float = 0.25
## High contrast: how far the dark patch reaches round a text (text_patch()).
const PATCH_PX: float = 1.5
## The least share of the cell the picture keeps beside a count in the
## corner (less: the count gets its own row).
const PICTURE_LEAST: float = 0.72
## A path that ends at an Emitter or an Observer stops this far from it,
## and the half width of the lane it runs in (lane_reach()).
const LANE_CLEAR_PX: float = 1.5
const LANE_HALF_PX: float = 3.0
## A roomy Observer's track (ObserverRing): its width as a share of the
## cell and its share of collector.ring's alpha.
const OBSERVER_TRACK_WIDTH: float = 0.045
const TRACK_ALPHA: float = 0.5
## Space Grotesk's digits and capitals reach 0.36 em above and below the
## centre draw_text_centered() gives (measured: ascent 1.0 em, descent
## 0.3 em, cap height 0.7 em), the box observer_layout() fits.
const GLYPH_HALF_EM: float = 0.36
## An Observer's forms (observer_layout(), SMALL CELLS in the header).
const FORM_RING: StringName = &"ring"
const FORM_PLATE: StringName = &"plate"
const FORM_STACKED: StringName = &"stacked"
## The largest radius of an Observer's type icon, as a share of the cell: it
## says which stream belongs here, so it takes all the room the count and the
## ring leave it, up to this (phone audit 2026-12-22: at 0.07 a new player
## could not tell the types apart on a phone).
const TYPE_ICON_SHARE: float = 0.115
## The type icons' least radius (under it none is drawn), the radius from
## which one is told at a glance on a phone (under it, or with no icons, the
## quiet ring takes the types' colours), and the gap between them and the
## digits beside them.
const TYPE_ICON_LEAST: float = 2.4
const TYPE_ICON_PLAIN: float = 4.0
const ICON_GAP_PX: float = 0.75
## The quiet ring in the types' colours: its alpha, its least width, and
## the dark gap on each side of every type's arc (radians).
const TYPE_RING_ALPHA: float = 0.95
const TYPE_RING_LEAST: float = 1.2
const TYPE_SPLIT: float = 0.09
## The pieces of that ring where the Observer takes one type alone.
const TYPE_PIECES: int = 4
## An Observer's tag: no cell under this many px has one, and its gap from
## the ring.
const TAG_LEAST_EXTENT: float = 60.0
const TAG_CLEAR_PX: float = 1.0
## Points per rounded corner.
const CORNER_SEGMENTS: int = 6
## The Emitter halo's alpha: base plus the breath's swing.
const EMITTER_GLOW_BASE: float = 0.25
const EMITTER_GLOW_BREATH: float = 0.15
## A full Observer's halo alpha.
const OBSERVER_GLOW_ALPHA: float = 0.5
## refused(): the red edge's width as a share of the cell (at least
## REFUSED_MIN_WIDTH px), the strongest alpha of its soft glow lines, how
## long reduced motion shows the still edge, and the extra width and the
## white inner line of high contrast.
const REFUSED_WIDTH: float = 0.045
const REFUSED_MIN_WIDTH: float = 3.0
const REFUSED_GLOW_MAX: float = 0.4
const REFUSED_GLOW_LINES: int = 3
const REFUSED_STILL_SECONDS: float = 1.3
const REFUSED_CONTRAST_EXTRA: float = 2.0
const REFUSED_INNER_LINE: float = 2.0
## On an Observer: the edge that has no side (all round), how far its glow
## reaches out of the ring as a share of the cell, and the dark gap (radians)
## between a coloured quarter and the rest of the ring.
const REFUSED_ALL: int = -1
const REFUSED_RING_REACH: float = 0.12
const REFUSED_SPLIT: float = 0.07
## On an Emitter: the px between the edge and the count it opens for.
const EDGE_TEXT_PX: float = 1.5
## The halo's side as a share of the cell (the texture fades out well
## inside its square, so the light stays on its own cell).
const GLOW_SCALE: float = 1.0
## Waiting marks (spec 15.29): drawn on cells at least this many px; a
## mark's radius (never under MARK_MIN_PX) and the distance between marks as
## shares of the cell. The marks sit on an arc round the bottom, centred in
## the band between the inner ring's clear circle (observer_layout()'s
## `clear`, which the content never passes and which does not change with
## the count, so the marks never move while it does) and the cell's edge,
## and a mark is MARK_RADIUS of the cell unless that band is narrower (then
## it fills the band: about 0.07 at 48 px). The track, the inner ring and
## the fill arc leave a window there (observer_layout()'s `gap`), so a mark
## never lies on a ring or the fill. The marks are beads set into the glass
## square's bottom edge (they are too large to fit inside the glass): each
## lies on its own board.bg disc, MARK_RIM_PX wider, and a bezel in
## cell.edge (the glass outline's colour and width, observer_layout()'s
## `bezel_width`) runs round that disc, so the outline loops round every
## bead and is never broken. A mark is never under 3 px, so its wedge stays
## readable at the smallest drawn cell.
const MARKS_MIN_EXTENT: float = 48.0
const MARK_RADIUS: float = 0.08
const MARK_MIN_PX: float = 3.0
const MARK_STEP: float = 0.12
const MARK_RIM_PX: float = 1.0
## How much of a type icon's rim a lost cross on the ring may cover, px.
const ICON_RIM_PX: float = 1.5

## WHAT AN OBSERVER SAYS (header). The parts forecast_ops() returns. The
## ghost arc's alpha in the glass style and its width as a share of the
## delivered arc's, the least it covers of a turn beside a delivered one, and
## the outline style's line width (px).
const FORECAST_PARTS: Array[StringName] = [&"ghost", &"spill", &"over", &"play"]
const GHOST_ALPHA: float = 0.8
const GHOST_WIDTH: float = 0.72
const GHOST_LEAST: float = 0.0625
const OUTLINE_PX: float = 1.5
## arc_share(): the least and the most of a turn an open arc covers, and the
## share from which it closes.
const ARC_LEAST: float = 1.0 / 12.0
const ARC_MOST: float = 11.0 / 12.0
const ARC_CLOSING: float = 0.99
## The green wash of an Observer that is done, on a large and on the
## smallest cell (whose ring is a thin line).
const DONE_WASH: float = 0.12
const DONE_WASH_SMALL: float = 0.24
## The spill (spill_band()): its line's width as a share of the cell (at
## least SPILL_MIN_WIDTH px), the dark gap between it and the ring (px; at
## least SPILL_GAP_LEAST), its band's end SPILL_EDGE_PX inside the cell's
## edge, its least share of a turn (one more than 9 still shows), its alpha
## and its glow's softer arcs' alphas.
const SPILL_WIDTH: float = 0.025
const SPILL_MIN_WIDTH: float = 1.5
const SPILL_GAP_PX: float = 2.0
const SPILL_GAP_LEAST: float = 1.5
const SPILL_EDGE_PX: float = 0.5
const SPILL_MIN_SHARE: float = 0.125
const SPILL_ALPHA: float = 0.85
const SPILL_GLOW_ALPHAS: Array[float] = [0.08, 0.16]
## Where the cell has no such room outside its ring (under about 62 px,
## spill_draws_in()): the ring keeps SPILL_RING_SHARE of its line (at least
## SPILL_RING_LEAST px), the inner part of it, and the gap (up to
## SPILL_GAP_PX) and the spill are shares of the cell between two widths, px.
const SPILL_RING_SHARE: float = 0.4
const SPILL_RING_LEAST: float = 0.8
const SPILL_SMALL_GAP: float = 0.045
const SPILL_SMALL_GAP_LEAST: float = 1.1
const SPILL_SMALL_WIDTH: float = 0.036
const SPILL_SMALL_WIDTH_LEAST: float = 0.85
const SPILL_SMALL_WIDTH_MOST: float = 1.6
## Too many: the exclamation mark's height as a share of the cell (at least
## OVER_WANTED px where they fit, and never under OVER_LEAST), its line's
## width as a share of its height (at least OVER_LINE_LEAST px) and the dark
## between its bar and its dot, in its line's widths (at least
## OVER_GAP_LEAST px). OVER_FREE: the dark on each side of one that stands
## left of two rows, px: with less it is a thick spot on the ring's line.
const OVER_SHARE: float = 0.2
const OVER_WANTED: float = 9.0
const OVER_LEAST: float = 7.0
const OVER_LINE: float = 0.2
const OVER_LINE_LEAST: float = 1.6
const OVER_GAP: float = 0.75
const OVER_GAP_LEAST: float = 1.5
const OVER_FREE: float = 1.25
## Ready: the play triangle's box (HudIcons' square) as a share of the cell
## at most, and its least side in px (under it the triangle is not drawn).
const PLAY_SHARE: float = 0.24
const PLAY_MIN_SIDE: float = 8.0
## The ready breath: OBSERVER_GLOW_ALPHA times this base plus this swing of
## StageLight.breath().
const READY_BREATH_BASE: float = 0.35
const READY_BREATH_SWING: float = 0.45

## Grid coordinates: x = column from the left, y = row from the top.
var grid_pos: Vector2i = Vector2i.ZERO
## GameTypes.CellKind.
var kind: int = GameTypes.CellKind.EMPTY
## Source cells: particle type, direction, density, number in the level's
## source list (0-based) and how many particles the upcoming turn emits
## (drawn as "x3" on a dark plate, "x0" dim when it is silent this wave;
## -1 = nothing to say, the level is over: no count is drawn).
var source_type: int = GameTypes.ParticleType.RED
var source_dir: Vector2i = GameTypes.DIR_RIGHT
var source_density: int = 1
var source_index: int = -1
var source_next_count: int = 0
## Source cells: the level has one wave, so the cell's spoken texts name none
## (waves are taught on level 11, spec 15.41).
var only_wave: bool = false
## The board draws this Emitter's count on its stream (THE STREAM in the
## board's header); a cell under SMALL_UNDER px then leaves its own out.
var stream_plate: bool = false
## Collector cells: accepted particle types and progress in density units.
var collector_accepts: Array[int] = []
var collector_index: int = -1
var delivered: int = 0
var required: int = 0
## What the Observer asks for now: required + its waiting marks (spec 15.29).
var need: int = 0
var _waiting_marks: int = 0
## The level has more than one Emitter / Observer: the cell's spoken name
## carries its tag (tagged_kind()).
var show_index: bool = false
## An Observer also draws its tag, where the cell has the room: the board
## gives names_needed() of its level.
var draw_index: bool = true
## Debug wireframe mode: border and text labels only.
var wireframe: bool = false
## The board draws this cell's ground and glass (or Barrier) for every
## cell at once (src/grid/grid_glass.gd, GridGlass); the cell then draws
## neither, only its Glow, Content and refused children. The tutorial's
## cells keep false and draw their own. Ignored in wireframe.
var glass_by_grid: bool = false

## FORECAST AND READY (header): the board's planned Observers show their
## forecast and the ready look; false elsewhere (tutorial, title).
var forecast_shown: bool = false

var _observer_light: float = 0.0
var _glow_level: float = 0.0
## The forecast (-1: none), its need and state; the ghost's and the spill's
## held lights and eased shares; ready, its held light and its breath's clock.
var _forecast_after: int = -1
var _forecast_need: int = 0
var _forecast_state: StringName = &""
var _ghost_level: float = 0.0
var _ghost_fill: float = 0.0
var _spill_level: float = 0.0
## _emitter_layout(): what the kept layout was worked out for, and the layout.
var _layout_asked: Array = []
var _layout_kept: Dictionary = {}
var _spill_share: float = 0.0
## The green ring's held light: exactly its number (WHAT AN OBSERVER SAYS).
var _done_level: float = 0.0
var _ready: bool = false
var _ready_level: float = 0.0
var _ready_time: float = 0.0
var _breath_time: float = 0.0
var _glow: CellGlow = null
var _content: CellContent = null
## The refused() edges that show: side (refused_side()) -> its light.
var _refused: Dictionary[int, RefusedEdge] = {}
var _refused_node: CellRefused = null


## One edge of the refused() cue: its light and, under reduced motion, the
## seconds its still form has left.
class RefusedEdge:
	extends RefCounted

	var light: StageLight = StageLight.new()
	var still: float = 0.0

	func level() -> float:
		return maxf(light.level, 1.0 if still > 0.0 else 0.0)

	func show(reduced: bool) -> void:
		if reduced:
			still = REFUSED_STILL_SECONDS
		else:
			light.hit()

	func end() -> void:
		light.fade_out()
		still = 0.0

	func step(seconds: float, reduced: bool) -> void:
		if reduced:
			# Reduced motion on mid-rise: the rise stops, the edge only falls.
			light.fade_out()
		elif still > 0.0:
			# Reduced motion off while the still edge shows: it leaves as a
			# light does, falling over FALL_SECONDS.
			light.level = 1.0
			light.fade_out()
			still = 0.0
		light.step(seconds)
		still = maxf(still - seconds, 0.0)


## The halo of an Emitter or a full Observer, drawn over the glass with the
## additive material and under the CellContent sibling. Its tint and alpha
## are its modulate; it draws nothing in high contrast or under reduced
## motion.
class CellGlow:
	extends Node2D

	func _draw() -> void:
		if modulate.a <= 0.0 or ThemePalette.high_contrast() or ThemePalette.reduced_motion():
			return
		var host: Control = get_parent() as Control
		if host == null:
			return
		var side: float = minf(host.size.x, host.size.y) * GLOW_SCALE
		if side <= 0.0:
			return
		var square: Vector2 = Vector2(side, side)
		draw_texture_rect(LightTextures.halo(), Rect2(host.size * 0.5 - square * 0.5, square), false)


## What sits on an Emitter or Observer (orb, rings, arrow, icons, counts):
## the cell's last child, so it draws after the Glow, whose light stays
## behind it. It redraws whenever its cell does.
class CellContent:
	extends Node2D

	func _draw() -> void:
		var host: Node = get_parent()
		if host != null:
			host.call(&"_draw_content", self)


## The refused() cue (see LIGHT in the header): the cell's last child, so it
## reads above the content; the cell draws it (_draw_refused()).
class CellRefused:
	extends Node2D

	func _draw() -> void:
		var host: Node = get_parent()
		if host != null:
			host.call(&"_draw_refused", self)


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	resized.connect(_on_resized)


## Sets the grid position and resets the cell to an empty cell.
func configure(pos: Vector2i) -> void:
	grid_pos = pos
	kind = GameTypes.CellKind.EMPTY
	name = "GridCell_%d_%d" % [pos.x, pos.y]
	queue_redraw()


## Makes this a wall cell.
func set_wall() -> void:
	kind = GameTypes.CellKind.WALL
	queue_redraw()


## Makes this a source cell.
func set_source(index: int, type: int, direction: Vector2i, density: int) -> void:
	kind = GameTypes.CellKind.SOURCE
	source_index = index
	source_type = type
	source_dir = direction
	source_density = density
	_ensure_glow()
	set_process(true)  # the breath
	queue_redraw()


## Makes this a collector cell.
func set_collector(index: int, accepts: Array[int], required_density: int) -> void:
	kind = GameTypes.CellKind.COLLECTOR
	collector_index = index
	collector_accepts = accepts.duplicate()
	required = required_density
	need = required_density
	_waiting_marks = 0
	_forecast_after = -1
	_forecast_need = 0
	_forecast_state = &""
	_ghost_level = 0.0
	_ready = false
	_ready_level = 0.0
	# A freshly built Observer shows its fill at once; deliveries ease.
	_observer_light = StageLight.observer_fill(delivered, need)
	_glow_level = _glow_goal()
	_done_level = 1.0 if _shows(GameTypes.ZONE_EXACT) else 0.0
	_spill_level = 1.0 if _shows(GameTypes.ZONE_OVER) else 0.0
	_spill_share = _spill_goal()
	_ensure_glow()
	_update_glow()
	queue_redraw()


## Updates a collector's delivered density. The ring eases to it (at once
## under reduced motion).
func set_delivered(value: int) -> void:
	if delivered != value:
		delivered = value
		if ThemePalette.reduced_motion():
			_observer_light = StageLight.observer_fill(delivered, need)
		_step_forecast(0.0)
		set_process(true)
		queue_redraw()


## A waiting Observer's need (required + marks) and its waiting marks
## (clamped to 0..GameTypes.WAITING_CAP; spec 15.29). The ring eases to the
## new share (at once under reduced motion, or with `at_once`, for a cell
## just built from a resumed session).
func set_need(p_need: int, waiting: int, at_once: bool = false) -> void:
	var marks: int = clampi(waiting, 0, GameTypes.WAITING_CAP)
	if need == p_need and _waiting_marks == marks:
		return
	need = p_need
	_waiting_marks = marks
	if at_once or ThemePalette.reduced_motion():
		_observer_light = StageLight.observer_fill(delivered, need)
		_glow_level = _glow_goal()
		_done_level = 1.0 if _shows(GameTypes.ZONE_EXACT) else 0.0
		_spill_level = 1.0 if _shows(GameTypes.ZONE_OVER) else 0.0
	_step_forecast(0.0)
	set_process(true)
	queue_redraw()


## The full halo's goal: 1 only for an Observer that is full and EXACT. Too
## many fills the ring but gives no halo, so it reads calm, not done.
func _glow_goal() -> float:
	if _observer_light >= 1.0 and GameTypes.zone_state(delivered, need) == GameTypes.ZONE_EXACT:
		return 1.0
	return 0.0


## FORECAST (header): what the planned pulse leaves this Observer with:
## `delivered_after` density against `need_after`, in `state`
## (GameTypes.ZONE_*). `delivered_after` -1 clears it (nothing planned: a
## replay, the end). Drawn only where `forecast_shown`.
func set_forecast(delivered_after: int, need_after: int, state: StringName) -> void:
	var after: int = maxi(delivered_after, -1)
	var p_need: int = need_after if after >= 0 else 0
	var p_state: StringName = state if after >= 0 else &""
	if after == _forecast_after and p_need == _forecast_need and p_state == _forecast_state:
		return
	_forecast_after = after
	_forecast_need = p_need
	_forecast_state = p_state
	_step_forecast(0.0)
	set_process(true)
	queue_redraw()


## READY (header): the whole board's forecast wins; the triangle and the
## breath follow it.
func set_ready(on: bool) -> void:
	if _ready == on:
		return
	_ready = on
	if on:
		_ready_time = 0.0
	_step_forecast(0.0)
	_ensure_glow()
	_update_glow()
	set_process(true)
	queue_redraw()


## Whether set_ready() was given true.
func is_ready() -> bool:
	return _ready


## The ready look's held light 0..1 (the triangle's alpha, the breath's).
func ready_level() -> float:
	return _ready_level


## The forecast's ghost arc's held light 0..1.
func ghost_level() -> float:
	return _ghost_level


## The spill's held light 0..1.
func spill_level() -> float:
	return _spill_level


## The green ring's held light 0..1: the Observer shows exactly its number.
func done_level() -> float:
	return _done_level


## True while this cell shows a forecast that differs from what the
## Observer holds or asks for now: its count shows the forecast.
func forecast_differs() -> bool:
	return (forecast_shown and kind == GameTypes.CellKind.COLLECTOR and _forecast_after >= 0
		and (_forecast_after != delivered or _forecast_need != need))


## The count the cell draws, (held, need): the forecast while it differs
## from now (at once), else delivered / need. Whatever else names the
## Observer's number (the line of a hold) takes it from here.
func shown_count() -> Vector2i:
	return Vector2i(_forecast_after, _forecast_need) if forecast_differs() else Vector2i(delivered, need)


func shown_count_text() -> String:
	var count: Vector2i = shown_count()
	return "%d/%d" % [count.x, count.y]


## What the Observer says now (GameTypes.ZONE_*): the forecast's state while
## it shows one that differs from now, else what it holds against its need.
func shown_state() -> StringName:
	if forecast_differs():
		return _forecast_state
	return GameTypes.zone_state(delivered, need)


## Whether the Observer says `state` about a number it asks for (one that
## asks for nothing is never done, nor over).
func _shows(state: StringName) -> bool:
	return kind == GameTypes.CellKind.COLLECTOR and (_forecast_need if forecast_differs() else need) > 0 and shown_state() == state


## The count's colour token (WHAT AN OBSERVER SAYS in the header):
## status.good for exactly its number, light.solus for too many, else
## text.primary. The same for a forecast as for a count: never dimmed.
func count_token() -> StringName:
	if _shows(GameTypes.ZONE_EXACT):
		return &"status.good"
	if _shows(GameTypes.ZONE_OVER):
		return &"light.solus"
	return &"text.primary"


## How the spill is drawn now (LookLevel.observer_spill()).
func spill_style() -> StringName:
	return LookLevel.observer_spill(_look_level())


## How the ghost arc is drawn now (LookLevel.observer_ghost()).
func ghost_style() -> StringName:
	return LookLevel.observer_ghost(_look_level())


func _look_level() -> StringName:
	return LookLevel.of_settings(ThemePalette.settings())


## The count text a planned Observer's layout reserves room for (FORECAST
## in the header): the widest, at the text floor, of the count now, the
## forecast and the need's own width plus two digits over it ("00/9",
## "000/99": no digits are wider than zeros), so a forecast up to 99 (999
## over a need of 99 or more) keeps the form and the size. Pure.
static func count_reserve(p_delivered: int, p_need: int, after: int, need_after: int) -> String:
	var widest_need: int = maxi(maxi(p_need, need_after), 0)
	var digits: int = maxi(2, str(widest_need + 1).length())
	var candidates: PackedStringArray = PackedStringArray([
		"0".repeat(digits) + "/" + str(widest_need), "%d/%d" % [p_delivered, p_need], "%d/%d" % [after, need_after]])
	var face: Font = ThemePalette.font()
	var best: String = candidates[0]
	var best_width: float = -1.0
	for text: String in candidates:
		var width: float = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.MIN_TEXT_PX).x
		if width > best_width + 0.001:
			best = text
			best_width = width
	return best


## The count this cell's layout reserves room for ("" where it shows no
## forecast: the layout is as it always was).
func _reserve_text() -> String:
	if not forecast_shown or kind != GameTypes.CellKind.COLLECTOR:
		return ""
	var after: int = _forecast_after if _forecast_after >= 0 else delivered
	var need_after: int = _forecast_need if _forecast_after >= 0 else need
	return count_reserve(delivered, need, after, need_after)


## The ghost arc's goal: the forecast's share of its need.
func _ghost_goal() -> float:
	return StageLight.observer_fill(_forecast_after, _forecast_need) if _forecast_after >= 0 else _ghost_fill


## The spill's goal while the Observer says too many: how far over, as a
## share of a turn (SPILL_MIN_SHARE .. 1).
func _spill_goal() -> float:
	if not _shows(GameTypes.ZONE_OVER):
		return _spill_share
	var after: int = _forecast_after if forecast_differs() else delivered
	var asked: int = _forecast_need if forecast_differs() else need
	return clampf(float(after - asked) / float(maxi(asked, 1)), SPILL_MIN_SHARE, 1.0)


## Moves the lights of what the Observer says on by `seconds` (WHAT AN
## OBSERVER SAYS, FORECAST AND READY in the header): the ghost, the green
## ring, the spill and ready, held lights, the shares eased at the fill's pace;
## at once under reduced motion; a dark light's share jumps to its goal, so
## a ghost comes in where it belongs. True while something still moves.
func _step_forecast(seconds: float) -> bool:
	var reduced: bool = ThemePalette.reduced_motion()
	var ghost_on: bool = forecast_differs()
	var spill_on: bool = _shows(GameTypes.ZONE_OVER)
	var done_on: bool = _shows(GameTypes.ZONE_EXACT)
	var ready_on: bool = _ready and forecast_shown
	var ghost_goal: float = _ghost_goal()
	var spill_goal: float = _spill_goal()
	var ease_step: float = seconds / UiStyle.LIGHT_EASE_MIN
	if reduced or _ghost_level <= 0.0:
		_ghost_fill = ghost_goal
	elif ghost_on:
		_ghost_fill = move_toward(_ghost_fill, ghost_goal, ease_step)
	if reduced or _spill_level <= 0.0:
		_spill_share = spill_goal
	elif spill_on:
		_spill_share = move_toward(_spill_share, spill_goal, ease_step)
	if reduced:
		_ghost_level = 1.0 if ghost_on else 0.0
		_spill_level = 1.0 if spill_on else 0.0
		_done_level = 1.0 if done_on else 0.0
		_ready_level = 1.0 if ready_on else 0.0
	else:
		_ghost_level = StageLight.toward(_ghost_level, ghost_on, seconds)
		_spill_level = StageLight.toward(_spill_level, spill_on, seconds)
		_done_level = StageLight.toward(_done_level, done_on, seconds)
		_ready_level = StageLight.toward(_ready_level, ready_on, seconds)
	var breathing: bool = ready_on and _breath_shown()
	if breathing:
		_ready_time = fmod(_ready_time + seconds, StageLight.BREATH_PERIOD)
	var still: bool = (_ghost_level == (1.0 if ghost_on else 0.0) and _spill_level == (1.0 if spill_on else 0.0)
		and _done_level == (1.0 if done_on else 0.0) and _ready_level == (1.0 if ready_on else 0.0) and (not ghost_on or _ghost_fill == ghost_goal)
		and (not spill_on or _spill_share == spill_goal))
	return breathing or not still


## The ready breath shows (LookLevel.observer_breath(); never in wireframe).
func _breath_shown() -> bool:
	return not wireframe and LookLevel.observer_breath(_look_level())


## The ready breath's halo alpha now (0 where it does not show).
func ready_breath_alpha() -> float:
	if kind != GameTypes.CellKind.COLLECTOR or not forecast_shown or _ready_level <= 0.0 or not _breath_shown():
		return 0.0
	return OBSERVER_GLOW_ALPHA * _ready_level * (READY_BREATH_BASE + READY_BREATH_SWING * StageLight.breath(_ready_time))


## "9 of 7: 2 more than it asks" (one more: "9 of 7: one more than it asks"),
## the calm sentence of an Observer that got too many. Pure.
static func over_text(p_delivered: int, p_need: int) -> String:
	var over: int = p_delivered - p_need
	return I18n.fill_over(
		I18n.tn("%d of %d: one more than it asks", "%d of %d: %d more than it asks", over),
		[p_delivered, p_need], over)


## The waiting marks shown on this Observer (0 for any other cell).
func waiting_marks() -> int:
	return _waiting_marks if kind == GameTypes.CellKind.COLLECTOR else 0


## Whether the cell draws its waiting marks: an Observer cell at least
## MARKS_MIN_EXTENT px, outside the debug wireframe. Every contrast and
## motion mode keeps them (they are shapes, not light).
func marks_shown() -> bool:
	return kind == GameTypes.CellKind.COLLECTOR and not wireframe and minf(size.x, size.y) >= MARKS_MIN_EXTENT


## The Observer's shown fill 0..1 (see LIGHT in the header); 0 for any
## other cell.
func observer_light() -> float:
	return _observer_light if kind == GameTypes.CellKind.COLLECTOR else 0.0


## A particle reached this Observer: only nudges the eased fill (the
## delivery itself arrives through set_delivered()). No flash.
func collected() -> void:
	set_process(true)
	queue_redraw()


## A placement or a particle was refused here: a red edge rises on the
## cell's glass square, or on an Observer's ring, and falls (see LIGHT in the
## header); under reduced motion a still edge for REFUSED_STILL_SECONDS. Never
## a dot, never a shake. Again while it shows: rises again from where it is.
## `from` is the side a particle came from, seen from the cell's middle
## ((0, -1): from above); only an Observer uses it.
func refused(from: Vector2 = Vector2.ZERO) -> void:
	if _refused_node == null:
		_refused_node = CellRefused.new()
		_refused_node.name = "Refused"
		add_child(_refused_node)
	_keep_refused_last()
	var side: int = refused_side(from) if kind == GameTypes.CellKind.COLLECTOR else REFUSED_ALL
	if not _refused.has(side):
		_refused[side] = RefusedEdge.new()
	_refused[side].show(ThemePalette.reduced_motion())
	_refused_node.queue_redraw()
	set_process(true)


## The refusal is over (the player's next action): the refused() edge falls
## from where it is, over its own time; it is never cut. The still edge of
## reduced motion goes at once, as it came.
func end_refused() -> void:
	for side: int in _refused:
		_refused[side].end()
	if _refused_node != null:
		_refused_node.queue_redraw()
	set_process(true)


## The refused() cue's strength 0..1 (0 when it is not showing): its
## brightest side's.
func refused_level() -> float:
	var out: float = 0.0
	for side: int in _refused:
		out = maxf(out, _refused[side].level())
	return out


## The sides (refused_side()) that show the refused() cue, with the strength
## of each; empty when none does.
func refused_sides() -> Dictionary[int, float]:
	var out: Dictionary[int, float] = {}
	for side: int in _refused:
		out[side] = _refused[side].level()
	return out


## The quarter of an Observer's ring that faces `from` (seen from the cell's
## middle): 0 above, 1 right, 2 below, 3 left; REFUSED_ALL for no side.
static func refused_side(from: Vector2) -> int:
	if from == Vector2.ZERO:
		return REFUSED_ALL
	if absf(from.x) > absf(from.y):
		return 1 if from.x > 0.0 else 3
	return 2 if from.y > 0.0 else 0


## Draws the refused() edge onto `canvas` (the cell's last child).
func _draw_refused(canvas: CanvasItem) -> void:
	var extent: float = minf(size.x, size.y)
	var level: float = refused_level()
	if level <= 0.0 or extent < 4.0:
		return
	var red: Color = UiStyle.color(&"board.refused")
	var hc: bool = ThemePalette.high_contrast()
	var reduced: bool = ThemePalette.reduced_motion()
	var mesh: LineMesh = LineMesh.new()
	if kind == GameTypes.CellKind.COLLECTOR:
		var ring: Dictionary = ObserverRing.shape(extent, hc)
		var paints: Dictionary[StringName, Color] = {&"ground": UiStyle.color(&"board.bg"), &"red": red, &"white": Color.WHITE}
		for side: int in _refused:
			for line: Dictionary in refused_ring_lines(ring, extent, side, _refused[side].level(), hc, reduced):
				var paint: Color = paints[line[&"paint"] as StringName]
				mesh.line(_moved(ObserverRing.path(ring, line[&"inset"] as float, line[&"from"] as float, line[&"to"] as float), size * 0.5), Color(paint, line[&"alpha"] as float), line[&"width"] as float)
	else:
		# The lines stay inside the cell (the glow's outer lines in the glass
		# inset), so a neighbour drawn later never cuts them.
		for line: Dictionary in refused_lines(size, level, hc, reduced):
			var tint: Color = Color.WHITE if line["white"] else red
			for piece: PackedVector2Array in refused_pieces(line):
				mesh.line(piece, Color(tint, float(line["alpha"])), float(line["width"]))
	mesh.draw(canvas)


## What this cell draws of a line of refused_lines(): the whole square, open
## where an Emitter's texts stand.
func refused_pieces(line: Dictionary) -> Array[PackedVector2Array]:
	var points: PackedVector2Array = rounded_points(line["rect"], line["radius"])
	points.append(points[0])
	return open_at_texts(points, float(line["width"]))


## The pieces of a line `width` px wide round this cell (in its own
## coordinates) that leave an Emitter's texts free: its "x2" is said beside
## the orb, on the edge of the glass; the digit on the orb is only in the way
## on the smallest cells. The whole line round any other cell. The refused()
## edge and the board's cursor ring open here alike.
func open_at_texts(points: PackedVector2Array, width: float) -> Array[PackedVector2Array]:
	var texts: Array[Rect2] = []
	if kind == GameTypes.CellKind.SOURCE:
		for label: Dictionary in drawn_labels():
			var on_orb: bool = label.get(&"on_orb", false)
			texts.append((label["rect"] as Rect2).grow(width * 0.5 + (0.0 if on_orb else EDGE_TEXT_PX)))
	return LineMesh.pieces_off(points, texts)


## The lines of the refused() edge on an Observer's ring (pure): `ring` is
## ObserverRing.shape() of a cell of `extent` px, `side` the quarter
## (refused_side()) or REFUSED_ALL. [{inset, from, to, width, alpha, paint}]
## in drawing order, for ObserverRing.path(); `paint` is &"ground" (the ring
## goes dark under it, so no green or cream mixes with the red), &"red" or
## &"white". The inner side of every line is the full ring's inner side or
## further out: the number inside never gets less room.
static func refused_ring_lines(ring: Dictionary, extent: float, side: int, level: float, high_contrast: bool, reduced: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if level <= 0.0 or extent <= 0.0:
		return out
	var from: float = -PI * 0.5
	var to: float = PI * 1.5
	var split: float = 0.0
	if side != REFUSED_ALL:
		from = -PI * 0.5 + PI * 0.5 * float(side) - PI * 0.25
		to = from + PI * 0.5
		split = REFUSED_SPLIT
	var stroke: float = ring[&"stroke"] as float
	var width: float = maxf(REFUSED_MIN_WIDTH, stroke) + (REFUSED_CONTRAST_EXTRA if high_contrast else 0.0)
	out.append(_refused_arc(stroke - width * 0.5, from, to, width, level, &"ground"))
	if high_contrast:
		out.append(_refused_arc(stroke - width - REFUSED_INNER_LINE * 0.5, from + split, to - split, REFUSED_INNER_LINE, level, &"white"))
	elif not reduced:
		# The glow, outward only: from the edge's outer side to its reach.
		var room: float = maxf(extent * REFUSED_RING_REACH - (width - stroke), 0.0)
		var step: float = room / float(REFUSED_GLOW_LINES)
		for i: int in REFUSED_GLOW_LINES:
			var share: float = float(i + 1) / float(REFUSED_GLOW_LINES + 1)
			if step > 0.0:
				out.append(_refused_arc(stroke - width - step * (float(i) + 0.5), from + split, to - split, step, REFUSED_GLOW_MAX * (1.0 - share) * level, &"red"))
	out.append(_refused_arc(stroke - width * 0.5, from + split, to - split, width, level, &"red"))
	return out


static func _refused_arc(inset: float, from: float, to: float, line_width: float, alpha: float, paint: StringName) -> Dictionary:
	return {&"inset": inset, &"from": from, &"to": to, &"width": line_width, &"alpha": alpha, &"paint": paint}


## The lines of the refused() edge on a cell of `cell_size` at `level`
## (pure): [{rect, radius, width, alpha, white}], drawn in order. The edge
## is the glass square itself (glass_rect(), GLASS_RADIUS); high contrast
## makes it REFUSED_CONTRAST_EXTRA wider with a white REFUSED_INNER_LINE
## inside it; elsewhere, unless `reduced`, REFUSED_GLOW_LINES fainter lines
## on each side of it (alpha at most REFUSED_GLOW_MAX x level) are its glow.
static func refused_lines(cell_size: Vector2, level: float, high_contrast: bool, reduced: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var extent: float = minf(cell_size.x, cell_size.y)
	if level <= 0.0 or extent <= 0.0:
		return out
	var rect: Rect2 = glass_rect(cell_size)
	var radius: float = extent * GLASS_RADIUS
	# The glass inset: how far a line may reach out of the glass square and
	# stay inside the cell (its outer edge, half its width included).
	var room: float = extent * GLASS_INSET
	var width: float = maxf(REFUSED_MIN_WIDTH, extent * REFUSED_WIDTH)
	if high_contrast:
		var wide: float = width + REFUSED_CONTRAST_EXTRA
		var grow: float = _refused_grow(0.0, wide, room)
		out.append(_refused_line(rect, radius, grow, wide, level, false))
		var inset: float = wide * 0.5 + REFUSED_INNER_LINE * 0.5
		out.append(_refused_line(rect, radius, grow - inset, REFUSED_INNER_LINE, level, true))
		return out
	if not reduced:
		var glow: float = width * 0.7
		for i: int in REFUSED_GLOW_LINES:
			var share: float = float(i + 1) / float(REFUSED_GLOW_LINES + 1)
			var alpha: float = REFUSED_GLOW_MAX * (1.0 - share) * level
			# inward lines keep the square at least half the glass (never a dot)
			var inward: float = minf(glow * float(i + 1), minf(rect.size.x, rect.size.y) * 0.25 * float(i + 1) / float(REFUSED_GLOW_LINES))
			out.append(_refused_line(rect, radius, _refused_grow(room * share, glow, room), glow, alpha, false))
			out.append(_refused_line(rect, radius, -inward, glow, alpha, false))
	out.append(_refused_line(rect, radius, _refused_grow(0.0, width, room), width, level, false))
	return out


## How far a refused line of `line_width` may grow out of the glass square:
## `wanted`, or less, so its outer edge stays within `room` (in the cell).
static func _refused_grow(wanted: float, line_width: float, room: float) -> float:
	return minf(wanted, room - line_width * 0.5)


static func _refused_line(rect: Rect2, radius: float, grow: float, line_width: float, alpha: float, white: bool) -> Dictionary:
	return {"rect": rect.grow(grow), "radius": maxf(radius + grow, 1.0), "width": line_width, "alpha": alpha, "white": white}


func _keep_refused_last() -> void:
	if _refused_node != null and _refused_node.get_index() != get_child_count() - 1:
		move_child(_refused_node, -1)


## Whether the halo shows: an Emitter, or an Observer whose halo has not
## faded out or that breathes while ready (READY in the header); never in
## high contrast, under reduced motion or in wireframe.
func glow_shown() -> bool:
	if wireframe or ThemePalette.high_contrast() or ThemePalette.reduced_motion():
		return false
	match kind:
		GameTypes.CellKind.SOURCE:
			return true
		GameTypes.CellKind.COLLECTOR:
			return _glow_level > 0.0 or ready_breath_alpha() > 0.0
	return false


## The Emitter halo's alpha at `time_sec`: 0.25 + 0.15 * breath, 0.25..0.40.
static func emitter_glow_alpha(time_sec: float) -> float:
	return EMITTER_GLOW_BASE + EMITTER_GLOW_BREATH * StageLight.breath(time_sec)


## The glass square of a cell of `cell_size`: inset by GLASS_INSET of its
## shorter side. Pure.
static func glass_rect(cell_size: Vector2) -> Rect2:
	var inset: float = minf(cell_size.x, cell_size.y) * GLASS_INSET
	return Rect2(Vector2.ZERO, cell_size).grow(-inset)


## The outline of `rect` with corners rounded by `radius` (clamped to half
## its shorter side), clockwise from the top-left corner, not closed: the
## first 2 x (CORNER_SEGMENTS + 1) points are the two top corners. Pure.
static func rounded_points(rect: Rect2, radius: float) -> PackedVector2Array:
	var r: float = clampf(radius, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	var points: PackedVector2Array = PackedVector2Array()
	points.append_array(_corner(Vector2(rect.position.x + r, rect.position.y + r), r, PI))
	points.append_array(_corner(Vector2(rect.end.x - r, rect.position.y + r), r, PI * 1.5))
	points.append_array(_corner(Vector2(rect.end.x - r, rect.end.y - r), r, 0.0))
	points.append_array(_corner(Vector2(rect.position.x + r, rect.end.y - r), r, PI * 0.5))
	return points


## A quarter circle round `center` from `from_angle`, clockwise on screen.
static func _corner(center: Vector2, radius: float, from_angle: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in CORNER_SEGMENTS + 1:
		var angle: float = from_angle + PI * 0.5 * float(i) / float(CORNER_SEGMENTS)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return points


## Updates how many particles a source emits on the upcoming turn.
func set_next_count(value: int) -> void:
	if source_next_count != value:
		source_next_count = value
		queue_redraw()


## Screen-reader texts (spec 14.2).
func set_accessibility(a11y_name: String, a11y_description: String) -> void:
	if accessibility_name != a11y_name:
		accessibility_name = a11y_name
	if accessibility_description != a11y_description:
		accessibility_description = a11y_description


## "row 3, column 4" (1-based).
func where() -> String:
	return I18n.t("row %d, column %d") % [grid_pos.y + 1, grid_pos.x + 1]


## What the cell itself is, without operators or particles:
## "Empty cell", "Barrier", "Amplitude Emitter facing right, emits 2 next
## wave", "Observer for Amplitude, 3 of 7 delivered". `after`: what the
## planned pulse leaves an Observer with, (held, need), where that differs from
## now; it is the number its ring shows, so the words have it too: "Observer
## for Amplitude, 7 of 7 after the pulse", over its need "...: 2 too many".
func describe_kind(after: Vector2i = NO_FORECAST) -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return Names.BARRIER
		GameTypes.CellKind.SOURCE:
			var type_name: String = GameTypes.particle_type_name(source_type)
			var facing: String = GameTypes.dir_word(source_dir)
			if only_wave:
				return _only_wave_kind(type_name, facing)
			if source_density > 1:
				if source_next_count > 0:
					return I18n.tn("%s %s facing %s, each particle worth %d, emits %d next wave", "%s %s facing %s, each particle worth %d, emits %d next wave", source_next_count) % [
						type_name, Names.EMITTER, facing, source_density, source_next_count]
				return I18n.t("%s %s facing %s, each particle worth %d, emits nothing next wave") % [type_name, Names.EMITTER, facing, source_density]
			if source_next_count > 0:
				return I18n.tn("%s %s facing %s, emits %d next wave", "%s %s facing %s, emits %d next wave", source_next_count) % [
					type_name, Names.EMITTER, facing, source_next_count]
			return I18n.t("%s %s facing %s, emits nothing next wave") % [type_name, Names.EMITTER, facing]
		GameTypes.CellKind.COLLECTOR:
			if after.x > after.y:
				var over: int = after.x - after.y
				return I18n.fill_over(
					I18n.tn("%s for %s, %d of %d after the pulse: one too many", "%s for %s, %d of %d after the pulse: %d too many", over),
					[Names.OBSERVER, accepts_text(), after.x, after.y], over)
			if after.x >= 0:
				return I18n.t("%s for %s, %d of %d after the pulse") % [Names.OBSERVER, accepts_text(), after.x, after.y]
			return I18n.t("%s for %s, %d of %d delivered") % [Names.OBSERVER, accepts_text(), delivered, need]
	return I18n.t("Empty cell")


## What an Observer asks for, said once as a level opens: "Observer for
## Amplitude, row 3, column 3, needs 3 in total", its tag in front as in
## tagged_kind(). "" for any other cell.
func describe_goal() -> String:
	if kind != GameTypes.CellKind.COLLECTOR:
		return ""
	var goal: String = I18n.t("%s for %s, %s, needs %d in total") % [Names.OBSERVER, accepts_text(), where(), need]
	if not show_index:
		return goal
	return I18n.t_noted("%s: %s (the tag of a cell, what the cell is)") % [index_tag(), goal]


## An Emitter where `only_wave`: what it emits; once that is sent, only what
## it is.
func _only_wave_kind(type_name: String, facing: String) -> String:
	if source_density > 1:
		if source_next_count > 0:
			return I18n.tn("%s %s facing %s, each particle worth %d, emits %d", "%s %s facing %s, each particle worth %d, emits %d", source_next_count) % [
				type_name, Names.EMITTER, facing, source_density, source_next_count]
		return I18n.t("%s %s facing %s, each particle worth %d") % [type_name, Names.EMITTER, facing, source_density]
	if source_next_count > 0:
		return I18n.tn("%s %s facing %s, emits %d", "%s %s facing %s, emits %d", source_next_count) % [
			type_name, Names.EMITTER, facing, source_next_count]
	return I18n.t("%s %s facing %s") % [type_name, Names.EMITTER, facing]


## describe_kind() with the cell's tag in front where the level has several
## Emitters or Observers (`show_index`): "E2: Frequency Emitter facing down,
## emits 3 next wave". The cell's accessible name and what is spoken for a
## tap, a hold or Confirm on the cell use it, so the tag is there also where
## none is drawn (SMALL CELLS in the header). `after` as in describe_kind().
func tagged_kind(after: Vector2i = NO_FORECAST) -> String:
	var tag: String = index_tag() if show_index else ""
	if tag.is_empty():
		return describe_kind(after)
	return I18n.t_noted("%s: %s (the tag of a cell, what the cell is)") % [tag, describe_kind(after)]


## Every text the cell draws now: [{text, size, rect}], `rect` the text's
## glyph box in the cell's own coordinates (`on_orb`: the digit on an
## Emitter's orb). From the same rules as the
## drawing (emitter_labels(), observer_layout()); for tests of SMALL CELLS.
## Empty for an empty cell, a Barrier and the debug wireframe.
func drawn_labels() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var extent: float = minf(size.x, size.y)
	if wireframe or extent <= 0.0:
		return out
	var center: Vector2 = size * 0.5
	var face: Font = ThemePalette.font()
	if kind == GameTypes.CellKind.SOURCE:
		var origin: Vector2 = center - Vector2(extent, extent) * 0.5
		var labels: Dictionary = _emitter_layout(extent)
		var count_rect: Rect2 = labels[&"count_rect"] as Rect2
		if count_rect.has_area():
			out.append({&"text": _emitter_count(extent), &"size": labels[&"size"], &"rect": Rect2(count_rect.position + origin, count_rect.size)})
		if labels[&"digit_shown"] as bool:
			var digit_rect: Rect2 = labels[&"digit_rect"] as Rect2
			var digit_size: int = labels[&"digit_size"] as int
			if digit_size == 0:
				digit_size = maxi(8, roundi((labels[&"icon_radius"] as float) * 1.15))
			out.append({&"text": str(source_density), &"size": digit_size, &"rect": Rect2(digit_rect.position + origin, digit_rect.size), &"on_orb": true})
	elif kind == GameTypes.CellKind.COLLECTOR:
		var layout: Dictionary = _collector_layout(extent)
		var count_size: int = layout[&"count_size"] as int
		for line: Dictionary in layout[&"lines"] as Array[Dictionary]:
			out.append({&"text": line[&"text"], &"size": count_size, &"rect": _glyph_box(face, line[&"text"] as String, count_size, center + (line[&"at"] as Vector2))})
		if (layout[&"any_word"] as bool) and _types_alpha(layout) > 0.0:
			var any_size: int = layout[&"any_size"] as int
			var any_text: String = I18n.t("any").to_upper()
			out.append({&"text": any_text, &"size": any_size, &"rect": _glyph_box(face, any_text, any_size, center + Vector2(0.0, layout[&"any_y"] as float))})
		if _draws_tag() and layout[&"tag_shown"] as bool:
			var tag_size: int = layout[&"tag_size"] as int
			out.append({&"text": index_tag(), &"size": tag_size, &"rect": _glyph_box(face, index_tag(), tag_size, center + (layout[&"tag_at"] as Vector2))})
	return out


## High contrast (`hc`; else none): the dark patches under the texts in this
## cell's corners, in its own coordinates (SMALL CELLS in the header).
func text_patches(hc: bool) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var extent: float = minf(size.x, size.y)
	if not hc or wireframe or extent <= 0.0:
		return out
	var origin: Vector2 = (size - Vector2(extent, extent)) * 0.5
	var texts: Array[Rect2] = []
	if kind == GameTypes.CellKind.SOURCE:
		texts = [_emitter_layout(extent)[&"count_rect"] as Rect2]
	elif kind == GameTypes.CellKind.COLLECTOR and _draws_tag():
		var layout: Dictionary = _collector_layout(extent)
		if layout[&"tag_shown"] as bool:
			texts = [_glyph_box(ThemePalette.font(), index_tag(), layout[&"tag_size"] as int, Vector2(extent, extent) * 0.5 + (layout[&"tag_at"] as Vector2))]
	for text: Rect2 in texts:
		if text.has_area():
			var patch: Rect2 = text_patch(text, extent)
			out.append(Rect2(patch.position + origin, patch.size))
	return out


## The patch under a text at `box` in a cell of `extent` px: PATCH_PX round
## it, on the cell.
static func text_patch(box: Rect2, extent: float) -> Rect2:
	return box.grow(PATCH_PX).intersection(Rect2(0.0, 0.0, extent, extent))


## Adds this cell's text_patches() to `mesh`: under everything else in it.
func _add_patches(mesh: LineMesh, hc: bool) -> void:
	for patch: Rect2 in text_patches(hc):
		mesh.shape(rounded_points(patch, PATCH_PX), UiStyle.color(&"board.bg"))


## The box of an Observer's number in the cell's own coordinates; no area in
## any other cell.
func number_rect() -> Rect2:
	var out: Rect2 = Rect2()
	var extent: float = minf(size.x, size.y)
	if kind != GameTypes.CellKind.COLLECTOR or wireframe or extent <= 0.0:
		return out
	var layout: Dictionary = _collector_layout(extent)
	for line: Dictionary in layout[&"lines"] as Array[Dictionary]:
		var box: Rect2 = _glyph_box(ThemePalette.font(), line[&"text"] as String, layout[&"count_size"] as int, size * 0.5 + (line[&"at"] as Vector2))
		out = out.merge(box) if out.has_area() else box
	return out


## An Observer's outline in the cell's own coordinates, for the light round it
## (GameBoard OBSERVER TAP): {rect, radius (its corners)}. Its ring on a cell
## under ObserverRing.ROOMY_EXTENT px, whose outermost line it is; the glass
## square on a larger one, whose rings are inside it.
func outline_box() -> Dictionary:
	var extent: float = minf(size.x, size.y)
	var ring: Dictionary = ObserverRing.shape(extent, ThemePalette.high_contrast())
	if ring[&"roomy"] as bool:
		return {&"rect": glass_rect(size), &"radius": extent * GLASS_RADIUS}
	var half: float = ring[&"half"]
	return {&"rect": Rect2(size * 0.5 - Vector2(half, half), Vector2(half, half) * 2.0), &"radius": ring[&"corner"]}


## Whether Observers that ask for `needs` need their tags drawn: only where
## two of them ask for the same number. Pure.
static func names_needed(needs: Array[int]) -> bool:
	for i: int in needs.size():
		if needs.find(needs[i], i + 1) >= 0:
			return true
	return false


func _draws_tag() -> bool:
	return show_index and draw_index


## The box of the "O2" this Observer draws, in the cell's own coordinates; no
## area where it draws none and in any other cell.
func tag_rect() -> Rect2:
	var extent: float = minf(size.x, size.y)
	if kind != GameTypes.CellKind.COLLECTOR or not _draws_tag() or wireframe or extent <= 0.0:
		return Rect2()
	var tag: Dictionary = _observer_tag(extent, ObserverRing.shape(extent, ThemePalette.high_contrast()))
	if not (tag[&"tag_shown"] as bool):
		return Rect2()
	return _glyph_box(ThemePalette.font(), index_tag(), tag[&"tag_size"] as int, size * 0.5 + (tag[&"tag_at"] as Vector2))


## The glyph box (GLYPH_HALF_EM) of `text` at `px`, centred on `at`.
static func _glyph_box(face: Font, text: String, px: int, at: Vector2) -> Rect2:
	var half: Vector2 = _glyph_size(face, text, px) * 0.5
	return Rect2(at - half, half * 2.0)


## What the cell does, for its accessibility_description (spec 14.1): what its
## name (describe_kind()) leaves out, for it is heard after that. A Barrier
## stops particles, an Emitter lets them pass, an Observer says what is left to
## deliver. "" for an empty cell (the board writes the placement instructions
## there). Every cell that is not empty also says that no operator can be
## placed on it.
func describe_role() -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return I18n.t("A %s: a particle that runs into it is lost. No piece can be placed here.") % Names.BARRIER
		GameTypes.CellKind.SOURCE:
			return I18n.t("Particles pass over it. No piece can be placed here.")
		GameTypes.CellKind.COLLECTOR:
			var sentences: PackedStringArray = PackedStringArray()
			if need <= 0:
				sentences.append(I18n.t("Nothing required: %d delivered.") % delivered)
			elif GameTypes.zone_state(delivered, need) == GameTypes.ZONE_OVER:
				# Too many: told calmly, never as done or as a fault.
				sentences.append(over_text(delivered, need) + ".")
			elif GameTypes.zone_state(delivered, need) == GameTypes.ZONE_EXACT:
				sentences.append(I18n.t("Done: %d of %d delivered.") % [delivered, need])
			else:
				sentences.append(I18n.t("Needs %d in total: %d delivered, %d to go.") % [need, delivered, maxi(0, need - delivered)])
			if _waiting_marks > 0:
				sentences.append(waited_text(collector_index, _waiting_marks, need))
			if not _accepts_any():
				sentences.append(I18n.t("A particle of another type is lost here."))
			sentences.append(I18n.t("No piece can be placed here."))
			return " ".join(sentences)
	return ""


## The neutral waiting sentence of Observer `index` (0-based) with `marks`
## waiting marks and `p_need` (spec 15.29): "O2 has waited 2 waves; it now
## asks for 6." The HUD row says the same. Pure.
static func waited_text(index: int, marks: int, p_need: int) -> String:
	return I18n.tn("%s has waited %d wave; it now asks for %d.", "%s has waited %d waves; it now asks for %d.", marks) % [
		Names.observer_tag(index), marks, p_need]


## "Amplitude", "Amplitude and Frequency", "Amplitude, Frequency and
## Resonance" or "any type".
func accepts_text() -> String:
	if _accepts_any():
		return I18n.t("any type")
	var names: PackedStringArray = PackedStringArray()
	for type: int in collector_accepts:
		names.append(GameTypes.particle_type_name(type))
	return I18n.join_list(names)


## True when the collector takes every particle type.
func _accepts_any() -> bool:
	return collector_accepts.is_empty() or collector_accepts.size() >= GameTypes.PARTICLE_TYPE_COUNT


func _process(delta: float) -> void:
	var seconds: float = maxf(delta, 0.0)
	var ease_step: float = seconds / UiStyle.LIGHT_EASE_MIN
	var reduced: bool = ThemePalette.reduced_motion()
	var settled: bool = true
	for side: int in _refused.keys():
		var edge: RefusedEdge = _refused[side]
		var was: float = edge.level()
		edge.step(seconds, reduced)
		if edge.level() != was:
			_refused_node.queue_redraw()
		if edge.level() > 0.0:
			settled = false
		elif seconds > 0.0:
			_refused.erase(side)
	if kind == GameTypes.CellKind.COLLECTOR:
		var target: float = StageLight.observer_fill(delivered, need)
		var before: float = _observer_light
		_observer_light = target if reduced else move_toward(_observer_light, target, ease_step)
		var glow_target: float = _glow_goal()
		var glow_before: float = _glow_level
		_glow_level = glow_target if reduced else move_toward(_glow_level, glow_target, ease_step)
		if before != _observer_light or glow_before != _glow_level:
			queue_redraw()
		settled = settled and _observer_light == target and _glow_level == glow_target
		# The ghost, the spill, the green ring and the triangle.
		var lights_before: Vector4 = Vector4(_ghost_level, _ghost_fill, _spill_level, _spill_share)
		var held_before: Vector2 = Vector2(_ready_level, _done_level)
		if _step_forecast(seconds):
			settled = false
		if lights_before != Vector4(_ghost_level, _ghost_fill, _spill_level, _spill_share) or held_before != Vector2(_ready_level, _done_level):
			queue_redraw()
	elif kind == GameTypes.CellKind.SOURCE:
		# The breath runs only while it shows; the orb itself stands still.
		settled = false
		if glow_shown():
			_breath_time = fmod(_breath_time + seconds, StageLight.BREATH_PERIOD)
	_update_glow()
	if settled and seconds > 0.0:
		set_process(false)


## Adds the Glow child and, after it, the Content child (draw order: the
## cell's glass, then the halo, then the content). Once per cell.
func _ensure_glow() -> void:
	if _glow != null:
		return
	_glow = CellGlow.new()
	_glow.name = "Glow"
	_glow.material = LightTextures.additive_material()
	_glow.visible = false
	add_child(_glow)
	_content = CellContent.new()
	_content.name = "Content"
	add_child(_content)
	# The content is part of the cell's picture: it redraws with the cell.
	draw.connect(_content.queue_redraw)
	_keep_refused_last()


## Draws the Emitter's or Observer's content onto `canvas` (the Content
## child); nothing in wireframe, which the cell draws itself.
func _draw_content(canvas: CanvasItem) -> void:
	var extent: float = minf(size.x, size.y)
	if wireframe or extent < 4.0:
		return
	var center: Vector2 = size * 0.5
	match kind:
		GameTypes.CellKind.SOURCE:
			_draw_source(canvas, center, extent)
		GameTypes.CellKind.COLLECTOR:
			_draw_collector(canvas, center, extent)


## Shows, tints and fades the halo child (see LIGHT in the header).
func _update_glow() -> void:
	if _glow == null:
		return
	var shown: bool = glow_shown()
	if _glow.visible != shown:
		_glow.visible = shown
	if not shown:
		return
	var tint: Color = ThemePalette.solus()
	# A full Observer's halo, or the ready breath, whichever is brighter.
	var alpha: float = maxf(OBSERVER_GLOW_ALPHA * _glow_level, ready_breath_alpha())
	if kind == GameTypes.CellKind.SOURCE:
		tint = ThemePalette.particle_color(source_type)
		alpha = emitter_glow_alpha(_breath_time)
	var wanted: Color = Color(tint.r, tint.g, tint.b, alpha)
	if not _glow.modulate.is_equal_approx(wanted):
		_glow.modulate = wanted


func _on_resized() -> void:
	if _glow != null:
		_glow.queue_redraw()
	if _refused_node != null:
		_refused_node.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_accept"):
		accept_event()
		activated.emit(grid_pos)


func _draw() -> void:
	var extent: float = minf(size.x, size.y)
	if extent < 4.0:
		return
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	var center: Vector2 = size * 0.5
	# A setting may have flipped since the last frame (the board redraws
	# every cell then): the halo follows at once.
	_update_glow()
	if wireframe:
		var line_width: float = ThemePalette.grid_line_width()
		draw_rect(rect, ThemePalette.cell_fill(), true)
		draw_rect(rect.grow(-line_width * 0.5), ThemePalette.grid_line(), false, line_width)
		_draw_wireframe(center, extent)
		return

	if glass_by_grid:
		return
	draw_rect(rect, ThemePalette.board_background(), true)
	if kind == GameTypes.CellKind.WALL:
		_draw_wall(extent)
		return
	_draw_glass(extent)
	# An Emitter's or Observer's content is drawn by the Content child, over
	# the Glow child (see _draw_content()).


## The glass square (see LOOK in the header).
func _draw_glass(extent: float) -> void:
	var glass: Rect2 = glass_rect(size)
	var points: PackedVector2Array = rounded_points(glass, extent * GLASS_RADIUS)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_colored_polygon(points, UiStyle.color(&"cell.glass"))
	if ThemePalette.high_contrast():
		draw_polyline(outline, UiStyle.color(&"cell.edge"), 2.0, true)
		return
	draw_polyline(outline, UiStyle.color(&"cell.edge"), 1.0, true)
	# The top light: the two top corners and the edge between them.
	var top: Color = UiStyle.color(&"cell.top")
	if top.a > 0.0:
		draw_polyline(points.slice(0, (CORNER_SEGMENTS + 1) * 2), top, 1.0, true)


## The tag of an Emitter ("E1") or Observer ("O2") cell, from Names; "" for
## any other cell. Used only when the level has several: an Observer's is
## drawn, an Emitter's is in its spoken name alone (SMALL CELLS).
func index_tag() -> String:
	match kind:
		GameTypes.CellKind.SOURCE:
			return Names.emitter_tag(source_index)
		GameTypes.CellKind.COLLECTOR:
			return Names.observer_tag(collector_index)
	return ""


## The debug wireframe's label: "#" for a Barrier, "ER>" for an Emitter of
## Resonance facing right (E, the particle letter, the arrow), "O 1/4" for an
## Observer with 1 of 4 delivered (of its need), "" for an empty cell. The initials come
## from Names, like the index tags.
func wireframe_text() -> String:
	match kind:
		GameTypes.CellKind.WALL:
			return "#"
		GameTypes.CellKind.SOURCE:
			return "%s%s%s" % [Names.emitter_initial(), GameTypes.particle_type_letter(source_type), GameTypes.dir_arrow(source_dir)]
		GameTypes.CellKind.COLLECTOR:
			return "%s %d/%d" % [Names.observer_initial(), delivered, need]
	return ""


func _draw_wireframe(center: Vector2, extent: float) -> void:
	var text: String = wireframe_text()
	if not text.is_empty():
		ThemePalette.draw_text_centered(self, center, text, maxi(8, roundi(extent * 0.24)), ThemePalette.text())


## A Barrier: the glass square's shape in wall.fill, a brick hatch in
## wall.hatch (so it does not rely on colour alone) and a wall.edge.
func _draw_wall(extent: float) -> void:
	var inner: Rect2 = glass_rect(size)
	var points: PackedVector2Array = rounded_points(inner, extent * GLASS_RADIUS)
	draw_colored_polygon(points, UiStyle.color(&"wall.fill"))
	var hatch: Color = UiStyle.color(&"wall.hatch")
	var step: float = inner.size.y / 3.0
	for row: int in range(1, 3):
		var y: float = inner.position.y + step * float(row)
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), hatch, 2.0)
	for row: int in 3:
		var shift: float = 0.33 if row % 2 == 0 else 0.66
		var x: float = inner.position.x + inner.size.x * shift
		var top: float = inner.position.y + step * float(row)
		draw_line(Vector2(x, top), Vector2(x, top + step), hatch, 2.0)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, UiStyle.color(&"wall.edge"), 2.0, true)


func _draw_source(canvas: CanvasItem, center: Vector2, extent: float) -> void:
	var facing: Vector2 = Vector2(source_dir)
	var labels: Dictionary = _emitter_layout(extent)
	var origin: Vector2 = center - Vector2(extent, extent) * 0.5
	var picture: float = labels[&"picture"] as float
	var orb_at: Vector2 = origin + (labels[&"orb_at"] as Vector2)
	var hc: bool = ThemePalette.high_contrast()
	var color: Color = ThemePalette.particle_color(source_type)
	# The halo (the Glow child) breathes round the orb, wherever it stands.
	if _glow != null:
		var share: float = picture / extent
		_glow.scale = Vector2(share, share)
		_glow.position = orb_at - center * share
	# The orb stands still; only its halo breathes. An arrow on its rim
	# points where the particles go, on a dark head a little larger, so it
	# reads on the orb's colour. All of it is one list (LineMesh).
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	_add_patches(mesh, hc)
	var orb: PackedVector2Array = circle_points(orb_at, labels[&"orb_radius"] as float)
	mesh.shape(orb, Color(color, 0.3 if hc else 0.22))
	orb.append(orb[0])
	mesh.line(orb, Color(color, 1.0 if hc else 0.7), labels[&"orb_line"] as float)
	var head: Dictionary = labels[&"arrow"] as Dictionary
	var tip: Vector2 = origin + (head[&"tip"] as Vector2)
	var rim: float = head[&"rim"] as float
	var length: float = head[&"length"] as float
	var width: float = head[&"width"] as float
	mesh.arrow(tip + facing * rim, facing, length + rim * 2.5, width + rim * 3.0, Color(0.0, 0.0, 0.0, 0.8))
	mesh.arrow(tip, facing, length, width, Color.WHITE)
	mesh.draw(canvas)
	# The particle it emits, with its number.
	Particle.draw_icon(
		canvas, origin + (labels[&"icon_at"] as Vector2), labels[&"icon_radius"] as float, source_type,
		GameTypes.ParticleState.DRIFTING, icon_label(labels, source_density))
	# How many particles the upcoming turn emits, behind the arrow and off
	# the orb; "x0" (dim) when it is silent this wave, so a waiting Emitter
	# is told apart from a firing one.
	var corner_size: int = labels[&"size"] as int
	var count_rect: Rect2 = labels[&"count_rect"] as Rect2
	if count_rect.has_area():
		var count_color: Color = ThemePalette.text() if source_next_count > 0 else ThemePalette.text_dim()
		ThemePalette.draw_text_centered(canvas, origin + count_rect.get_center(), _emitter_count(extent), corner_size, count_color, text_rim())


## The number an Emitter's particle writes ("" for none), from its
## emitter_labels(). The icon writes it itself at every size (never under the
## text floor, BeadNumbers.text_px()), so that the high contrast drawing
## leaves out its core and its pattern under it. Pure.
static func icon_label(labels: Dictionary, density: int) -> String:
	return str(density) if (labels[&"digit_shown"] as bool) else ""


## The dark rim of a count or a tag in a cell's corner (px): in high contrast
## the cell's white outline runs right behind it. 0: none.
static func text_rim() -> int:
	return 5 if ThemePalette.high_contrast() else 0


## The count this Emitter draws in a cell of `extent` px: "x3", or "" with
## nothing to say (the level is over) and on a cell under SMALL_UNDER px
## whose stream already carries it (`stream_plate`).
func _emitter_count(extent: float) -> String:
	if source_next_count < 0 or (stream_plate and source_next_count > 0 and extent < SMALL_UNDER):
		return ""
	return "x%d" % source_next_count


## This Emitter's emitter_labels() at `extent` px (read it only), worked out
## once for what it shows: the board asks for it about a hundred times in a row
## while it looks for the place of a lost cross beside it.
func _emitter_layout(extent: float) -> Dictionary:
	var asked: Array = [extent, source_dir, _emitter_count(extent), source_density, ThemePalette.font_scale(), ThemePalette.high_contrast()]
	if _layout_asked != asked:
		_layout_asked = asked
		_layout_kept = emitter_labels(extent, Vector2(source_dir), _emitter_count(extent), source_density)
	return _layout_kept


## Where an Emitter's parts go in a cell of `extent` px (SMALL CELLS in the
## header), relative to the cell's top left corner. No two of them overlap,
## at any size: the orb with its bead, the density digit on the bead, the
## arrow on the orb's rim and the count. Static; it reads only the font and
## the font scale. `facing`: the Emitter's direction; `count_text`: "x3" (""
## draws none); `density`: the emitted particle's density. Keys:
##   size         the count's size, never under UiStyle.MIN_TEXT_PX
##   picture      the size the orb, the bead and the arrow are drawn at: the
##                cell's own, or as much of it as the count leaves (px)
##   orb_at, orb_radius, orb_line
##                the orb: ORB_RADIUS of the picture and its rim's width
##   icon_at, icon_radius
##                the bead, behind the arrow. On a small picture it grows
##                towards the orb's size, so its shape still shows round the
##                digit
##   arrow        {tip, length, width, rim}: the arrow head and how far its
##                dark head reaches past it
##   count_rect   the count's glyph box (empty with no count): in the corner
##                behind the arrow, off the orb; on a cell under
##                SMALL_UNDER px in a row of its own behind it (facing up or
##                down) or under it
##   digit_size, digit_rect, digit_shown
##                the density digit's size at the floor and its glyph box on
##                the bead; the size is 0 where the digit follows the bead's
##                size (a roomy cell). The icon writes it (icon_label()). Not shown for density 1, nor where it would
##                lie on the count (a cell under 20 px, a small phone held
##                sideways): the count is the one a player plans with
static func emitter_labels(extent: float, facing: Vector2, count_text: String, density: int = 1) -> Dictionary:
	var floor_px: int = UiStyle.MIN_TEXT_PX
	var face: Font = ThemePalette.font()
	var size: int = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.2, 0.26))
	var count_box: Vector2 = _glyph_size(face, count_text, size) if not count_text.is_empty() else Vector2.ZERO
	var side: Vector2 = Vector2(absf(facing.y), absf(facing.x))
	var picture: float = extent
	var orb_at: Vector2 = Vector2.ZERO
	var count_at: Vector2 = Vector2.ZERO
	var in_corner: bool = count_text.is_empty() or extent >= SMALL_UNDER
	# The orb gives way to the count behind its arrow.
	if in_corner and count_box.x > 0.0:
		var fit: Vector2 = _corner_picture(extent, facing, count_box)
		in_corner = fit.x >= PICTURE_LEAST * extent
		if in_corner:
			picture = fit.x
			orb_at = facing * fit.y
	if in_corner:
		count_at = _corner_place(extent, -facing + side, count_box, orb_at, _orb_reach(picture) + ORB_CLEAR_PX)
	else:
		# A row of its own for the count: under the orb, or, facing up or
		# down, behind it.
		var edge: float = extent * 0.5 - ROW_EDGE_PX
		var room: float = edge * 2.0 - count_box.y - ROW_CLEAR_PX
		var back: Vector2 = -facing if facing.y != 0.0 else Vector2.DOWN
		if facing.y != 0.0:
			# The arrow's tip, the orb and the count share the height. Where
			# that leaves the density digit a little short of room, the arrow
			# reaches over the cell's edge.
			var front: float = edge
			if density > 1:
				var short: float = ARROW_LENGTH_LEAST + DIGIT_CLEAR_PX + _glyph_size(face, str(density), floor_px).y + DIGIT_CLEAR_PX - (edge * 2.0 - count_box.y)
				if short > 0.0 and short <= ARROW_OVER_PX + ROW_EDGE_PX:
					front += short
			picture = minf(extent, _picture_for(room + front - edge, true))
			orb_at = facing * (front - _arrow_tip(picture))
		else:
			picture = minf(extent, _picture_for(room, false))
			orb_at = Vector2(0.0, minf(0.0, edge - count_box.y - ROW_CLEAR_PX - _orb_reach(picture)))
		count_at = back * (edge - count_box.y * 0.5)
	var middle: Vector2 = Vector2(extent, extent) * 0.5
	var out: Dictionary = {&"size": size, &"picture": picture}
	out[&"orb_at"] = middle + orb_at
	out[&"orb_radius"] = picture * ORB_RADIUS
	out[&"orb_line"] = _orb_line(picture)
	var tip: float = _arrow_tip(picture)
	var length: float = maxf(picture * ARROW_LENGTH, ARROW_LENGTH_LEAST)
	out[&"arrow"] = {
		&"tip": middle + orb_at + facing * tip, &"length": length,
		&"width": maxf(picture * ARROW_WIDTH, clampf(extent * ARROW_WIDTH_SMALL, ARROW_WIDTH_SMALLEST, ARROW_WIDTH_LEAST)), &"rim": clampf(picture * 0.03, 0.75, 2.0),
	}
	out[&"count_rect"] = Rect2(middle + count_at - count_box * 0.5, count_box)
	# The bead sits behind the arrow. With a digit at the floor it is as
	# large as the digit needs, and stays between the orb's back and the
	# arrow's base.
	var icon_radius: float = picture * BEAD_RADIUS
	var own_px: int = maxi(8, roundi(icon_radius * 1.15))
	var digit_size: int = floor_px if density > 1 and own_px < floor_px else 0
	var digit_box: Vector2 = _glyph_size(face, str(density), maxi(own_px, floor_px))
	var behind: float = picture * 0.14
	if digit_size > 0:
		icon_radius = maxf(icon_radius, minf(BEAD_DIGIT_PX, picture * BEAD_MOST))
		var half: float = (digit_box * facing.abs()).length() * 0.5
		behind = clampf(behind, half - (tip - length) + DIGIT_CLEAR_PX, maxf(picture * ORB_RADIUS - half, half - (tip - length) + DIGIT_CLEAR_PX))
	else:
		icon_radius = maxf(icon_radius, minf(BEAD_PLAIN_PX, picture * BEAD_MOST))
	out[&"icon_at"] = middle + orb_at - facing * behind
	out[&"icon_radius"] = icon_radius
	var digit_rect: Rect2 = Rect2((out[&"icon_at"] as Vector2) - digit_box * 0.5, digit_box) if density > 1 else Rect2()
	var digit_shown: bool = density > 1
	if digit_shown and count_box.x > 0.0 and digit_rect.intersects(out[&"count_rect"] as Rect2):
		digit_shown = false
		digit_rect = Rect2()
		digit_size = 0
	out[&"digit_size"] = digit_size
	out[&"digit_shown"] = digit_shown
	out[&"digit_rect"] = digit_rect
	return out


## The largest picture (x, px) at which an Emitter's orb clears a text of
## `box` px in the corner behind its arrow, and how far (y, px) the picture
## moves forward along its own lane for that; the arrow's tip stays on the
## cell. Pure.
static func _corner_picture(extent: float, facing: Vector2, box: Vector2) -> Vector2:
	var edge: float = extent * 0.5 - EDGE_PX
	var along: Vector2 = facing.abs()
	# The box's near sides, back along the lane and across it.
	var back: float = edge - box.dot(along)
	var across: float = maxf(edge - box.dot(Vector2(along.y, along.x)), 0.0)
	var share: float = 1.0
	while share > 0.3:
		var picture: float = extent * share
		var reach: float = _orb_reach(picture) + ORB_CLEAR_PX
		var needs: float = 0.0
		if across < reach:
			needs = maxf(sqrt(reach * reach - across * across) - back, 0.0)
		if needs <= maxf(edge - _arrow_tip(picture), 0.0) + 0.001:
			return Vector2(picture, needs)
		share -= 0.01
	return Vector2(extent * 0.3, 0.0)


## The largest picture (px) that fits `room` px: the orb alone, or, with
## `arrow`, the orb and the arrow in front of it. Pure.
static func _picture_for(room: float, arrow: bool) -> float:
	var picture: float = room / (ORB_RADIUS * 2.0)
	while picture > 4.0:
		if _orb_reach(picture) + (_arrow_tip(picture) if arrow else _orb_reach(picture)) <= room + 0.001:
			return picture
		picture -= 0.1
	return picture


## The orb's rim width, its outer edge from its centre, and the arrow tip's
## distance from that centre, for a picture of `picture` px. Pure.
static func _orb_line(picture: float) -> float:
	return maxf(2.0 if ThemePalette.high_contrast() else minf(1.5, picture * 0.05), picture * 0.03)


static func _orb_reach(picture: float) -> float:
	return picture * ORB_RADIUS + _orb_line(picture) * 0.5


static func _arrow_tip(picture: float) -> float:
	return maxf(picture * ARROW_TIP, picture * ORB_RADIUS + ARROW_OUT_LEAST)


## The centre of a text of `box` px in the cell's corner towards `corner`
## (its signs): from its old place (0.27 of the cell out) moved towards the
## corner by the least of CORNER_STEPS steps that keeps it `keep_off` px from
## the orb's centre `orb_at`; the corner itself (EDGE_PX inside the cell)
## where none does. Relative to the cell's centre. Pure.
static func _corner_place(extent: float, corner: Vector2, box: Vector2, orb_at: Vector2, keep_off: float) -> Vector2:
	var way: Vector2 = corner.sign()
	var last: Vector2 = way * (Vector2(extent, extent) * 0.5 - Vector2(EDGE_PX, EDGE_PX) - box * 0.5)
	var first: Vector2 = way * extent * 0.27
	first = Vector2(minf(absf(first.x), absf(last.x)), minf(absf(first.y), absf(last.y))) * way
	for step: int in CORNER_STEPS:
		var at: Vector2 = first.lerp(last, float(step) / float(CORNER_STEPS))
		if not _box_touches_disc(Rect2(at - box * 0.5, box), orb_at, keep_off):
			return at
	return last


## The glyph box of `text` at `px` (GLYPH_HALF_EM). Pure.
static func _glyph_size(face: Font, text: String, px: int) -> Vector2:
	return Vector2(face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x, float(px) * GLYPH_HALF_EM * 2.0)


## Whether the box `box` reaches into the disc of `radius` round `at`. Pure.
static func _box_touches_disc(box: Rect2, at: Vector2, radius: float) -> bool:
	var nearest: Vector2 = Vector2(clampf(at.x, box.position.x, box.end.x), clampf(at.y, box.position.y, box.end.y))
	return nearest.distance_to(at) < radius


## The points of a circle (LineMesh closes it).
static func circle_points(at: Vector2, radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	var count: int = clampi(int(radius * 2.5), 16, 48)
	for i: int in count:
		var angle: float = TAU * float(i) / float(count)
		points.append(at + Vector2(cos(angle), sin(angle)) * radius)
	return points


## Whether `box` (in the cell's own coordinates) lies off everything this
## cell draws, with `gap` px between (LOST MARKS in the board's header): an
## Emitter's orb, arrow, count and tag, an Observer's ring (its number is
## inside), its spill and tag, a Barrier's glass.
func clear_of(box: Rect2, gap: float = 1.0) -> bool:
	var extent: float = minf(size.x, size.y)
	if extent < 4.0 or kind == GameTypes.CellKind.EMPTY:
		return true
	if kind == GameTypes.CellKind.WALL or wireframe:
		return not glass_rect(size).intersects(box)
	var origin: Vector2 = (size - Vector2(extent, extent)) * 0.5
	var local: Rect2 = Rect2(box.position - origin, box.size)
	for label: Dictionary in drawn_labels():
		if (label[&"rect"] as Rect2).grow(gap).intersects(box):
			return false
	if kind == GameTypes.CellKind.COLLECTOR:
		var round_middle: Rect2 = Rect2(local.position - Vector2(extent, extent) * 0.5, local.size)
		var ring: Dictionary = ObserverRing.shape(extent, ThemePalette.high_contrast())
		return ObserverRing.outside(ring, round_middle, gap) and not _spill_meets(extent, ring, round_middle.grow(gap))
	var labels: Dictionary = _emitter_layout(extent)
	if _box_touches_disc(local, labels[&"orb_at"] as Vector2, _orb_reach(labels[&"picture"] as float) + gap):
		return false
	# The arrow head as it is drawn, on its dark one.
	var head: Dictionary = labels[&"arrow"] as Dictionary
	var facing: Vector2 = Vector2(source_dir)
	var rim: float = head[&"rim"] as float
	return not LineMesh.arrow_meets((head[&"tip"] as Vector2) + facing * rim, facing, (head[&"length"] as float) + rim * 2.5, (head[&"width"] as float) + rim * 3.0, local.grow(gap))


## Whether this is an Emitter whose arrow points in between two arms of a
## lost cross that fills `box`, in the cell's own coordinates: on the smallest
## cells it may stand over the arrow's tip then (LOST MARKS in the board's
## header).
func arrow_between(box: Rect2) -> bool:
	var extent: float = minf(size.x, size.y)
	if kind != GameTypes.CellKind.SOURCE or wireframe or extent < 4.0:
		return false
	var origin: Vector2 = (size - Vector2(extent, extent)) * 0.5
	var head: Dictionary = _emitter_layout(extent)[&"arrow"] as Dictionary
	return LineMesh.arrow_between(origin + (head[&"tip"] as Vector2), Vector2(source_dir), box)


## Everything this Observer says inside and beside its ring, as boxes in the
## cell's own coordinates: what a lost cross that stands ON the ring keeps
## off (LOST MARKS in the board's header). Its number (`widest`: as wide as
## the cell keeps room for, for a pulse that changes it), its word or type
## icons (less ICON_RIM_PX of their rim), the triangle or the exclamation
## mark while it stands in their place, its tag and its waiting marks. []
## for any other cell.
func ring_says(widest: bool = false) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var extent: float = minf(size.x, size.y)
	if kind != GameTypes.CellKind.COLLECTOR or wireframe or extent < 4.0:
		return out
	var center: Vector2 = size * 0.5
	var layout: Dictionary = _collector_layout(extent)
	for label: Dictionary in drawn_labels():
		out.append(label[&"rect"] as Rect2)
	var reserve: String = _reserve_text() if widest else ""
	var rows: PackedStringArray = PackedStringArray([reserve]) if layout[&"form"] == FORM_RING else reserve.split("/")
	var lines: Array[Dictionary] = layout[&"lines"] as Array[Dictionary]
	for i: int in mini(rows.size(), lines.size()):
		if not rows[i].is_empty():
			out.append(_glyph_box(ThemePalette.font(), rows[i], layout[&"count_size"] as int, center + (lines[i][&"at"] as Vector2)))
	var play: Rect2 = layout[&"play_ink"] as Rect2
	if play.has_area() and forecast_shown and (_ready or _ready_level > 0.0):
		out.append(Rect2(play.position + center, play.size))
	var over: Rect2 = layout[&"over"] as Rect2
	if over.has_area() and (_shows(GameTypes.ZONE_OVER) or _spill_level > 0.0):
		out.append(Rect2(over.position + center, over.size))
	var icon_half: float = (layout[&"icon_radius"] as float) - ICON_RIM_PX
	for icon: Vector2 in layout[&"icons"] as Array[Vector2]:
		out.append(Rect2(center + icon - Vector2(icon_half, icon_half), Vector2(icon_half, icon_half) * 2.0))
	var mark_half: float = (layout[&"mark_radius"] as float) + MARK_RIM_PX
	for mark: Vector2 in layout[&"marks"] as Array[Vector2]:
		out.append(Rect2(center + mark - Vector2(mark_half, mark_half), Vector2(mark_half, mark_half) * 2.0))
	return out


## How far a path through this cell must stay away from its centre on the
## side `way` (THE STREAM in the board's header; phone audit F8): past an
## Emitter's orb, arrow and count, or an Observer's ring and the spill where
## that crosses the lane, with LANE_CLEAR_PX between. 0 for any other cell.
## `shift`: how far the path's lane lies off the middle of the cell (LANES in
## stream_paths.gd).
func lane_reach(way: Vector2, shift: Vector2 = Vector2.ZERO) -> float:
	var extent: float = minf(size.x, size.y)
	if wireframe or extent < 4.0:
		return 0.0
	var middle: Vector2 = Vector2(extent, extent) * 0.5 + shift
	var across: Vector2 = Vector2(way.y, way.x).abs()
	if kind == GameTypes.CellKind.COLLECTOR:
		# The number is inside the ring, but on the smallest cells (15 px,
		# the late boards on a small phone held sideways).
		var ring: Dictionary = ObserverRing.shape(extent, ThemePalette.high_contrast())
		var edge: float = ring[&"half"] as float
		if _spill_meets(extent, ring, Rect2(shift - across * LANE_HALF_PX, Vector2.ZERO).expand(shift + across * LANE_HALF_PX + way * extent)):
			edge = maxf(edge, edge - spill_band(extent, ring).x)
		for label: Dictionary in drawn_labels():
			edge = maxf(edge, _reach_across((label[&"rect"] as Rect2), size * 0.5 + shift, way, across))
		return edge + LANE_CLEAR_PX
	if kind != GameTypes.CellKind.SOURCE:
		return 0.0
	var labels: Dictionary = _emitter_layout(extent)
	var orb: Vector2 = (labels[&"orb_at"] as Vector2) - middle
	# The near side of the line, not its middle, for an orb beside it.
	var off: float = maxf(absf(orb.dot(across)) - LANE_HALF_PX, 0.0)
	var radius: float = _orb_reach(labels[&"picture"] as float)
	var reach: float = 0.0
	if off < radius:
		reach = orb.dot(way) + sqrt(radius * radius - off * off)
	var head: Dictionary = labels[&"arrow"] as Dictionary
	if way.is_equal_approx(Vector2(source_dir)):
		reach = maxf(reach, ((head[&"tip"] as Vector2) - middle).dot(way) + (head[&"rim"] as float))
	reach = maxf(reach, _reach_across(labels[&"count_rect"] as Rect2, middle, way, across))
	return maxf(reach, 0.0) + LANE_CLEAR_PX


## How far `box` reaches from `middle` on the side `way` where it lies across
## a lane through it (`across`: the axis square to it); 0 where it does not.
## Pure.
static func _reach_across(box: Rect2, middle: Vector2, way: Vector2, across: Vector2) -> float:
	if not box.has_area():
		return 0.0
	var from: Vector2 = box.position - middle
	var to: Vector2 = box.end - middle
	if from.dot(across) >= LANE_HALF_PX or to.dot(across) <= -LANE_HALF_PX:
		return 0.0
	return maxf(maxf(from.dot(way), to.dot(way)), 0.0)


func _draw_collector(canvas: CanvasItem, center: Vector2, extent: float) -> void:
	var any_type: bool = _accepts_any()
	var layout: Dictionary = _collector_layout(extent)
	# The rings, the arcs, the ready triangle and the fraction's line: one
	# list (WHAT AN OBSERVER SAYS in the header).
	var mesh: LineMesh = LineMesh.new(LineMesh.feather_for(canvas))
	_add_patches(mesh, ThemePalette.high_contrast())
	var ring: Dictionary = layout[&"ring"] as Dictionary
	if (ring[&"half"] as float) > extent * 0.5:
		# A ring that stands over its cell's edge (the smallest cells): a dark
		# ground keeps the glass lines round it out of the number.
		mesh.shape(_moved(ObserverRing.path(ring, 0.0, -PI * 0.5, PI * 1.5), center), Color(UiStyle.color(&"board.bg"), 1.0 if ThemePalette.high_contrast() else 0.85))
	_add_wash(mesh, ring, center)
	add_ops(mesh, ring, center, _observer_ops(extent, layout))
	var fraction: float = layout[&"fraction"] as float
	if fraction > 0.0:
		# Delivered over need: the fraction's line.
		LineMesh.add_segment(mesh.points, mesh.colors, center - Vector2(fraction, 0.0), center + Vector2(fraction, 0.0), ThemePalette.text_dim(), 1.0)
	mesh.draw(canvas)
	# Accepted types as small shapes ("ANY" = any type; where the word has no
	# room all four shapes), then delivered / need. While ready, the triangle
	# takes the types' place: they fade out as it comes in.
	var types_alpha: float = _types_alpha(layout)
	if (layout[&"any_word"] as bool) and types_alpha > 0.0:
		ThemePalette.draw_text_centered(canvas, center + Vector2(0.0, layout[&"any_y"] as float), I18n.t("any").to_upper(), layout[&"any_size"] as int,
			Color(ThemePalette.text(), ThemePalette.text().a * types_alpha))
	var icon_radius: float = layout[&"icon_radius"] as float
	var icons: Array[Vector2] = layout[&"icons"] as Array[Vector2]
	if types_alpha > 0.0:
		for i: int in icons.size():
			var icon_type: int = i if any_type else collector_accepts[i]
			Particle.draw_icon(canvas, center + icons[i], icon_radius, icon_type, GameTypes.ParticleState.DRIFTING, "", types_alpha)
	var plate: Rect2 = layout[&"plate"] as Rect2
	if plate.has_area():
		plate.position += center
		canvas.draw_colored_polygon(rounded_points(plate, minf(plate.size.x, plate.size.y) * 0.2), Color(0.0, 0.0, 0.0, 1.0 if ThemePalette.high_contrast() else 0.85))
	var ink: Color = UiStyle.color(count_token())
	for line: Dictionary in layout[&"lines"] as Array[Dictionary]:
		ThemePalette.draw_text_centered(canvas, center + (line[&"at"] as Vector2), line[&"text"] as String, layout[&"count_size"] as int, ink)
	var mark_radius: float = layout[&"mark_radius"] as float
	var bezel: Color = UiStyle.color(&"cell.edge")
	for at: Vector2 in layout[&"marks"] as Array[Vector2]:
		draw_waiting_mark(canvas, center + at, mark_radius, 1.0, MARK_RIM_PX)
		# The bead's bezel: the glass outline loops round its disc.
		canvas.draw_arc(center + at, mark_radius + MARK_RIM_PX, 0.0, TAU, 24, bezel, layout[&"bezel_width"] as float, true)
	if _draws_tag() and layout[&"tag_shown"] as bool:
		ThemePalette.draw_text_centered(canvas, center + (layout[&"tag_at"] as Vector2), index_tag(), layout[&"tag_size"] as int, ThemePalette.text_dim(), text_rim())


## This Observer's observer_layout() at `extent` px, with the count it
## shows now and, on the board, the count it reserves room for.
func _collector_layout(extent: float) -> Dictionary:
	var any_type: bool = _accepts_any()
	var marks: int = _waiting_marks if marks_shown() else 0
	return observer_layout(
		extent, 0 if any_type else collector_accepts.size(), marks, shown_count_text(),
		I18n.t("any").to_upper() if any_type else "", ThemePalette.high_contrast(), _reserve_text())


## The type icons' (or the word's) alpha: 1, less the light of what takes
## their place where the layout has room for it: the ready triangle, or the
## exclamation mark of too many (FORECAST AND READY in the header).
func _types_alpha(layout: Dictionary) -> float:
	var taken: float = 0.0
	if forecast_shown and (layout[&"play"] as Rect2).has_area():
		taken = _ready_level
	if (layout[&"over"] as Rect2).has_area():
		taken = maxf(taken, _spill_level)
	return 1.0 - taken


## Everything the rings of this Observer say now (WHAT AN OBSERVER SAYS in
## the header), from its own size, for tests: see _observer_ops(). [] for
## any other cell and in wireframe.
func observer_ops() -> Array[Dictionary]:
	var extent: float = minf(size.x, size.y)
	if kind != GameTypes.CellKind.COLLECTOR or wireframe or extent < 4.0:
		return []
	return _observer_ops(extent, _collector_layout(extent))


## The part of observer_ops() that the forecast and ready add on the board:
## the ghost arc, the spill with its exclamation mark and the triangle; []
## where `forecast_shown` is false.
func forecast_ops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not forecast_shown:
		return out
	for op: Dictionary in observer_ops():
		if op[&"part"] in FORECAST_PARTS:
			out.append(op)
	return out


## The ops an Observer's rings are drawn with on a cell of `extent` px laid
## out as `layout`, in drawing order. Each is {part, op, token, alpha,
## width, ...}: `op` &"arc" (inset, from, to: a line along the ring `inset`
## px inside its outer edge, ObserverRing.path()), &"line" (a, b) or &"icon"
## (id, rect, strokes: HudIcons.strokes() of rect). `token` is a UiStyle
## colour token, drawn at its alpha times `alpha`; an arc with a `type` >= 0
## takes that particle type's colour instead. `part`:
##   &"track", &"quiet"   the ring at rest (the track on a roomy cell only)
##   &"fill"              what was delivered: an open arc at the full width
##   &"ghost"             what the planned pulse adds: an open, thinner arc
##   &"types"             the types' colours on those two where the quiet
##                        ring tells the types (type_spots())
##   &"done"              exactly its number: one closed ring in status.good
##   &"spill"             too many: how far over, clear outside the ring
##   &"over"              and the exclamation mark in the types' place
##   &"play"              ready
func _observer_ops(extent: float, layout: Dictionary) -> Array[Dictionary]:
	var ops: Array[Dictionary] = []
	var ring: Dictionary = layout[&"ring"] as Dictionary
	var gap: float = layout[&"gap"] as float
	var roomy: bool = ring[&"roomy"] as bool
	var stroke: float = ring[&"stroke"] as float
	var top: float = -PI * 0.5
	var bottom: float = PI * 0.5
	var open: float = 1.0 - _done_level
	# At rest: the quiet line, in the types' colours where their dots are
	# small or have no room (type_arcs()). It goes as the green ring or a full
	# one comes.
	var rest: float = open * (1.0 - (_spill_level if not roomy else 0.0))
	if roomy:
		for piece: Vector2 in arc_pieces(bottom - TAU, bottom, bottom, gap):
			ops.append(_arc_op(&"track", &"collector.ring", open * (1.0 if ThemePalette.high_contrast() else TRACK_ALPHA), stroke * 0.5, piece, maxf(2.0, extent * OBSERVER_TRACK_WIDTH)))
	if rest > 0.0:
		var thin: float = ring[&"thin"] as float
		var inset: float = (ring[&"half"] as float) - (ring[&"inner"] as float) if roomy else stroke * 0.5
		if layout[&"type_ring"] as bool:
			for part: Dictionary in type_arcs(_shown_types()):
				for piece: Vector2 in arc_pieces(top + (part[&"from"] as float), top + (part[&"to"] as float), bottom, gap):
					var arc: Dictionary = _arc_op(&"quiet", &"collector.ring", TYPE_RING_ALPHA * rest, inset, piece, minf(maxf(thin, TYPE_RING_LEAST), stroke))
					arc[&"type"] = part[&"type"]
					ops.append(arc)
		else:
			for piece: Vector2 in arc_pieces(bottom - TAU, bottom, bottom, gap):
				ops.append(_arc_op(&"quiet", &"collector.ring", rest, inset, piece, thin))
	# Too many: on a cell with no room outside its ring the ring draws in to
	# the inner part of its own line, so that a dark gap parts it from the
	# spill.
	var line: float = lerpf(stroke, spill_ring_line(ring), _spill_level if spill_draws_in(extent, ring) else 0.0)
	var at: float = stroke - line * 0.5
	# The arcs: open until the number is right (arc_share()), and closed by
	# the spill's own light.
	var fill_end: float = _open_share(observer_light())
	var ghost_end: float = _open_share(_ghost_fill)
	var ghost_on: bool = _ghost_level > 0.0 and _ghost_fill > observer_light() + 0.0001 and forecast_shown
	if ghost_on and fill_end > 0.0:
		# A small gain still shows: the delivered arc gives way to it.
		fill_end = minf(fill_end, maxf(ghost_end - GHOST_LEAST * _ghost_level, 0.0))
	if fill_end > 0.0 and open > 0.0:
		for piece: Vector2 in arc_pieces(top, top + TAU * fill_end, bottom, gap):
			ops.append(_arc_op(&"fill", &"collector.fill", open, at, piece, line))
	# Too many: what is still to come gets as wide and as bright as what is
	# there, so that the ring is one closed line and the spill is the news.
	var ghost_line: float = line * lerpf(GHOST_WIDTH, 1.0, _spill_level)
	if ghost_on and open > 0.0:
		for piece: Vector2 in arc_pieces(top + TAU * fill_end, top + TAU * ghost_end, bottom, gap):
			if ghost_style() != LookLevel.GHOST_OUTLINE:
				ops.append(_arc_op(&"ghost", &"collector.fill", lerpf(GHOST_ALPHA, 1.0, _spill_level) * _ghost_level * open, at, piece, ghost_line))
				continue
			if _spill_level < 1.0:
				ops.append_array(_band_outline(ring, &"ghost", &"collector.fill", _ghost_level * open * (1.0 - _spill_level), at, line, piece))
			if _spill_level > 0.0:
				ops.append(_arc_op(&"ghost", &"collector.fill", _ghost_level * open * _spill_level, at, piece, line))
	if rest > 0.0 and layout[&"type_ring"] as bool:
		# The light would hide the types' own line: the middle of each type's
		# part keeps its colour on it.
		for spot: Dictionary in type_spots(_shown_types()):
			var from: float = top + (spot[&"from"] as float)
			var to: float = top + (spot[&"to"] as float)
			var on: Array[Dictionary] = []
			for piece: Vector2 in arc_pieces(from, minf(to, top + TAU * fill_end), bottom, gap):
				on.append(_arc_op(&"types", &"collector.ring", rest, at, piece, line))
			if ghost_on:
				for piece: Vector2 in arc_pieces(maxf(from, top + TAU * fill_end), minf(to, top + TAU * ghost_end), bottom, gap):
					on.append(_arc_op(&"types", &"collector.ring", rest * _ghost_level, at, piece, ghost_line))
			for op: Dictionary in on:
				op[&"type"] = spot[&"type"]
			ops.append_array(on)
	if _done_level > 0.0:
		for piece: Vector2 in arc_pieces(top, top + TAU, bottom, gap):
			ops.append(_arc_op(&"done", &"status.good", _done_level, stroke * 0.5, piece, stroke))
	if _spill_level > 0.0 and _spill_share > 0.0:
		_add_spill(ops, extent, ring, gap)
	var over: Rect2 = layout[&"over"] as Rect2
	if _spill_level > 0.0 and _ready_level < 1.0 and over.has_area():
		ops.append({
			&"part": &"over", &"op": &"icon", &"id": &"over", &"rect": over,
			&"strokes": over_strokes(over), &"width": over.size.x,
			&"token": &"collector.fill", &"alpha": _spill_level * (1.0 - _ready_level),
		})
	var play: Rect2 = layout[&"play"] as Rect2
	if forecast_shown and _ready_level > 0.0 and play.has_area():
		ops.append({
			&"part": &"play", &"op": &"icon", &"id": &"play", &"rect": play,
			&"strokes": HudIcons.strokes(&"play", play), &"width": HudIcons.stroke_width(play.size.x),
			&"token": &"light.solus", &"alpha": _ready_level,
		})
	return ops


## The drawn share of an arc whose light is at `share` (arc_share()): open
## (at most ARC_MOST) until the spill's light closes it. The green ring
## closes it for an Observer that is done.
func _open_share(share: float) -> float:
	var whole: float = arc_share(share)
	return lerpf(minf(whole, ARC_MOST), whole, _spill_level)


## How much of the ring an arc for `share` (0..1) of an Observer's number
## covers: the share itself, but a small one is seen (at least ARC_LEAST)
## and one short of the number never looks closed (at most ARC_MOST, up to
## 99 of 100). It grows with the share without a jump. Pure.
static func arc_share(share: float) -> float:
	var x: float = clampf(share, 0.0, 1.0)
	if x >= ARC_CLOSING:
		return lerpf(ARC_MOST, 1.0, (x - ARC_CLOSING) / (1.0 - ARC_CLOSING))
	return minf(maxf(x, minf(x * 8.0, ARC_LEAST)), ARC_MOST)


## The quiet ring in the colours of `types`: [{type, from, to}], radians
## clockwise from the top, equal shares with a gap (TYPE_SPLIT on each side)
## between any two. Each type's arc is on the side of its icon
## (_icons_beside(): the first half on the left, from the top down), so the
## arcs of the right side are centred on it. One type alone has TYPE_PIECES
## pieces, so that its ring is never closed. Pure.
static func type_arcs(types: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if types.is_empty():
		return out
	var left: int = ceili(float(types.size()) * 0.5)
	var on_left: Array[int] = types.slice(0, left)
	on_left.reverse()
	var turn: Array[int] = types.slice(left)
	var start: float = 0.0
	if not turn.is_empty():
		start = PI * 0.5 - TAU / float(types.size()) * float(turn.size()) * 0.5
	turn.append_array(on_left)
	var count: int = TYPE_PIECES if turn.size() == 1 else turn.size()
	var each: float = TAU / float(count)
	for i: int in count:
		var from: float = start + each * float(i)
		out.append({&"type": turn[i % turn.size()], &"from": from + TYPE_SPLIT, &"to": from + each - TYPE_SPLIT})
	return out


## The middle third of every arc of type_arcs(), in the same form: where the
## light of the ring keeps the type's colour once it covers that arc. Pure.
static func type_spots(types: Array[int]) -> Array[Dictionary]:
	var out: Array[Dictionary] = type_arcs(types)
	for spot: Dictionary in out:
		var third: float = ((spot[&"to"] as float) - (spot[&"from"] as float)) / 3.0
		spot[&"from"] = (spot[&"from"] as float) + third
		spot[&"to"] = (spot[&"to"] as float) - third
	return out


## The particle types this Observer takes, in the order they are drawn.
func _shown_types() -> Array[int]:
	if not _accepts_any():
		return collector_accepts
	var out: Array[int] = []
	for type: int in GameTypes.PARTICLE_TYPE_COUNT:
		out.append(type)
	return out


## The spill's ops (WHAT AN OBSERVER SAYS in the header) in its band
## (spill_band()): from the top, _spill_share of a turn.
func _add_spill(ops: Array[Dictionary], extent: float, ring: Dictionary, gap: float) -> void:
	var band: Vector2 = spill_band(extent, ring)
	var width: float = band.y - band.x
	var narrow: bool = spill_draws_in(extent, ring)
	var style: StringName = spill_style()
	var line: float = width if narrow else clampf(maxf(SPILL_MIN_WIDTH, extent * SPILL_WIDTH), 0.0, width)
	# The line keeps to the band's side nearest the ring.
	var middle: float = band.y - line * 0.5
	for piece: Vector2 in arc_pieces(-PI * 0.5, -PI * 0.5 + TAU * _spill_share, PI * 0.5, gap):
		if style == LookLevel.SPILL_OUTLINE:
			ops.append_array(_band_outline(ring, &"spill", &"collector.fill", _spill_level, (band.x + band.y) * 0.5, width, piece))
			continue
		if style == LookLevel.SPILL_GLOW and not narrow:
			# Softer arcs round it: the whole band, then a narrower one.
			for k: int in SPILL_GLOW_ALPHAS.size():
				var glow_width: float = width if k == 0 else minf(width, line * 2.0)
				var glow_at: float = (band.x + band.y) * 0.5 if k == 0 else clampf(middle, band.x + glow_width * 0.5, band.y - glow_width * 0.5)
				ops.append(_arc_op(&"spill", &"collector.fill", SPILL_GLOW_ALPHAS[k] * _spill_level, glow_at, piece, glow_width))
		ops.append(_arc_op(&"spill", &"collector.fill", SPILL_ALPHA * _spill_level, middle, piece, line))


## The spill's band on a cell of `extent` px whose ring is `ring`, as insets
## from the outer edge of the ring's full line (under 0: outside it): x its
## outer side, y the side towards the ring. Outside the ring, SPILL_GAP_PX
## off it (less where there is less) and SPILL_EDGE_PX inside the cell. A cell
## with no room for that (spill_draws_in()): the same outside the line its
## ring draws in to, which on a small one ends on the dark rim round the next
## cell's glass. Pure.
static func spill_band(extent: float, ring: Dictionary) -> Vector2:
	if not spill_draws_in(extent, ring):
		var room: float = _spill_room(extent, ring)
		return Vector2(-room, -minf(SPILL_GAP_PX, room - SPILL_MIN_WIDTH))
	var inner: float = (ring[&"stroke"] as float) - spill_ring_line(ring) - clampf(extent * SPILL_SMALL_GAP, SPILL_SMALL_GAP_LEAST, SPILL_GAP_PX)
	return Vector2(inner - clampf(extent * SPILL_SMALL_WIDTH, SPILL_SMALL_WIDTH_LEAST, SPILL_SMALL_WIDTH_MOST), inner)


## Whether an Observer's ring draws in to the inner part of its own line
## (spill_ring_line()) while it says too many: a cell of `extent` px that has
## no room for the spill and a gap one can see outside the full line. Pure.
static func spill_draws_in(extent: float, ring: Dictionary) -> bool:
	return _spill_room(extent, ring) - SPILL_MIN_WIDTH < SPILL_GAP_LEAST


static func _spill_room(extent: float, ring: Dictionary) -> float:
	return extent * 0.5 - SPILL_EDGE_PX - (ring[&"half"] as float)


## The width of the line that a ring which draws in keeps. Pure.
static func spill_ring_line(ring: Dictionary) -> float:
	return minf(maxf((ring[&"stroke"] as float) * SPILL_RING_SHARE, SPILL_RING_LEAST), ring[&"stroke"] as float)


## Whether the spill crosses `box` (round the cell's centre) while the
## Observer says too many: where it is going, not where its light is now, so
## what keeps off it is placed once.
func _spill_meets(extent: float, ring: Dictionary, box: Rect2) -> bool:
	if not _shows(GameTypes.ZONE_OVER):
		return false
	var band: Vector2 = spill_band(extent, ring)
	if ObserverRing.outside(ring, box, -band.x):
		return false
	var line: PackedVector2Array = ObserverRing.path(ring, (band.x + band.y) * 0.5, -PI * 0.5, -PI * 0.5 + TAU * _spill_goal())
	var off: Array[PackedVector2Array] = LineMesh.pieces_off(line, [box.grow((band.y - band.x) * 0.5)])
	return off.size() != 1 or off[0] != line


static func _arc_op(part: StringName, token: StringName, alpha: float, inset: float, piece: Vector2, width: float) -> Dictionary:
	return {&"part": part, &"op": &"arc", &"token": token, &"alpha": alpha, &"inset": inset, &"from": piece.x, &"to": piece.y, &"width": width, &"type": -1}


## A band of `width` px round the line `inset` px inside the ring, over the
## angles of `piece`, as its outline: its two edges (OUTLINE_PX lines inside
## the band) and its two ends.
static func _band_outline(ring: Dictionary, part: StringName, token: StringName, alpha: float, inset: float, width: float, piece: Vector2) -> Array[Dictionary]:
	var line: float = minf(OUTLINE_PX, width * 0.5)
	var outer: float = inset - width * 0.5 + line * 0.5
	var inner: float = inset + width * 0.5 - line * 0.5
	var out: Array[Dictionary] = [
		_arc_op(part, token, alpha, inner, piece, line),
		_arc_op(part, token, alpha, outer, piece, line),
	]
	for angle: float in [piece.x, piece.y]:
		out.append({
			&"part": part, &"op": &"line", &"token": token, &"alpha": alpha, &"width": line, &"type": -1,
			&"a": ObserverRing.point(ring, inner + line * 0.5, angle), &"b": ObserverRing.point(ring, outer - line * 0.5, angle),
		})
	return out


## Appends `ops` (_observer_ops()) to `mesh`, round `center`, on the ring
## `ring`.
static func add_ops(mesh: LineMesh, ring: Dictionary, center: Vector2, ops: Array[Dictionary]) -> void:
	for op: Dictionary in ops:
		var type: int = op.get(&"type", -1) as int
		var tint: Color = ThemePalette.particle_color(type) if type >= 0 else UiStyle.color(op[&"token"] as StringName)
		tint.a *= clampf(op[&"alpha"] as float, 0.0, 1.0)
		if tint.a <= 0.0:
			continue
		var width: float = op[&"width"] as float
		match op[&"op"]:
			&"arc":
				mesh.line(_moved(ObserverRing.path(ring, op[&"inset"] as float, op[&"from"] as float, op[&"to"] as float), center), tint, width)
			&"line":
				mesh.line(PackedVector2Array([center + (op[&"a"] as Vector2), center + (op[&"b"] as Vector2)]), tint, width)
			&"icon":
				for stroke: PackedVector2Array in op[&"strokes"]:
					mesh.line(_moved(stroke, center), tint, width)


static func _moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		out.append(point + by)
	return out


## The soft wash inside the ring: green once the Observer is done (stronger
## on a small cell, whose ring is a thin line), else light.solus by how much
## it holds, and full when it has too many. Never in high contrast.
func _add_wash(mesh: LineMesh, ring: Dictionary, center: Vector2) -> void:
	if ThemePalette.high_contrast():
		return
	var inside: PackedVector2Array = _moved(ObserverRing.path(ring, (ring[&"stroke"] as float) * 0.5, -PI * 0.5, PI * 1.5), center)
	var held: float = maxf(observer_light(), _spill_level) * (1.0 - _done_level)
	if held > 0.0:
		mesh.shape(inside, Color(ThemePalette.solus(), 0.1 * held))
	if _done_level > 0.0:
		var small: float = clampf((ObserverRing.STROKE_FULL_EXTENT - (ring[&"half"] as float) * 2.0) / 14.0, 0.0, 1.0)
		mesh.shape(inside, Color(ThemePalette.good(), lerpf(DONE_WASH, DONE_WASH_SMALL, small) * _done_level))


## Where an Observer's parts go in a cell of `extent` px, relative to the
## cell's centre: everything inside its ring (ObserverRing), so no line of
## it ever touches a digit. Static; it reads only the font.
## `accepts`: the number of type icons (0: any type, `any_text` or all four);
## `marks`: the waiting marks to draw (0 when the cell is too small);
## `count_text`: the "delivered/need" text. Keys:
##   ring         ObserverRing.shape(): the ring this cell draws
##   form         FORM_RING: the count on one line, the types above it.
##                FORM_STACKED: delivered over need in the middle, the types
##                beside it, where the ring is too narrow for one line at the
##                text floor. FORM_PLATE: the same rows on a dark `plate` over
##                the ring, only for a number wider than the ring itself
##                (three digits on a cell under about 30 px)
##   lines        [{text, at}]: the count's line or rows, centred on `at`, at
##                count_size (never under UiStyle.MIN_TEXT_PX); count_y the
##                one line's height
##   fraction     half the width of the line between the two rows (0: none)
##   plate        Rect2 of FORM_PLATE's plate, else empty
##   icons        Array[Vector2]: the type icons' centres; icon_radius
##   any_word     whether `any_text` is drawn (at any_y, any_size) for "any
##                type"; else all four types have an icon
##   type_ring    true where the icons are small (TYPE_ICON_PLAIN) or have
##                no room (TYPE_ICON_LEAST): the quiet ring takes the types'
##                colours (type_arcs())
##   tag_shown, tag_at, tag_size
##                the index tag ("O2") in the top left corner, only where it
##                clears the ring's outer edge
##   marks        Array[Vector2]: the marks' centres on an arc round the
##                bottom, in the middle of the band between the clear region
##                and the cell's edge; mark_radius; bezel_width (the glass
##                outline's width, the beads' bezels)
##   gap          the half angle of the window round the bottom (PI / 2)
##                that the rings and arcs leave for the marks; 0 without
##   play, play_ink
##                READY (header): the square to draw HudIcons' &"play" in
##                and the box its strokes cover (half a stroke included),
##                where the type icons are; side PLAY_SHARE of the cell at
##                most, PLAY_MIN_SIDE at least, else Rect2()
##   over         too many (header): the box of the exclamation mark in the
##                same place (over_strokes()), OVER_SHARE of the cell high at
##                most, OVER_LEAST px at least, else Rect2()
## `reserve_text`: a count the form and the size must also hold (FORECAST in
## the header, count_reserve()): the widest of it and `count_text` is fitted,
## and `lines` carry `count_text`. "" fits `count_text` alone.
static func observer_layout(extent: float, accepts: int, marks: int, count_text: String, any_text: String = "", hc: bool = false, reserve_text: String = "") -> Dictionary:
	var ring: Dictionary = ObserverRing.shape(extent, hc)
	var roomy: bool = ring[&"roomy"] as bool
	var face: Font = ThemePalette.font()
	var floor_px: int = UiStyle.MIN_TEXT_PX
	var out: Dictionary = {&"ring": ring}
	# The count is fitted as the widest of what it shows and what it reserves
	# (as wide at the floor: the reserve, or "64/64" would be a size larger
	# than "76/64").
	var sized: String = count_text
	if not reserve_text.is_empty() and _glyph_size(face, reserve_text, floor_px).x >= _glyph_size(face, count_text, floor_px).x:
		sized = reserve_text
	var wanted: int = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.22, 0.28) if roomy else ThemePalette.fitted_font_size(extent, 0.24, 0.3))
	var one: Vector2 = _fit_count(ring, face, sized, wanted, extent * 0.08)
	var form: StringName = FORM_RING
	var count_size: int = int(one.x)
	var count_y: float = one.y
	var plate: Rect2 = Rect2()
	var fraction: float = 0.0
	var lines: Array[Dictionary] = [{&"text": count_text, &"at": Vector2(0.0, count_y)}]
	var icons: Array[Vector2] = []
	var icon_count: int = accepts if accepts > 0 else GameTypes.PARTICLE_TYPE_COUNT
	var icon_radius: float = extent * TYPE_ICON_SHARE
	var any_word: bool = false
	var any_size: int = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.16, 0.2))
	var any_y: float = -extent * 0.14
	var play: Rect2 = Rect2()
	var cap: float = maxf(extent * PLAY_SHARE, PLAY_MIN_SIDE)
	var over: Rect2 = Rect2()
	if count_size > 0:
		var count_half: Vector2 = _glyph_size(face, sized, count_size) * 0.5
		var above: float = count_y - count_half.y - 1.0
		if accepts == 0 and not any_text.is_empty():
			var word: Vector2 = _fit_word(ring, face, any_text, any_size, any_y, above)
			any_word = word.x > 0.0
			if any_word:
				any_size = int(word.x)
				any_y = word.y
		if not any_word:
			icon_radius = _icons_above(ring, icon_count, icon_radius, -extent * 0.16, above, icons)
		play = _play_above(ring, above, cap)
		over = _over_above(ring, above, maxf(extent * OVER_SHARE, OVER_WANTED))
	else:
		# SMALL CELLS (header): delivered over need, as large as the ring
		# holds them.
		form = FORM_STACKED
		var parts: PackedStringArray = count_text.split("/")
		var half_gap: float = ObserverRing.row_half_gap(extent)
		count_size = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.3, 0.36))
		var half: Vector2 = Vector2.ZERO
		while count_size >= floor_px:
			var wide: float = 0.0
			for text: String in [count_text, reserve_text]:
				for part: String in text.split("/"):
					wide = maxf(wide, _glyph_size(face, part, count_size).x)
			half = Vector2(wide * 0.5, float(count_size) * GLYPH_HALF_EM * 2.0 + half_gap)
			if ObserverRing.clears(ring, Rect2(-half, half * 2.0)):
				break
			count_size -= 1
		if count_size < floor_px:
			# Three digits on a small cell: on a dark plate over the ring.
			form = FORM_PLATE
			count_size = floor_px
			var room: Vector2 = Vector2(extent, extent) * 0.5
			plate = Rect2(-half - Vector2(1.0, 0.5), half * 2.0 + Vector2(2.0, 1.0)).intersection(Rect2(-room, room * 2.0))
		var row: float = float(count_size) * GLYPH_HALF_EM + half_gap
		lines = [{&"text": parts[0], &"at": Vector2(0.0, -row)}, {&"text": parts[1] if parts.size() > 1 else "", &"at": Vector2(0.0, row)}]
		count_y = 0.0
		if extent >= ObserverRing.LINE_EXTENT:
			fraction = minf(half.x, extent * 0.5 - 1.0)
		any_size = floor_px
		if form == FORM_STACKED:
			icon_radius = _icons_beside(ring, icon_count, icon_radius, half.x, icons)
			play = _play_beside(ring, half.x, cap)
			over = _over_beside(ring, half.x, ObserverRing.gap_of(extent), maxf(extent * OVER_SHARE, OVER_WANTED))
	if icons.is_empty():
		icon_radius = 0.0
	out[&"play"] = play
	out[&"play_ink"] = play_ink(play)
	out[&"over"] = over
	out[&"form"] = form
	out[&"plate"] = plate
	out[&"lines"] = lines
	out[&"fraction"] = fraction
	out[&"icons"] = icons
	out[&"type_ring"] = not any_word and icon_radius < TYPE_ICON_PLAIN
	out[&"any_word"] = any_word
	out[&"icon_radius"] = icon_radius
	out[&"any_y"] = any_y
	out[&"any_size"] = any_size
	out[&"count_y"] = count_y
	out[&"count_size"] = count_size
	out.merge(_observer_tag(extent, ring))
	# The band between the clear region and the cell's edge: the marks sit in
	# its middle, as large as MARK_RADIUS allows and the band holds with the
	# rim and half the bezel round it (less a hair, so rounding never puts
	# the bezel past the cell's edge).
	var clear: float = ring[&"clear_half"] as float
	var bezel_width: float = 2.0 if hc else 1.0
	var edge: float = extent * 0.5
	var band_half: float = (edge - clear) * 0.5
	var mark_radius: float = maxf(MARK_MIN_PX, minf(extent * MARK_RADIUS, band_half - MARK_RIM_PX - bezel_width * 0.5 - 0.05))
	# Where the 3 px floor beats the band the bead moves in by the
	# difference, so its bezel never leaves the cell.
	var arc: float = minf(clear + band_half, edge - mark_radius - MARK_RIM_PX - bezel_width * 0.5 - 0.05)
	# Neighbouring beads stay apart: the straight line between two centres
	# holds both discs with their rims, the bezel's stroke and 1 px of dark,
	# so each bezel reads as its own loop of the outline.
	var apart: float = 2.0 * (mark_radius + MARK_RIM_PX) + bezel_width + 1.0
	var step_angle: float = maxf(extent * MARK_STEP / arc, 2.0 * asin(minf(1.0, apart * 0.5 / arc)))
	var at: Array[Vector2] = []
	for i: int in marks:
		var angle: float = PI * 0.5 - (float(i) - float(marks - 1) * 0.5) * step_angle
		at.append(Vector2(cos(angle), sin(angle)) * arc)
	out[&"marks"] = at
	out[&"mark_radius"] = mark_radius
	out[&"bezel_width"] = bezel_width
	var gap: float = 0.0
	if marks > 0:
		gap = float(marks - 1) * 0.5 * step_angle + (mark_radius + MARK_RIM_PX + 1.0) / arc
	out[&"gap"] = gap
	return out


## The index tag ("O2") of an Observer in the top left corner of a cell of
## `extent` px, moved towards it as far as `ring` asks: {tag_shown, tag_at
## (from the cell's centre), tag_size}. Where even the corner is on the ring
## none is drawn (tagged_kind() carries it). Pure.
static func _observer_tag(extent: float, ring: Dictionary) -> Dictionary:
	var face: Font = ThemePalette.font()
	var floor_px: int = UiStyle.MIN_TEXT_PX
	var tag_size: int = maxi(floor_px, ThemePalette.fitted_font_size(extent, 0.16, 0.2))
	var tag_shown: bool = false
	var tag_at: Vector2 = Vector2.ZERO
	while extent >= TAG_LEAST_EXTENT and tag_size >= floor_px and not tag_shown:
		var tag_box: Vector2 = _glyph_size(face, "O8", tag_size)
		var first: Vector2 = Vector2(extent * 0.15, extent * 0.13) - Vector2(extent, extent) * 0.5
		var last: Vector2 = Vector2(EDGE_PX, EDGE_PX) + tag_box * 0.5 - Vector2(extent, extent) * 0.5
		for step: int in CORNER_STEPS + 1:
			tag_at = first.lerp(last, float(step) / float(CORNER_STEPS))
			if ObserverRing.outside(ring, Rect2(tag_at - tag_box * 0.5, tag_box), TAG_CLEAR_PX):
				tag_shown = true
				break
		if not tag_shown:
			tag_size -= 1
	return {&"tag_size": maxi(tag_size, floor_px), &"tag_shown": tag_shown, &"tag_at": tag_at}


## The count on one line inside `ring`: x its size (from `wanted` down to
## the text floor; 0 where even that does not fit), y its height (`low`,
## nearer the middle where only that holds it). Pure.
static func _fit_count(ring: Dictionary, face: Font, text: String, wanted: int, low: float) -> Vector2:
	for size: int in range(wanted, UiStyle.MIN_TEXT_PX - 1, -1):
		var half: Vector2 = _glyph_size(face, text, size) * 0.5
		if ObserverRing.clears(ring, Rect2(Vector2(0.0, low) - half, half * 2.0)):
			return Vector2(float(size), low)
	var least: Vector2 = _glyph_size(face, text, UiStyle.MIN_TEXT_PX) * 0.5
	var y: float = low
	while y > 0.0:
		y = maxf(y - 0.5, 0.0)
		if ObserverRing.clears(ring, Rect2(Vector2(0.0, y) - least, least * 2.0)):
			return Vector2(float(UiStyle.MIN_TEXT_PX), y)
	return Vector2.ZERO


## The word for "any type" inside `ring` and above `bottom`: x its size (0:
## no room), y its height, as near `wanted_y` as it fits. Pure.
static func _fit_word(ring: Dictionary, face: Font, text: String, wanted: int, wanted_y: float, bottom: float) -> Vector2:
	for size: int in range(wanted, UiStyle.MIN_TEXT_PX - 1, -1):
		var half: Vector2 = _glyph_size(face, text, size) * 0.5
		var y: float = minf(wanted_y, bottom - half.y)
		if ObserverRing.clears(ring, Rect2(Vector2(0.0, y) - half, half * 2.0)):
			return Vector2(float(size), y)
	return Vector2.ZERO


## Puts `count` type icons in a row inside `ring` and above `bottom`, near
## the height `wanted_y`, into `out` and returns their radius: `radius`, or
## as much of it as fits, never under TYPE_ICON_LEAST (0 and none then).
static func _icons_above(ring: Dictionary, count: int, radius: float, wanted_y: float, bottom: float, out: Array[Vector2]) -> float:
	var r: float = radius
	while r >= TYPE_ICON_LEAST:
		var side: float = float(count - 1) * 0.5 * r * 2.5
		var y: float = minf(wanted_y, bottom - r)
		if ObserverRing.clears_disc(ring, Vector2(side, y), r):
			for i: int in count:
				out.append(Vector2((float(i) - float(count - 1) * 0.5) * r * 2.5, y))
			return r
		r -= 0.1
	return 0.0


## Puts `count` type icons beside the two rows of digits (`half` px wide on
## each side of the middle) into `out`: one on the left, two on both sides,
## three as two and one, four as two and two. Returns their radius, as
## _icons_above() does.
static func _icons_beside(ring: Dictionary, count: int, radius: float, half: float, out: Array[Vector2]) -> float:
	var left: int = ceili(float(count) * 0.5)
	var r: float = radius
	while r >= TYPE_ICON_LEAST:
		var places: Array[Vector2] = []
		for i: int in count:
			var on_left: bool = i < left
			var in_column: int = left if on_left else count - left
			var y: float = (float(i if on_left else i - left) - float(in_column - 1) * 0.5) * r * 2.5
			var room: float = ObserverRing.reach_at(ring, absf(y) + r * 0.7)
			var x: float = (half + ICON_GAP_PX + room) * 0.5
			if room - half - ICON_GAP_PX < r * 2.0 or not ObserverRing.clears_disc(ring, Vector2(x, y), r):
				places.clear()
				break
			places.append(Vector2(-x if on_left else x, y))
		if not places.is_empty():
			out.append_array(places)
			return r
		r -= 0.1
	return 0.0


## The play triangle's ink in its square of side `side`: the unit box of
## HudIcons' play strokes, scaled, with a stroke round it (half each side).
static func _play_ink_size(side: float) -> Vector2:
	var unit: Rect2 = HudIcons.ink_box(&"play", Rect2(0.0, 0.0, 1.0, 1.0))
	return unit.size * side + Vector2.ONE * HudIcons.stroke_width(side)


## The box the play strokes cover in the square `play` (half a stroke
## included); Rect2() for an empty square. Pure.
static func play_ink(play: Rect2) -> Rect2:
	if not play.has_area():
		return Rect2()
	return HudIcons.ink_box(&"play", play).grow(HudIcons.stroke_width(play.size.x) * 0.5)


## The square whose play ink is centred on `ink_center`.
static func _play_square(side: float, ink_center: Vector2) -> Rect2:
	var unit: Rect2 = HudIcons.ink_box(&"play", Rect2(0.0, 0.0, 1.0, 1.0))
	return Rect2(ink_center - unit.get_center() * side, Vector2(side, side))


## The largest play square, side `cap` down to PLAY_MIN_SIDE in half pixels,
## whose ink lies inside `ring` and above `bottom`, centred across and as
## near the middle of that room as it fits; Rect2() when none does. Pure.
static func _play_above(ring: Dictionary, bottom: float, cap: float) -> Rect2:
	var side: float = floorf(cap * 2.0) * 0.5
	var wanted: float = (bottom - (ring[&"clear_half"] as float)) * 0.5
	while side >= PLAY_MIN_SIDE:
		var ink: Vector2 = _play_ink_size(side)
		var low: float = ink.y * 0.5 - ObserverRing.reach_at(ring, ink.x * 0.5)
		var high: float = bottom - ink.y * 0.5
		if low <= high:
			var at: Vector2 = Vector2(0.0, clampf(wanted, low, high))
			if ObserverRing.clears(ring, Rect2(at - ink * 0.5, ink)):
				return _play_square(side, at)
		side -= 0.5
	return Rect2()


## The largest play square, side `cap` down to PLAY_MIN_SIDE, whose ink lies
## inside `ring` left of two rows of digits `half` px wide on each side of
## the middle; Rect2() when none does. Pure.
static func _play_beside(ring: Dictionary, half: float, cap: float) -> Rect2:
	var side: float = floorf(cap * 2.0) * 0.5
	while side >= PLAY_MIN_SIDE:
		var ink: Vector2 = _play_ink_size(side)
		var room: float = ObserverRing.reach_at(ring, ink.y * 0.5)
		if room - half - ICON_GAP_PX >= ink.x:
			return _play_square(side, Vector2(-(half + ICON_GAP_PX + room) * 0.5, 0.0))
		side -= 0.5
	return Rect2()


## The size of an exclamation mark `height` px high: its line's width, its
## height.
static func _over_size(height: float) -> Vector2:
	return Vector2(maxf(height * OVER_LINE, OVER_LINE_LEAST), height)


## The two strokes of the exclamation mark in `box` (observer_layout()'s
## `over`), each as wide as the box: a bar and, under a dark gap, a square
## dot. [] for an empty box. Pure.
static func over_strokes(box: Rect2) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if not box.has_area():
		return out
	var x: float = box.get_center().x
	var line: float = box.size.x
	var bar_end: float = box.end.y - line - maxf(line * OVER_GAP, OVER_GAP_LEAST)
	out.append(PackedVector2Array([Vector2(x, box.position.y), Vector2(x, bar_end)]))
	out.append(PackedVector2Array([Vector2(x, box.end.y - line), Vector2(x, box.end.y)]))
	return out


## The largest exclamation mark, `cap` px high down to OVER_LEAST in half
## pixels, that lies inside `ring` and above `bottom`, centred across and as
## near the middle of that room as it fits; Rect2() when none does. Pure.
static func _over_above(ring: Dictionary, bottom: float, cap: float) -> Rect2:
	var height: float = floorf(cap * 2.0) * 0.5
	var wanted: float = (bottom - (ring[&"clear_half"] as float)) * 0.5
	while height >= OVER_LEAST:
		var mark: Vector2 = _over_size(height)
		var low: float = height * 0.5 - ObserverRing.reach_at(ring, mark.x * 0.5)
		var high: float = bottom - height * 0.5
		if low <= high:
			return Rect2(Vector2(0.0, clampf(wanted, low, high)) - mark * 0.5, mark)
		height -= 0.5
	return Rect2()


## The same left of two rows of digits `half` px wide on each side of the
## middle, midway between them and the ring's line (`gap` px outside the
## ring's clear region), with OVER_FREE px on each side. Pure.
static func _over_beside(ring: Dictionary, half: float, gap: float, cap: float) -> Rect2:
	var height: float = floorf(cap * 2.0) * 0.5
	while height >= OVER_LEAST:
		var mark: Vector2 = _over_size(height)
		var line: float = ObserverRing.reach_at(ring, height * 0.5) + gap
		if line - half >= mark.x + OVER_FREE * 2.0:
			return Rect2(Vector2(-(half + line) * 0.5, 0.0) - mark * 0.5, mark)
		height -= 0.5
	return Rect2()


## One waiting mark (spec 15.29) centred on `at`, `radius` px: a calm
## stage.muted ring with a quarter wedge in light.solus from the top (a
## "◔"), the same in every mode; never red. The HUD's Observer rows draw it
## too, and the tutorial's still picture (its trail of marks, at `alpha`).
## `rim` > 0 first cuts a board.bg disc `rim` px wider than the mark, so a
## mark drawn over the Observer's rings keeps its shape (the board's cells).
static func draw_waiting_mark(canvas: CanvasItem, at: Vector2, radius: float, alpha: float = 1.0, rim: float = 0.0) -> void:
	var muted: Color = ThemePalette.stage_muted()
	var solus: Color = ThemePalette.solus()
	muted.a *= alpha
	solus.a *= alpha
	if rim > 0.0:
		var ground: Color = UiStyle.color(&"board.bg")
		ground.a *= alpha
		canvas.draw_circle(at, radius + rim, ground, true, -1.0, true)
	var width: float = maxf(1.0, radius * 0.35)
	canvas.draw_arc(at, radius, 0.0, TAU, 20, muted, width, true)
	var wedge: PackedVector2Array = PackedVector2Array([at])
	var segments: int = 6
	for k: int in segments + 1:
		var angle: float = -PI * 0.5 + PI * 0.5 * float(k) / float(segments)
		wedge.append(at + Vector2(cos(angle), sin(angle)) * radius)
	canvas.draw_colored_polygon(wedge, solus)


## The pieces (x: from, y: to, in radians, from < to) of the arc from
## `from` to `to` that lie outside the window of half angle `gap` round the
## angle `around` (in any turn). Pure.
static func arc_pieces(from: float, to: float, around: float, gap: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if to <= from:
		return out
	if gap <= 0.0:
		out.append(Vector2(from, to))
		return out
	# The first window that ends after `from`.
	var c: float = around + TAU * ceilf((from - gap - around) / TAU)
	var cursor: float = from
	while cursor < to:
		var lo: float = c - gap
		if lo > cursor:
			var stop: float = minf(lo, to)
			if stop - cursor > 0.0001:
				out.append(Vector2(cursor, stop))
		cursor = maxf(cursor, c + gap)
		c += TAU
	return out
