/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/render.scad>
use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/validate.scad>
use <../../polysymmetrica/models/platonics_all.scad>
use <../../polysymmetrica/core/prisms.scad>
use <../../polysymmetrica/core/truncation.scad>

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

module test_ps_render_mesh__auto_keeps_raw_on_convex_cube() {
    p = hexahedron();
    mesh = ps_render_mesh(p, 1, "auto");
    assert_int_eq(len(mesh[1]), len(p.faces), "cube auto should keep raw faces");
    assert(max([for (f = mesh[1]) len(f)]) > 3, "cube raw faces should remain non-triangulated");
}

module test_ps_render_mesh__always_triangulates_cube() {
    p = hexahedron();
    mesh = ps_render_mesh(p, 1, "always");
    assert_int_eq(len(mesh[1]), 12, "cube triangulated face count");
    assert(min([for (f = mesh[1]) len(f)]) == 3, "cube triangulated min arity");
    assert(max([for (f = mesh[1]) len(f)]) == 3, "cube triangulated max arity");
}

module test_ps_render_weld_points__preserves_first_match_epsilon_semantics() {
    points = [[0, 0, 0], [0.75, 0, 0], [1.5, 0, 0], [0, 3, 0]];
    welded = _ps_render_weld_points(points, 1);

    assert(
        welded[0] == [[0, 0, 0], [1.5, 0, 0], [0, 3, 0]],
        "point welding should preserve the first representative in input order"
    );
    assert(
        welded[1] == [0, 0, 1, 2],
        "point welding should return stable source-to-welded indices"
    );
}

module test_ps_render_mesh__auto_triangulates_star_faces() {
    p = poly_antiprism(5, 2);
    mesh_raw = ps_render_mesh(p, 1, "raw");
    mesh_auto = ps_render_mesh(p, 1, "auto");

    assert_int_eq(len(mesh_raw[1]), len(p.faces), "star raw face count");
    assert(max([for (f = mesh_raw[1]) len(f)]) > 3, "star raw includes non-triangle faces");

    assert(min([for (f = mesh_auto[1]) len(f)]) == 3, "star auto triangulated min arity");
    assert(max([for (f = mesh_auto[1]) len(f)]) == 3, "star auto triangulated max arity");
    assert(len(mesh_auto[1]) > len(mesh_raw[1]), "star auto should produce more triangles than raw faces");
    assert_int_eq(len(mesh_auto[0]), 12, "non-manifold semantic star candidate should retain the boundary fan mesh");

    q_auto = poly_make(mesh_auto[0], mesh_auto[1]);
    assert(_ps_edges_manifold(mesh_auto[0], mesh_auto[1]), "star auto triangulated mesh should be edge-manifold");
    assert(poly_valid(q_auto, "star_ok"), "star auto triangulated mesh should be star_ok valid");
}

module test_ps_render_mesh__auto_keeps_atut_mesh_manifold() {
    p = poly_truncate(tetrahedron(), t=-0.5);
    mesh = ps_render_mesh(p, 1, "auto");
    q = poly_make(mesh[0], mesh[1]);

    assert(
        max([for (f = p.faces) _ps_face_self_intersections(p.verts, f)]) > 0,
        "anti-truncated tetrahedron should include self-crossing faces"
    );
    assert_int_eq(len(mesh[1]), 20, "anti-truncated tetrahedron should use semantic filled-cell triangles");
    assert(_ps_edges_manifold(mesh[0], mesh[1]), "anti-truncated tetrahedron render mesh should be edge-manifold");
    assert(poly_valid(q, "star_ok"), "anti-truncated tetrahedron render mesh should be star_ok valid");
}

module run_TestRender() {
    test_ps_render_mesh__auto_keeps_raw_on_convex_cube();
    test_ps_render_mesh__always_triangulates_cube();
    test_ps_render_weld_points__preserves_first_match_epsilon_semantics();
    test_ps_render_mesh__auto_triangulates_star_faces();
    test_ps_render_mesh__auto_keeps_atut_mesh_manifold();
}

run_TestRender();
