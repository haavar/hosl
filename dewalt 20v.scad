/*
 * DeWalt 20V MAX battery interface
 * hosl
 *
 * Tool-side interface for DeWalt 20V MAX slide packs: the pocket a pack slides
 * into, and seats for the two power terminals.
 *
 *   dewalt_20v_negative()      the pack's swept volume: difference() it out of
 *                              a body to get the pocket (rails, latch catch).
 *   dewalt_20v_terminal_cut()  seats for two male blade tabs (B+ / B-) reaching
 *                              down into the pack: stop, clip window, release
 *                              slot, room for the crimp. Same frame and anchors
 *                              as the negative -- call both with one anchor.
 *   dewalt_tab_6_3()           description of the blade tab the seats are for.
 *
 * Geometry reverse-engineered from a third-party dock STEP ("battery dock v7",
 * 2022). Provenance, measurements, verification tooling and a regression
 * fixture are in "dewalt 20v.md" next to this file. Only B+/B- are broken out;
 * many genuine tools also need the middle pins faked (see the notes).
 *
 * Requires BOSL2, which this file includes itself, so use include, not use:
 *
 *   include <hosl/dewalt 20v.scad>
 *
 *   difference() {
 *       cuboid([60, 80, 25], anchor = FRONT + BOTTOM);
 *       dewalt_20v_negative(anchor = "mouth");
 *       dewalt_20v_terminal_cut(blade_depth = 7.5, anchor = "mouth");
 *   }
 *
 * FRAME (what comes out): +Z up, pack's top deck at Z = 0.5 in the "step"
 * frame; -Y is the mouth, the pack seats toward +Y; X is symmetric. Anchor
 * "mouth" = centreline x mating face x entry face: snap it to the front-bottom
 * edge of your body. Constants below are in the measurement frame (Y up, Z
 * along the slide, mouth toward +Z) so each one maps 1:1 to a measured plane;
 * the one rotation lives in _dw20_place().
 */

include <BOSL2/std.scad>

module __end_customizer_options__() { }

// =============================================================================
//  Measured constants -- measurement frame. EXACT = bisected off the dock mesh
//  to ~1e-4 mm. Internal: not meant to be changed by callers.
// =============================================================================

_dw20_rail_half_x      =  25.519;  // EXACT  flange half-width (front part)
_dw20_rail_mid_half_x  =  22.331;  // EXACT  flange half-width behind the step
_dw20_rail_step_z      = -36.028;  // EXACT  flange narrows behind this
_dw20_rail_nose_front  = -47.045;  // EXACT  foot of the 45 deg nose
_dw20_rail_nose_back   = -51.307;  // EXACT  tip of the flange nose
_dw20_rail_floor_y     =  -5.072;  // EXACT  underside of the flange
_dw20_deck_y           =   0.500;  // EXACT  pack's top deck
_dw20_slot_half_x      =  18.069;  // EXACT  neck below the flange
_dw20_slot_floor_y     =  -9.922;  // EXACT  mating face (dock's bottom face)
_dw20_back_stop_z      = -58.010;  // EXACT  pack seats here
_dw20_entry_face_z     =  12.170;  // EXACT  dock's front face

_dw20_flare_back_z     = -26.063;  // EXACT  mouth reliefs (outside the seated pack)
_dw20_flare_front_z    = -15.313;  // EXACT
_dw20_chamfer_start_y  =  -7.215;  // EXACT
_dw20_mouth_ramp_top_z = -18.752;  // EXACT
_dw20_mouth_ramp_end_y =  -6.418;  // EXACT
_dw20_mouth_ramp_slope =   1.8868; // EXACT  dZ per unit drop in Y

_dw20_latch_half_x     =  11.845;  // EXACT  latch catch in the deck
_dw20_latch_top_y      =   5.330;  // EXACT  flat roof
_dw20_latch_back_z     =  -6.473;  // EXACT  foot of the cam ramp
_dw20_latch_face_z     =   0.250;  // EXACT  RETENTION FACE
_dw20_latch_ramp_y0    =   1.377;  // EXACT  ramp leaves the wall
_dw20_latch_ramp_slope =   1.050;  // EXACT  NOT 45 deg -- see notes s4
_dw20_latch_face_top_y =   4.549;  // EXACT  retention face chamfers above
_dw20_latch_face_slope =   1.000;  // EXACT

_dw20_term_x           =  11.498;  // EXACT  B+/B- slot centres at +/- this
_dw20_term_z           = -51.760;  // EXACT  centre of the dock's terminal slots
                                   //        (-55.010 .. -48.510)

// =============================================================================
//  Blade tab
// =============================================================================

// A 6.3 mm male tab made for connector housings: flat blade, shoulder "wings"
// at its root (they stop it), a spring "lance" punched out of the blade near
// the root (it springs into a window and stops it pulling back), crimp barrel
// behind. Defaults measured off the tab used in the Huskie adapter (2026).
//   blade_l          tip -> underside of the wings
//   lance_tip        tip -> free end of the lance (points back toward the barrel)
//   lance_root       tip -> where the lance leaves the blade (start of its window)
//   lance_same_side  lance sticks out on the same side as the crimp barrel
//   body_*           neck + crimped barrel + wire, behind the wings
function dewalt_tab_6_3(
    blade_w = 6.4, blade_t = 0.8, blade_l = 14.0,
    wing_w = 8.0, wing_h = 1.5,
    lance_w = 2.4, lance_tip = 13.6, lance_root = 8.2, lance_out = 1.2,
    lance_same_side = true,
    body_w = 4.5, body_t = 4.0, body_l = 10.0
) = struct_set([], [
    "blade_w", blade_w, "blade_t", blade_t, "blade_l", blade_l,
    "wing_w", wing_w, "wing_h", wing_h,
    "lance_w", lance_w, "lance_tip", lance_tip, "lance_root", lance_root,
    "lance_out", lance_out, "lance_same_side", lance_same_side,
    "body_w", body_w, "body_t", body_t, "body_l", body_l,
]);

// Deepest the blade may reach into the pack with only plain blade below the
// deck (the lance and its window stay in the adapter).
function dewalt_tab_max_depth(tab, margin = 0.5) = struct_val(tab, "lance_root") - margin;

// How far the sprung lance sticks out of the blade at the deck, for a given
// blade_depth: 0 while the lance root stays above the deck, then rising
// linearly from the root toward lance_out at the lance tip.
function dewalt_tab_lance_in_pack(tab, blade_depth) =
    let(r = struct_val(tab, "lance_root"), t = struct_val(tab, "lance_tip"))
    blade_depth <= r ? 0 : struct_val(tab, "lance_out") * (blade_depth - r) / (t - r);

// Height of the pack's top deck above the mating face (the face your body's
// underside sits on): the pocket's ceiling, 10.422.
function dewalt_20v_deck_height() = _dw20_deck_y - _dw20_slot_floor_y;

// Terminal positions relative to the "mouth" anchor: [half-spacing in X,
// distance from the entry face into the body]. The tabs sit at
// [+/-x, distance] from the mouth, on the deck.
function dewalt_20v_terminal_pos() = [_dw20_term_x, _dw20_entry_face_z - _dw20_term_z];

// Height of a tab's wing stop above the deck, for a given blade_depth.
function dewalt_20v_tab_stop(tab = dewalt_tab_6_3(), blade_depth = 7.5) =
    struct_val(tab, "blade_l") - blade_depth;

// =============================================================================
//  Pocket
// =============================================================================

// The pack's swept volume (space it occupies + space it slides through). A
// single closed solid; difference() it out of your body.
//   clearance      added on every face. 0 reproduces the dock, which already
//                  carries DeWalt's running clearance; 0.1-0.2 for FDM slop.
//   front_extend   how far the pocket runs out past the entry face
//   bottom_extend  how far it runs below the mating face
//   entry_chamfer  45 deg lead-in at the entry face (not in the dock; 0 = off)
//   lead_in        the dock's own mouth reliefs
module dewalt_20v_negative(clearance = 0, front_extend = 1.83, bottom_extend = 4.078,
                           entry_chamfer = 1.2, lead_in = true,
                           anchor = "step", spin = 0, orient = UP) {
    c = clearance;
    zf = _dw20_entry_face_z + front_extend;
    yb = _dw20_slot_floor_y - bottom_extend;
    ch = max(entry_chamfer, 0);

    // bounding box in the measurement frame, for attachable()
    lo = [-(_dw20_rail_half_x + c + ch), yb, _dw20_back_stop_z - c];
    hi = [  _dw20_rail_half_x + c + ch,
            max(_dw20_latch_top_y + c, _dw20_deck_y + c + ch), zf];

    _dw20_place(lo, hi, anchor, spin, orient)
        _dw20_negative(c, zf, yb, ch, lead_in);
}

// =============================================================================
//  Terminal seats
// =============================================================================

// Cut for both terminal tabs. Each tab goes in from ABOVE, tip first: the blade
// passes a slot through the deck and reaches blade_depth into the pack; the
// wings land on the slat around the slot (the stop); the lance springs into a
// window beside the slot (the catch). That window runs out through the deck,
// so with the pack out, a small screwdriver pushed up along the blade from the
// pocket presses the lance flat to release the tab.
//   tab          from dewalt_tab_6_3()
//   blade_depth  how far the blade reaches below the pack's deck (DeWalt tools
//                are mostly ~10). Past dewalt_tab_max_depth(tab) the root of
//                the lance goes into the pack too: see max_lance_in_pack.
//   max_lance_in_pack  how far the lance may stick out of the blade at the
//                deck (dewalt_tab_lance_in_pack()). 0 = plain blade only.
//   barrel_out   crimp barrels face away from the centreline (else toward it)
//   body_h       height of the clearance above the wings (barrel + wire);
//                runs out of your body's top if you make it tall
//   clearance    fit clearance on the tab
module dewalt_20v_terminal_cut(tab = dewalt_tab_6_3(), blade_depth = 7.5,
                               max_lance_in_pack = 0,
                               barrel_out = true, body_h = 25, clearance = 0.15,
                               anchor = "step", spin = 0, orient = UP) {
    assert(dewalt_tab_lance_in_pack(tab, blade_depth) <= max_lance_in_pack + 1e-6,
           str("blade_depth ", blade_depth, " puts ",
               dewalt_tab_lance_in_pack(tab, blade_depth),
               " mm of sprung lance into the pack (max_lance_in_pack = ",
               max_lance_in_pack, "); plain blade only up to ",
               dewalt_tab_max_depth(tab)));
    assert(struct_val(tab, "blade_l") - blade_depth > struct_val(tab, "blade_l")
                                                    - struct_val(tab, "lance_tip") + 0.5,
           "blade_depth leaves no slat for the lance to catch on");
    ys = _dw20_deck_y + struct_val(tab, "blade_l") - blade_depth;   // wing stop
    half = max(struct_val(tab, "wing_w"), struct_val(tab, "body_w")) / 2 + 1;
    reach = struct_val(tab, "blade_t") / 2 + struct_val(tab, "body_t") + 1;

    lo = [-(_dw20_term_x + reach), _dw20_deck_y - blade_depth - 1, _dw20_term_z - half];
    hi = [  _dw20_term_x + reach,  ys + body_h,                    _dw20_term_z + half];

    _dw20_place(lo, hi, anchor, spin, orient)
        for (sx = [-1, 1])
            _dw20_terminal(tab, sx * _dw20_term_x, barrel_out ? sx : -sx,
                           ys, blade_depth, body_h, clearance);
}

// =============================================================================
//  Internals
// =============================================================================

// Measurement frame -> emitted Z-up frame: [x, y, z] -> [x, -z, y].
function _dw20_zup(p) = [p[0], -p[2], p[1]];

// Wraps geometry built in the measurement frame: rotates it Z-up and makes it
// attachable with the shared named anchors. The anchors are positions in the
// measurement frame, so every module that uses this lines up with every other
// for the same anchor name, whatever its own bounding box.
module _dw20_place(lo, hi, anchor, spin, orient) {
    cen  = _dw20_zup((lo + hi) / 2);
    size = [hi[0] - lo[0], hi[2] - lo[2], hi[1] - lo[1]];
    a = function(p) _dw20_zup(p) - cen;
    anchors = [
        named_anchor("step",       a([0, 0, 0]),                                              UP),
        named_anchor("mouth",      a([0, _dw20_slot_floor_y, _dw20_entry_face_z]),            DOWN),
        named_anchor("backstop",   a([0, _dw20_slot_floor_y, _dw20_back_stop_z]),             DOWN),
        named_anchor("deck",       a([0, _dw20_deck_y, _dw20_term_z]),                        UP),
        named_anchor("latch-face", a([0, _dw20_deck_y, _dw20_latch_face_z]),                  FRONT),
        named_anchor("terminal-l", a([-_dw20_term_x, _dw20_deck_y, _dw20_term_z]),            UP),
        named_anchor("terminal-r", a([ _dw20_term_x, _dw20_deck_y, _dw20_term_z]),            UP),
    ];
    attachable(anchor, spin, orient, size = size, anchors = anchors) {
        translate(-cen) rot([90, 0, 0]) children();
        union() {}
    }
}

module _dw20_negative(c, zf, yb, ch, lead_in) {
    c45 = c * sqrt(2);
    zb = _dw20_back_stop_z - c;
    xs = _dw20_slot_half_x + c;
    xm = _dw20_rail_mid_half_x + c;
    xr = _dw20_rail_half_x + c;
    yt = _dw20_deck_y + c;

    union() {
        // rail band: narrow nose, 45 deg widening, step out, straight out the front
        _dw20_band([
            [xs, zb],
            [xs, _dw20_rail_nose_back  - c],
            [xm, _dw20_rail_nose_front - c],
            [xm, _dw20_rail_step_z     - c],
            [xr, _dw20_rail_step_z     - c],
            [xr, zf],
        ], _dw20_rail_floor_y - c, yt);

        // lower slot (the pack's neck)
        _dw20_band([
            [xs, zb],
            [xs, _dw20_flare_front_z - c],
            [xr, _dw20_flare_front_z - c],
            [xr, zf],
        ], yb, _dw20_rail_floor_y + c);

        if (lead_in) {
            // 45 deg chamfer along the neck's bottom corners
            cy = _dw20_chamfer_start_y + c45 - c;
            d  = cy - _dw20_slot_floor_y;
            translate([0, 0, _dw20_flare_back_z - c])
                linear_extrude(_dw20_flare_front_z - _dw20_flare_back_z + c)
                    polygon([
                        [-xs, cy], [xs, cy],
                        [xs + d, _dw20_slot_floor_y], [xs + d, yb],
                        [-xs - d, yb], [-xs - d, _dw20_slot_floor_y],
                    ]);
            // ramp easing the neck out to full flange width under the flange
            cm = c * sqrt(1 + _dw20_mouth_ramp_slope ^ 2);
            ey = _dw20_mouth_ramp_end_y - c;
            translate([-xr, 0, 0]) rot([90, 0, 90]) linear_extrude(2 * xr)
                polygon([
                    [_dw20_rail_floor_y + c, _dw20_mouth_ramp_top_z - cm],
                    [_dw20_rail_floor_y + c, _dw20_flare_front_z],
                    [ey,                     _dw20_flare_front_z],
                    [ey, _dw20_mouth_ramp_top_z - cm
                         + _dw20_mouth_ramp_slope * (_dw20_rail_floor_y + c - ey)],
                ]);
        }

        _dw20_latch(c, c45);

        // ADDED: 45 deg lead-in at the entry face; oversized in front of it
        if (ch > 0) {
            yc = (_dw20_deck_y + yb) / 2;
            h0 = _dw20_deck_y - yb;
            translate([0, yc, _dw20_entry_face_z - ch])
                prismoid(size1 = [2 * xr, h0], size2 = [2 * (xr + ch), h0 + ch],
                         h = ch, shift = [0, ch / 2], anchor = BOTTOM);
            if (zf > _dw20_entry_face_z)
                translate([0, yc + ch / 2, (_dw20_entry_face_z + zf) / 2])
                    cuboid([2 * (xr + ch), h0 + ch, zf - _dw20_entry_face_z]);
        }
    }
}

// Latch catch: 1.050-slope cam ramp at the back, retention face at the front.
// Profile drawn in (Y, Z), extruded along X. Rooted at the flange floor so it
// is embedded in the rail band, not just touching it.
module _dw20_latch(c, c45) {
    cr = c * sqrt(1 + _dw20_latch_ramp_slope ^ 2);
    zback = _dw20_latch_back_z - c;
    zface = _dw20_latch_face_z + c;
    ytop  = _dw20_latch_top_y + c;
    ry0 = _dw20_latch_ramp_y0 + (cr - c) / _dw20_latch_ramp_slope;
    fy0 = _dw20_latch_face_top_y + (c45 - c);
    z_ramp_top = _dw20_latch_back_z - cr + _dw20_latch_ramp_slope * (ytop - _dw20_latch_ramp_y0);
    z_face_top = _dw20_latch_face_z + c45 - _dw20_latch_face_slope * (ytop - _dw20_latch_face_top_y);
    translate([-_dw20_latch_half_x - c, 0, 0]) rot([90, 0, 90])
        linear_extrude(2 * (_dw20_latch_half_x + c))
            polygon([
                [_dw20_rail_floor_y, zback], [_dw20_rail_floor_y, zface],
                [fy0, zface], [ytop, z_face_top],
                [ytop, z_ramp_top], [ry0, zback],
            ]);
}

// One terminal seat, measurement frame: blade thickness along X, blade width
// along Z (the slide axis), Y up. s = side the crimp barrel faces (+1 = +X).
module _dw20_terminal(tab, x0, s, ys, depth, body_h, c) {
    v = function(k) struct_val(tab, k);
    t  = v("blade_t");
    ls = v("lance_same_side") ? s : -s;           // side the lance sticks out
    yl = ys - (v("blade_l") - v("lance_tip"));    // lance tip = window's top edge
    yd = _dw20_deck_y;

    // box from x-offsets a..b off the blade centre (on side `side`), y0..y1,
    // z half-width hz
    module box(side, a, b, y0, y1, hz)
        translate([x0 + side * (a + b) / 2, (y0 + y1) / 2, _dw20_term_z])
            cube([abs(b - a), y1 - y0, 2 * hz], center = true);

    union() {
        // blade slot through the slat, and on down into the pack
        box(1, -t / 2 - c, t / 2 + c, yd - depth - 1, ys + 0.01, v("blade_w") / 2 + c);
        // lance window + release slot: beside the blade on the lance side,
        // from below the deck up to the lance tip (its top edge is the catch)
        box(ls, t / 2 - 0.01, t / 2 + v("lance_out") + 0.3,
            yd - 1, yl, v("lance_w") / 2 + 0.4);
        // above the stop: wings, then neck + barrel + wire on the barrel side,
        // and room for the sprung lance on the way in
        box(1, -t / 2 - c - 0.1, t / 2 + c + 0.1, ys, ys + body_h, v("wing_w") / 2 + c + 0.15);
        box(s, -t / 2 - c, t / 2 + v("body_t") + c, ys, ys + body_h, v("body_w") / 2 + c);
        box(ls, t / 2 - 0.01, t / 2 + v("lance_out") + 0.3,
            ys - 0.01, ys + body_h, v("lance_w") / 2 + 0.4);
    }
}

// Extrude a plan-view (X, Z) half-profile, mirrored about X = 0, between two Y.
module _dw20_band(half_profile, y0, y1) {
    pts = concat(half_profile,
                 [for (i = [len(half_profile) - 1 : -1 : 0])
                     [-half_profile[i][0], half_profile[i][1]]]);
    translate([0, y0, 0]) rot([-90, 0, 0]) linear_extrude(y1 - y0)
        polygon([for (p = pts) [p[0], -p[1]]]);
}

// No top-level geometry below this line: include executes the file, so any
// would land in every model that includes it.
