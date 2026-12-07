/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/duals.scad>
use <../../polysymmetrica/core/reciprocation.scad>
use <../../polysymmetrica/core/vertex.scad>
use <../../polysymmetrica/core/vertex_realization.scad>
use <../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>
use <../../polysymmetrica/models/platonics_all.scad>

EPS = 1e-7;

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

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

function _idx_loop(n) =
    [for (i = [0:1:n-1]) i];

function _points_max_diff(a, b) =
    max([for (i = [0:1:len(a)-1]) norm(a[i] - b[i])]);

function _ray_lambda(vertex_pt, neighbor_pt, p) =
    let(dir = neighbor_pt - vertex_pt)
    v_dot(p - vertex_pt, dir) / v_dot(dir, dir);

function _first_vertex_figure_of_valence(poly, valence) =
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

module test_ps_vertex_figure_cap_modes__recognizes_supported_modes() {
    modes = ps_vertex_figure_cap_modes();

    assert_int_eq(len(modes), 6, "cap mode count");
    assert(ps_vertex_figure_cap_mode_is_valid("edge_fraction"), "edge_fraction should be valid");
    assert(ps_vertex_figure_cap_mode_is_valid("edge_intrinsic"), "edge_intrinsic should be valid");
    assert(ps_vertex_figure_cap_mode_is_valid("unit_edge"), "unit_edge should be valid");
    assert(ps_vertex_figure_cap_mode_is_valid("centric"), "centric should be valid");
    assert(ps_vertex_figure_cap_mode_is_valid("radial"), "radial should be valid");
    assert(ps_vertex_figure_cap_mode_is_valid("polar"), "polar should be valid");
    assert(!ps_vertex_figure_cap_mode_is_valid("planar_edge_fraction"), "planar_edge_fraction should be removed");
    assert(!ps_vertex_figure_cap_mode_is_valid("poly_centroidal"), "poly_centroidal should be removed");
    assert(!ps_vertex_figure_cap_mode_is_valid("bogus"), "bogus cap mode should be rejected");
}

module test_ps_vertex_figure_points__edge_fraction_matches_raw_edge_points() {
    p = tetrahedron();
    verts = poly_verts(p);
    vi = 0;
    t = 0.25;
    fig = ps_vertex_figure(p, vi);
    neighbors = ps_vertex_figure_neighbors_idx(fig);
    expected = [for (ni = neighbors) verts[vi] + t * (verts[ni] - verts[vi])];
    pts = ps_vertex_figure_points(p, vi, t = t, cap_mode = "edge_fraction");

    assert(_points_max_diff(pts, expected) <= EPS, str("edge_fraction points should match raw edge points pts=", pts, " expected=", expected));
}

module test_ps_vertex_figure_points__edge_fraction_preserves_skew_irregular_valence4() {
    p = _irregular_valence4_bipyramid();
    pts = ps_vertex_figure_points(p, 0, t = 0.22, cap_mode = "edge_fraction");
    err = _ps_face_planarity_err(pts, _idx_loop(len(pts)));

    assert(err > 1e-3, str("edge_fraction should preserve non-planar raw cap err=", err, " pts=", pts));
}

module test_ps_vertex_figure_realize__edge_intrinsic_uses_fixed_reference_distance() {
    p = ps_fixture_cuboid_4x1x2();
    verts = poly_verts(p);
    vi = 0;
    fig = ps_vertex_figure(p, vi);
    neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
    realization = ps_vertex_figure_realize(
        fig,
        verts[vi],
        neighbors,
        t=0.4,
        rule="edge_intrinsic",
        reference_distance=2
    );
    reference_points = ps_vertex_realization_t1_points(realization);
    actual_points = ps_vertex_realization_points(realization);
    reference_distances = [for (point = reference_points) norm(point - verts[vi])];
    actual_distances = [for (point = actual_points) norm(point - verts[vi])];

    assert(ps_vertex_realization_rule(realization) == "edge_intrinsic", "edge-intrinsic rule identity");
    assert(max([for (distance = reference_distances) abs(distance - 2)]) <= EPS, "edge-intrinsic t=1 distance");
    assert(max([for (distance = actual_distances) abs(distance - 0.8)]) <= EPS, "edge-intrinsic t scaling");
    assert(
        max([
            for (i = [0:1:len(neighbors)-1])
                abs(v_dot(actual_points[i] - verts[vi], neighbors[i] - verts[vi]) - norm(actual_points[i] - verts[vi]) * norm(neighbors[i] - verts[vi]))
        ]) <= EPS,
        "edge-intrinsic points remain on source edge rays"
    );
}

module test_ps_vertex_figure_realize__unit_edge_is_fixed_at_one() {
    p = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    vi = _first_vertex_figure_of_valence(p, 4);
    verts = poly_verts(p);
    fig = ps_vertex_figure(p, vi);
    neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
    realization = ps_vertex_figure_realize(
        fig,
        verts[vi],
        neighbors,
        t=1,
        rule="unit_edge",
        reference_distance=17
    );
    distances = [
        for (point = ps_vertex_realization_t1_points(realization))
            norm(point - verts[vi])
    ];

    assert(ps_vertex_realization_rule(realization) == "unit_edge", "unit-edge rule identity");
    assert(max([for (distance = distances) abs(distance - 1)]) <= EPS, "unit-edge reference distance");
}

module test_ps_vertex_figure_realize__centric_chooses_a_planar_reference_plane() {
    p = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    vi = _first_vertex_figure_of_valence(p, 4);
    verts = poly_verts(p);
    fig = ps_vertex_figure(p, vi);
    neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
    vertex_pt = verts[vi];
    realization = ps_vertex_figure_realize(
        fig,
        vertex_pt,
        neighbors,
        t=0.4,
        rule="centric",
        reference_distance=2
    );
    normal = ps_vertex_realization_normal(realization);
    plane = ps_vertex_realization_t1_plane(realization);
    points = ps_vertex_realization_points(realization);
    t1_points = ps_vertex_realization_t1_points(realization);

    assert(ps_vertex_realization_status(realization) == "planar", "centric realization should be planar by construction");
    assert(_points_max_diff([normal], [ps_vertex_figure_centric_normal(vertex_pt, neighbors)]) <= EPS, "centric normal should come from the local figure centre");
    assert(max([for (point = t1_points) abs(v_dot(normal, point) - plane[1])]) <= EPS, "centric t=1 points should lie on the selected plane");
    assert(max([for (point = points) abs(v_dot(normal, point) - (v_dot(normal, vertex_pt) + 0.8))]) <= EPS, "centric t points should lie on the scaled plane");
    assert(
        max([
            for (i = [0:1:len(neighbors)-1])
                let(lambda = _ray_lambda(vertex_pt, neighbors[i], points[i]))
                norm(points[i] - (vertex_pt + lambda * (neighbors[i] - vertex_pt)))
        ]) <= EPS,
        "centric points should retain source-edge correspondence"
    );
}

module test_ps_vertex_figure_realize__radial_uses_parent_center_plane() {
    p = ps_fixture_cuboid_4x1x2();
    verts = poly_verts(p);
    faces = poly_faces(p);
    vi = 0;
    fig = ps_vertex_figure(p, vi);
    vertex_pt = verts[vi];
    neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
    parent_center = _ps_poly_mid_center(verts, faces);
    realization = ps_vertex_figure_realize(
        fig,
        vertex_pt,
        neighbors,
        t=0.4,
        rule="radial",
        reference_distance=1.7,
        parent_center=parent_center
    );
    normal = ps_vertex_realization_normal(realization);
    expected_normal = ps_vertex_figure_radial_normal(vertex_pt, parent_center);
    plane = ps_vertex_realization_t1_plane(realization);
    points = ps_vertex_realization_points(realization);
    t1_points = ps_vertex_realization_t1_points(realization);

    assert(ps_vertex_realization_status(realization) == "planar", "radial realization should be planar by construction");
    assert(_points_max_diff([normal], [expected_normal]) <= EPS, "radial normal should point toward the parent centre");
    assert(norm(normal - ps_vertex_figure_centric_normal(vertex_pt, neighbors)) > 1e-3, "elongated cuboid should distinguish radial from centric");
    assert(ps_vertex_realization_parent_center(realization) == parent_center, "radial parent centre should be retained");
    assert(max([for (point = t1_points) abs(v_dot(normal, point) - plane[1])]) <= EPS, "radial t=1 points should lie on the selected plane");
    assert(max([for (point = points) abs(v_dot(normal, point) - (v_dot(normal, vertex_pt) + 0.68))]) <= EPS, "radial t points should lie on the scaled plane");
    assert(
        max([
            for (i = [0:1:len(neighbors)-1])
                let(lambda = _ray_lambda(vertex_pt, neighbors[i], points[i]))
                norm(points[i] - (vertex_pt + lambda * (neighbors[i] - vertex_pt)))
        ]) <= EPS,
        "radial points should retain source-edge correspondence"
    );

    at_zero = ps_vertex_figure_realize(
        fig,
        vertex_pt,
        neighbors,
        t=0,
        rule="radial",
        parent_center=parent_center
    );
    assert(ps_vertex_realization_status(at_zero) == "planar", "radial t=0 should retain its reference classification");
    assert(max([for (point = ps_vertex_realization_points(at_zero)) norm(point - vertex_pt)]) <= EPS, "radial t=0 points should coincide at the source vertex");
}

module test_ps_vertex_figure_realize__polar_uses_explicit_reciprocal_face() {
    p = ps_fixture_cuboid_4x1x2();
    reciprocal = poly_dual(p);
    verts = poly_verts(p);
    vi = 0;
    fig = ps_vertex_figure(p, vi);
    neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
    polar_plane = ps_vertex_figure_polar_plane_from_face(poly_verts(reciprocal), poly_faces(reciprocal)[vi]);
    realization = ps_vertex_figure_realize(
        fig,
        verts[vi],
        neighbors,
        t=0.4,
        rule="polar",
        polar_plane=polar_plane
    );
    normalized_plane = ps_vertex_figure_polar_plane_normalized(polar_plane);
    points = ps_vertex_realization_points(realization);
    t1_points = ps_vertex_realization_t1_points(realization);

    assert(ps_vertex_realization_status(realization) == "planar", "polar realization should be planar by construction");
    assert(ps_vertex_realization_polar_plane(realization) == normalized_plane, "polar realization should retain its normalized plane");
    assert(ps_vertex_realization_t1_plane(realization) == normalized_plane, "polar t=1 plane should be explicit reciprocal geometry");
    assert(max([for (point = t1_points) abs(v_dot(normalized_plane[0], point) - normalized_plane[1])]) <= EPS, "polar t=1 points should lie on the supplied plane");
    assert(max([for (point = points) abs(v_dot(normalized_plane[0], point) - (v_dot(normalized_plane[0], verts[vi]) + 0.4 * (normalized_plane[1] - v_dot(normalized_plane[0], verts[vi]))))]) <= EPS, "polar t points should interpolate to the supplied plane");
    assert(
        max([
            for (i = [0:1:len(neighbors)-1])
                let(lambda = _ray_lambda(verts[vi], neighbors[i], points[i]))
                norm(points[i] - (verts[vi] + lambda * (neighbors[i] - verts[vi])))
        ]) <= EPS,
        "polar points should retain source-edge correspondence"
    );
}

module test_ps_vertex_figure_points__polar_uses_explicit_reciprocation_sphere() {
    p = ps_fixture_cuboid_4x1x2();
    verts = poly_verts(p);
    vi = 0;
    sphere = ps_reciprocation_sphere([0, 0, 0], 1);
    plane = ps_reciprocation_polar_plane(sphere, verts[vi]);
    points = ps_vertex_figure_points(
        p,
        vi,
        t=1,
        cap_mode="polar",
        reciprocation=sphere
    );

    assert(max([for (point = points) abs(v_dot(plane[0], point) - plane[1])]) <= EPS, "polar sphere points should lie on its polar plane");
}

function _count_near(values, target, eps=EPS) =
    len([for (value = values) if (abs(value - target) <= eps) value]);

module test_vertex_realization_fixture__cuboid_has_three_edge_lengths() {
    p = ps_fixture_cuboid_4x1x2();
    verts = poly_verts(p);
    lengths = [
        for (e = poly_edges(p))
            norm(verts[e[0]] - verts[e[1]])
    ];

    assert_int_eq(len(verts), 8, "4x1x2 cuboid vertex count");
    assert_int_eq(len(poly_faces(p)), 6, "4x1x2 cuboid face count");
    assert_int_eq(_count_near(lengths, 1), 4, "4x1x2 cuboid unit edges");
    assert_int_eq(_count_near(lengths, 2), 4, "4x1x2 cuboid depth edges");
    assert_int_eq(_count_near(lengths, 4), 4, "4x1x2 cuboid width edges");
}

module test_vertex_realization_fixture__dual_has_irregular_valence_four_vertices() {
    p = ps_fixture_cuboid_4x1x2_dual();
    edges = poly_edges(p);
    edge_faces = ps_edge_faces_table(poly_faces(p), edges);

    assert_int_eq(len(poly_verts(p)), 6, "dual vertex count");
    assert_int_eq(len(poly_faces(p)), 8, "dual face count");
    for (vi = [0:1:len(poly_verts(p))-1]) {
        fig = ps_vertex_figure(p, vi, edges, edge_faces);
        assert_int_eq(len(ps_vertex_figure_neighbors_idx(fig)), 4, "dual vertex valence");
    }
}

module test_vertex_realization_fixture__dual_raw_edge_fraction_figure_is_planar() {
    p = ps_fixture_cuboid_4x1x2_dual();
    errs = [
        for (vi = [0:1:len(poly_verts(p))-1])
            let(pts = ps_vertex_figure_points(p, vi, t=0.22, cap_mode="edge_fraction"))
                _ps_face_planarity_err(pts, _idx_loop(len(pts)))
    ];

    assert(max(errs) <= EPS, str("dual raw edge-fraction figures should be planar errs=", errs));
}

module test_vertex_realization_fixture__off_center_dual_exposes_skew_valence4() {
    midpoint_dual = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/2);
    off_center_dual = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    midpoint_vi = _first_vertex_figure_of_valence(midpoint_dual, 4);
    off_center_vi = _first_vertex_figure_of_valence(off_center_dual, 4);
    midpoint_verts = poly_verts(midpoint_dual);
    off_center_verts = poly_verts(off_center_dual);
    midpoint_fig = ps_vertex_figure(midpoint_dual, midpoint_vi);
    off_center_fig = ps_vertex_figure(off_center_dual, off_center_vi);
    midpoint_neighbors = [for (ni = ps_vertex_figure_neighbors_idx(midpoint_fig)) midpoint_verts[ni]];
    off_center_neighbors = [for (ni = ps_vertex_figure_neighbors_idx(off_center_fig)) off_center_verts[ni]];
    midpoint_realization = ps_vertex_figure_realize(midpoint_fig, midpoint_verts[midpoint_vi], midpoint_neighbors, 0.4);
    off_center_realization = ps_vertex_figure_realize(off_center_fig, off_center_verts[off_center_vi], off_center_neighbors, 0.4);

    assert_int_eq(len(poly_verts(off_center_dual)), 14, "off-centre dual vertex count");
    assert_int_eq(len(poly_faces(off_center_dual)), 12, "off-centre dual face count");
    face_sizes = [for (face = poly_faces(off_center_dual)) len(face)];
    assert(min(face_sizes) == 4 && max(face_sizes) == 4, "off-centre dual should have quadrilateral faces");
    assert(ps_vertex_realization_status(midpoint_realization) == "planar", "midpoint dual should provide a planar valence-four baseline");
    assert(ps_vertex_realization_status(off_center_realization) == "skew", "off-centre dual should expose a skew valence-four figure");
    assert(is_undef(ps_vertex_realization_t1_plane(off_center_realization)), "off-centre skew figure should have no intrinsic t=1 plane");
}

module test_ps_vertex_figure_realize__records_raw_edge_fraction_contract() {
    p = tetrahedron();
    verts = poly_verts(p);
    vi = 0;
    fig = ps_vertex_figure(p, vi);
    neighbors_idx = ps_vertex_figure_neighbors_idx(fig);
    neighbors = [for (ni = neighbors_idx) verts[ni]];
    t = 0.4;
    realization = ps_vertex_figure_realize(fig, verts[vi], neighbors, t);
    expected = [for (neighbor = neighbors) verts[vi] + t * (neighbor - verts[vi])];
    plane = ps_vertex_realization_t1_plane(realization);

    assert(ps_vertex_realization_is_valid(realization), "realization record tag should be valid");
    assert(is_object(realization), "realization should be an object");
    assert(has_key(realization, "rule") && has_key(realization, "t1_plane"), "realization object schema");
    assert(ps_vertex_realization_rule(realization) == "edge_fraction", "rule identity should be retained");
    assert_int_eq(ps_vertex_realization_vertex_idx(realization), vi, "realization source vertex");
    assert(ps_vertex_realization_edges_idx(realization) == ps_vertex_figure_edges_idx(fig), "edge correspondence should be retained");
    assert(ps_vertex_realization_neighbors_idx(realization) == neighbors_idx, "neighbor correspondence should be retained");
    assert(ps_vertex_realization_t(realization) == t, "signed t should be retained");
    assert(_points_max_diff(ps_vertex_realization_points(realization), expected) <= EPS, "actual points should use raw edge fractions");
    assert(_points_max_diff(ps_vertex_realization_t1_points(realization), neighbors) <= EPS, "t=1 should mean whole-edge endpoints");
    assert(ps_vertex_realization_status(realization) == "planar", "trivalent reference figure should be planar");
    assert(!is_undef(ps_vertex_realization_normal(realization)), "planar reference figure should provide a normal");
    assert(!is_undef(plane), "planar reference figure should provide a t=1 plane");
    assert(max([for (point = neighbors) abs(v_dot(plane[0], point) - plane[1])]) <= EPS, "neighbors should lie on the reported t=1 plane");
}

module test_ps_vertex_figure_realize__t_zero_and_signed_t_use_same_reference() {
    p = _irregular_valence4_bipyramid();
    verts = poly_verts(p);
    vi = 0;
    fig = ps_vertex_figure(p, vi);
    neighbors = [for (ni = ps_vertex_figure_neighbors_idx(fig)) verts[ni]];
    at_zero = ps_vertex_figure_realize(fig, verts[vi], neighbors, 0);
    anti = ps_vertex_figure_realize(fig, verts[vi], neighbors, -0.3);

    assert(ps_vertex_realization_status(at_zero) == "skew", "skew status should be based on t=1, not collapsed t=0 points");
    assert(is_undef(ps_vertex_realization_normal(at_zero)), "skew reference should have no normal");
    assert(is_undef(ps_vertex_realization_t1_plane(at_zero)), "skew reference should have no t=1 plane");
    assert(_points_max_diff(ps_vertex_realization_points(at_zero), [for (i = [0:1:len(neighbors)-1]) verts[vi]]) <= EPS, "t=0 should place every point at the source vertex");
    assert(_points_max_diff(ps_vertex_realization_t1_points(anti), neighbors) <= EPS, "signed t must not alter the t=1 reference");
    assert(ps_vertex_realization_t(anti) == -0.3, "negative t should be retained");
}

module test_ps_vertex_figure_points__anti_trunc_points_are_on_opposite_rays() {
    p = _irregular_valence4_bipyramid();
    verts = poly_verts(p);
    vi = 0;
    fig = ps_vertex_figure(p, vi);
    neighbors = ps_vertex_figure_neighbors_idx(fig);
    pts = ps_vertex_figure_points(p, vi, t = -0.3, cap_mode = "edge_fraction");
    lambdas = [
        for (i = [0:1:len(pts)-1])
            _ray_lambda(verts[vi], verts[neighbors[i]], pts[i])
    ];

    assert(max(lambdas) < 0, str("anti-trunc points should lie opposite incident neighbor rays lambdas=", lambdas));
}

module test_ps_vertex_figure_points__local_matches_neighbor_helper() {
    neighbor_pts = [[1, 0, 0], [0.1, 1, 0.3], [-1, 0.2, -0.1], [0, -1, 0.2]];
    pts1 = ps_vertex_figure_points_local(
        neighbor_pts,
        t = 0.22,
        cap_mode = "edge_fraction"
    );
    pts2 = ps_vertex_figure_points_from_neighbors(
        [0, 0, 0],
        neighbor_pts,
        t = 0.22,
        cap_mode = "edge_fraction"
    );

    assert(_points_max_diff(pts1, pts2) <= EPS, str("local helper should match neighbor helper pts1=", pts1, " pts2=", pts2));
}

module test_ps_vertex_figure_points_from_raw__matches_neighbor_helper_raw_loop() {
    vertex_pt = [0.2, -0.1, 0.3];
    neighbor_pts = [[1.2, 0.0, 0.1], [0.4, 1.1, 0.7], [-0.8, 0.2, -0.2], [0.0, -1.0, 0.6]];
    raw_pts = [for (p = neighbor_pts) vertex_pt + 0.31 * (p - vertex_pt)];
    pts1 = ps_vertex_figure_points_from_raw(vertex_pt, raw_pts, "edge_fraction");
    pts2 = ps_vertex_figure_points_from_neighbors(vertex_pt, neighbor_pts, 0.31, "edge_fraction");

    assert(_points_max_diff(pts1, pts2) <= EPS, str("raw helper should match neighbor helper for raw edge-fraction loop pts1=", pts1, " pts2=", pts2));
}

module test_ps_vertex_figure_points_from_neighbors__small_t_retains_raw_ray_fraction() {
    vertex_pt = [1, 0, 0];
    neighbor_pts = [[1.1, 0.01, 0], [1.1, -0.01, 0], [1.1, 0, 0.01]];
    t = 2e-8;
    pts = ps_vertex_figure_points_from_neighbors(
        vertex_pt,
        neighbor_pts,
        t,
        cap_mode = "edge_fraction"
    );
    lambdas = [
        for (i = [0:1:len(pts)-1])
            _ray_lambda(vertex_pt, neighbor_pts[i], pts[i])
    ];

    assert_int_eq(len(pts), len(neighbor_pts), "small-t vertex figure point count");
    assert(min(lambdas) > 0, str("small-t raw points should remain on incident rays lambdas=", lambdas, " pts=", pts));
    assert(max(lambdas) < 4e-8, str("small-t raw points should stay near the requested cut lambdas=", lambdas, " pts=", pts));
}

module run_TestVertex() {
    test_ps_vertex_figure_cap_modes__recognizes_supported_modes();
    test_ps_vertex_figure_points__edge_fraction_matches_raw_edge_points();
    test_ps_vertex_figure_points__edge_fraction_preserves_skew_irregular_valence4();
    test_ps_vertex_figure_realize__edge_intrinsic_uses_fixed_reference_distance();
    test_ps_vertex_figure_realize__unit_edge_is_fixed_at_one();
    test_ps_vertex_figure_realize__centric_chooses_a_planar_reference_plane();
    test_ps_vertex_figure_realize__radial_uses_parent_center_plane();
    test_ps_vertex_figure_realize__polar_uses_explicit_reciprocal_face();
    test_ps_vertex_figure_points__polar_uses_explicit_reciprocation_sphere();
    test_vertex_realization_fixture__cuboid_has_three_edge_lengths();
    test_vertex_realization_fixture__dual_has_irregular_valence_four_vertices();
    test_vertex_realization_fixture__dual_raw_edge_fraction_figure_is_planar();
    test_vertex_realization_fixture__off_center_dual_exposes_skew_valence4();
    test_ps_vertex_figure_realize__records_raw_edge_fraction_contract();
    test_ps_vertex_figure_realize__t_zero_and_signed_t_use_same_reference();
    test_ps_vertex_figure_points__anti_trunc_points_are_on_opposite_rays();
    test_ps_vertex_figure_points__local_matches_neighbor_helper();
    test_ps_vertex_figure_points_from_raw__matches_neighbor_helper_raw_loop();
    test_ps_vertex_figure_points_from_neighbors__small_t_retains_raw_ray_fraction();
}

run_TestVertex();

cube([0.01, 0.01, 0.01], center = true);
