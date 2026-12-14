/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/edge_regions.scad>
use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/loop_shells.scad>
use <../../polysymmetrica/core/placement.scad>
use <../../polysymmetrica/core/truncation.scad>
use <../../polysymmetrica/models/platonics_all.scad>

EPS = 1e-8;

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

module assert_near(a, b, eps=EPS, msg="") {
    assert(abs(a - b) <= eps, str(msg, " expected=", b, " got=", a));
}

function _test_coord(points, axis) = [for (p = points) p[axis]];

function _test_shell_points_are_finite(points) =
    len([
        for (p = points)
            if (!is_undef(p) && len(p) == 3 && norm(p) < 1e9)
                1
    ]) == len(points);

function _test_shell_max_point_delta(a, b) =
    let(
        pts_a = ps_loop_shell_points(a),
        pts_b = ps_loop_shell_points(b)
    )
    max(concat(
        [0],
        [
            for (i = [0:1:len(pts_a)-1])
                for (axis = [0:1:2])
                    abs(pts_a[i][axis] - pts_b[i][axis])
        ]
    ));

module assert_shells_equivalent(a, b, msg="") {
    assert_int_eq(len(a), len(b), str(msg, " shell count"));

    for (i = [0:1:len(a)-1]) {
        assert_int_eq(ps_loop_shell_source_idx(a[i]), ps_loop_shell_source_idx(b[i]), str(msg, " shell source idx i=", i));
        assert(ps_loop_shell_source_kind(a[i]) == ps_loop_shell_source_kind(b[i]), str(msg, " shell source kind i=", i));
        assert(ps_loop_shell_faces(a[i]) == ps_loop_shell_faces(b[i]), str(msg, " shell faces i=", i));
        assert_int_eq(len(ps_loop_shell_points(a[i])), len(ps_loop_shell_points(b[i])), str(msg, " shell point count i=", i));
        assert(_test_shell_max_point_delta(a[i], b[i]) <= EPS, str(msg, " shell point coords i=", i));
    }
}

module test_ps_edge_region_shells__tetra_edge_single_atom() {
    p = tetrahedron();
    shells = ps_edge_region_shells(p, outset = 0.4, z0 = -0.3, z1 = 0.6, inter_radius = 12, edge_idx = 0);
    shell = shells[0];
    pts = ps_loop_shell_points(shell);

    assert_int_eq(len(shells), 1, "tetrahedron edge should have one edge-region atom");
    assert_int_eq(len(pts), 8, "edge shell should have bottom+top rectangle vertices");
    assert_int_eq(len(ps_loop_shell_faces(shell)), 8, "edge shell should have two triangulated caps plus four sides");
    assert(ps_loop_shell_source_kind(shell) == "edge_region", "edge shell source kind");
    assert_int_eq(ps_loop_shell_source_idx(shell), 0, "edge shell source idx");
    assert_near(min(_test_coord(pts, 2)), -0.3, EPS, "edge shell z min");
    assert_near(max(_test_coord(pts, 2)), 0.6, EPS, "edge shell z max");
    assert(_test_shell_points_are_finite(pts), "edge shell points should be finite");
}

module test_ps_edge_region_shells__uses_edge_placement_context() {
    p = hexahedron();
    place_on_edges(p, edge_len = 12, indices = 0) {
        shells = ps_edge_region_shells(p, outset = 0.4, z0 = -0.5, z1 = 1.5, edge_len = 12);
        pts = ps_loop_shell_points(shells[0]);

        assert_int_eq(len(shells), 1, "cube edge should have one edge-region atom");
        assert_int_eq(ps_loop_shell_source_idx(shells[0]), $ps_edge_idx, "edge shell should inherit source edge idx");
        assert_near(min(_test_coord(pts, 0)), -$ps_edge_len / 2, EPS, "context edge shell x min");
        assert_near(max(_test_coord(pts, 0)), $ps_edge_len / 2, EPS, "context edge shell x max");
        assert_near(min(_test_coord(pts, 2)), -0.5, EPS, "context edge shell z min");
        assert_near(max(_test_coord(pts, 2)), 1.5, EPS, "context edge shell z max");
    }
}

module test_ps_edge_region_shells__anti_tet_splits_some_edges() {
    p = poly_truncate(tetrahedron(), t = -0.5);
    edge_count = len(ps_edge_sites(p));
    shell_counts = [
        for (ei = [0:1:edge_count-1])
            len(ps_edge_region_shells(p, outset = 0.2, z0 = -0.2, z1 = 0.2, inter_radius = 10, edge_idx = ei))
    ];

    assert(max(shell_counts) > 1, str("anti-truncated tetrahedron should split at least one edge into multiple atoms counts=", shell_counts));
}

module test_ps_edge_region_shells__crossing_side_constraints_split_z_range() {
    p = poly_truncate(tetrahedron(), t = -1);
    edge_count = len(ps_edge_sites(p));
    shell_counts = [
        for (ei = [0:1:edge_count-1])
            len(ps_edge_region_shells(p, outset = 1.4, z0 = -1.2, z1 = 2, inter_radius = 26, edge_idx = ei))
    ];

    assert(max(shell_counts) > 1, str("crossing side constraints should split edge region shells counts=", shell_counts));
}

module test_ps_edge_region_shells__crossing_wedges_are_lhr_outward() {
    p = poly_truncate(tetrahedron(), t = -1);
    edge_count = len(ps_edge_sites(p));
    shells = [
        for (ei = [0:1:edge_count-1])
            each ps_edge_region_shells(p, outset = 1.4, z0 = -1.2, z1 = 2, inter_radius = 26, edge_idx = ei)
    ];
    wedge_shells = [
        for (shell = shells)
            if (len(ps_loop_shell_points(shell)) == 6)
                shell
    ];
    inward_wedges = [
        for (shell = wedge_shells)
            if (_ps_faces_signed_volume6_rhr(ps_loop_shell_points(shell), ps_loop_shell_faces(shell)) >= -EPS)
                shell
    ];

    assert(len(wedge_shells) > 0, "crossing case should produce wedge shells");
    assert_int_eq(len(inward_wedges), 0, "crossing wedge shells should be LHR outward");
}

module test_ps_edge_region_shells__side_constraints_preserve_identity() {
    constraints = [[0, -0.4], [0, 0.4]];
    bottom_ys = _ps_er_side_ys_for_z(constraints, -1);
    top_ys = _ps_er_side_ys_for_z(constraints, 1);

    assert_near(bottom_ys[0], -0.4, EPS, "bottom left constraint should keep its source identity");
    assert_near(bottom_ys[1], 0.4, EPS, "bottom right constraint should keep its source identity");
    assert_near(top_ys[0], -0.4, EPS, "top left constraint should keep its source identity");
    assert_near(top_ys[1], 0.4, EPS, "top right constraint should keep its source identity");
}

module test_ps_edge_region_shells__crossing_constraints_are_split_at_crossing_z() {
    ranges = _ps_er_stable_z_ranges([1, -0.4], [-1, 0.4], -1, 1, EPS);

    assert_int_eq(len(ranges), 2, "crossing constraints should split into two stable z ranges");
    assert_near(ranges[0][1], 0.4, EPS, "first split should end at crossing z");
    assert_near(ranges[1][0], 0.4, EPS, "second split should start at crossing z");
}

module test_ps_edge_region_shells_from_context__matches_oneoff_tetra() {
    p = tetrahedron();
    ctx = ps_edge_region_context(p, inter_radius = 12);
    oneoff = ps_edge_region_shells(p, outset = 0.4, z0 = -0.3, z1 = 0.6, inter_radius = 12, edge_idx = 0);
    cached = ps_edge_region_shells_from_context(ctx, outset = 0.4, z0 = -0.3, z1 = 0.6, edge_idx = 0);

    assert_shells_equivalent(cached, oneoff, "tetra context path should match oneoff path");
}

module test_ps_edge_region_context__is_named_record() {
    ctx = ps_edge_region_context(tetrahedron(), inter_radius = 12);

    assert(is_object(ctx), "edge-region context should be an object");
    assert(ctx.record_kind == "edge_region_context", "edge-region context record kind");
    assert(len(ctx.edge_sites) == 6, "edge-region context edge sites");
    assert(len(ctx.face_sites) == 4, "edge-region context face sites");
    assert(len(ctx.face_span_sites) == 4, "edge-region context face span sites");
    assert(ctx.eps == EPS, "edge-region context tolerance");
}

module test_ps_edge_region_shells_from_context__matches_oneoff_crossing_wedges() {
    p = poly_truncate(tetrahedron(), t = -1);
    ctx = ps_edge_region_context(p, inter_radius = 26);
    edge_count = len(ps_edge_sites(p));

    for (ei = [0:1:edge_count-1]) {
        oneoff = ps_edge_region_shells(p, outset = 1.4, z0 = -1.2, z1 = 2, inter_radius = 26, edge_idx = ei);
        cached = ps_edge_region_shells_from_context(ctx, outset = 1.4, z0 = -1.2, z1 = 2, edge_idx = ei);

        assert_shells_equivalent(cached, oneoff, str("crossing context path should match oneoff path edge=", ei));
    }
}

module test_ps_current_edge_region_shells__matches_explicit_context() {
    p = poly_truncate(tetrahedron(), t = -1);
    ctx = ps_edge_region_context(p, inter_radius = 26);

    place_on_edges(p, inter_radius = 26, indices = 0, edge_regions = true) {
        current = ps_current_edge_region_shells(outset = 1.4, z0 = -1.2, z1 = 2);
        explicit = ps_edge_region_shells_from_context(ctx, outset = 1.4, z0 = -1.2, z1 = 2, edge_idx = $ps_edge_idx);

        assert_shells_equivalent(current, explicit, "current edge-region helper should use placement context");
    }
}

module run_TestEdgeRegions() {
    echo("Running TestEdgeRegions...");
    test_ps_edge_region_shells__tetra_edge_single_atom();
    test_ps_edge_region_shells__uses_edge_placement_context();
    test_ps_edge_region_shells__anti_tet_splits_some_edges();
    test_ps_edge_region_shells__crossing_side_constraints_split_z_range();
    test_ps_edge_region_shells__crossing_wedges_are_lhr_outward();
    test_ps_edge_region_shells__side_constraints_preserve_identity();
    test_ps_edge_region_shells__crossing_constraints_are_split_at_crossing_z();
    test_ps_edge_region_shells_from_context__matches_oneoff_tetra();
    test_ps_edge_region_context__is_named_record();
    test_ps_edge_region_shells_from_context__matches_oneoff_crossing_wedges();
    test_ps_current_edge_region_shells__matches_explicit_context();
    echo("TestEdgeRegions passed");
}

run_TestEdgeRegions();

cube([0.01, 0.01, 0.01], center = true);
