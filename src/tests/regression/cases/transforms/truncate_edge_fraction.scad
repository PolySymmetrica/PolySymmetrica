/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/truncation.scad>

T_VALUES = [-0.4, 0.2, 0.4, 0.6];

TESTS = [
    ["edge_fraction_t_sweep"]
];

T_MAX = len(TESTS);
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;

assert(T >= 0 && T < T_MAX, str("T out of range: ", T));

function _irregular_valence4_bipyramid() =
    poly_make(
        [
            [0, 0, 1.7],
            [1.4, 0, 0],
            [0.2, 1.1, 0.35],
            [-1.0, 0.1, -0.15],
            [-0.1, -1.4, 0.25],
            [0.1, 0, -1.2]
        ],
        [
            [0, 2, 1],
            [0, 3, 2],
            [0, 4, 3],
            [0, 1, 4],
            [5, 1, 2],
            [5, 2, 3],
            [5, 3, 4],
            [5, 4, 1]
        ],
        1
    );

module _render_poly_at(poly, pos, label, ir = 13) {
    translate(pos)
        reg_poly_preview(poly, ir = ir);

    translate(pos + [0, -13, -9])
        reg_text_label(label, size = 2.5, h = 0.12);
}

module _render_mode_sweep() {
    base = _irregular_valence4_bipyramid();
    positions = [
        [-28, 23, 0],
        [28, 23, 0],
        [-28, -23, 0],
        [28, -23, 0]
    ];

    for (i = [0:1:len(T_VALUES) - 1]) {
        t = T_VALUES[i];
        _render_poly_at(
            poly_truncate(base, t = t, cap_mode = "edge_fraction"),
            positions[i],
            str("t=", t)
        );
    }

    translate([0, -51, -20])
        reg_panel_label(TESTS[T][0], y = 0, z = 0, size = 2.7, h = 0.14);
}

if (REG_LIST)
    reg_list_tests(TESTS, render_args = REG_RENDER_ARGS_POLY_GRID);
else
    _render_mode_sweep();
