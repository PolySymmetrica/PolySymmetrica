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
use <../../../../polysymmetrica/core/segments.scad>
use <../../../../examples/printing/frame-and-faces/face_plate.scad>
use <../../../../examples/printing/frame-and-faces/frame_face_model.scad>

IR = 10;
FACE_THK = 0.72;
RIM_SCALE = 2 / 3;
CUT_Z0 = -0.78;
CUT_Z1 = 0.78;
CAP_Z = 0.48;
RAY_R = 0.16;
NODE_R = 0.52;

SIDE_IR = 20;
SIDE_FACE = 2;
SIDE_EDGE_T = 3;
SIDE_FACE_T = 1.4;
SIDE_BASE_Z = -SIDE_FACE_T / 4;
SIDE_INSET = 1;
SIDE_MAX_PROJECT = 10;

TESTS = [
    ["retro_antiprism_7_4_face_rings", 4, "rings"],
    ["retro_antiprism_7_4_side_plate", 4, "side_plate"],
    ["retro_antiprism_7_4_cap_regions", 4, "caps"],
    ["antiprism_7_3_cap_regions_control", 3, "caps"]
];
RENDER_ARGS = "--projection=o --render";

T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T >= 0 && T < len(TESTS), str("T out of range: ", T));

VIEW = TESTS[T][2];
// The runner supplies one set of CLI flags for this file. Choose the camera per case here.
$vpt = VIEW == "side_plate" ? [0, -2, 0] : [0, 0, 0];
$vpr = VIEW == "side_plate" ? [14, 0, 0] : [55, 0, 25];
$vpd = VIEW == "side_plate" ? 390 : 112;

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

module _source_triangle() {
    assert(len($ps_face_pts2d) == 3, "expected a triangular side");
    translate([0, 0, -1.2]) {
        color("gainsboro")
            linear_extrude(height = 0.1) polygon($ps_face_pts2d);
        color("dimgray")
            for (i = [0:2])
                reg_local_segment([$ps_face_pts2d[i], $ps_face_pts2d[(i + 1) % 3]], r = 0.28);
    }
}

module _bevel_plate() {
    face_plate(face_thk = SIDE_FACE_T, base_z = SIDE_BASE_Z, boundary_inset = SIDE_INSET, max_project = SIDE_MAX_PROJECT);
}

module _side_panel(poly, to_local, offset_x, stage, label) {
    translate([offset_x, 0, 0]) {
        rotate(90)
            multmatrix(to_local)
                place_on_faces(poly, SIDE_IR, indices = SIDE_FACE) {
                    _source_triangle();
                    color("lightskyblue")
                        if (stage == 0)
                            _bevel_plate();
                        else if (stage == 1)
                            // Isolate the first subtraction in face_plate_with_proxies().
                            difference() {
                                _bevel_plate();
                                ps_face_seam_clearance_volume(SIDE_BASE_Z - 0.5, SIDE_BASE_Z + SIDE_FACE_T + 0.5, eps = 1e-4);
                            }
                        else
                            face_plate_with_proxies(SIDE_FACE_T, SIDE_BASE_Z, SIDE_INSET, SIDE_EDGE_T, SIDE_EDGE_T,
                                max_project = SIDE_MAX_PROJECT);
                }
        translate([0, -28, 0])
            reg_text_label(label, size = 3.1);
    }
}

module _side_plate_panels(poly) {
    frame = ps_face_site_frame(ps_face_sites(poly, SIDE_IR)[SIDE_FACE]);
    center = ps_placement_frame_center(frame);
    axes = [ps_placement_frame_ex(frame), ps_placement_frame_ey(frame), ps_placement_frame_ez(frame)];
    to_local = [for (axis = axes) concat(axis, [-v_dot(axis, center)])];

    _side_panel(poly, to_local, -70, 0, "Bevel");
    _side_panel(poly, to_local, 0, 1, "Seam clearance");
    _side_panel(poly, to_local, 70, 2, "Proxy replay");
}

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
} else {
    poly = poly_antiprism(7, p = TESTS[T][1]);
    if (VIEW == "side_plate") {
        _side_plate_panels(poly);
    } else {
        _edge_frame(poly);
        if (VIEW == "rings")
            place_on_faces(poly, IR) _face_ring();
        else
            place_on_faces(poly, IR, indices = [0, 1]) _cap_region_halves();
    }
}
