/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../polysymmetrica/core/render.scad>
use <../../../../examples/printing/frame-and-faces/frame_face_model.scad>

// Keep this view close enough to expose the star cap and side seams without
// letting the near frame hide the rest of the prism.
IR = 30;
EDGE_T = 3.6;
SEAM_T = 2.4;

TESTS = [
    ["prism_6_2_crossing_seams", function() poly_prism(6, p = 2, height_scale = 1.15)]
];

T_MAX = len(TESTS);
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;

assert(T >= 0 && T < T_MAX, str("T out of range: ", T));

module _rounded_edge_bar(d = EDGE_T) {
    hull() {
        translate($ps_edge_pts_local[0]) sphere(d = d, $fn = 18);
        translate($ps_edge_pts_local[1]) sphere(d = d, $fn = 18);
    }
}

module _crossing_seam_frame(poly) {
    color("dimgray")
        place_on_edges(poly, IR)
            _rounded_edge_bar();

    // The seam helper's support-only filter selects exact simple/simple
    // component crossings, while the star cap remains visible as one cap.
    color("darkorange")
        place_on_faces(poly, IR)
            face_seam_supports(
                support_t = SEAM_T,
                top_z = 1.5,
                extend = -1.0,
                boundary_kind = "all",
                include_boundary = false,
                include_foreign = true,
                include_crossings = true,
                support_only = true
            );
}

module _render_test(spec) {
    poly = spec[1]();

    color("gainsboro", 0.24)
        poly_render(poly, IR, triangulate = "auto");

    _crossing_seam_frame(poly);
    reg_panel_label(spec[0], y = -54, z = -38, size = 3.0);
}

if (REG_LIST) {
    reg_list_tests(
        TESTS,
        render_args = "--projection=o --camera=0,0,0,55,0,25,220 --render"
    );
} else {
    _render_test(TESTS[T]);
}
