/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>

TESTS = [["forward_and_crossed"]];
RENDER_ARGS = "--projection=o --camera=0,0,-2,56,0,0,166 --render";
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T == 0, str("T out of range: ", T));

module _wire(poly, edge_len) {
    place_on_edges(poly, edge_len = edge_len) {
        a = $ps_edge_verts_idx[0];
        b = $ps_edge_verts_idx[1];
        cap = (a < 7) == (b < 7);
        color(cap ? (a < 7 ? "slategray" : "deepskyblue") : "gray")
            hull()
                for (endpoint = $ps_edge_pts_local)
                    translate(endpoint) sphere(r = cap ? 0.48 : 0.25, $fn = 12);
    }
}

module _side_panel(step, x, label) {
    poly = poly_antiprism(7, p = step);
    edge_len = 34;

    translate([x, 0, 0]) {
        _wire(poly, edge_len);

        // Highlight the triangle attached to the first bottom cap edge.
        color("darkorange")
            place_on_faces(poly, edge_len = edge_len, indices = 2)
                reg_face_fill(0.55);

        color("mediumseagreen")
            cylinder(h = 38, r = 0.58, center = true, $fn = 16);

        translate([0, -15, -19])
            rotate([56, 0, 0]) reg_text_label(label, size = 2.7);
    }
}

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    _side_panel(3, -22, "{7/3} forward");
    _side_panel(4, 22, "{7/4} crossed");
}
