/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/face_regions.scad>
use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>

IR = 10;
FACE_THK = 0.72;
RIM_SCALE = 2 / 3;
CUT_Z0 = -0.78;
CUT_Z1 = 0.78;
RAY_R = 0.16;
NODE_R = 0.52;

TESTS = [["retro_antiprism_7_4_face_rings"]];
RENDER_ARGS = "--projection=o --camera=0,0,0,55,0,25,78 --render";

T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T == 0, str("T out of range: ", T));

module _ray(a, b, color_name, radius = RAY_R) {
    color(color_name)
        hull() {
            translate(a) sphere(r = radius, $fn = 10);
            translate(b) sphere(r = radius, $fn = 10);
        }
}

module _face_orientation_rays() {
    // The silver marker is the face-plane origin. The rays show only the
    // local face-frame orientation: lime is +Z and crimson is -Z.
    _ray([0, 0, 0], [0, 0, 2.7], "white");
    _ray([0, 0, 0], [0, 0, -2.7], "black", radius = RAY_R * 0.72);

    color("white")
        translate([0, 0, 0])
            sphere(r = NODE_R, $fn = 12);
}

module _face_ring() {
    face_color = len($ps_face_pts2d) == 7
        ? "red"
        : ($ps_face_idx >= 9 ? "green" : "blue");

    // Show the source face at its natural placement plane. The ring and its
    // face-region subtraction remain the opaque structural overlay.
    color(face_color, 0.25)
        linear_extrude(height = 0.12, center = true)
            polygon(points = $ps_face_pts2d);

    difference() {
        color(len($ps_face_pts2d) == 7 ? "tomato" : "lightskyblue", 0.82)
            linear_extrude(height = FACE_THK, center = true)
                polygon(points = $ps_face_pts2d);

        linear_extrude(height = FACE_THK + 0.12, center = true)
            scale([RIM_SCALE, RIM_SCALE])
                polygon(points = $ps_face_pts2d);

        // Subtract the positive face-region intersection volume. Its sloped
        // boundary is the feature whose orientation is under investigation.
        ps_face_region_loop_volume(CUT_Z0, CUT_Z1, max_project = 30);
    }

    _face_orientation_rays();
}

module _edge_frame(poly) {
    color("gray", 0.72)
        place_on_edges(poly, IR)
            hull()
                for (pt = $ps_edge_pts_local)
                    translate(pt) sphere(r = 0.30, $fn = 10);

    color("gold")
        place_on_vertices(poly, IR)
            sphere(r = 0.56, $fn = 12);
}

POLY = poly_antiprism(7, p = 4);

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    _edge_frame(POLY);
    place_on_faces(POLY, IR)
        _face_ring();
    reg_panel_label("{7/4} crossed antiprism face rings", y = -42, z = -26, size = 2.8);
}
