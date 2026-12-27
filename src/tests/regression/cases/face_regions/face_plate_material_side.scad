/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../polysymmetrica/core/truncation.scad>
use <../../../../examples/printing/frame-and-faces/face_plate.scad>
use <../../../../polysymmetrica/models/tetrahedron.scad>

IR = 15;
FACE_THK = 1.4;
BASE_Z = -FACE_THK / 4;
TOP_THK = 0.3;
MOUNT_THK = 1;
MOUNT_WIDTH = 2.2;
MAX_PROJECT = 10;
P = poly_truncate(tetrahedron(), t=-0.5);
GISHARP = poly_antiprism(7, 4);
TESTS = [["atut_t_neg05"], ["retro_7_4_side"]];
RENDER_ARGS = "--projection=o --camera=0,0,0,55,0,25,88 --render";
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;
assert(T >= 0 && T < len(TESTS), str("T out of range: ", T));

$vpt = [0, 0, 0];
$vpr = [55, 0, 25];
$vpd = 88;

module _atut_ray(a, b, color_name, radius=0.12) {
    color(color_name)
        hull() {
            translate(a) sphere(r=radius, $fn=10);
            translate(b) sphere(r=radius, $fn=10);
        }
}

module _atut_face_orientation_rays() {
    _atut_ray([0, 0, 0], [0, 0, 2.5], "white");
    _atut_ray([0, 0, 0], [0, 0, -2.5], "black", radius=0.09);
}

module _face_plate_material_side_atut() {
    // Isolate the four end faces whose source/material winding is opposite to
    // the coherent topology frame. White shows topology +Z; black shows material-side -Z.
    place_on_faces(P, IR, indices=[4, 5, 6, 7]) {
        color("tomato")
            face_plate(
                face_thk=FACE_THK,
                top_thk=TOP_THK,
                base_z=BASE_Z,
                max_project=MAX_PROJECT,
                boundary_inset=0.4
            );

        color("deepskyblue")
            face_mounting_plate(
                face_thk=FACE_THK,
                mount_thk=MOUNT_THK,
                mount_width=MOUNT_WIDTH,
                top_thk=TOP_THK,
                base_z=BASE_Z,
                max_project=MAX_PROJECT,
                boundary_inset=0.4
            );

        _atut_face_orientation_rays();
    }
}

module _face_plate_material_side_gisharp() {
    place_on_faces(GISHARP, IR, indices=[2]) {
        color("tomato")
            face_plate(
                face_thk=FACE_THK,
                top_thk=TOP_THK,
                base_z=BASE_Z,
                max_project=MAX_PROJECT,
                boundary_inset=0.4
            );

        color("deepskyblue")
            face_mounting_plate(
                face_thk=FACE_THK,
                mount_thk=MOUNT_THK,
                mount_width=MOUNT_WIDTH,
                top_thk=TOP_THK,
                base_z=BASE_Z,
                max_project=MAX_PROJECT,
                boundary_inset=0.4
            );

        _atut_face_orientation_rays();
    }
}

if (REG_LIST)
    reg_list_tests(TESTS, render_args=RENDER_ARGS);
else if (T == 0)
    _face_plate_material_side_atut();
else
    _face_plate_material_side_gisharp();
