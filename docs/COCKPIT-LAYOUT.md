# Cockpit layout — generic 46 ft cruising catamaran

Scale illustration for the simulation. It is not a production boat, it is not a lines plan, and it is not for navigation.

The on-screen name is the pair from `godot/scripts/boat_spec.gd`:

- EN: 46 ft cruising catamaran (generic illustration)
- FR: Catamaran de croisière 46 pieds (illustration générique)

No builder, brand, or production-model name is used. The mesh is built at load by `godot/scripts/boat_mesh.gd` (flat `StandardMaterial3D` colours, no texture): two slender hulls, a bridgedeck and coachroof, an open cockpit well, two trampolines, a mast, a boom, a sail, rudders and stub keels. Anchors stay in `godot/scripts/cockpit_layout.gd`. Axes: **-Z is the bow**, **+X is starboard**, **Y is up**, waterline **Y = 0**.

The silhouette is generic on purpose: raked stem, transom stern, one plain coachroof band, cockpit aft of the cabin, no hard top over the helm, no logo and no decal. The only on-screen words are the generic EN/FR name already required on the instrument panel.

Published figures are only the LOA, beam, and draft already in `boat_spec.gd` and [`POLAR_SOURCES.md`](POLAR_SOURCES.md). LWL, displacement, and sail area stay in that file. This mesh does not use them and does not claim the triangle matches the published sail area.

`Origin_Seated` is the default XR origin (PICO-10). Its Y is the existing design value 1.25 m, not a measured eye height. Local OpenXR puts the tracked head on that node. `Origin_Standing` is selected only when `CockpitLayout.USE_STANDING_ORIGIN` is true or the environment variable `BMSAIL_STANDING_ORIGIN` is `1`. The in-headset control is PICO-51 and is not in this scene.

The desktop fallback camera stays a child of that origin at local `(0, 1.6, 0)` with `far` 3000. That offset is the existing desktop value. It is not the seated eye-height estimate below. The headless self-test places a camera the same way and checks that `Sail_View_Target` is inside the frustum.

| Item | Value | Status | Source or basis |
|---|---|---|---|
| LOA | 13.9 m | published | `BoatSpec.LOA_M`. [`POLAR_SOURCES.md`](POLAR_SOURCES.md), retrieved 2026-12-06. Hull length. |
| Beam | 7.35 m | published | `BoatSpec.BEAM_M`. Same file. Outer width of the bridgedeck and of the two hulls together. |
| Draft (hull bottom) | 1.65 m | published | `BoatSpec.DRAFT_M`. Same file. Bottom of each hull box. Not a hydrostatics model. |
| Seat height above sole | 0.415 m | estimate | Midpoint, to the millimetre, of NASA OCHMO-HB-004 Rev A Table 1 "Popliteal Height, Sitting" / "Height of seat pan": 33.0 cm to 50.0 cm. Read 2026-12-07. [Handbook PDF](https://www.nasa.gov/wp-content/uploads/2023/12/ochmo-hb-004-rev-a-dec2023.pdf). Not a percentile. Not a boat measurement. Microgravity footnotes 2 and 3 are not applied. |
| Seated eye height above the seat | 0.777 m | estimate | Midpoint of Table 1 "Eye Height, Sitting" / "Placement of panels to be within line-of-sight": 66.5 cm to 88.9 cm. Same page and date. Applied as height above the seat surface. A floor-to-eye reading of that range would sit inside the seat-pan range on the same table. |
| Seated eye height above the sole | 1.192 m | estimate | Sum of the two midpoints above (0.415 + 0.777). Not a handbook row. |
| Standing head above the seated eye | 0.40 m | estimate | ESTIMATE (layout choice, no source). OCHMO-TB-049 (read 2026-12-07) and the handbook table do not print a standing eye height. [Brief PDF](https://www.nasa.gov/wp-content/uploads/2025/07/ochmo-tb-049-anthropometrics.pdf). |
| Standing eye height above the sole | 1.592 m | estimate | Seated eye height above the sole plus 0.40 m. Not a published standing eye height. |
| Origin_Seated | (0, 1.25, 3.6) m | estimate | Y is the existing PICO-10 design value, not a measurement (`godot/scripts/xr_boot.gd`). Z is the cockpit station below. X is the centreline. |
| Origin_Standing | (0, 1.65, 3.6) m | estimate | Seated origin plus the 0.40 m raise. Same X and Z. |
| Desktop camera local offset | (0, 1.6, 0) m | estimate | Existing PICO-10 desktop fallback in `main.gd`. Not a measured eye height. Not changed here. |
| Cockpit station, aft of midships | 3.6 m | estimate | ESTIMATE (layout choice, no source). The helm Z used before this scene. |
| Helm forward of the seated station | 0.610 m | estimate | Midpoint of Table 1 "Buttock-Knee Length, Sitting" / "Placement of panels in front of subject": 52.1 cm to 69.9 cm. Same page and date. Used as the distance from the seated station to the wheel and the panel. |
| Helm height above the sole | 0.95 m | estimate | ESTIMATE (layout choice, no source). Table 1 knee height (45.5 cm to 63.5 cm, "Height of panels in front of subject") was read and was not used: that row is knee height, not a wheel centre. |
| Cockpit sole, top | 1.225 m | estimate | Bridgedeck top 1.175 m plus pad thickness 0.05 m. |
| Hull width | 1.24 m | estimate | ESTIMATE (layout choice, no source). Diameter of the previous primitive hull (radius 0.62 m). Not a published hull beam. |
| Bridgedeck centre above the waterline | 1.05 m | estimate | ESTIMATE (layout choice, no source). Previous grey-box deck. |
| Bridgedeck thickness | 0.25 m | estimate | ESTIMATE (layout choice, no source). Previous grey-box deck. |
| Bridgedeck top above the waterline | 1.175 m | estimate | Centre 1.05 m plus half of 0.25 m. |
| Bridgedeck length | 0.62 × LOA | estimate | ESTIMATE (layout choice, no source). Centred at Z = 0.4 m. |
| Cockpit pad thickness | 0.05 m | estimate | ESTIMATE (layout choice, no source). |
| Cockpit floor length | 3.6 m | estimate | ESTIMATE (layout choice, no source). Centred on the seated station. |
| Cockpit side inset | 1.1 m each side | estimate | ESTIMATE (layout choice, no source). Floor width is beam minus twice this inset. |
| Seat pan width | 0.390 m | estimate | Midpoint of Table 1 "Hip Breadth, Sitting" / "Width of seat pan": 31.5 cm to 46.5 cm. Same page and date. |
| Seat pan length | 0.497 m | estimate | Midpoint of Table 1 "Buttock-Popliteal Length, Sitting" / "Length of seat pan": 42.2 cm to 57.2 cm. Same page and date. |
| Seat cushion thickness | 0.05 m | estimate | ESTIMATE (layout choice, no source). The pan top stays at the seat height above the sole. Four thin legs leave the centre clear. |
| Wheel diameter | 0.56 m | estimate | ESTIMATE (layout choice, no source). |
| Wheel thickness | 0.08 m | estimate | ESTIMATE (layout choice, no source). |
| Pedestal width | 0.12 m | estimate | ESTIMATE (layout choice, no source). |
| Instrument panel above the wheel centre | 0.28 m | estimate | ESTIMATE (layout choice, no source). |
| Instrument panel size | 1.20 m × 0.40 m × 0.05 m | estimate | ESTIMATE (layout choice, no source). |
| Mast station | Z = -1.4 m | estimate | ESTIMATE (layout choice, no source). Forward of midships. Previous primitive. |
| Mast height | 18 m | estimate | ESTIMATE (layout choice, no source). Carried from the previous grey box so the sail-view target at 4.5 m stays on the spar. Base on the bridgedeck top. Not a measured spar and not a published figure. |
| Mast thickness | 0.16 m | estimate | ESTIMATE (layout choice, no source). |
| Boom height | 3.0 m | estimate | ESTIMATE (layout choice, no source). Previous primitive. |
| Boom thickness | 0.12 m | estimate | ESTIMATE (layout choice, no source). |
| Sail luff | 15 m | estimate | ESTIMATE (layout choice, no source). Previous primitive triangle. Not the published sail area. |
| Sail foot | 6 m | estimate | ESTIMATE (layout choice, no source). Previous primitive. |
| Sail view target | (0, 4.5, -1.4) m | estimate | ESTIMATE (layout choice, no source). A point on the mast and on the sail luff (luff runs from the boom at 3.0 m up 15 m). The self-test checks it against the desktop frustum. |
| Cabin height | 1.0 m | estimate | ESTIMATE (layout choice, no source). Plain box on the bridgedeck. Not a coachroof copy. |
| Cabin side inset | 1.0 m each side | estimate | ESTIMATE (layout choice, no source). |
| Cabin length | 0.34 × LOA | estimate | ESTIMATE (layout choice, no source). Centre at Z = -1.2 m. |
| Leg thickness | 0.04 m | estimate | ESTIMATE (layout choice, no source). |
| Canoe-body draft | 1.15 m | estimate | ESTIMATE (layout choice, no source). Bottom of the hull shell. The stub keel continues down to the published draft. Not a published lines draft. |
| Stem rake | 1.15 m | estimate | ESTIMATE (layout choice, no source). Aft shift of the keel in the entry, below 65% of the section depth. The sheer stays on the station. The bow rakes. Not a vertical stem and not a builder profile. |
| Transom breadth | 0.70 × hull half-breadth | estimate | ESTIMATE (layout choice, no source). The stern is a transom, not a point. |
| Widest hull station | 0.45 bow to stern | estimate | ESTIMATE (layout choice, no source). Not a published prismatic coefficient. |
| Entry fullness | 1.55 | estimate | ESTIMATE (layout choice, no source). Unitless. Higher is finer. Not a published lines coefficient. |
| Forefoot station | 0.24 | estimate | ESTIMATE (layout choice, no source). Rocker has faded by this station (bow = 0, stern = 1). |
| Forefoot rise | 1.35 | estimate | ESTIMATE (layout choice, no source). Unitless. How quickly the forefoot rises toward the stem. |
| Stern rocker station | 0.82 | estimate | ESTIMATE (layout choice, no source). Stern rocker starts here. |
| Transom rocker | 0.22 | estimate | ESTIMATE (layout choice, no source). Fraction of canoe-body depth the keel has risen at the transom. |
| Rake fade station | 0.30 | estimate | ESTIMATE (layout choice, no source). Stem rake has faded by this station. |
| Stub keel | chord 1.10 m, thickness 0.10 m, station 0.50, tip 0.64 × chord | estimate | ESTIMATE (layout choice, no source). Tip at the published draft. Root pushed 0.04 m into the shell so the fin meets the canoe body. Not a copied keel plan. |
| Rudder | chord 0.42 m, thickness 0.06 m, station 0.93, tip 0.60 × chord | estimate | ESTIMATE (layout choice, no source). Same draft as the stub keel. Not a copied blade plan. |
| Trampolines | sag 0.08 m, centre gap 0.20 m, bow inset 0.70 m | estimate | ESTIMATE (layout choice, no source). Two nets forward of the bridgedeck. Not a measured cloth. |
| Cockpit coaming | height 0.32 m, thickness 0.08 m | estimate | ESTIMATE (layout choice, no source). Port, starboard and forward only. The aft end is open. No hard top. |
| Coachroof band | height 0.28 m, 0.38 m above the deck, 0.012 m proud | estimate | ESTIMATE (layout choice, no source). One plain band. Not a window grid. |
| Coachroof rake | 0.55 m | estimate | ESTIMATE (layout choice, no source). Front face leans aft from the deck to the roof. The cabin uses the existing cabin length, inset and height. |
| Masthead fraction | 0.55 | estimate | ESTIMATE (layout choice, no source). Head thickness / base thickness. The 18 m mast height is not a published figure. |
| Boom tip fraction | 0.62 | estimate | ESTIMATE (layout choice, no source). Tip thickness / root thickness. |
| Sail camber | 0.35 m | estimate | ESTIMATE (layout choice, no source). Lateral belly of the mainsail triangle. Not the published sail area. |
| Wheel inner fraction | 0.72 | estimate | ESTIMATE (layout choice, no source). Inner radius / outer radius. Outer diameter stays 0.56 m. |

Helm world position from the rows above: Y = 1.225 + 0.95 = 2.175 m, Z = 3.6 − 0.610 = 2.990 m, X = 0.

## Top view

Bow is up. Port is left. The outer rectangle is LOA by beam. The drawing is schematic.

```
                 bow (-Z)
                    ^
        hull tip          hull tip      stems stay apart; rake is in profile
   +----+                 +----+
   |    \____ trampoline ____/    |
   |           [ cabin ]          |   cabin centre Z = -1.2 m, one plain band
   |             mast             |   mast Z = -1.4 m
   |        sail view target      |
   |         open cockpit         |   no hard top; well is aft
   |           [ panel ]          |
   |           (wheel)            |   helm Z = 2.990 m
   |           (seat)             |   seated / standing Z = 3.6 m
   +----+                 +----+
        transom           transom
                    v
                stern (+Z)
            length = LOA = 13.9 m
     outer width at midships = beam = 7.35 m
```

`Hull_Port` is the port hull centre (−X). `Hull_Starboard` is +X. `Bridgedeck` is the deck-box centre. `Origin_Seated` and `Origin_Standing` share the seat's X and Z.

## Cockpit props (PICO-22)

Home-made props in `godot/scripts/cockpit_props.gd`, parented under the existing anchors. The wheel ring and the pedestal stay the ones built by `boat_mesh.gd`. New lengths below are estimates, not builder plans.

| Item | Value | Status | Source or basis |
|---|---|---|---|
| Helm spokes | 6 | estimate | layout choice, no source |
| Spoke width | 0.028 m | estimate | layout choice, no source |
| Hub radius | 0.045 m | estimate | layout choice, no source |
| Winch radius | 0.07 m | estimate | layout choice, no source |
| Winch height | 0.12 m | estimate | layout choice, no source |
| Cleat length | 0.16 m | estimate | layout choice, no source |
| Cleat width | 0.035 m | estimate | layout choice, no source |
| Cleat height | 0.03 m | estimate | layout choice, no source |
| Side bench width | 0.42 m | estimate | layout choice, no source |
| Side bench depth | 1.15 m | estimate | layout choice, no source |
| Bench cushion thickness | 0.06 m | estimate | layout choice, no source |
| Cockpit table width | 0.55 m | estimate | layout choice, no source |
| Cockpit table depth | 0.40 m | estimate | layout choice, no source |
| Cockpit table thickness | 0.03 m | estimate | layout choice, no source |
| Cockpit table height above sole | 0.62 m | estimate | layout choice, no source |
| Companionway step width | 0.50 m | estimate | layout choice, no source |
| Companionway step depth | 0.28 m | estimate | layout choice, no source |
| Companionway step height | 0.16 m | estimate | layout choice, no source |
| Instrument pod width | 0.36 m | estimate | layout choice, no source |
| Instrument pod height | 0.16 m | estimate | layout choice, no source |
| Instrument pod depth | 0.04 m | estimate | layout choice, no source |

The instrument pod is blank. It shows no reading. Its top stays at or below the existing panel top, so it does not raise the panel.
