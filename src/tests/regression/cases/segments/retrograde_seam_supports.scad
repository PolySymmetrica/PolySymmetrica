/*
 * This file is part of PolySymmetrica.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../polysymmetrica/core/render.scad>
use <../../../../examples/printing/frame-and-faces/frame_face_model.scad>

IR = 20;
SEAM_T = 1.8;

TESTS = [
    ["retrograde_7_4_material_seam_supports", function() poly_antiprism(7, p = 4)]
];

T_MAX = len(TESTS);
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;

assert(T >= 0 && T < T_MAX, str("T out of range: ", T));

module _support_frame(poly) {
    // The two indexed side families are the mirrored {7/4} triangle cases.
    // The material-aware support path must stop each bar at its exposed
    // arrangement interval instead of spanning the complete geometric cut.
    color("darkorange")
        place_on_faces(poly, IR, indices = [2, 9])
            face_seam_supports(
                support_t = SEAM_T,
                top_z = 0,
                boundary_kind = "all",
                include_boundary = false,
                include_foreign = true,
                include_crossings = true,
                support_only = true
            );
}

module _render_test(spec) {
    poly = spec[1]();

    color("gainsboro", 0.22)
        poly_render(poly, IR, triangulate = "auto");

    _support_frame(poly);
    reg_panel_label(spec[0], y = -31, z = -27, size = 2.8);
}

if (REG_LIST) {
    reg_list_tests(
        TESTS,
        render_args = "--projection=o --camera=0,0,0,55,0,25,145 --render"
    );
} else {
    _render_test(TESTS[T]);
}
