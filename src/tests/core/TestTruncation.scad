/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/duals.scad>
use <../../polysymmetrica/core/prisms.scad>
use <../../polysymmetrica/core/transform.scad>
use <../../polysymmetrica/core/truncation.scad>
use <../../polysymmetrica/core/vertex.scad>
use <../../polysymmetrica/core/vertex_realization.scad>
use <../../polysymmetrica/core/reciprocation.scad>
use <../../polysymmetrica/core/solvers.scad>
use <../../polysymmetrica/core/validate.scad>
use <../../polysymmetrica/models/platonics_all.scad>
use <../../polysymmetrica/models/archimedians_all.scad>
use <../../polysymmetrica/models/catalans_all.scad>
use <../../examples/experiments/vertex_figures/vertex_realization_fixtures.scad>
use <../testing_util.scad>

EPS = 1e-7;
ENABLE_CANTITRUNC_PLANARITY_TEST = false;
ENABLE_SNUB_PERF_SMOKE = false;

module assert_near(a, b, eps=EPS, msg="") {
    assert(abs(a-b) <= eps, str(msg, " expected=", b, " got=", a));
}
module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

function _count_faces_of_size(poly, k) =
    ps_sum([ for (f = poly_faces(poly)) (len(f)==k) ? 1 : 0 ]);

function _edge_rel_spread(poly) =
    let(
        verts = poly_verts(poly),
        edges = poly_edges(poly),
        lens = [for (e = edges) norm(verts[e[0]] - verts[e[1]])],
        avg = (len(lens) == 0) ? 0 : (ps_sum(lens) / len(lens))
    )
    (len(lens) == 0 || avg == 0) ? 0 : ((max(lens) - min(lens)) / avg);

function _self_crossing_face_count(poly, eps=1e-9) =
    ps_sum([
        for (f = poly_faces(poly))
            (_ps_face_self_intersections(poly_verts(poly), f, eps) > 0) ? 1 : 0
    ]);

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

function _map_face_c(size, c_by_size, default=0) =
    let(idxs = [for (i = [0:1:len(c_by_size)-1]) if (c_by_size[i][0] == size) i])
    (len(idxs) == 0) ? default : c_by_size[idxs[0]][1];

function _max_vertex_diff(p1, p2) =
    let(
        v1 = poly_verts(p1),
        v2 = poly_verts(p2),
        n = min(len(v1), len(v2))
    )
    (n == 0) ? 0 : max([for (i = [0:1:n-1]) norm(v1[i] - v2[i])]);

function _point_set_max_nearest_diff(a, b) =
    (len(a) != len(b)) ? 1e99
        : (len(a) == 0) ? 0
        : max([
            for (pa = a)
                min([for (pb = b) norm(pa - pb)])
        ]);

function _poly_vertex_set_max_diff(p1, p2) =
    max(
        _point_set_max_nearest_diff(poly_verts(p1), poly_verts(p2)),
        _point_set_max_nearest_diff(poly_verts(p2), poly_verts(p1))
    );

function _points_max_diff(a, b) =
    (len(a) != len(b)) ? 1e99
        : (len(a) == 0) ? 0
        : max([for (i = [0:1:len(a)-1]) norm(a[i] - b[i])]);

function _source_vertex_faces(source, transformed) =
    let(
        faces = poly_faces(transformed),
        n = len(poly_verts(source))
    )
    [for (i = [len(faces) - n:1:len(faces)-1]) faces[i]];

function _skew_quad_prism() =
    let(
        v = [
            [0,0,0],[2,0,0],[2,1,0],[0,1,0],
            [0.3,0.2,1],[2.2,0.1,1],[2.1,1.2,1],[0.1,1.1,1]
        ],
        f = [
            [0,1,2,3],
            [4,5,6,7],
            [0,1,5,4],
            [1,2,6,5],
            [2,3,7,6],
            [3,0,4,7]
        ]
    )
    poly_make(v, f);

function _star_fan_pyramid() =
    let(
        s = [1, 3, 5, 2, 4],
        base = [for (i = [0:1:4]) [cos(90 + i * 72), sin(90 + i * 72), 0]],
        verts = concat([[0, 0, 1]], base),
        side_faces = [
            for (i = [0:1:len(s)-1])
                [0, s[i], s[(i + 1) % len(s)]]
        ],
        base_face = [for (i = [len(s)-1:-1:0]) s[i]]
    )
    poly_make(verts, concat(side_faces, [base_face]), 1);


// point eq / find / unique
module test__ps_unique_points__dedups_with_eps() {
    pts = [[0,0,0],[0,0,0.0],[1,0,0],[1,0,0.0000000001]];
    uniq = _ps_unique_points(pts, 1e-6);
    assert_int_eq(len(uniq), 2, "dedup to 2");
}

module test__ps_face_points_to_indices__maps() {
    uniq = [[0,0,0],[1,0,0],[0,1,0]];
    face = [[0,0,0],[0,1,0],[1,0,0]];
    idx = _ps_face_points_to_indices(uniq, face, 1e-9);
    assert(idx == [0,2,1], "maps indices");
}


// truncation: default t, corner t
module test__ps_corner_t__equilateral_is_one_thirdish() {
    verts = [[0,0,0],[1,0,0],[0.5,sqrt(3)/2,0]];
    face = [0,1,2];
    t = _ps_corner_t(verts, face, 0);
    assert_near(t, 1/3, 1e-6, "equilateral corner t");
}

module test__ps_truncate_default_t__tetra_one_thirdish() {
    p=_tetra_poly();
    t=_ps_truncate_default_t(p, tol=1e-2, fallback=0.2);
    assert_near(t, 1/3, 1e-2, "default t tetra ~1/3");
}


// truncation main: combinatorics for t=1/3
module test_poly_truncate__tetra_counts_at_one_third() {
    p=_tetra_poly();
    q=poly_truncate(p, 1/3);

    assert_int_eq(len(poly_verts(q)), 12, "trunc tetra verts=12");
    assert_int_eq(len(poly_faces(q)), 8, "trunc tetra faces=8");

    sizes = [for (f=poly_faces(q)) len(f)];
    assert_int_eq(ps_sum([for (s=sizes) if (s==3) 1]), 4, "4 tri faces");
    assert_int_eq(ps_sum([for (s=sizes) if (s==6) 1]), 4, "4 hex faces");
}

module test_poly_truncate__miswound_input_uses_oriented_fan() {
    p = _tetra_poly();
    faces = poly_faces(p);
    p_bad = _ps_poly_object(
        poly_verts(p),
        concat([[faces[0][2], faces[0][1], faces[0][0]]], [for (i = [1:1:len(faces)-1]) faces[i]]),
        poly_e_over_ir(p)
    );
    q = poly_truncate(p_bad, 1/3);

    assert_poly_valid(q);
    assert_int_eq(len(poly_verts(q)), 12, "miswound trunc tetra verts=12");
    assert_int_eq(len(poly_edges(q)), 18, "miswound trunc tetra edges=18");
    assert_int_eq(len(poly_faces(q)), 8, "miswound trunc tetra faces=8");
}

// truncation t=0: counts preserved (geometry changes because of dedup path; still should match input)
module test_poly_truncate__t_zero_counts_preserved() {
    p=_tetra_poly();
    q=poly_truncate(p, 0);
    assert_int_eq(len(poly_verts(q)), len(poly_verts(p)), "t=0 verts");
    assert_int_eq(len(poly_faces(q)), len(poly_faces(p)), "t=0 faces");
    assert_face_matches(p, q);
}

// chamfer: cube should have 6 original faces + 12 edge faces (hexes)
module test_poly_chamfer__cube_face_counts() {
    p = hexahedron();
    q = poly_chamfer(p, 0.1);
    assert_int_eq(len(poly_faces(q)), 18, "chamfer cube faces=18");
    assert_int_eq(_count_faces_of_size(q, 6), 12, "chamfer cube: 12 hex edge faces");
}


// truncation + dual: size relations
module test_poly_truncate_then_dual__counts_relations() {
    p=_tetra_poly();
    q=poly_truncate(p, 1/3);
    d=poly_dual(q);

    assert_int_eq(len(poly_verts(d)), len(poly_faces(q)), "dual verts==faces");
    assert_int_eq(len(poly_faces(d)), len(poly_verts(q)), "dual faces==verts");
}

module test_poly_rectify__tetra_counts() {
    p=_tetra_poly();
    q=poly_rectify(p);
    assert_poly_valid(q);

    // rectified tetrahedron is an octahedron
    assert(len(poly_verts(q)) == 6, "rectify tetra verts");
    assert(len(poly_faces(q)) == 8, "rectify tetra faces");
    assert(_count_faces_of_size(q,3) == 8, "rectify tetra: 8 triangles");
}

module test_poly_truncate__t_half_edge_fraction_matches_strict_rectify() {
    p = octahedron();
    q = poly_truncate(p, t = 0.5, cap_mode = "edge_fraction");
    r = poly_rectify(p);

    assert(poly_valid(q, "closed", 1e-7), "truncate t=0.5 edge_fraction should produce closed rectification");
    assert_int_eq(len(poly_verts(q)), len(poly_verts(r)), "t=0.5 truncate verts should match strict rectify");
    assert_int_eq(len(poly_faces(q)), len(poly_faces(r)), "t=0.5 truncate faces should match strict rectify");
    assert(_poly_vertex_set_max_diff(q, r) < 1e-8, "t=0.5 edge_fraction should match strict rectification coordinates");
}

module test_poly_truncate__intrinsic_overlap_uses_realized_fractions() {
    p = hexahedron();
    q_intrinsic = poly_truncate(
        p,
        t = 0.5,
        cap_mode = "edge_intrinsic",
        edge_intrinsic_distance = 1.5
    );
    q_equivalent = poly_truncate(
        p,
        t = 0.75,
        cap_mode = "edge_intrinsic",
        edge_intrinsic_distance = 1
    );
    q_hyper = poly_truncate(p, t = 0.75);

    assert_int_eq(len(poly_verts(q_intrinsic)), len(poly_verts(q_equivalent)), "equivalent intrinsic cuts should have equal vertex counts");
    assert_int_eq(len(poly_faces(q_intrinsic)), len(poly_faces(q_equivalent)), "equivalent intrinsic cuts should have equal face counts");
    assert(_poly_vertex_set_max_diff(q_intrinsic, q_equivalent) < 1e-8, "equivalent intrinsic parameterizations should produce the same realized points");
    assert(poly_faces(q_intrinsic) == poly_faces(q_equivalent), "equivalent intrinsic parameterizations should preserve face orientation");
    assert(len(poly_verts(q_hyper)) > 0 && len(poly_faces(q_hyper)) > 0, "hyper-truncation should remain supported");
}

module test_poly_truncate__star_vertex_cap_allowed() {
    p = _star_fan_pyramid();
    q = poly_truncate(p, 0.2);
    apex_cap = poly_faces(q)[len(poly_faces(p))];

    assert(poly_valid(q, "star_ok"), "truncated star-fan pyramid should be valid in star_ok mode");
    assert_int_eq(len(apex_cap), 5, "truncated star-fan apex cap should be pentagonal");
    assert(_ps_face_self_intersections(poly_verts(q), apex_cap) > 0, "truncated star-fan apex cap should retain star crossing");
}

module test_poly_rectify__star_vertex_cap_allowed() {
    p = _star_fan_pyramid();
    q = poly_rectify(p);
    apex_cap = poly_faces(q)[len(poly_faces(p))];

    assert(poly_valid(q, "star_ok"), "rectified star-fan pyramid should be valid in star_ok mode");
    assert_int_eq(len(apex_cap), 5, "rectified star-fan apex cap should be pentagonal");
    assert(_ps_face_self_intersections(poly_verts(q), apex_cap) > 0, "rectified star-fan apex cap should retain star crossing");
}

module test_poly_truncate__star_antiprism_keeps_star_ok_output() {
    q = poly_truncate(poly_antiprism(5, 2), t = 0.18);

    assert(poly_valid(q, "star_ok"), "truncated 5/2 antiprism should be valid in star_ok mode");
    assert(_self_crossing_face_count(q) > 0, "truncated 5/2 antiprism should retain self-crossing star loops");
}

module test_poly_truncate__cap_mode_profile_overrides_by_vertex() {
    p = _irregular_valence4_bipyramid();
    q = poly_truncate(
        p,
        t = 0.22,
        profile = [["vert", "id", 0, ["cap_mode", "edge_fraction"]]]
    );
    apex_cap = poly_faces(q)[len(poly_faces(p))];

    assert(
        _ps_face_planarity_err(poly_verts(q), apex_cap) > 1e-3,
        "vertex profile cap_mode=edge_fraction should preserve the raw skew cap at that vertex"
    );
}

module test_poly_truncate__off_center_dual_retains_skew_quadrilateral_cap() {
    p = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    vi = _first_vertex_of_valence(p, 4);
    q = poly_truncate(p, t=0.4);
    cap = poly_faces(q)[len(poly_faces(p)) + vi];

    assert_int_eq(len(cap), 4, "off-centre dual truncation cap should remain quadrilateral");
    assert_int_eq(len(poly_faces(q)), len(poly_faces(p)) + len(poly_verts(p)), "off-centre dual truncation should preserve face-cycle topology");
    assert(_ps_face_planarity_err(poly_verts(q), cap) > 1e-4, "raw off-centre dual cap should remain visibly skew");
}

module test_poly_truncate__centric_cuboid_cap_is_planar() {
    p = ps_fixture_cuboid_4x1x2();
    vi = 0;
    q = poly_truncate(p, t=0.4, cap_mode="centric");
    cap = poly_faces(q)[len(poly_faces(p)) + vi];

    assert_int_eq(len(cap), 3, "centric cuboid cap should remain triangular");
    assert_int_eq(len(poly_faces(q)), len(poly_faces(p)) + len(poly_verts(p)), "centric cuboid truncation should preserve face-cycle topology");
    assert(_ps_face_planarity_err(poly_verts(q), cap) <= 1e-7, "centric cuboid cap should be planar");
}

module test_poly_truncate__radial_cuboid_caps_are_planar() {
    p = ps_fixture_cuboid_4x1x2();
    q = poly_truncate(p, t=0.4, cap_mode="radial");
    faces0 = poly_faces(p);
    verts0 = poly_verts(p);
    cap = poly_faces(q)[len(faces0)];
    center = _ps_poly_mid_center(verts0, faces0);
    vertex_pt = verts0[0];
    radial_normal = ps_vertex_figure_radial_normal(vertex_pt, center);

    assert_int_eq(len(cap), 3, "radial cuboid cap should remain triangular");
    assert_int_eq(len(poly_faces(q)), len(faces0) + len(verts0), "radial cuboid truncation should preserve face-cycle topology");
    assert(_ps_face_planarity_err(poly_verts(q), cap) <= 1e-7, "radial cuboid cap should be planar");
    cap_points = [for (i = cap) poly_verts(q)[i]];
    cap_plane_values = [for (point = cap_points) v_dot(radial_normal, point)];
    assert(max(cap_plane_values) - min(cap_plane_values) <= 1e-7, "radial cuboid cap should use a parent-centre-oriented plane");
    assert(
        abs(abs(v_dot(radial_normal, ps_face_normal(poly_verts(q), cap))) - 1) <= 1e-7,
        "radial cuboid cap normal should follow the parent-centre radial"
    );
}

module test_poly_truncate__polar_cuboid_caps_use_reciprocal_faces() {
    p = ps_fixture_cuboid_4x1x2();
    reciprocal = poly_dual(p);
    polar_planes = [
        for (vi = [0:1:len(poly_verts(p))-1])
            ps_vertex_figure_polar_plane_from_face(poly_verts(reciprocal), poly_faces(reciprocal)[vi])
    ];
    q = poly_truncate(p, t=0.4, cap_mode="polar", polar_planes_by_vert=polar_planes);
    cap = poly_faces(q)[len(poly_faces(p))];

    assert_int_eq(len(cap), 3, "polar cuboid cap should remain triangular");
    assert_int_eq(len(poly_faces(q)), len(poly_faces(p)) + len(poly_verts(p)), "polar cuboid truncation should preserve face-cycle topology");
    assert(_ps_face_planarity_err(poly_verts(q), cap) <= 1e-7, "polar cuboid cap should be planar");
}

module test_poly_truncate__polar_accepts_reciprocation_sphere() {
    p = ps_fixture_cuboid_4x1x2();
    sphere = ps_reciprocation_sphere([0, 0, 0], 1);
    planes = ps_reciprocation_vertex_polar_planes(poly_verts(p), sphere);
    q_explicit = poly_truncate(p, t=0.4, cap_mode="polar", polar_planes_by_vert=planes);
    q_sphere = poly_truncate(p, t=0.4, cap_mode="polar", reciprocation=sphere);

    assert_int_eq(len(poly_verts(q_sphere)), len(poly_verts(q_explicit)), "sphere polar vertex count");
    assert_int_eq(len(poly_faces(q_sphere)), len(poly_faces(q_explicit)), "sphere polar face count");
    assert(
        max([
            for (i = [0:1:len(poly_verts(q_sphere))-1])
                norm(poly_verts(q_sphere)[i] - poly_verts(q_explicit)[i])
        ]) <= EPS,
        "sphere polar realization should match explicit polar planes"
    );
}

module test_poly_truncate__polar_off_center_dual_keeps_coordinate_system() {
    source = hexahedron();
    sphere = ps_reciprocation_sphere([0.1, 0, 0], 1);
    reciprocal = poly_dual(source, reciprocation=sphere);
    verts = poly_verts(reciprocal);
    faces = poly_faces(reciprocal);
    edges = poly_edges(reciprocal);
    edge_faces = ps_edge_faces_table(faces, edges);
    positive_x_vertex = [
        for (vi = [0:1:len(verts)-1])
            if (verts[vi][0] > 0.2) vi
    ][0];
    planes = ps_reciprocation_vertex_polar_planes(verts, sphere);
    edge_pts = _ps_truncate_edge_points_by_vert_cap_mode(
        len(verts),
        edges,
        [for (vi = [0:1:len(verts)-1]) 0.1],
        reciprocal,
        edge_faces,
        [for (vi = [0:1:len(verts)-1]) "polar"],
        EPS,
        1,
        _ps_poly_mid_center(verts, faces),
        planes,
        sphere
    );
    incident_edge_indices = [
        for (ei = [0:1:len(edges)-1])
            if (search(positive_x_vertex, edges[ei]) != []) ei
    ];
    realized_fractions = [
        for (ei = incident_edge_indices)
            _ps_truncate_realized_edge_fraction(
                verts,
                edges[ei],
                positive_x_vertex,
                edge_pts[ei][positive_x_vertex == edges[ei][0] ? 0 : 1],
                EPS
            )
    ];

    assert(
        min([for (fraction = realized_fractions) abs(fraction - 0.084) < 1e-6 ? 1 : 0]) == 1,
        str("off-centre polar truncation should retain source coordinates, fractions=", realized_fractions)
    );
}

module test_poly_truncate__cap_points_match_realization_record() {
    p = _irregular_valence4_bipyramid();
    verts = poly_verts(p);
    edges = _ps_edges_from_faces(poly_faces(p));
    edge_faces = ps_edge_faces_table(poly_faces(p), edges);
    poly0 = p;
    parent_center = _ps_poly_mid_center(poly_verts(poly0), poly_faces(poly0));
    reciprocal = poly_dual(poly0);
    polar_planes = [
        for (vi = [0:1:len(verts)-1])
            ps_vertex_figure_polar_plane_from_face(poly_verts(reciprocal), poly_faces(reciprocal)[vi])
    ];
    modes = ps_vertex_figure_cap_modes();

    for (mode = modes) {
        actual_by_edge = _ps_truncate_edge_points_by_vert_cap_mode(
            len(verts),
            edges,
            [for (vi = [0:1:len(verts)-1]) 0.22],
            poly0,
            edge_faces,
            [for (vi = [0:1:len(verts)-1]) mode],
            EPS,
            1,
            parent_center,
            polar_planes
        );
        fig = ps_vertex_figure(poly0, 0, edges, edge_faces);
        cap_edges = ps_vertex_figure_edges_idx(fig);
        actual = [for (ei = cap_edges) actual_by_edge[ei][edges[ei][0] == 0 ? 0 : 1]];
        neighbors_idx = ps_vertex_figure_neighbors_idx(fig);
        neighbors = [for (ni = neighbors_idx) verts[ni]];
        realization = ps_vertex_figure_realize(
            fig,
            verts[0],
            neighbors,
            t=0.22,
            rule=mode,
            eps=EPS,
            parent_center=parent_center,
            polar_plane=polar_planes[0]
        );
        expected = ps_vertex_realization_points(realization);

        assert(
            _points_max_diff(actual, expected) < 1e-8,
            str("poly_truncate cap points should match realization record for mode ", mode, " actual=", actual, " expected=", expected)
        );
    }

    actual_profile_by_edge = _ps_truncate_edge_points_by_vert_cap_mode(
        len(verts),
        edges,
        [for (vi = [0:1:len(verts)-1]) 0.22],
        poly0,
        edge_faces,
        [for (vi = [0:1:len(verts)-1]) "edge_fraction"],
        EPS
    );
    fig_profile = ps_vertex_figure(poly0, 0, edges, edge_faces);
    cap_edges_profile = ps_vertex_figure_edges_idx(fig_profile);
    actual_profile = [for (ei = cap_edges_profile) actual_profile_by_edge[ei][edges[ei][0] == 0 ? 0 : 1]];
    neighbors_profile_idx = ps_vertex_figure_neighbors_idx(fig_profile);
    neighbors_profile = [for (ni = neighbors_profile_idx) verts[ni]];
    realization_profile = ps_vertex_figure_realize(fig_profile, verts[0], neighbors_profile, t=0.22, rule="edge_fraction", eps=EPS);
    expected_profile = ps_vertex_realization_points(realization_profile);

    assert(
        _points_max_diff(actual_profile, expected_profile) < 1e-8,
        str("poly_truncate profile cap_mode override should match realization record actual=", actual_profile, " expected=", expected_profile)
    );
}

module test_poly_rectify__star_prism_keeps_star_ok_output() {
    q = poly_rectify(poly_prism(5, 2));

    assert(poly_valid(q, "star_ok"), "rectified 5/2 prism should be valid in star_ok mode");
    assert(_self_crossing_face_count(q) > 0, "rectified 5/2 prism should retain self-crossing star loops");
}

module test_poly_cantitruncate__tetra_counts() {
    p = _tetra_poly();
    edges = _ps_edges_from_faces(poly_faces(p));
    q = poly_cantitruncate(p, 0.2, 0.1);
    assert_poly_valid(q);

    expected_faces = len(poly_faces(p)) + len(edges) + len(poly_verts(p));
    assert_int_eq(len(poly_faces(q)), expected_faces, "cantitruncate faces count");
    assert_int_eq(_count_faces_of_size(q, 3), 0, "cantitruncate tetra: 0 triangles");
    assert_int_eq(_count_faces_of_size(q, 4), 6, "cantitruncate tetra: 6 quads");
    assert_int_eq(_count_faces_of_size(q, 6), 8, "cantitruncate tetra: 8 hexagons (4 face + 4 vertex)");
}

module test_poly_cantitruncate__cube_counts() {
    p = hexahedron();
    edges = _ps_edges_from_faces(poly_faces(p));
    q = poly_cantitruncate(p, 0.2, 0.2);
    assert_poly_valid(q);

    expected_faces = len(poly_faces(p)) + len(edges) + len(poly_verts(p));
    assert_int_eq(len(poly_faces(q)), expected_faces, "cantitruncate cube faces count");
    assert_int_eq(_count_faces_of_size(q, 4), 12, "cantitruncate cube: 12 quads (edges)");
    assert_int_eq(_count_faces_of_size(q, 6), 8, "cantitruncate cube: 8 hexagons (verts)");
    assert_int_eq(_count_faces_of_size(q, 8), 6, "cantitruncate cube: 6 octagons (faces)");
}

module test_poly_cantitruncate__dodeca_counts() {
    p = dodecahedron();
    edges = _ps_edges_from_faces(poly_faces(p));
    q = poly_cantitruncate(p, 0.2, 0.2);
    assert_poly_valid(q);

    expected_faces = len(poly_faces(p)) + len(edges) + len(poly_verts(p));
    assert_int_eq(len(poly_faces(q)), expected_faces, "cantitruncate dodeca faces count");
    assert_int_eq(_count_faces_of_size(q, 4), 30, "cantitruncate dodeca: 30 quads (edges)");
    assert_int_eq(_count_faces_of_size(q, 6), 20, "cantitruncate dodeca: 20 hexagons (verts)");
    assert_int_eq(_count_faces_of_size(q, 10), 12, "cantitruncate dodeca: 12 decagons (faces)");
}

module test_poly_cantitruncate__cube_edge_face_adjacency() {
    p = hexahedron();
    q = poly_cantitruncate(p, 0.2, 0.2);
    faces = poly_faces(q);
    edges = _ps_edges_from_faces(poly_faces(p));

    // pick the first edge-face (quad) after face cycles
    face_count = len(poly_faces(p));
    quad = faces[face_count]; // edge 0 quad
    // adjacent face cycles are expected to share its vertices
    shared = [
        for (v = quad)
            ps_sum([for (f = [0:1:face_count-1]) (_ps_index_of(faces[f], v) >= 0) ? 1 : 0])
    ];
    // each quad vertex should belong to at least one original-face cycle
    assert(min(shared) >= 1, "cantitruncate cube: quad vertices shared with face cycles");
}

module test_poly_cantitruncate__strict_exposes_tetrakis_vertex_cap_nonplanarity() {
    p = tetrakis_hexahedron();
    q = poly_cantitruncate(p, t=0.2, c=0.1);
    cap_faces = _source_vertex_faces(p, q);
    err = _ps_faces_max_planarity_err(poly_verts(q), cap_faces);

    assert(err > 1e-3, str("strict cantitruncate should expose tetrakis source-vertex cap non-planarity err=", err));
}

module test_poly_cantitruncate__off_center_dual_preserves_direct_incidence() {
    p = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    q = poly_cantitruncate(p, t=0.2, c=0.1);
    source_faces = len(poly_faces(p));
    source_edges = len(poly_edges(p));
    source_verts = len(poly_verts(p));

    // Direct cantitruncation has exactly one generated cycle per source
    // element. In particular, there is no planarization/infill family.
    assert_int_eq(
        len(poly_faces(q)),
        source_faces + source_edges + source_verts,
        "cantitruncate off-centre dual: direct source-incidence face count"
    );
    assert_int_eq(
        _count_faces_of_size(q, 4),
        source_edges,
        "cantitruncate off-centre dual: one quad per source edge"
    );
    assert_int_eq(
        _count_faces_of_size(q, 6),
        8,
        "cantitruncate off-centre dual: eight trivalent source-vertex cycles"
    );
    assert_int_eq(
        _count_faces_of_size(q, 8),
        source_faces + 6,
        "cantitruncate off-centre dual: source-face and valence-four cycles"
    );

    valence4 = _first_vertex_of_valence(p, 4);
    cap_faces = _source_vertex_faces(p, q);
    assert(
        _ps_face_planarity_err(poly_verts(q), cap_faces[valence4]) > 1e-3,
        "cantitruncate off-centre dual should retain the skew valence-four source-vertex cycle"
    );
}

module test_poly_cantitruncate__profile_vertex_t_and_edge_de() {
    p = hexahedron();
    q_profile = poly_cantitruncate(
        p,
        t=0.2,
        c=0.1,
        profile=[
            ["vert", "all", ["t", 0.14]],
            ["edge", "all", ["de", 0.05]]
        ]
    );
    q_ref = poly_cantitruncate(
        p,
        t=0.14,
        c=0.1,
        profile=[["edge", "all", ["de", 0.05]]]
    );

    assert(_max_vertex_diff(q_profile, q_ref) < 1e-7, "cantitruncate should preserve vertex t and edge de profile semantics");
    assert(poly_valid(q_profile, "star_ok", 1e-7), "cantitruncate with vertex t and edge de profile should remain manifold and winding-consistent");
}

module test_poly_cantellate__profile_face_df_and_c() {
    p = hexahedron();

    q_df = poly_cantellate(p, df=0.05, profile=[["face", "family", 0, ["df", 0.1]]]);
    q_df_ref = poly_cantellate(p, df=0.1);
    assert(_max_vertex_diff(q_df, q_df_ref) < 1e-7, "cantellate profile face df should override scalar df");

    q_c = poly_cantellate(p, df=0.05, profile=[["face", "family", 0, ["c", 0.5]]]);
    q_c_ref = poly_cantellate(p, c=0.5);
    assert(_max_vertex_diff(q_c, q_c_ref) < 1e-7, "cantellate profile face c should override scalar df");
}

module test_poly_cantitruncate__unsupported_profile_ignored() {
    p = hexahedron();
    q0 = poly_cantitruncate(p, 0.2, 0.2);
    q1 = poly_cantitruncate(
        p,
        0.2,
        0.2,
        profile=[
            ["face", "all", ["df", 0.1]],
            ["edge", "all", ["t", 0.3]]
        ]
    );
    assert(_max_vertex_diff(q0, q1) < 1e-7, "cantitruncate unsupported profile should be ignored");
}

module test_poly_cantitruncate__profile_face_c() {
    p = hexahedron();
    q1 = poly_cantitruncate(p, 0.2, 0.1, profile=[["face", "family", 0, ["c", 0.2]]]);
    qx = poly_cantitruncate(p, 0.2, 0.2);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "cantitruncate profile face c should override scalar c");
}

module test_poly_cantitruncate__profile_vert_t() {
    p = hexahedron();
    q1 = poly_cantitruncate(p, 0.2, 0.2, profile=[["vert", "family", 0, ["t", 0.1]]]);
    qx = poly_cantitruncate(p, 0.1, 0.2);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "cantitruncate profile vert t should override scalar t");
}

module test_poly_cantitruncate__profile_edge_c() {
    p = hexahedron();
    q1 = poly_cantitruncate(
        p,
        0.2,
        0.1,
        profile=[
            ["face", "all", ["c", 0.2]],
            ["edge", "all", ["c", 0.2]]
        ]
    );
    qx = poly_cantitruncate(p, 0.2, 0.2);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "cantitruncate profile edge c should apply with face c");
}

module test_ps_cantitruncate_profile_rows__direct_matches_scalar_cube() {
    p = hexahedron();
    rows = ps_cantitruncate_profile_rows(p, [[4, 0.2]], 0.1);
    q1 = poly_cantitruncate(p, t=0.2, c=0, profile=rows);
    qx = poly_cantitruncate(p, 0.2, 0.2);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "cantitruncate rows path should match scalar cube path");
}

module test_solve_cantitruncate_dominant_edges_profile_rows__matches_legacy_rows() {
    base = poly_rectify(octahedron()); // cuboctahedron
    sol = solve_cantitruncate_dominant_edges(base, 4);
    t = sol[0];
    rows = ps_cantitruncate_profile_rows(base, sol[1], 0, sol[2]);
    rowsp = solve_cantitruncate_dominant_edges_profile_rows(base, 4);

    q0 = poly_cantitruncate(base, t=t, c=0, profile=rows);
    q1 = poly_cantitruncate(base, t=0, c=0, profile=rowsp);
    assert(_max_vertex_diff(q0, q1) < 1e-7, "cantitruncate dominant edges profile-rows solver should match map-to-rows path");
}

module test_ps_cantitruncate_profile_rows__default_c_applies_missing_sizes() {
    base = poly_rectify(octahedron()); // cuboctahedron: face sizes 3 and 4
    // Deliberately provide only one size to ensure default_c is applied to the other.
    rows = ps_cantitruncate_profile_rows(base, [[4, 0.2]], 0.05);
    faces = poly_faces(base);
    size4_face_ids = [for (fi = [0:1:len(faces)-1]) if (len(faces[fi]) == 4) fi];

    // Profile-rows path: scalar c=0 should not matter if rows carry default_c for missing sizes.
    q_rows = poly_cantitruncate(base, t=0.2, c=0, profile=rows);

    // Independent reference path:
    // - all faces get default_c
    // - size-4 faces are explicitly overridden to c=0.2
    q_ref = poly_cantitruncate(
        base,
        t=0.2,
        c=0,
        profile=[
            ["face", "all", ["c", 0.05]],
            ["face", "id", size4_face_ids, ["c", 0.2]]
        ]
    );

    assert(_max_vertex_diff(q_rows, q_ref) < 1e-7, "ps_cantitruncate_profile_rows should encode default_c for missing face-size families");
}

module test_poly_cantitruncate_dominant_edges__consistent_pairs() {
    base = poly_rectify(octahedron()); // cuboctahedron
    sol = solve_cantitruncate_dominant_edges(base, 4);
    c_by_size = sol[1];
    c_edge_by_pair = sol[2];
    assert(len(c_edge_by_pair) > 0, "cantitruncate dominant edges: pairs present");
    for (p = c_edge_by_pair)
        let(
            c0 = _map_face_c(p[0], c_by_size),
            c1 = _map_face_c(p[1], c_by_size),
            c_avg = (c0 + c1) / 2
        )
        assert_near(p[2], c_avg, 1e-6, str("cantitruncate dominant edges pair ", p[0], "-", p[1]));
}

module test_poly_cantitruncate_dominant_edges__planarity() {
    if (!ENABLE_CANTITRUNC_PLANARITY_TEST)
        echo("NOTE: cantitruncate dominant edges planarity test disabled");
    else {
        base = poly_rectify(octahedron()); // cuboctahedron
        sol = solve_cantitruncate_dominant_edges(base, 4);
        p = poly_cantitruncate(
            base,
            t=sol[0],
            c=0,
            profile=ps_cantitruncate_profile_rows(base, sol[1], 0, sol[2])
        );
        verts = poly_verts(p);
        faces = poly_faces(p);
        errs = [for (f = faces) _ps_face_planarity_err(verts, f)];
        max_err = max(errs);
        assert(max_err <= 1e-3, str("cantitruncate dominant edges planarity max_err=", max_err));
    }
}

module test_great_rhombi__cube_square_faces() {
    p = great_rhombicuboctahedron();
    assert_poly_valid(p);
}
module test_truncate__validity() {
    p = poly_truncate(tetrahedron(), 1/3);
    ps_assert_poly_valid_mode(p, "closed");
}

module test_truncate__tetra_archimedean_counts() {
    p = poly_truncate(tetrahedron(), 1/3);
    assert_poly_valid(p);

    assert(len(poly_verts(p)) == 12, "trunc tetra verts");
    assert(len(poly_faces(p)) == 8,  "trunc tetra faces");
    assert(_count_faces_of_size(p,3) == 4, "trunc tetra: 4 triangles");
    assert(_count_faces_of_size(p,6) == 4, "trunc tetra: 4 hexagons");
}

module test_truncate__octa_archimedean_counts() {
    p = poly_truncate(octahedron(), 1/3);
    assert_poly_valid(p);

    // truncated octahedron: 24 verts, 14 faces = 8 hex + 6 squares
    assert(len(poly_verts(p)) == 24, "trunc octa verts");
    assert(len(poly_faces(p)) == 14, "trunc octa faces");
    assert(_count_faces_of_size(p,4) == 6, "trunc octa: 6 squares");
    assert(_count_faces_of_size(p,6) == 8, "trunc octa: 8 hexagons");
}

module test_truncate__icosa_archimedean_counts() {
    p = poly_truncate(icosahedron(), 1/3);
    assert_poly_valid(p);

    // truncated icosahedron: 60 verts, 32 faces = 12 pent + 20 hex
    assert(len(poly_verts(p)) == 60, "trunc icosa verts");
    assert(len(poly_faces(p)) == 32, "trunc icosa faces");
    assert(_count_faces_of_size(p,5) == 12, "trunc icosa: 12 pentagons");
    assert(_count_faces_of_size(p,6) == 20, "trunc icosa: 20 hexagons");
}

module test_truncate__hexa_archimedean_counts() {
    // If you don't have a hexahedron() model file, use dual(octa)
    c = poly_dual(octahedron());
    p = poly_truncate(c, 1/3);
    assert_poly_valid(p);

    // truncated cube: 24 verts, 14 faces = 8 tri + 6 oct
    assert(len(poly_verts(p)) == 24, "trunc cube verts");
    assert(len(poly_faces(p)) == 14, "trunc cube faces");
    assert(_count_faces_of_size(p,3) == 8, "trunc cube: 8 triangles");
    assert(_count_faces_of_size(p,8) == 6, "trunc cube: 6 octagons");
}

module test_truncate__dodeca_archimedean_counts() {
    // If you don't have dodecahedron() model file, use dual(icosa)
    d = poly_dual(icosahedron());
    p = poly_truncate(d, 1/3);
    assert_poly_valid(p);

    // truncated dodeca: 60 verts, 32 faces = 20 tri + 12 dec
    assert(len(poly_verts(p)) == 60, "trunc dodeca verts");
    assert(len(poly_faces(p)) == 32, "trunc dodeca faces");
    assert(_count_faces_of_size(p,3) == 20, "trunc dodeca: 20 triangles");
    assert(_count_faces_of_size(p,10) == 12, "trunc dodeca: 12 decagons");
}

// chamfer: positive t should move face planes inward (closer to origin)
module test_poly_chamfer__positive_t_inward() {
    p = _tetra_poly();
    q = poly_chamfer(p, 0.1);

    verts_p = poly_verts(p);
    faces_p = poly_faces(p);
    verts_q = poly_verts(q);
    faces_q = poly_faces(q);

    for (fi = [0 : 1 : len(faces_p)-1]) {
        fp = faces_p[fi];
        fq = faces_q[fi];
        np = ps_face_normal(verts_p, fp);
        nq = ps_face_normal(verts_q, fq);
        dp = v_dot(np, verts_p[fp[0]]);
        dq = v_dot(nq, verts_q[fq[0]]);
        assert(dq < dp, str("chamfer t>0 inward face ", fi, " dp=", dp, " dq=", dq));
    }
}

module test_poly_chamfer__tetra_changes_geom() {
    p = _tetra_poly();
    q = poly_chamfer(p, 0.2);
    assert(len(poly_verts(q)) != len(poly_verts(p)), "chamfer tetra should add vertices");
    assert(len(poly_faces(q)) != len(poly_faces(p)), "chamfer tetra should add faces");
}

module test_poly_chamfer__skew_prism_shrinks_all_faces() {
    p = _skew_quad_prism();
    t = 0.9;

    verts0 = poly_verts(p);
    faces0 = ps_orient_all_faces_outward(verts0, poly_faces(p));
    edges = _ps_edges_from_faces(faces0);
    edge_faces = ps_edge_faces_table(faces0, edges);
    face_n = [ for (f = faces0) ps_face_normal(verts0, f) ];

    fi = 0;
    f = faces0[fi];
    n = len(f);
    center = poly_face_center(p, fi, 1);
    ex = poly_face_ex(p, fi, 1);
    ey = poly_face_ey(p, fi, 1);
    pts2d = [
        for (k = [0:1:n-1])
            let(v = verts0[f[k]] - center)
                [v_dot(v, ex), v_dot(v, ey)]
    ];

    area0 = _ps_poly_area_abs_2d(pts2d);
    collapse = _ps_face_bisector_collapse_d(f, fi, center, ex, ey, face_n[fi], pts2d, edges, edge_faces, face_n, verts0);
    d_f = -t * collapse;
    inset2d = _ps_face_inset_bisector_2d(f, fi, d_f, 0, center, ex, ey, face_n[fi], pts2d, edges, edge_faces, face_n, verts0);
    area1 = _ps_poly_area_abs_2d(inset2d);

    assert(area1 < area0, str("chamfer t=0.9 should shrink face area: area0=", area0, " area1=", area1));
}

module test__ps_face_inset_bisector_2d__list_matches_scalar() {
    p = hexahedron();
    verts0 = poly_verts(p);
    faces0 = ps_orient_all_faces_outward(verts0, poly_faces(p));
    edges = _ps_edges_from_faces(faces0);
    edge_faces = ps_edge_faces_table(faces0, edges);
    face_n = [ for (f = faces0) ps_face_normal(verts0, f) ];

    fi = 0;
    f = faces0[fi];
    n = len(f);
    n_f = face_n[fi];
    center = poly_face_center(p, fi, 1);
    ex = poly_face_ex(p, fi, 1);
    ey = poly_face_ey(p, fi, 1);
    pts2d = [
        for (k = [0:1:n-1])
            let(v = verts0[f[k]] - center)
                [v_dot(v, ex), v_dot(v, ey)]
    ];

    d_f = 0.1;
    d_e = 0.2;
    inset_scalar = _ps_face_inset_bisector_2d(f, fi, d_f, d_e, center, ex, ey, n_f, pts2d, edges, edge_faces, face_n, verts0);
    inset_list = _ps_face_inset_bisector_2d(f, fi, d_f, [for (_ = [0:1:n-1]) d_e], center, ex, ey, n_f, pts2d, edges, edge_faces, face_n, verts0);

    for (k = [0:1:n-1]) {
        assert_near(inset_list[k][0], inset_scalar[k][0], 1e-8, str("inset list x match ", k));
        assert_near(inset_list[k][1], inset_scalar[k][1], 1e-8, str("inset list y match ", k));
    }
}

module test__ps_is_regular_base__detects_regular() {
    assert(_ps_is_regular_base(hexahedron()), "regular base: cube");
    assert(!_ps_is_regular_base(cuboctahedron()), "irregular base: cuboctahedron");
}

module test_poly_snub__cube_counts() {
    p = hexahedron();
    q = poly_snub(p, verbose=0);
    assert_poly_valid(q);

    assert_int_eq(len(poly_verts(q)), 24, "snub cube verts count");
    assert_int_eq(len(poly_edges(q)), 60, "snub cube edges count");
    assert_int_eq(len(poly_faces(q)), 38, "snub cube faces count");
    assert_int_eq(_count_faces_of_size(q, 3), 32, "snub cube: 32 triangles");
    assert_int_eq(_count_faces_of_size(q, 4), 6, "snub cube: 6 squares");
}

module test_poly_snub__dodeca_counts() {
    p = dodecahedron();
    // Use explicit parameters here to keep test runtime bounded;
    // default-solving behavior is covered by cube default tests.
    q = poly_snub(p, c=0.07, angle=15, verbose=0);
    assert_poly_valid(q);

    assert_int_eq(len(poly_verts(q)), 60, "snub dodeca verts count");
    assert_int_eq(len(poly_edges(q)), 150, "snub dodeca edges count");
    assert_int_eq(len(poly_faces(q)), 92, "snub dodeca faces count");
    assert_int_eq(_count_faces_of_size(q, 3), 80, "snub dodeca: 80 triangles");
    assert_int_eq(_count_faces_of_size(q, 5), 12, "snub dodeca: 12 pentagons");
}

module test_poly_snub__cube_twist_moves_vertices() {
    p = hexahedron();
    q0 = poly_snub(p, angle=0, c=0.2, verbose=0);
    q1 = poly_snub(p, angle=20, c=0.2, verbose=0);
    verts0 = poly_verts(q0);
    verts1 = poly_verts(q1);
    max_d = max([for (i = [0:1:len(verts0)-1]) norm(verts1[i] - verts0[i])]);
    assert(max_d > 1e-4, "snub cube: twist moves vertices");
}

module test_poly_snub__strict_exposes_tetrakis_vertex_cap_nonplanarity() {
    p = tetrakis_hexahedron();
    q = poly_snub(p, c=0.1, df=0.1, angle=15, verbose=0);
    cap_faces = _source_vertex_faces(p, q);
    err = _ps_faces_max_planarity_err(poly_verts(q), cap_faces);

    assert(err > 1e-4, str("strict snub should expose tetrakis vertex-cap non-planarity err=", err));
}

module test_poly_snub__strict_exposes_irregular_vertex_cap_nonplanarity() {
    p = _irregular_valence4_bipyramid();
    q = poly_snub(p, c=0.1, df=0.1, angle=15, verbose=0);
    cap_faces = _source_vertex_faces(p, q);
    err = _ps_faces_max_planarity_err(poly_verts(q), cap_faces);

    assert(err > 1e-4, str("strict snub should expose irregular vertex-cap non-planarity err=", err));
}

module test_poly_snub__off_center_dual_preserves_direct_incidence() {
    p = ps_fixture_off_center_cuboidal_cuboctahedron_dual(1/3);
    q = poly_snub(p, c=0.1, df=0.1, angle=15, verbose=0);
    source_faces = len(poly_faces(p));
    source_edges = len(poly_edges(p));
    source_verts = len(poly_verts(p));

    // Snub has one source-face cycle, two triangles per source edge, and one
    // source-vertex cycle. No planarizing/infill family is permitted.
    assert_int_eq(len(poly_verts(q)), 48, "snub off-centre dual: one site per face corner");
    assert_int_eq(
        len(poly_faces(q)),
        source_faces + 2 * source_edges + source_verts,
        "snub off-centre dual: direct source-incidence face count"
    );
    assert_int_eq(len(poly_edges(q)), 120, "snub off-centre dual: derived edge count");
    assert_int_eq(_count_faces_of_size(q, 3), 56, "snub off-centre dual: edge triangles and trivalent cycles");
    assert_int_eq(_count_faces_of_size(q, 4), 18, "snub off-centre dual: face and valence-four cycles");

    valence4 = _first_vertex_of_valence(p, 4);
    cap_faces = _source_vertex_faces(p, q);
    assert(
        _ps_face_planarity_err(poly_verts(q), cap_faces[valence4]) > 1e-3,
        "snub off-centre dual should retain the skew valence-four source-vertex cycle"
    );
}

module test__ps_snub_oriented_edge_faces__cube_consistent_handedness() {
    p = hexahedron();
    verts0 = poly_verts(p);
    faces0 = poly_faces(p);
    edges = poly_edges(p);
    edge_faces = ps_edge_faces_table(faces0, edges);
    face_n = [for (fi = [0:1:len(faces0)-1]) ps_face_normal(verts0, faces0[fi])];

    signs = [
        for (ei = [0:1:len(edges)-1])
            let(
                e = edges[ei],
                fpair = _ps_snub_oriented_edge_faces(e, edge_faces[ei], face_n, verts0),
                n0 = face_n[fpair[0]],
                n1 = face_n[fpair[1]],
                e_dir = v_norm(verts0[e[1]] - verts0[e[0]])
            )
            v_dot(v_cross(n0, n1), e_dir)
    ];
    assert(min(signs) >= -1e-9, str("snub edge-face orientation sign should be non-negative, min=", min(signs)));

    same_on_swap = [
        for (ei = [0:1:len(edges)-1])
            let(
                e = edges[ei],
                raw = edge_faces[ei],
                a = _ps_snub_oriented_edge_faces(e, raw, face_n, verts0),
                b = _ps_snub_oriented_edge_faces(e, [raw[1], raw[0]], face_n, verts0)
            )
            (a[0] == b[0] && a[1] == b[1]) ? 1 : 0
    ];
    assert(min(same_on_swap) == 1, "snub edge-face orientation should be invariant to face-pair order");
}

module test_poly_snub__cube_edge_tris_near_equilateral() {
    p = hexahedron();
    q = poly_snub(p, verbose=0);
    verts = poly_verts(q);
    faces = poly_faces(q);
    edges = poly_edges(q);
    edge_faces = ps_edge_faces_table(faces, edges);
    tri_faces = [for (fi = [0:1:len(faces)-1]) if (len(faces[fi]) == 3) fi];
    tri_sq = [
        for (fi = tri_faces)
            let(nbrs = [for (ei = [0:1:len(edges)-1]) if (edge_faces[ei][0] == fi || edge_faces[ei][1] == fi) (edge_faces[ei][0] == fi ? edge_faces[ei][1] : edge_faces[ei][0])])
            if (len([for (n = nbrs) if (n >= 0 && len(faces[n]) == 4) n]) > 0) fi
    ];
    errs = [
        for (fi = tri_sq)
            let(f = faces[fi])
                let(
                    l0 = norm(verts[f[0]] - verts[f[1]]),
                    l1 = norm(verts[f[1]] - verts[f[2]]),
                    l2 = norm(verts[f[2]] - verts[f[0]]),
                    avg = (l0 + l1 + l2) / 3
                )
                max([abs(l0-avg), abs(l1-avg), abs(l2-avg)]) / avg
    ];
    err = (len(errs) == 0) ? 1 : max(errs);
    assert(err < 0.01, str("snub cube: edge triangles should be near equilateral err=", err));
}

module test_poly_snub__cube_default_global_edges_near_uniform() {
    p = hexahedron();
    q = poly_snub(p, verbose=0);
    spread = _edge_rel_spread(q);
    assert(spread < 0.02, str("snub cube default: global edge spread <2% got=", spread));
}

module test_poly_snub__cube_default_params_reasonable() {
    p = hexahedron();
    params = _ps_snub_default_params(p, verbose=0);
    assert(params[3] == "regular", "snub cube: regular-tier default");
    assert(params[2] > 0.03 && params[2] < 0.12, str("snub cube: c in expected range got=", params[2]));
    assert(params[1] > 8 && params[1] < 25, str("snub cube: angle in expected range got=", params[1]));
}

module test_poly_snub__fixed_c_angle_solver_nonzero() {
    a = _ps_snub_default_angle_c(hexahedron(), 0.07, steps=8, a_max=30, verbose=0);
    assert(a > 8 && a < 25, str("snub cube fixed-c angle should be nonzero got=", a));
}

module test_poly_snub__fixed_c_auto_beats_zero_angle() {
    p = hexahedron();
    q0 = poly_snub(p, c=0.07, angle=0, verbose=0);
    q1 = poly_snub(p, c=0.07, verbose=0);
    assert(_edge_rel_spread(q1) < _edge_rel_spread(q0), "snub cube fixed-c auto-angle improves edge uniformity vs angle=0");
}

module test_poly_snub__default_solver_returns_structured_overrides() {
    p = hexahedron();
    rows = ps_snub_default_profile(p, verbose=0);
    q0 = poly_snub(p, verbose=0);
    q1 = poly_snub(p, profile=rows, verbose=0);
    assert(len(rows) > 0, "snub structured defaults should return rows");
    assert(_max_vertex_diff(q0, q1) < 1e-7, "snub structured defaults should recreate auto result");
}

module test_poly_snub__profile_face_angle_overrides_scalar() {
    p = hexahedron();
    q0 = poly_snub(p, angle=0, c=0.07, df=0.05, verbose=0);
    q1 = poly_snub(p, angle=0, c=0.07, df=0.05, profile=[["face", "family", 0, ["angle", 18]]], verbose=0);
    qx = poly_snub(p, angle=18, c=0.07, df=0.05, verbose=0);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "snub profile face angle should match explicit angle");
    assert(_max_vertex_diff(q1, q0) > 1e-4, "snub profile face angle should override scalar angle");
}

module test_poly_snub__profile_face_df_overrides_scalar() {
    p = hexahedron();
    q1 = poly_snub(p, angle=15, c=0.07, df=0.02, profile=[["face", "family", 0, ["df", 0.06]]], verbose=0);
    qx = poly_snub(p, angle=15, c=0.07, df=0.06, verbose=0);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "snub profile face df should match explicit df");
}

module test_poly_snub__profile_vert_c_overrides_scalar() {
    p = hexahedron();
    q1 = poly_snub(p, angle=15, c=0.02, df=0.05, profile=[["vert", "family", 0, ["c", 0.08]]], verbose=0);
    qx = poly_snub(p, angle=15, c=0.08, df=0.05, verbose=0);
    assert(_max_vertex_diff(q1, qx) < 1e-7, "snub profile vert c should match explicit c");
}

// Informational performance smoke test for default snub solving.
// This is intentionally non-failing and opt-in to avoid slowing normal CI/dev runs.
module perf_snub__defaults_smoke() {
    echo("PERF_SNUB: start cube default params");
    p0 = _ps_snub_default_params(hexahedron(), verbose=0);
    echo("PERF_SNUB: done cube default params", p0);

    echo("PERF_SNUB: start dodeca default params");
    p1 = _ps_snub_default_params(dodecahedron(), verbose=0);
    echo("PERF_SNUB: done dodeca default params", p1);
}

module test_transform_vertex_fan_paths__cuboctahedron_valid_outputs() {
    p = cuboctahedron();
    qs = [
        poly_truncate(p, 0.12),
        poly_rectify(p),
        poly_cantellate(p, df=0.04),
        poly_cantitruncate(p, t=0.08, c=0.02)
    ];

    for (q = qs)
        assert_poly_valid(q);
}

// suite
module run_TestTruncation() {
    test__ps_unique_points__dedups_with_eps();
    test__ps_face_points_to_indices__maps();

    test__ps_corner_t__equilateral_is_one_thirdish();
    test__ps_truncate_default_t__tetra_one_thirdish();

    test_poly_truncate__tetra_counts_at_one_third();
    test_poly_truncate__miswound_input_uses_oriented_fan();
    test_poly_truncate__t_zero_counts_preserved();
    test_poly_chamfer__cube_face_counts();
    test_poly_truncate_then_dual__counts_relations();
    test_poly_rectify__tetra_counts();
    test_poly_truncate__t_half_edge_fraction_matches_strict_rectify();
    test_poly_truncate__intrinsic_overlap_uses_realized_fractions();
    test_poly_truncate__star_vertex_cap_allowed();
    test_poly_rectify__star_vertex_cap_allowed();
    test_poly_truncate__star_antiprism_keeps_star_ok_output();
    test_poly_truncate__cap_mode_profile_overrides_by_vertex();
    test_poly_truncate__off_center_dual_retains_skew_quadrilateral_cap();
    test_poly_truncate__centric_cuboid_cap_is_planar();
    test_poly_truncate__radial_cuboid_caps_are_planar();
    test_poly_truncate__polar_cuboid_caps_use_reciprocal_faces();
    test_poly_truncate__polar_accepts_reciprocation_sphere();
    test_poly_truncate__polar_off_center_dual_keeps_coordinate_system();
    test_poly_truncate__cap_points_match_realization_record();
    test_poly_rectify__star_prism_keeps_star_ok_output();
    test_poly_cantitruncate__tetra_counts();
    test_poly_cantitruncate__cube_counts();
    test_poly_cantitruncate__dodeca_counts();
    test_poly_cantitruncate__cube_edge_face_adjacency();
    test_poly_cantitruncate__strict_exposes_tetrakis_vertex_cap_nonplanarity();
    test_poly_cantitruncate__off_center_dual_preserves_direct_incidence();
    test_poly_cantitruncate__profile_vertex_t_and_edge_de();
    test_poly_cantellate__profile_face_df_and_c();
    test_poly_cantitruncate__unsupported_profile_ignored();
    test_poly_cantitruncate__profile_face_c();
    test_poly_cantitruncate__profile_vert_t();
    test_poly_cantitruncate__profile_edge_c();
    test_ps_cantitruncate_profile_rows__direct_matches_scalar_cube();
    test_solve_cantitruncate_dominant_edges_profile_rows__matches_legacy_rows();
    test_ps_cantitruncate_profile_rows__default_c_applies_missing_sizes();
    test_poly_cantitruncate_dominant_edges__consistent_pairs();
    test_poly_cantitruncate_dominant_edges__planarity();
    test_great_rhombi__cube_square_faces();
    test_truncate__validity();
    
    test_truncate__tetra_archimedean_counts();
    test_truncate__octa_archimedean_counts();
    test_truncate__icosa_archimedean_counts();
    test_truncate__hexa_archimedean_counts();
    test_truncate__dodeca_archimedean_counts();
    test_poly_chamfer__positive_t_inward();
    test_poly_chamfer__tetra_changes_geom();
    test_poly_chamfer__skew_prism_shrinks_all_faces();
    test_transform_vertex_fan_paths__cuboctahedron_valid_outputs();
    test__ps_face_inset_bisector_2d__list_matches_scalar();
    test__ps_is_regular_base__detects_regular();
    test_poly_snub__cube_counts();
    test_poly_snub__dodeca_counts();
    test_poly_snub__cube_twist_moves_vertices();
    test_poly_snub__strict_exposes_tetrakis_vertex_cap_nonplanarity();
    test_poly_snub__strict_exposes_irregular_vertex_cap_nonplanarity();
    test_poly_snub__off_center_dual_preserves_direct_incidence();
    test__ps_snub_oriented_edge_faces__cube_consistent_handedness();
    test_poly_snub__cube_edge_tris_near_equilateral();
    test_poly_snub__cube_default_global_edges_near_uniform();
    test_poly_snub__cube_default_params_reasonable();
    test_poly_snub__fixed_c_angle_solver_nonzero();
    test_poly_snub__fixed_c_auto_beats_zero_angle();
    test_poly_snub__default_solver_returns_structured_overrides();
    test_poly_snub__profile_face_angle_overrides_scalar();
    test_poly_snub__profile_face_df_overrides_scalar();
    test_poly_snub__profile_vert_c_overrides_scalar();
    if (ENABLE_SNUB_PERF_SMOKE)
        perf_snub__defaults_smoke();
    else
        echo("NOTE: snub perf smoke test disabled");
}

run_TestTruncation();
