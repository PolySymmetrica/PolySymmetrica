/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/face_regions.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>

IR = 10;
FACE_THK = 0.72;
RIM_SCALE = 2 / 3;
CUT_Z0 = -0.78;
CUT_Z1 = 0.78;
CAP_Z = 0.48;
RAY_R = 0.16;
NODE_R = 0.52;

TESTS = [
    ["retro_antiprism_7_4_face_rings", 4],
    ["retro_antiprism_7_4_cap_regions", 4],
    ["antiprism_7_3_cap_regions_control", 3]
];
RENDER_ARGS = "--projection=o --camera=0,0,0,55,0,25,112 --render";

T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T >= 0 && T < len(TESTS), str("T out of range: ", T));

module _ray(a, b, color_name, radius = RAY_R) {
    color(color_name)
        hull() {
            translate(a) sphere(r = radius, $fn = 10);
            translate(b) sphere(r = radius, $fn = 10);
        }
}

module _face_orientation_rays() {
    // White points along local +Z and black along local -Z.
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

module _cap_region_halves() {
    // The two colours identify the local face-frame halves independently of
    // the cap's global orientation: amber is local -Z and cyan is local +Z.
    color("darkorange", 0.62)
        ps_face_region_loop_volume(-CAP_Z, 0, max_project = 30);
    color("cyan", 0.62)
        ps_face_region_loop_volume(0, CAP_Z, max_project = 30);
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

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    poly = poly_antiprism(7, p = TESTS[T][1]);
    _edge_frame(poly);
    if (T == 0)
        place_on_faces(poly, IR) _face_ring();
    else
        place_on_faces(poly, IR, indices = [0, 1]) _cap_region_halves();
}
