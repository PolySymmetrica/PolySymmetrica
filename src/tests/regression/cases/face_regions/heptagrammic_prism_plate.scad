/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../examples/printing/frame-and-faces/frame_face_model.scad>

IR = 15;
EDGE_T = 3;
FACE_T = 1.2;
BASE_Z = -FACE_T / 4;
BOUNDARY_INSET = 1;
TESTS = [["prism_7_3_and_7_2_side_plates"]];
RENDER_ARGS = "--projection=o --camera=0,-1,0,18,0,0,130 --render";

T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T == 0, str("T out of range: ", T));

module _side_panel(poly, offset_x, label) {
    // A thin outline marks the source side face in each panel.
    site = ps_face_sites(poly, IR)[2];
    frame = ps_face_site_frame(site);
    center = ps_placement_frame_center(frame);
    to_local = [for (axis = [ps_placement_frame_ex(frame), ps_placement_frame_ey(frame), ps_placement_frame_ez(frame)])
        concat(axis, [-v_dot(axis, center)])];

    translate([offset_x, 0, 0]) {
        rotate(-45)
            multmatrix(to_local)
                place_on_faces(poly, IR, indices = 2) {
                    color("dimgray")
                        translate([0, 0, -0.8])
                            for (i = [0:3])
                                reg_local_segment([$ps_face_pts2d[i], $ps_face_pts2d[(i + 1) % 4]], r = 0.24);
                    color("lightskyblue")
                        face_plate_with_proxies(FACE_T, BASE_Z, BOUNDARY_INSET, EDGE_T, EDGE_T);
                }
        translate([0, -19, 0])
            reg_text_label(label, size = 2.05);
    }
}

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    _side_panel(poly_prism(7, p = 3), -17, "{7/3} side plate");
    _side_panel(poly_prism(7, p = 2), 17, "{7/2} side plate");
}
