/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

include <../../common/regression_common.scad>

use <../../../../polysymmetrica/core/funcs.scad>
use <../../../../polysymmetrica/core/duals.scad>
use <../../../../polysymmetrica/core/vertex.scad>
use <../../../../polysymmetrica/core/vertex_realization.scad>
use <../../../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>

function _first_vertex_of_valence(poly, valence) =
    let(
        verts = poly_verts(poly),
        edges = poly_edges(poly),
        edge_faces = ps_edge_faces_table(poly_faces(poly), edges),
        matches = [
            for (vi = [0:1:len(verts)-1])
                let(fig = ps_vertex_figure(poly, vi, edges, edge_faces))
                if (len(ps_vertex_figure_neighbors_idx(fig)) == valence) vi
        ]
    )
    assert(len(matches) > 0, str("no vertex of valence ", valence)) matches[0];

function _figure_neighbors(poly, vi) =
    let(
        verts = poly_verts(poly),
        edges = poly_edges(poly),
        edge_faces = ps_edge_faces_table(poly_faces(poly), edges),
        fig = ps_vertex_figure(poly, vi, edges, edge_faces),
        vertex_pt = verts[vi],
        neighbors_idx = ps_vertex_figure_neighbors_idx(fig)
    )
    [for (ni = neighbors_idx) verts[ni] - vertex_pt];

function _points_centroid(points) =
    [
        ps_sum([for (p = points) p[0]]) / len(points),
        ps_sum([for (p = points) p[1]]) / len(points),
        ps_sum([for (p = points) p[2]]) / len(points)
    ];

function _figure_polar_plane(poly, vi, scale = 1) =
    let(
        reciprocal = poly_dual(poly),
        plane = ps_vertex_figure_polar_plane_from_face(
            poly_verts(reciprocal),
            poly_faces(reciprocal)[vi]
        ),
        vertex_pt = poly_verts(poly)[vi]
    )
    [plane[0], scale * (plane[1] - v_dot(plane[0], vertex_pt))];

module _figure_beam(a, b, r = 0.20, color_name = "black") {
    if (norm(b - a) > 1e-8)
        color(color_name)
            hull() {
                translate(a) sphere(r = r, $fn = 12);
                translate(b) sphere(r = r, $fn = 12);
            }
}

module _figure_probe(poly, vi, t, rule, reference_distance = 1, scale = 1, display_scale = 1) {
    vertex_pt = poly_verts(poly)[vi];
    neighbors = [for (p = _figure_neighbors(poly, vi)) p * scale];
    parent_center = rule == "radial"
        ? (_ps_poly_mid_center(poly_verts(poly), poly_faces(poly)) - vertex_pt) * scale
        : undef;
    polar_plane = rule == "polar" ? _figure_polar_plane(poly, vi, scale) : undef;
    fig = let(
        edges = poly_edges(poly),
        edge_faces = ps_edge_faces_table(poly_faces(poly), edges)
    ) ps_vertex_figure(poly, vi, edges, edge_faces);
    realization = ps_vertex_figure_realize(
        fig,
        [0, 0, 0],
        neighbors,
        t = t,
        rule = rule,
        reference_distance = reference_distance,
        parent_center = parent_center,
        polar_plane = polar_plane
    );
    reference_points = [
        for (point = ps_vertex_realization_t1_points(realization)) point * display_scale
    ];
    actual_points = [
        for (point = ps_vertex_realization_points(realization)) point * display_scale
    ];

    // The black rays make the edge-fraction rule explicit: gold is t=1 and
    // tomato is the requested t on those same incident edge lines.
    for (i = [0:1:len(reference_points)-1]) {
        _figure_beam([0, 0, 0], reference_points[i], 0.10);
        color("gold")
            translate(reference_points[i])
                sphere(r = 0.32, $fn = 16);
        color("tomato")
            translate(actual_points[i])
                sphere(r = 0.42, $fn = 16);
    }

    for (i = [0:1:len(actual_points)-1])
        _figure_beam(
            actual_points[i],
            actual_points[(i + 1) % len(actual_points)],
            0.16,
            "tomato"
        );

    color("white")
        sphere(r = 0.55, $fn = 18);

    if (ps_vertex_realization_status(realization) == "planar") {
        normal = ps_vertex_realization_normal(realization);
        center = _points_centroid(actual_points);
        _figure_beam(
            center - normal * 2.5 * display_scale,
            center + normal * 2.5 * display_scale,
            0.14,
            "limegreen"
        );
    }
}

CUBOID = ps_fixture_cuboid_4x1x2();
CENTERED_DUAL = ps_fixture_cuboid_4x1x2_dual();
DUAL = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
CENTERED_DUAL_VERTEX = _first_vertex_of_valence(CENTERED_DUAL, 4);
DUAL_VERTEX = _first_vertex_of_valence(DUAL, 4);
REG_RENDER_ARGS_VERTEX_FIGURE = "--projection=o --camera=0,0,0,55,0,25,30 --render";

TESTS = [
    ["cuboid_t0.4", CUBOID, 0, 0.4, "edge_fraction", 1, 1],
    ["cuboid_t1", CUBOID, 0, 1, "edge_fraction", 1, 1],
    ["dual_t0.4_skew", DUAL, DUAL_VERTEX, 0.4, "edge_fraction", 1, 3],
    ["dual_t1_skew", DUAL, DUAL_VERTEX, 1, "edge_fraction", 1, 3],
    ["cuboid_edge_intrinsic_t0.4", CUBOID, 0, 0.4, "edge_intrinsic", 1, 1],
    ["cuboid_edge_intrinsic_t1", CUBOID, 0, 1, "edge_intrinsic", 1, 1],
    ["dual_unit_edge_t0.4", DUAL, DUAL_VERTEX, 0.4, "unit_edge", 1, 3],
    ["dual_unit_edge_t1", DUAL, DUAL_VERTEX, 1, "unit_edge", 1, 3],
    ["cuboid_centric_t0.4", CUBOID, 0, 0.4, "centric", 1, 1],
    ["cuboid_centric_t1", CUBOID, 0, 1, "centric", 1, 1],
    ["centered_dual_centric_t0.4", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 0.4, "centric", 1, 3],
    ["centered_dual_centric_t1", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 1, "centric", 1, 3],
    ["dual_centric_t0.4", DUAL, DUAL_VERTEX, 0.4, "centric", 1, 3],
    ["dual_centric_t1", DUAL, DUAL_VERTEX, 1, "centric", 1, 3],
    ["cuboid_radial_t0", CUBOID, 0, 0, "radial", 1, 1],
    ["cuboid_radial_t0.4", CUBOID, 0, 0.4, "radial", 1, 1],
    ["cuboid_radial_t1", CUBOID, 0, 1, "radial", 1, 1],
    ["centered_dual_radial_t0", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 0, "radial", 1, 3],
    ["centered_dual_radial_t0.4", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 0.4, "radial", 1, 3],
    ["centered_dual_radial_t1", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 1, "radial", 1, 3],
    ["dual_radial_t0", DUAL, DUAL_VERTEX, 0, "radial", 1, 3],
    ["dual_radial_t0.4", DUAL, DUAL_VERTEX, 0.4, "radial", 1, 3],
    ["dual_radial_t1", DUAL, DUAL_VERTEX, 1, "radial", 1, 3],
    ["cuboid_polar_t0", CUBOID, 0, 0, "polar", 1, 1],
    ["cuboid_polar_t0.4", CUBOID, 0, 0.4, "polar", 1, 1],
    ["cuboid_polar_t1", CUBOID, 0, 1, "polar", 1, 1],
    ["centered_dual_polar_t0", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 0, "polar", 1, 3],
    ["centered_dual_polar_t0.4", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 0.4, "polar", 1, 3],
    ["centered_dual_polar_t1", CENTERED_DUAL, CENTERED_DUAL_VERTEX, 1, "polar", 1, 3],
    ["dual_polar_t0", DUAL, DUAL_VERTEX, 0, "polar", 1, 3],
    ["dual_polar_t0.4", DUAL, DUAL_VERTEX, 0.4, "polar", 1, 3],
    ["dual_polar_t1", DUAL, DUAL_VERTEX, 1, "polar", 1, 3]
];

T_MAX = len(TESTS);
T = is_undef(T) ? 0 : T;
REG_LIST = is_undef(REG_LIST) ? false : REG_LIST;

assert(T >= 0 && T < T_MAX, str("T out of range: ", T));

if (REG_LIST) {
    reg_list_tests(TESTS, render_args = REG_RENDER_ARGS_VERTEX_FIGURE);
} else {
    spec = TESTS[T];
    _figure_probe(spec[1], spec[2], spec[3], spec[4], spec[5], display_scale = spec[6]);
    reg_panel_label(str("vertex figure ", spec[0]), y = -34, z = -18);
}
