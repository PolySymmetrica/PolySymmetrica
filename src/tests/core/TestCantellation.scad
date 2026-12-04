/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/truncation.scad>
use <../../polysymmetrica/core/vertex.scad>
use <../../polysymmetrica/core/validate.scad>
use <../../polysymmetrica/models/catalans_all.scad>
use <../../polysymmetrica/models/platonics_all.scad>
use <../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>
use <../testing_util.scad>

EPS = 1e-7;

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

function _count_faces_of_size(poly, k) =
    ps_sum([ for (f = poly_faces(poly)) (len(f)==k) ? 1 : 0 ]);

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

function _cantellate_source_vertex_faces(poly, q) =
    let(
        faces = poly_faces(q)
    )
    [for (i = [len(faces) - len(poly_verts(poly)):1:len(faces)-1]) faces[i]];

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

module test_poly_cantellate__tetra_counts() {
    p = tetrahedron();
    q = poly_cantellate(p, 0.2);
    expected_faces = len(poly_faces(p)) + len(_ps_edges_from_faces(poly_faces(p))) + len(poly_verts(p));
    assert_int_eq(len(poly_faces(q)), expected_faces, "cantellate faces count");
    assert_int_eq(_count_faces_of_size(q, 3), 8, "cantellate tetra: 8 triangles");
    assert_int_eq(_count_faces_of_size(q, 4), 6, "cantellate tetra: 6 quads");
}

module test_poly_cantellate__cube_counts() {
    p = hexahedron();
    q = poly_cantellate(p, 0.2);
    expected_faces = len(poly_faces(p)) + len(_ps_edges_from_faces(poly_faces(p))) + len(poly_verts(p));
    assert_int_eq(len(poly_faces(q)), expected_faces, "cantellate cube faces count");
    assert_int_eq(_count_faces_of_size(q, 3), 8, "cantellate cube: 8 triangles");
    assert_int_eq(_count_faces_of_size(q, 4), 18, "cantellate cube: 18 quads");
}

module test_poly_cantellate__strict_exposes_irregular_vertex_cap_nonplanarity() {
    p = _irregular_valence4_bipyramid();
    q = poly_cantellate(p, df = 0.1);
    verts = poly_verts(q);
    vert_faces = _cantellate_source_vertex_faces(p, q);
    err = _ps_faces_max_planarity_err(verts, vert_faces);

    assert(err > 1e-4, str("strict cantellate should expose irregular source-vertex cap non-planarity err=", err));
}

module test_poly_cantellate__off_center_dual_preserves_direct_incidence() {
    p = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    q = poly_cantellate(p, df=0.1);
    source_faces = len(poly_faces(p));
    source_edges = len(poly_edges(p));
    source_verts = len(poly_verts(p));

    // The direct operator has exactly one output cycle per source element.
    // In particular, it must not create a planarizing/infill face family.
    assert_int_eq(len(poly_verts(q)), 48, "cantellate off-centre dual: one site per face corner");
    assert_int_eq(
        len(poly_faces(q)),
        source_faces + source_edges + source_verts,
        "cantellate off-centre dual: direct source-incidence face count"
    );
    assert_int_eq(len(poly_edges(q)), 96, "cantellate off-centre dual: derived edge count");
    assert_int_eq(_count_faces_of_size(q, 3), 8, "cantellate off-centre dual: eight trivalent vertex cycles");
    assert_int_eq(_count_faces_of_size(q, 4), 42, "cantellate off-centre dual: all remaining cycles are quads");

    valence4 = _first_vertex_of_valence(p, 4);
    cap_faces = _cantellate_source_vertex_faces(p, q);
    assert(
        _ps_face_planarity_err(poly_verts(q), cap_faces[valence4]) > 1e-3,
        "cantellate off-centre dual should retain the skew valence-four source-vertex cycle"
    );
}

module run_TestCantellation() {
    test_poly_cantellate__tetra_counts();
    test_poly_cantellate__cube_counts();
    test_poly_cantellate__strict_exposes_irregular_vertex_cap_nonplanarity();
    test_poly_cantellate__off_center_dual_preserves_direct_incidence();
}

run_TestCantellation();
