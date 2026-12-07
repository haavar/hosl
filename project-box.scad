/*
 * Parametric Project Box Library
 * hosl
 *
 * A two-part project enclosure with a friction-fit lid and corner screw posts.
 * The lid screws thread into heat-set inserts, or straight into the printed
 * plastic for quick boxes that won't be opened much.
 *
 * Requires BOSL2: https://github.com/BelfrySCAD/BOSL2 (bundled via include
 * below, so the consumer doesn't need to include it separately).
 *
 * Usage:
 *   include <hosl/project-box.scad>
 *
 *   projectBox(85, 125, 30) {
 *       projectBoxTop();
 *       translate([100, 0, 0])
 *       projectBoxBottom();
 *   }
 *
 *   // quick box: M3x12 screws straight into the plastic, no inserts
 *   projectBox(85, 125, 30, screw=selfTapScrew("M3", l=12)) { ... }
 *
 * Main setup module
 *
 * Arguments:
 *  - x, y:            Inner footprint dimensions in mm
 *  - z:               Total inner height (body + lid combined)
 *  - lid_z:           Height of the lid
 *  - side_thickness:  Wall thickness on all four sides
 *  - floor_thickness: Thickness of the top and bottom faces
 *  - lip_w:           Width of the friction-fit lip
 *  - lip_h:           Height of the friction-fit lip
 *  - lip_play:        Clearance between the lid lip and the body groove
 *  - gasket_w:        Lid groove width for a press-fit sealing cord (0 = no cord)
 *  - gasket_gap:      Space left under the lip for the compressed cord
 *  - screw:           Lid screw and what it threads into, from insertScrew()
 *                     or selfTapScrew() (see Screws below). Default: an
 *                     M3x10 socket head into a 4.2 x 7 mm insert hole. The
 *                     corner posts wrap a side_thickness wall around the
 *                     hole the screw threads into.
 *  - fn:              Circle resolution
 *
 */

include <BOSL2/std.scad>
include <BOSL2/screws.scad>


module projectBox(
    x,
    y,
    z,
    lid_z          = 4,
    side_thickness = 2.8,
    floor_thickness = 3,
    lip_w          = 1.2,
    lip_h          = 2,
    lip_play       = 0.3,
    gasket_w       = 0,
    gasket_gap     = 0,
    screw          = insertScrew(),
    fn             = 100
) {
    // assignments run before statements in OpenSCAD, so the screw is checked
    // here rather than with assert() statements
    s    = _check_screw(screw, "projectBox");
    grip = lid_z + floor_thickness - struct_val(s, "head_h");  // lid material under the head
    fit  = _screw_fit(s, grip, "projectBox lid screws");
    _screw_report(fit, "projectBox lid screws", z - lid_z + floor_thickness);

    $pb_x         = x;
    $pb_y         = y;
    $pb_z         = z;
    $pb_lid_z     = lid_z;
    $pb_side_t    = side_thickness;
    $pb_floor_t   = floor_thickness;
    $pb_inner_rounding  = 1;
    $pb_lip_w     = lip_w;
    $pb_lip_h     = lip_h;
    $pb_lip_play  = lip_play;
    $pb_gasket_w  = gasket_w;
    $pb_gasket_gap = gasket_gap;
    $pb_screw     = fit;
    $pb_post_d    = _screw_receiver_d(fit);
    $fn           = fn;
    children();
}


module projectBoxTop() {
    color("DarkCyan") 
        difference() {
            _box(x=$pb_x, y=$pb_y, z=$pb_lid_z, wallThickness=$pb_side_t , pegD=$pb_post_d);
           
            groove_w = max($pb_lip_w + $pb_lip_play, $pb_gasket_w);
            groove_h = $pb_lip_h + max($pb_lip_play, $pb_gasket_gap);
            // 0.01 past the rim's face, so preview doesn't show the two fighting
            translate([0, 0, $pb_lid_z - groove_h / 2 + 0.005])
                _lip(rect([groove_w, groove_h + 0.01]));
            
            // screw holes: head recess flush with the top face, clearance
            // hole down through the corner post
            play = struct_val($pb_screw, "play");
            xcopies(n=2, spacing=$pb_x-$pb_post_d) ycopies(n=2, spacing=$pb_y-$pb_post_d)
                down($pb_floor_t)
                    screw_hole(struct_val($pb_screw, "spec"), head=struct_val($pb_screw, "head"),
                               l=$pb_lid_z + $pb_floor_t + 1,
                               hole_oversize=play, head_oversize=play,
                               anchor="head_top", orient=DOWN);
        }
    children();
}

module projectBoxBottom() {
    color("steelblue") 
        difference() {
            _box(x=$pb_x, y=$pb_y, z=$pb_z-$pb_lid_z, pegD=$pb_post_d);
            // holes the lid screws thread into
            xcopies(n=2, spacing=$pb_x-$pb_post_d) ycopies(n=2, spacing=$pb_y-$pb_post_d)
                translate([0,0,$pb_z-$pb_lid_z]) _screw_receiver($pb_screw);
        }
    color("orange") translate([0, 0, $pb_z-$pb_lid_z + $pb_lip_h/2]) _lip(rect([$pb_lip_w, $pb_lip_h]));
    children();
}

/*
 * Screws
 *
 * A screw is a BOSL2 struct describing the screw and the hole it threads
 * into. Make one with insertScrew() or selfTapScrew() and pass it to
 * projectBox() or pegs() as screw=. Both take:
 *  - spec:  BOSL2 screw spec ("M3", "M2.5", "#4-40", ...)
 *  - l:     Length (under the head; overall for flat heads). projectBox and
 *           pegs warn when it's too short, or too long for the insert hole.
 *  - head:  BOSL2 head type ("socket", "button", "pan", "flat", ...).
 *           projectBox recesses the head flush with the lid's top face.
 *  - play:  Extra diameter for the clearance and head holes in the lid
 *
 * insertScrew(spec="M3", l=10, head="socket", insert_d=4.2, insert_l=7, play=0.5)
 *   Threads into a heat-set insert.
 *    - insert_d:  Insert hole diameter
 *    - insert_l:  Insert hole depth
 *
 * selfTapScrew(spec="M3", l=10, head="socket", tap_d, play=0.5)
 *   Threads straight into the plastic, for boxes that won't be opened much.
 *   The hole is Thomas Sanladerer's "self-forming thread": a bore a little
 *   larger than the screw with three rounded ridges sticking in, which the
 *   screw forms its thread into. The plastic it pushes aside goes into the
 *   gaps between the ridges instead of stretching the whole wall. The hole
 *   is as deep as the screw reaches plus 1 mm, with a 45° lead-in at the top.
 *    - tap_d:  Diameter across the ridge tips. Default: 0.2 mm inside the
 *              screw's minor diameter, to the nearest 0.05 (2.2 mm for M3,
 *              1.3 mm for M2). screw-test.scad prints a range to pick from.
 *
 * screwReceiver(screw, grip=0)
 *   The hole a screw threads into, with its top at the origin, for cutting
 *   your own mounting points with difference(). grip is the thickness under
 *   the screw head; a self-tap hole goes 1 mm past where the screw ends.
 *
 * Examples:
 *
 *      // M3x10 socket heads into 4.2 x 7 mm insert holes (the default)
 *      projectBox(85, 125, 30) { ... }
 *
 *      // M3x12 straight into the plastic, no inserts
 *      projectBox(85, 125, 30, screw=selfTapScrew("M3", l=12)) { ... }
 *
 *      // the same, with the ridges sticking in less, for a printer that
 *      // prints holes small
 *      projectBox(85, 125, 30, screw=selfTapScrew("M3", l=12, tap_d=2.3)) { ... }
 *
 *      // M2.5 button heads into short inserts, kept in a variable
 *      lid_screw = insertScrew("M2.5", l=10, head="button", insert_d=3.6, insert_l=5);
 *      projectBox(85, 125, 30, screw=lid_screw) { ... }
 */
function insertScrew(spec="M3", l=10, head="socket", insert_d=4.2, insert_l=7, play=0.5) =
    _screw(spec, l, head, play, ["mount", "insert", "hole_d", insert_d, "hole_l", insert_l]);

function selfTapScrew(spec="M3", l=10, head="socket", tap_d, play=0.5) =
    let(
        info  = screw_info(spec),
        d     = struct_val(info, "diameter"),
        minor = d - 1.22687 * struct_val(info, "pitch")  // basic minor diameter of the thread
    )
    // hole depth depends on what the screw fastens, so _screw_fit sets hole_l
    _screw(spec, l, head, play, [
        "mount",     "self_tap",
        "hole_d",    default(tap_d, round((minor - 0.2) * 20) / 20),  // across the ridge tips
        "bore_d",    d + 0.2,
        "lead_in_d", d + 1
    ]);

function _screw(spec, l, head, play, mount) =
    let(
        info   = screw_info(spec, head),
        // flat head lengths are overall, so measure from the top face
        head_h = starts_with(head, "flat") ? 0 : default(struct_val(info, "head_height"), 0)
    )
    struct_set(struct_set([], ["spec", spec, "l", l, "head", head, "play", play,
                                "d", struct_val(info, "diameter"), "head_h", head_h]),
               mount);

// Returns s unchanged, or fails if it isn't a screw from insertScrew() or
// selfTapScrew()
function _check_screw(s, who) =
    assert(is_struct(s) && in_list(struct_val(s, "mount"), ["insert", "self_tap"]),
           str(who, " screw must come from insertScrew() or selfTapScrew()"))
    s;

// Fits a screw to what it clamps, where grip is the material under its head.
// Adds "grip", "engage" (how far it reaches past the grip) and, for self-tap
// screws, "hole_l": 1 mm past the tip so the screw doesn't bottom out.
function _screw_fit(s, grip, label) =
    let(
        self_tap = struct_val(s, "mount") == "self_tap",
        engage   = struct_val(s, "l") - grip
    )
    assert(!self_tap || engage > 0,
           str(label, " are too short to reach anything; l must be more than ", grip))
    struct_set(s, ["grip", grip, "engage", engage,
                   "hole_l", self_tap ? engage + 1 : struct_val(s, "hole_l")]);

// Echoes how a fitted screw sits, and warns when it's too short or too long.
// max_l is how much material there is under the top of the hole.
module _screw_report(s, label, max_l) {
    self_tap = struct_val(s, "mount") == "self_tap";
    d        = struct_val(s, "d");
    grip     = struct_val(s, "grip");
    engage   = struct_val(s, "engage");
    hole_d   = struct_val(s, "hole_d");
    hole_l   = struct_val(s, "hole_l");
    echo(str(label, ": ", struct_val(s, "spec"), " ", struct_val(s, "head"), " x ", struct_val(s, "l"),
             ", ", grip, " mm grip, ", engage, " mm threaded in, ",
             self_tap ? str("3-ridge hole ", round(hole_d * 100) / 100, " mm across the ridges in a ",
                            struct_val(s, "bore_d"), " mm bore")
                      : str("insert hole ", hole_d, " mm"),
             ", ", hole_l, " mm deep"));
    if (engage <= 0)
        echo(str("WARNING: ", label, " are too short to reach anything; need more than ",
                 grip, " mm"));
    else if (self_tap && engage < 2 * d)
        echo(str("WARNING: ", label, " only reach ", engage, " mm into the plastic; ",
                 "aim for ", 2 * d, " mm (2x diameter) or more"));
    else if (!self_tap && engage > hole_l)
        echo(str("WARNING: ", label, " reach ", engage, " mm in but the insert hole is only ",
                 hole_l, " mm deep"));
    if (hole_l >= max_l)
        echo(str("WARNING: ", label, " holes are ", hole_l, " mm deep but there's only ",
                 max_l, " mm of material"));
}

// Widest point of the hole a screw threads into
function _screw_receiver_d(s) =
    struct_val(s, "mount") == "insert" ? struct_val(s, "hole_d") : struct_val(s, "lead_in_d");

module screwReceiver(screw, grip=0) {
    _screw_receiver(_screw_fit(_check_screw(screw, "screwReceiver"), grip, "screwReceiver screws"));
}

// Hole a screw threads into, with its top at the origin: a heat insert hole,
// or a three-ridge self-tap hole (see selfTapScrew). Each ridge is the edge
// of a round knob as wide as the screw, so the tips are rounded and the gaps
// between ridges stay wide enough for the nozzle to follow. The 45° lead-in
// out to 1 mm over the screw size chamfers the tops of the ridges, which
// centers the screw tip and leaves room for the plastic the first threads
// push up, so it doesn't lift the lid or board.
module _screw_receiver(s) {
    hole_d = struct_val(s, "hole_d");
    hole_l = struct_val(s, "hole_l");
    if (struct_val(s, "mount") == "insert")
        cylinder(d=hole_d, h=hole_l, anchor=TOP);
    else {
        ridge_r   = struct_val(s, "d") / 2;
        lead_in_d = struct_val(s, "lead_in_d");
        difference() {
            cyl(d=struct_val(s, "bore_d"), h=hole_l, anchor=TOP);
            zrot_copies(n=3, r=hole_d / 2 + ridge_r)
                up(1) cyl(r=ridge_r, h=hole_l + 2, anchor=TOP);
        }
        if (lead_in_d > hole_d)
            up(0.01)
                cyl(d1=hole_d, d2=lead_in_d + 0.02, h=(lead_in_d - hole_d) / 2 + 0.01, anchor=TOP);
    }
}

module _lip(profile) {


    path = turtle([
       
        "move", $pb_x/2 - $pb_inner_rounding - $pb_side_t/2 - $pb_post_d, 
        "arcleft", $pb_inner_rounding, 90,
        "move", $pb_side_t/2 -$pb_inner_rounding + $pb_post_d/2,
        "arcright", $pb_post_d/2+$pb_side_t/2, 90,
        "move", $pb_side_t/2 -$pb_inner_rounding + $pb_post_d/2,
        "arcleft", $pb_inner_rounding, 90,
        "move", $pb_y/2 -$pb_inner_rounding - $pb_side_t/2 - $pb_post_d
    ]);
    
    // the 0.001 is to close a gap that I think comes from a rounding error
    xflip_copy() yflip_copy() 
            translate([-0.001, -($pb_y+$pb_side_t)/2+0.001, 0]) 
               path_sweep(profile, path);

}


module _box(x, y, z, wallThickness=$pb_side_t, floorThickness=$pb_floor_t, pegD, innerRounding=$pb_inner_rounding) {
        outerR=pegD/2+wallThickness;
        
        union() {
            // main box
            difference() {
                translate([0,0,-floorThickness]) cuboid([x+wallThickness*2, y+wallThickness*2, z+floorThickness], rounding=outerR, edges="Z", anchor=BOTTOM);
                cuboid([x, y, z+0.01], rounding=outerR, edges="Z", anchor=BOTTOM);

            }          
            // corner bracket
            // mirror copy creates the rounded corner on the other side, the flip_copy creates the 4 corners
            bracketDimmenstion=pegD+wallThickness;
           linear_extrude(z)
                xflip_copy() yflip_copy() translate([-x/2+bracketDimmenstion/2,y/2-bracketDimmenstion/2,0]) 
                    mirror_copy([1,1,0]) rect([bracketDimmenstion, bracketDimmenstion], rounding=[-innerRounding, outerR, 0, outerR]);

        }
}

/*
 * Four mounting pegs for a PCB or circuit board.
 *
 * Places pegs at the four corners of a rectangle matching the board's
 * hole spacing. Each peg has a blind hole for the board's screws: a heat-set
 * insert hole, or a three-ridge hole the screw threads straight into. Works
 * independently of projectBox.
 *
 * Arguments:
 *  - x, y:     Center-to-center spacing of the mounting holes in mm
 *  - d:        Outer diameter of each peg
 *  - h:        Height of each peg
 *  - screw:    Board screw and what it threads into, from insertScrew() or
 *              selfTapScrew() (see Screws above). Default: M2x6 into a
 *              2.9 x 5 mm insert hole.
 *  - board_t:  Thickness of the board under the screw heads. Sets how far
 *              the screws reach into the pegs, and so the self-tap hole depth.
 *  - board:    Optional [x, y, z] dimensions of the board. When provided,
 *              a transparent preview of the board is shown above the pegs
 *              in preview renders (not included in final output).
 *
 * Examples:
 *
 *      // 38x51mm board (e.g. Arduino Nano), with board preview
 *      pegs(31.8, 44.5, board=[38.1, 50.8, 10]);
 *
 *      // the same, with M2x6 screws straight into the pegs, no inserts
 *      pegs(31.8, 44.5, board=[38.1, 50.8, 10], screw=selfTapScrew("M2", l=6));
 */
module pegs(x, y, d=5, x_offset=0, y_offset=0, h=6,
            screw=insertScrew("M2", l=6, insert_d=2.9, insert_l=5), board_t=1.6, board=[]) {
    fit = _screw_fit(_check_screw(screw, "pegs"), board_t, "peg screws");
    _screw_report(fit, "peg screws", h);

    if (len(board) == 3)
        translate([0, 0, h])
            %cuboid(board, anchor=BOTTOM);

    translate([x_offset, y_offset, 0]) grid_copies(spacing=[x, y])
        difference() {
            cylinder(d=d, h=h);
            up(h) _screw_receiver(fit);
        }
}
