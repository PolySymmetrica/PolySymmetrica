/*
 * This file is part of PolySymmetrica.
 * Copyright 2025-2026 Susan Witts.
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../examples/printing/frame-and-faces/face_plate.scad>

IR = 15;
FACE_THK = 1.4;
BASE_Z = -FACE_THK / 4;
TOP_THK = 0.3;
MOUNT_THK = 1;
MOUNT_WIDTH = 2.2;
MAX_PROJECT = 10;
BOUNDARY_INSET = 1;
TESTS = [["retrograde_7_4_directed_side_mounts"]];
RENDER_ARGS = "--projection=o --camera=0,0,0,35,0,0,95 --render";
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T == 0, str("T out of range: ", T));

$vpt = [0, 0, 0];
$vpr = [35, 0, 0];
$vpd = 95;

module _retro_antiprism_directed_mounts() {
    poly = poly_antiprism(7, 4);

    place_on_faces(poly, IR, indices = [2]) {
        color("gainsboro", 0.35)
            linear_extrude(height = 0.15, center = true)
                ps_polygon(points = $ps_face_pts2d);

        color("tomato", 0.35)
            face_plate(
                face_thk = FACE_THK,
                top_thk = TOP_THK,
                base_z = BASE_Z,
                max_project = MAX_PROJECT,
                boundary_inset = BOUNDARY_INSET
            );

        color("deepskyblue")
            face_mounting_plate(
                face_thk = FACE_THK,
                mount_thk = MOUNT_THK,
                mount_width = MOUNT_WIDTH,
                top_thk = TOP_THK,
                base_z = BASE_Z,
                max_project = MAX_PROJECT,
                boundary_inset = BOUNDARY_INSET
            );

        color("white")
            translate([0, 0, 5])
                cylinder(d = 0.7, h = 10, center = true, $fn = 12);
        color("black")
            translate([0, 0, -5])
                cylinder(d = 0.7, h = 10, center = true, $fn = 12);
    }
}

if (REG_LIST)
    reg_list_tests(TESTS, render_args = RENDER_ARGS);
else
    _retro_antiprism_directed_mounts();
