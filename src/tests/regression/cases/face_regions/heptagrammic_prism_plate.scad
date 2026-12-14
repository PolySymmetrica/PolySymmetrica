/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/segments.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../examples/printing/frame-and-faces/edge_seg.scad>
use <../../../../examples/printing/frame-and-faces/face_plate.scad>

IR = 15;
EDGE_T = 3;
FACE_T = 1.2;
BASE_Z = -FACE_T / 4;
BOUNDARY_INSET = 1;
TESTS = [["prism_7_3_side_hull_overcut"]];
RENDER_ARGS = "--projection=o --camera=0,-1,0,18,0,0,130 --render";

T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T == 0, str("T out of range: ", T));

// Match the printable demo's face and proxy dimensions independently of its
// selected model. Both panels use the same cutters up to the grouped hull.
module _plate() {
    difference() {
        face_plate(face_thk = FACE_T, base_z = BASE_Z, max_project = 10, boundary_inset = BOUNDARY_INSET);
        ps_face_seam_clearance_volume(BASE_Z - 0.5, BASE_Z + FACE_T + 0.5, clearance = 0, eps = 1e-4);
    }
}

module _proxy_face() {
    _plate();
    foreign_faces = [for (i = [0:len($ps_poly_faces_idx) - 1]) if (i != $ps_proxy_target_face_idx) i];
    face_seam_supports(support_t = EDGE_T, top_z = 1, extend = -2.2,
        include_boundary = false, foreign_indices = foreign_faces);
}

module _plate_after_proxy_subtraction(remove_grouped_hull) {
    difference() {
        _plate();
        place_on_face_foreign_proxy_sites() {
            _proxy_face();
            edge_seg($ps_edge_pts_local, $ps_poly_center_local, edge_t = EDGE_T, fin_t = 0);
        }
        if (remove_grouped_hull)
            place_on_face_foreign_proxy_volume_group_hulls();
    }
}

module _side_panel(poly, offset_x, remove_grouped_hull, label) {
    // A thin outline marks the same source side face in both panels.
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
                        _plate_after_proxy_subtraction(remove_grouped_hull);
                }
        translate([0, -19, 0])
            reg_text_label(label, size = 2.05);
    }
}

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    poly = poly_prism(7, p = 3);
    _side_panel(poly, -17, false, "Without grouped hull");
    _side_panel(poly, 17, true, "With grouped hull");
}
