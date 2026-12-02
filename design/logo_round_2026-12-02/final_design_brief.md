# lmmlab — Final Logo Direction & Design Brief
Task t_8f09ae17 · 2026-12-02 · inputs: t_c70e47e5 (references), t_424359ee (Qwen C1–C6), t_ff8770cc (Wan w1–w6)
Reviewed by independent vision passes on all masters, both contact/probe sheets, the live hex sticker and both owner references.

---

## 1. DECISION

**Selected direction (hybrid): "Selected structure in the hexagon" — a covariance-lattice emblem inside the brand hexagon, in palette A (teal → gold on charcoal), carrying the reference sheet's structural rules, paired with a real-typeset lowercase two-tone wordmark.**

Base raster references for the hybrid: **C6_icon_a_covgrid** (primary — metaphor + frame), **w4_lattice_a** (lattice geometry and glass treatment), **w6_hexbadge_a** (lessons: rim clearance, single rim, no sheen), **C1_lockup_a_hex** (lockup proportion + wordmark-on-dark colors). The hybrid is to be **rebuilt as vector**, not re-generated raster — see §7.

No single concept is production-ready; the hybrid fixes the specific defects enumerated in §3.

## 2. WHY THIS DIRECTION

**Package identity — strongest of all twelve.**
lmmlab is deterministic selection among candidate covariance structures for longitudinal LMM/GLMM. The lattice = the candidate structures (the package's actual object of comparison); the single gold cell + rising gold trajectory ending in a node orb = "compared, one selected, over time". This is the only metaphor family (C6/w4) that encodes *structure selection* rather than generic "growth". Bars+trend (C4/w3) and trajectory fans (C2/C5/w1/w2) read as any fintech/analytics logo — exactly the "low ownability" failure the C5 critique showed. The existing approved hourglass (E2) told the convergence story but reads as "time", not "selection", and its filaments collapse at 32 px.

**Scalability — the one property every failed mark lacked.**
Three independent probes agree: closed containers and dark high-contrast fields survive tiny sizes. Reference B's own sheet ranks its hexagon badge #1 for small size; w6 and C6 read as a badge at 32 px where w1/w2/w4(w/o frame)/C5 fuse into blobs. The lattice itself is the fragile layer — so the system ships a **micro variant** (frame + arc + orb only, no lattice) for ≤48 px. Gold-on-charcoal beats periwinkle at small size (dark tiles hold contrast when anti-aliasing, per the 32 px sheet findings).

**References — structure adopted, palette kept.**
The brief follows task-0's recommended fork (a): adopt the reference *design language* — rounded 3D glass geometry, visible saturated objects, gold-as-selected / cool-as-structure rule, all-lowercase two-tone wordmark, hexagon badge primacy — but recolor into the live brand (teal #19f5d6 → amber #ffb347 on charcoal #070b14). Cost of fork (b) is a full re-skin of hex sticker, favicon set and pkgdown neon theme for a look that loses the small-size contrast argument. Gold already bridges both files (#FEC918 appears in the owner's own references), so palette A reads *reference-consistent*, not contrary. Owner's standing ban — "flat primitive abstraction" — is respected: the emblem keeps glass materials, glow and real objects.

## 3. CONCEPT SCORECARD (own vision passes + parent QC)

| concept | verdict | decisive finding |
|---|---|---|
| C1 lockup A hex | **7.5 — keep as lockup moodboard** | hexagon reads; wordmark crop-clean; teal curves slightly compete with gold; 7 nodes vs 5 |
| C2 icon A hex | 6.5 — reject raster | frame disputed (corner probes say octagon; vision pass says hexagon) — proof rasters can't define geometry; fan fuses at 32 px |
| C3 wordmark B | 6 — study only | final letterforms must be typeset, not generated; l/I ambiguity confirmed |
| C4 lockup B bars | 8.5 best raster render — reject as mark | faithful to references but generic "growth chart" trope; off-brand palette costs re-skin |
| C5 icon B tile | 5 — reject | "slash in a box", poor 32 px, story drifts to progress-not-selection |
| **C6 icon A covgrid** | **8 — hybrid base** | reads exactly as "covariance matrix, one selected"; frame holds at 32 px; grid needs bolder gutters |
| w1 converge a | 5.5 — reject | glow bleed, fan fuses at 32 px, count drift |
| w2 converge b | 6 — reject | cleanest fan but no outer silhouette; tubes merge at favicon size |
| w3 bars b | 7.5 — reject as mark | clearest silhouette in Wan lane; same generic-chart problem as C4 |
| **w4 lattice a** | 6.5 — hybrid geometry donor | strongest metaphor, but halo-bleed + tile merge without a frame; fixed by C6's container + micro variant |
| w5 plates b | 4 — reject | muddiest at 32 px |
| **w6 hexbadge a** | 7 — hybrid lessons donor | badge silhouette wins; orb-into-rim merge (reads "Ø/Q") = mandatory clearance rule; double rim + sheen = remove |

## 4. EMBLEM SPECIFICATION (master mark)

- **Frame:** true rounded hexagon, pointy-top (as the current sticker), **single** thin gold rim `#FEC918` (2–2.5 % of mark width). Six vertex node dots optional on hero sizes; **never** on micro. Exactly 6 corners — geometry is defined by vector, not by a model.
- **Field:** charcoal-navy interior `#0b1220 → #070b14`, faint teal edge vignette. No diagonal glass sheen (w6 lesson).
- **Lattice:** **3×3** rounded glass tiles, gutters ≥ 12 % of tile size, generous tile corner radius (reference language). Candidate tiles: teal `#19f5d6` at graduated opacity (lower-left dimmest → upper-right brightest) so the field itself "rises" toward the selection.
- **Selected element:** **exactly one** hero cell (upper-right of the lattice) lit gold `#ffb347→#FEC918`, slightly enlarged, with a controlled (not blooming) halo.
- **Trajectory:** one smooth gold arc rising monotonically from the lower-left of the field, grazing the lattice, terminating at the hero cell with a **node orb** floating **inside the frame with ≥ 10 % clearance from the rim** (w6 fix). At most 2 small beads on the arc; each ≥ 6 % of mark width so they survive 64 px.
- **Story test:** a stranger must be able to say "a grid of options, one picked, something rising through time" without prompting.
- **Style:** "2.5D glass" — translucency via gradients + rim-light + soft inner glow, rounded bevels, bright saturation. **Design rule: the mark must already read flat** — glow decorates, never carries the identity (C5/w4 lesson: render-dependent marks fail monochrome and favicon).

## 5. COLOR PALETTE (roles locked)

| role | color | source |
|---|---|---|
| ground / tile field | charcoal-navy `#070b14` | pkgdown neon theme |
| candidate / structure | teal `#19f5d6` (+opacity steps; light-mode deep teal `#0E9384`) | brand P2 / site |
| selected / payoff | gold `#FEC918` → `#ffb347` (gradient), shadow side `#FEAA02` | P2 + reference gold bridge |
| wordmark "lmm" on dark | steel navy `#5B95D1` | extracted from reference A |
| wordmark "lmm" on light | deep navy `#011A51` | extracted from reference A |
| wordmark "lab" | teal `#19f5d6` (dark bg) / `#0E9384` (light bg) | brand |
| depth accent (optional, ≤10 %) | violet `#8a6cff` | site theme; rim-glow only, never structural |
| light-mode scene bg | pale periwinkle `#E5E9F7 → #D1DDFC` | references |

Semantic rule inherited from reference sheet: **cool = structure, gold = the one selected element** — exactly one gold hero per composition, everywhere.

## 6. TYPOGRAPHY GUIDANCE

- **Wordmark is typeset, never AI-generated** (C3 evidence; Wan garble history; l/I trap).
- Family: bold rounded geometric sans, matching references — candidates: **Quicksand, Nunito, Comfortaa, Poppins, Baloo 2** (all OFL). Pick by live test, criterion: lowercase `l` must not read as capital `I` in `lmmlab`; a tail/curve on `l` (or clearly ascender-height stem) required; set at weight 600–700, **all lowercase**, generous letter-spacing (+2–4 %).
- Split at the morpheme boundary: **"lmm" | "lab"** (dark: steel-navy + teal; light: deep navy + deep teal).
- Optional signature detail: a small gold orb after the final `b` (from C3) — mirrors the trajectory endpoint in the emblem; allowed on hero/README only, dropped in compact UI lockups.
- UI/site body pairing: Inter or system-ui (pkgdown default is fine); headline accents same rounded family at lighter weight.

## 7. LOCKUPS & REQUIRED ASSET VARIANTS

1. **Master source:** `logo_master.svg` (emblem) + `lockup_h.svg` + `lockup_v.svg` — single source of truth; all PNGs rendered from vectors.
2. **Hex sticker** `man/figures/logo.png` — emblem only, rounded hexagon silhouette, true alpha, 4:5 portrait, 1024 px master (replaces hourglass after owner approval); also 512/256.
3. **Square app icon** — 1024×1024 squircle, full-bleed charcoal field, emblem centered with 8–10 % margin (Shiny app `inst/app/www`, PWA, og fallback).
4. **Favicon/micro set** — `micro.svg` variant: hexagon + rim + gold arc + orb only (no lattice, no beads); rendered 512/192/180/96/64/48/32/16 + `favicon.ico`; **legibility gate at 16 and 32 px**.
5. **Horizontal lockup** — emblem left, `lmmlab` right, baseline-aligned; dark-bg and light-bg versions; used in navbar and README banner; min height where micro detail holds: 24 px (below that: emblem only).
6. **Vertical lockup** — emblem above wordmark, the reference A composition; hero/README top; sizes 1024/768/480.
7. **Monochrome set** — one-color positive (white on charcoal) and negative (`#070b14` on white/periwinkle) for both lockups + micro; no gradients, no glow; must still pass the silhouette test (this is the version print/emboss/terminal-art uses).
8. **README banner** — 1600×420 dark strip `#070b14`: horizontal lockup left, one-line positioner right ("deterministic model selection for longitudinal mixed models") + engine line `mmrm · nlme · lme4 · glmmTMB` as plain typeset chips (per infographic rule: real text only, never model-rendered; no fake stat tables).
9. **Social/og card** — 1200×630, vertical or horizontal lockup on charcoal with teal vignette.
10. **Optional hero render** — a high-key 3D marketing render (Qwen, palette B allowed here as *art*, not as the brand palette) for README top only; all functional assets stay on the vector system.

## 8. PRODUCTION PATH & REFINEMENT GENERATION (if owner wants rasters first)

Final functional assets: hand-built SVG (deterministic, monochrome-safe, favicon-safe). If an approved *raster mood* of the hybrid is wanted before vector work, one Qwen refinement round with this fix-list encoded (never Wan for anything text; ≤5 concurrent Wan calls if used for alternates):

> Paste-ready seed (icon-only, palette A): rounded hexagonal badge, exactly six corners, single thin gold rim #FEC918, charcoal #070b14 interior, no glass sheen; inside: a 3×3 grid of rounded teal #19f5d6 glass tiles with wide dark gutters and graduated brightness, exactly ONE amber-gold #ffb347→#FEC918 tile lit at the upper-right; one smooth gold arc rises from lower-left to that tile, carrying at most two small gold beads, ending in a bright gold node orb floating with a clear dark gap of at least ten percent from the rim; bright saturated premium 3D glass, translucent, rim light; NOT flat vector, NOT minimal primitives; every curve monotone rising; no neural/brain/chat/glassware/hourglass imagery; absolutely NO text, letters, digits.

QC gate for any candidate raster before it enters the system: 32 px LANCZOS probe + 16 px probe, monochrome threshold copy, corner-count probe (6, not 8 — C2 lesson), orb-rim clearance, single gold hero, zero stray glyphs.

## 9. OPEN OWNER CALLS (flagged, not decided here)

1. Final blessing of **palette A** (recommended; zero re-skin) vs A-with-B-hero-art compromise vs full B (triggers hex/favicon/pkgdown re-skin work).
2. Wordmark gold-orb dot: yes/no.
3. Vertex node dots on the hexagon (continuity with current sticker): keep on hero only / drop entirely.
4. Whether to commission the vector rebuild + refinement round (next task) — nothing enters `design/icons/` or `man/figures/` on owner word only.
