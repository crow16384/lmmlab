# lmmlab logo — Wan concept round (kanban t_ff8770cc, 2026-12-02)

Model: `wan2.7-image-pro`, sync multimodal-generation endpoint (token-plan), `size 1024*1024`,
`n 1`, `watermark false`, thinking_mode default. Per parent instructions the Wan lane is
**icon-only — no text/wordmark in any image** (wan2.7 garbles letterforms; wordmark work is the
Qwen lane / post-compositing). Motifs follow the longitudinal-mixed-models identity: candidate
trajectories vs one selected curve, covariance lattice, repeated measures, selection seal.
No neural/brain/glassware/hourglass motifs; both palette forks represented:
**(a)** teal `#19f5d6` → amber `#ffb347` on charcoal `#070b14`,
**(b)** azure `#0047D2/#006CF0` + gold `#FEC918` on pale periwinkle `#E5E9F7`.

Files (this dir): `wN_*.png` masters, `wN_*_32.png` legibility thumbs, `wN_*_req.json`
verbatim request bodies (contain the prompts), `contact_sheet.png` (all six),
`probe32_sheet.png` (32px survives-the-silhouette probe).

## Concepts

| tag | metaphor | palette | 32px verdict (probe) | QC defects |
|---|---|---|---|---|
| w1_converge_a | selection fan: 4 fading candidates + 1 bold gold curve to node orb | a | reads; teal fan fuses into one mass, gold shaft+orb clear | 7 curves instead of 5 (6 candidates, not 4); 2 path nodes instead of 3 |
| w2_converge_b | same concept, reference-look | b | reads; blue/teal split lost, silhouette kept | candidates reach the edge — the fade-out clause was ignored; otherwise spec-exact 5 curves (4 azure + 1 gold, 3 gold spheres) |
| w3_bars_b | logo.png language: 4 ascending glass bars + gold trend line + ribbon | b | **clearest panel** — bars, diagonal, orb all survive | 4 trend nodes instead of 3 |
| w4_lattice_a | covariance 3x3 lattice, gold rising diagonal + arc + node orb | a | **best survival — all 9 orbs read distinctly**, gold diagonal clear | none material; gold diagonal can read as a backslash at 32px (pareidolia only) |
| w5_plates_b | repeated-measures staircase: 4 glass panels pierced by one gold curve | b | weakest — blue mass goes muddy, silhouette identity lost | panels read as a wedge blob at 32px; concept needs a bolder re-render to survive |
| w6_hexbadge_a | hex seal badge (current sticker shape) w/ fading candidates + gold curve | a | hexagon rim + gold curve read | right-edge orb merges with rim at 32px → reads like "Ø / Q" — glyph pareidolia risk; 3 thin curves instead of 4 |

No image contains letters/digits/axis text (fact-checked per image); no hourglass/flask/brain
motifs; every main curve monotone rising (no serpentine); all marks fully in-frame, ~10% margins.

## Honest shortlist (Wan lane)

1. **w4_lattice_a** — strongest small-size behavior and a genuinely package-specific metaphor
   (covariance structure + one selected diagonal).
2. **w3_bars_b** — closest to the owner's chosen references; wins the 32px bar-chart probe.
3. **w2_converge_b** — most literal "many models, one selected" story in the new high-key look.
4. **w6_hexbadge_a** — keeps the hex sticker format; needs the orb pulled off the rim before
   any favicon use.
5. **w1_converge_a** — same story in the existing brand palette; fix the curve count to re-use.
6. **w5_plates_b** — concept OK, current render too soft at 32px; re-render or drop.

## Verbatim prompts

Each prompt = `STYLE_<a|b>` preamble + concept text + shared `BAN` block (the exact assembly
lives in `gen_wan.py`; the sent strings are inside each `*_req.json`). Shared ban block:

> ABSOLUTELY NO TEXT: no letters, no numbers, no words, no labels, no legends, no axes or axis
> ticks, no signature, no watermark - every surface of every object, the border and the
> background must be completely bare of glyph-like marks. NO neural network, NO brain, NO chat
> bubble, NO circuit board, NO robot. NO hourglass silhouette, NO flask, NO beaker, NO test
> tube, NO lab glassware. NO clock face, NO numerals. Every curve is a single smooth arc rising
> monotonically from left to right - NO S-shaped serpentine squiggles, NO waves, NO loops, NO
> spirals. One single centered icon mark, fully inside the frame with about 10 percent margin,
> bold shapes with clear separation, must read at 32 pixels.

Preambles: **STYLE_A** = "Premium app-icon logo mark for the R statistics package lmmlab (linear
mixed models). Vivid saturated 2.5D emblem: translucent glowing glass objects with neon inner
glow and rim light, rounded beveled geometry, NOT photorealistic, NOT flat minimal vector.
Centered on a deep charcoal-navy rounded-square tile (#070b14) with subtle darker vignette.
Colors: glowing teal #19f5d6 for candidate elements, warm amber-gold #ffb347 to #FEC918 for the
single selected element." **STYLE_B** = same opening; then "Bright high-key 3D glassmorphism:
floating translucent glossy glass objects with rounded beveled geometry, internal glow, soft
studio light, glossy reflective white floor with soft drop shadows, pale periwinkle gradient
background #E5E9F7, stylized design render, NOT photorealistic macro, NOT flat vector. Colors:
azure blue glass deep #0047D2 to bright #006CF0 to sky #54BEFD for candidate elements, warm gold
#FEC918 to #FEAA02 for the single selected element."

Concept bodies (placeholders filled with the palette's element colors: teal/amber-gold or
azure-blue/gold):

- **CONVERGE (w1, w2):** "The mark: a fan of exactly FIVE glowing trajectory curves rising from
  one shared origin at the lower left toward the right. Exactly FOUR thin {cand} candidate
  curves spread like a hand of cards and each dissolves into a soft fade-out before the right
  edge. ONE thick {sel} curve, the steepest, rises above all others to the upper right, ends in
  a large radiant {sel} node orb, and carries exactly THREE small glowing node spheres along its
  path. The gold curve is about twice as thick as any thin curve. Meaning: many candidate mixed
  models compared, one selected."
- **BARS (w3):** "The mark: exactly FOUR rounded vertical glass bars rising in height from left
  to right like a growth chart, made of {cand} translucent glass, softly glowing; above them one
  smooth {sel} trend curve rises monotonically from the first bar to the upper right, marked
  with exactly THREE glossy node spheres and ending in a larger {sel} orb; a wide faint
  translucent ribbon sweeps behind the bars for depth. Meaning: repeated measurement, modeling,
  moving forward."
- **LATTICE (w4):** "The mark: a 3x3 array of nine rounded translucent glass tiles, evenly
  spaced like a covariance matrix, slightly tilted in perspective. Exactly THREE tiles along the
  rising diagonal from lower-left to upper-right glow {sel}, the others stay dimmer {cand}; the
  upper-right {sel} tile is brightest with a small {sel} node orb floating above it. A thin
  smooth {sel} arc passes through the centers of the three diagonal tiles, rising monotonically
  left to right. Meaning: covariance structures compared, one selected."
- **PLATES (w5):** "The mark: exactly FOUR flat rounded translucent glass panels, {cand}
  colored, stacked as a rising diagonal staircase to the upper right like repeated study visits
  in time; one continuous smooth {sel} curve rises monotonically through all four panels,
  touching each panel with a glowing {sel} node dot, and ends above the top panel in a large
  radiant {sel} orb. Clear separation between panels and the curve. Meaning: longitudinal
  repeated measures, one fitted trajectory."
- **HEXBADGE (w6):** "The mark: a single rounded hexagonal badge with chamfered corners - dark
  glass body and a thin glowing gold rim ring - floating centered. Inside the badge, completely
  not touching the rim: exactly FOUR thin {cand} curves that each fade out mid-flight, and ONE
  thick {sel} curve rising monotonically from lower left to upper right carrying exactly THREE
  small node dots and ending in a bright {sel} orb near the upper right. The hexagon is the only
  closed outline; no other frames, rings or grids. Meaning: model selection sealed in one
  emblem."

## Run notes

- 6 parallel requests: 5 OK (~55 s total), `w5` hit `Throttling.RateQuota`; single retry after
  a 25 s back-off succeeded. Wan batch concurrency cap ≈ 5.
- Usage mapping (for the root/consolidation task): package metadata hex `man/figures/logo.png`
  → w6 (fixed) or w4 crop; README header → w3/w2 art + real typeset wordmark next to it;
  favicon/pkgdown → w4 first (best 32px), w6 needs rim-clearance fix.
- Nothing here is approved — concept round for owner selection; palette fork (a vs b) is also
  still the owner's call, both covered: a = w1/w4/w6, b = w2/w3/w5.
- Repo (`~/Develop/R/lmmlab/design/icons/`) untouched per workspace rules — copy there on word.
