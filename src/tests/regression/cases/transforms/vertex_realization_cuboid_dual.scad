/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>
use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/placement.scad>
use <../../../../polysymmetrica/core/truncation.scad>

CAP_MODES = ["planar_edge_fraction", "edge_fraction", "centric", "poly_centroidal"];
REG_RENDER_ARGS_VERTEX_REALIZATION_GRID = "--projection=o --camera=0,0,0,55,0,25,360 --render=true";

TESTS = [
    ["cuboid_cantellate_strict_vs_planarized", "compare", "cuboid", "cantellate"],
    ["cuboid_cantellate_cap_modes", "modes", "cuboid", "cantellate"],
    ["cuboid_cantitruncate_strict_vs_planarized", "compare", "cuboid", "cantitruncate"],
    ["cuboid_cantitruncate_cap_modes", "modes", "cuboid", "cantitruncate"],
    ["dual_cantellate_strict_vs_planarized", "compare", "dual", "cantellate"],
    ["dual_cantellate_cap_modes", "modes", "dual", "cantellate"],
    ["dual_cantitruncate_strict_vs_planarized", "compare", "dual", "cantitruncate"],
    ["dual_cantitruncate_cap_modes", "modes", "dual", "cantitruncate"]
];

T_MAX = len(TESTS);
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;

assert(T >= 0 && T < T_MAX, str("T out of range: ", T));

function _fixture_poly(shape) =
    shape == "cuboid"
        ? ps_fixture_cuboid_4x1x2()
        : ps_fixture_cuboid_4x1x2_dual();

function _vertex_realization_poly(shape, kind, mode = "planar_edge_fraction", style = "planarized") =
    kind == "cantellate"
        ? poly_cantellate(
            _fixture_poly(shape),
            df = 0.18,
            style = style,
            cap_mode = (style == "planarized") ? mode : undef
        )
        : poly_cantitruncate(
            _fixture_poly(shape),
            t = 0.18,
            c = 0.09,
            style = style,
            cap_mode = (style == "planarized") ? mode : undef
        );

function _face_color(vertex_count) =
    vertex_count == 3 ? "deepskyblue" :
    vertex_count == 4 ? "darkorange" :
    vertex_count == 6 ? "mediumseagreen" :
    vertex_count >= 8 ? "orangered" :
    "orchid";

module _vertex_realization_preview(poly, ir) {
    place_on_faces(poly, ir)
        color(_face_color($ps_vertex_count))
            reg_face_fill(0.24);

    color("dimgray")
        place_on_edges(poly, ir)
            cube([$ps_edge_len, 0.44, 0.44], center = true);
}

module _render_poly_at(poly, pos, ir = 12) {
    translate(pos)
        _vertex_realization_preview(poly, ir);
}

module _render_compare(shape, kind) {
    _render_poly_at(
        _vertex_realization_poly(shape, kind, style = "strict"),
        [-24, 0, 0],
        ir = 21
    );

    _render_poly_at(
        _vertex_realization_poly(shape, kind, style = "planarized"),
        [24, 0, 0],
        ir = 21
    );
}

module _render_modes(shape, kind) {
    positions = [
        [-38, 25, 0],
        [38, 25, 0],
        [-38, -25, 0],
        [38, -25, 0]
    ];

    for (i = [0:1:len(CAP_MODES) - 1])
        _render_poly_at(
            _vertex_realization_poly(shape, kind, mode = CAP_MODES[i]),
            positions[i],
            ir = 17
        );
}

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = REG_RENDER_ARGS_VERTEX_REALIZATION_GRID);
} else {
    spec = TESTS[T];

    if (spec[1] == "compare")
        _render_compare(spec[2], spec[3]);
    else
        _render_modes(spec[2], spec[3]);

    reg_panel_label(spec[0], y = -48, z = -28, size = 2.8);
}
