/*
 * This file is part of PolySymmetrica.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/face_regions.scad>
use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../examples/printing/frame-and-faces/face_plate.scad>
use <../../../../examples/printing/frame-and-faces/frame_face_model.scad>

IR = 15;
FACE_THK = 1.4;
BASE_Z = -FACE_THK / 4;
BOUNDARY_INSET = 1;
EDGE_T = 1.4;
SIDE_FACE = 2;
CAP_Z = 0.42;
RAY_R = 0.28;
NODE_R = 0.72;
MAX_PROJECT = 10;

TESTS = [
    ["retro_antiprism_7_4_side_face_bevel", 0, "Bevel"],
    ["retro_antiprism_7_4_side_face_seam_clearance", 1, "Seam clearance"],
    ["retro_antiprism_7_4_side_face_proxy_replay", 2, "Proxy replay"]
];
RENDER_ARGS = "--projection=o --render";

T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T >= 0 && T < len(TESTS), str("T out of range: ", T));

$vpt = [0, 0, 0];
$vpr = [55, 0, 25];
$vpd = 145;

module _ray(a, b, color_name, radius = RAY_R) {
    color(color_name)
        hull() {
            translate(a) sphere(r = radius, $fn = 10);
            translate(b) sphere(r = radius, $fn = 10);
        }
}

module _face_orientation_rays() {
    // White points along local +Z; black points along local -Z.
    _ray([0, 0, 0], [0, 0, 5], "white");
    _ray([0, 0, 0], [0, 0, -5], "black", radius = RAY_R * 0.72);
    color("white")
        sphere(r = NODE_R, $fn = 12);
}

module _side_face_orientation_rays() {
    // The side-face normal is oblique in the solid, so make it longer than
    // the cap marker to keep its direction legible in the in-situ view.
    _ray([0, 0, 0], [0, 0, 8], "white", radius = RAY_R * 1.1);
    _ray([0, 0, 0], [0, 0, -8], "black", radius = RAY_R * 0.8);
    color("white")
        sphere(r = NODE_R * 1.15, $fn = 12);
}

module _cap_regions() {
    // Keep the two cap sides visible as orientation landmarks for the side face.
    color("darkorange", 0.38)
        ps_face_region_loop_volume(-CAP_Z, 0, max_project = MAX_PROJECT);
    color("cyan", 0.38)
        ps_face_region_loop_volume(0, CAP_Z, max_project = MAX_PROJECT);
    _face_orientation_rays();
}

module _edge_frame(poly) {
    color("gray", 0.48)
        place_on_edges(poly, IR)
            hull()
                for (pt = $ps_edge_pts_local)
                    translate(pt) sphere(r = EDGE_T / 2, $fn = 10);
}

module _side_face(poly, stage) {
    place_on_faces(poly, IR, indices = SIDE_FACE) {
        color("white", 0.3)
            linear_extrude(height = 0.12, center = true)
                polygon(points = $ps_face_pts2d);

        color("lightskyblue")
            if (stage == 0)
                face_plate(face_thk = FACE_THK, base_z = BASE_Z,
                    boundary_inset = BOUNDARY_INSET, max_project = MAX_PROJECT);
            else if (stage == 1)
                difference() {
                    face_plate(face_thk = FACE_THK, base_z = BASE_Z,
                        boundary_inset = BOUNDARY_INSET, max_project = MAX_PROJECT);
                    ps_face_seam_clearance_volume(BASE_Z - 0.5,
                        BASE_Z + FACE_THK + 0.5, eps = 1e-4);
                }
            else
                face_plate_with_proxies(FACE_THK, BASE_Z, BOUNDARY_INSET,
                    EDGE_T, EDGE_T, max_project = MAX_PROJECT);

        _side_face_orientation_rays();
    }
}

module _panel(poly, offset_x, stage, label) {
    translate([offset_x, 0, 0]) {
        _edge_frame(poly);

        // Caps 0 and 1 remain in their natural positions so the side-face
        // normal can be read against the whole crossed form.
        place_on_faces(poly, IR, indices = [0, 1])
            _cap_regions();

        _side_face(poly, stage);

        translate([0, -27, 0])
            reg_text_label(label, size = 2.8);
    }
}

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    poly = poly_antiprism(7, p = 4);
    _panel(poly, 0, TESTS[T][1], TESTS[T][2]);
}
