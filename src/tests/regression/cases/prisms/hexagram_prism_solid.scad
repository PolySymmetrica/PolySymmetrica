/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/prisms.scad>
use <../../../../polysymmetrica/core/render.scad>

TESTS = [
    ["solid_hexagram_prism"]
];

T_MAX = len(TESTS);
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;

assert(T >= 0 && T < T_MAX, str("T out of range: ", T));

if (REG_LIST) {
    reg_list_tests(
        TESTS,
        render_args = "--projection=o --camera=0,0,0,55,0,25,150 --render"
    );
} else {
    p = poly_prism(6, p = 2);
    color("lightsteelblue")
        poly_render(p, inter_radius = 40, triangulate = "auto");
    reg_panel_label(TESTS[T][0], y = -54, z = -34, size = 3.4);
}
