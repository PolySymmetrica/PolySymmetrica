/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/enriched_poly.scad>
use <../../polysymmetrica/core/loop_shells.scad>
use <../../polysymmetrica/core/placement.scad>
use <../../polysymmetrica/core/prisms.scad>
use <../../polysymmetrica/core/segments.scad>
use <../../polysymmetrica/core/validate.scad>
use <../../polysymmetrica/core/truncation.scad>
use <../../polysymmetrica/core/vertex.scad>
use <../../polysymmetrica/models/tetrahedron.scad>

EPS = 1e-8;
STAR_FACE_IDX = 1;
TRI_FACE_IDX = 12;
ANTI_FACE_IDX = 0;

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

module assert_list_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

module assert_near(a, b, eps=EPS, msg="") {
    assert(abs(a - b) <= eps, str(msg, " expected=", b, " got=", a));
}

function _test_punch_poly() =
    poly_antiprism(7, 3, angle = 15);

function _test_punch_poly_angle0() =
    poly_antiprism(7, 3, angle = 0);

function _test_penta_punch_poly() =
    poly_antiprism(5, 2, angle = 15);

function _test_antitet_poly() =
    poly_truncate(tetrahedron(), t = -0.5);

function _test_face_site(poly, face_idx) =
    ps_face_sites(poly)[face_idx];

function _test_source_counts(records, source_idx_pos, n) =
    [
        for (ei = [0:1:n-1])
            len([for (r = records) if (r[source_idx_pos] == ei) 1])
    ];

function _test_replay_kind_count(sites, kind) =
    len([for (s = sites) if (ps_replay_site_foreign_kind(s) == kind) 1]);

function _test_span_kind_count(sites, kind) =
    len([for (s = sites) if (ps_boundary_span_site_kind(s) == kind) 1]);

function _test_seg_intersects(a, b, c, d, eps=EPS) =
    let(
        r = b - a,
        s = d - c,
        den = r[0] * s[1] - r[1] * s[0],
        q = c - a,
        ta = (abs(den) <= eps) ? undef : ((q[0] * s[1] - q[1] * s[0]) / den),
        tb = (abs(den) <= eps) ? undef : ((q[0] * r[1] - q[1] * r[0]) / den)
    )
    !is_undef(ta) && !is_undef(tb) && ta > eps && ta < 1 - eps && tb > eps && tb < 1 - eps;

function _test_loop_self_hits(loop, eps=EPS) =
    let(n = len(loop))
    [
        for (i = [0:1:n-1])
            for (j = [i+1:1:n-1])
                if (abs(i - j) > 1 && !(i == 0 && j == n - 1))
                    if (_test_seg_intersects(loop[i], loop[(i + 1) % n], loop[j], loop[(j + 1) % n], eps))
                        [i, j]
    ];

function _test_shell_caps_are_simple(shell, eps=EPS) =
    len(_test_loop_self_hits(ps_loop_shell_bottom_loop2d(shell), eps)) == 0
        && len(_test_loop_self_hits(ps_loop_shell_top_loop2d(shell), eps)) == 0;

function _test_shell_caps_differ(shell, eps=EPS) =
    let(
        bottom = ps_loop_shell_bottom_loop2d(shell),
        top = ps_loop_shell_top_loop2d(shell)
    )
    len([
        for (i = [0:1:min(len(bottom), len(top))-1])
            if (norm(top[i] - bottom[i]) > eps)
                1
    ]) > 0;

function _test_loop_matches_face_winding(loop, eps=EPS) =
    ps_seam_clearance_loop_area(loop) * _ps_seg_poly_area2($ps_face_pts2d) > eps;

function _test_maybe_reverse(list) =
    is_undef(list) ? undef : _ps_reverse(list);

function _test_reversed_face_context(face_ctx) =
    ps_face_local_context(
        _ps_reverse(ps_face_local_context_pts3d_local(face_ctx)),
        _ps_reverse(ps_face_local_context_pts2d(face_ctx)),
        ps_face_local_context_idx(face_ctx),
        ps_face_local_context_poly_faces_idx(face_ctx),
        ps_face_local_context_poly_verts_local(face_ctx),
        _test_maybe_reverse(ps_face_local_context_neighbors_idx(face_ctx)),
        _test_maybe_reverse(ps_face_local_context_dihedrals(face_ctx)),
        ps_face_local_context_poly_center_local(face_ctx)
    );

function _test_loop_matches_context_winding(loop, face_ctx, eps=EPS) =
    ps_seam_clearance_loop_area(loop) * _ps_seg_poly_area2(ps_face_local_context_pts2d(face_ctx)) > eps;

function _test_coincident_intrusion_verts_local() =
    [
        [-2, -2, 0], [2, -2, 0], [2, 2, 0], [-2, 2, 0],
        [0, -2, -1], [0, 0, 1], [0, 2, -1],
        [0, -2, -1], [0, 0, 1], [0, 2, -1]
    ];

function _test_coincident_intrusion_faces_idx() =
    [
        [0, 1, 2, 3],
        [4, 5, 6],
        [7, 8, 9]
    ];

function _test_duplicate_face_cut_verts_local() =
    [
        [-2, -2, 0], [2, -2, 0], [2, 2, 0], [-2, 2, 0],
        [-1, -1, -1], [1, -1, 1], [1, 1, 1], [-1, 1, -1]
    ];

function _test_duplicate_face_cut_faces_idx() =
    [
        [0, 1, 2, 3],
        [4, 5, 6, 7]
    ];

module test_ps_face_arrangement__7_3_15_star_has_stable_structure() {
    site = _test_face_site(_test_punch_poly(), STAR_FACE_IDX);
    arr = ps_face_arrangement(ps_face_site_pts3d_local(site));

    assert_int_eq(len(arr[1]), 14, "star face crossing count");
    assert_int_eq(len(arr[2]), 21, "star face arrangement node count");
    assert_int_eq(len(arr[3]), 35, "star face arrangement span count");
    assert_int_eq(len(arr[4]), 16, "star face arrangement cell count");
    assert_list_eq(
        _test_source_counts(arr[3], 3, len(ps_face_site_pts2d(site))),
        [5, 5, 5, 5, 5, 5, 5],
        "star face split spans should distribute evenly across source edges"
    );
    assert_list_eq(
        [for (c = arr[1]) [c[0], c[2]]],
        [[0, 2], [0, 3], [0, 4], [0, 5], [1, 3], [1, 4], [1, 5], [1, 6], [2, 4], [2, 5], [2, 6], [3, 5], [3, 6], [4, 6]],
        "star face crossing source-edge pairs"
    );
}

module test_ps_face_frame_normal__anti_and_retro_caps_are_cyclic_invariant() {
    anti = poly_truncate(tetrahedron(), t = -1);
    retro = poly_antiprism(7, 4);

    for (poly = [anti, retro])
        for (f = poly_faces(poly))
            let(
                rotated = [for (i = [0:1:len(f)-1]) f[(2 + i) % len(f)]],
                n = ps_face_frame_normal(poly_verts(poly), f),
                n_rotated = ps_face_frame_normal(poly_verts(poly), rotated),
                n_reversed = ps_face_frame_normal(poly_verts(poly), _ps_reverse(f))
            ) {
                assert(v_dot(n, n_rotated) > 1 - 1e-9, "shape face normal should survive cyclic reindexing");
                assert(v_dot(n, n_reversed) < -1 + 1e-9, "shape face normal should flip on cycle reversal");
            }
}

module test_ps_face_boundary_model__7_3_15_star_has_true_nonzero_boundary() {
    site = _test_face_site(_test_punch_poly(), STAR_FACE_IDX);
    face_pts3d_local = ps_face_site_pts3d_local(site);
    bm = ps_face_boundary_model(face_pts3d_local);
    segments = ps_face_segments(face_pts3d_local);

    assert_int_eq(len(bm[1]), 1, "star face nonzero filled cell count");
    assert_int_eq(len(bm[2]), 1, "star face nonzero boundary loop count");
    assert_int_eq(len(bm[3]), 14, "star face nonzero boundary span count");
    assert_list_eq(
        _test_source_counts(bm[3], 2, len(ps_face_site_pts2d(site))),
        [2, 2, 2, 2, 2, 2, 2],
        "star face boundary spans should distribute evenly across source edges"
    );
    assert_int_eq(len(segments), 1, "star face nonzero should produce one visible filled segment");
    assert_list_eq(
        segments[0][2],
        [0, 4, 5, 2, 3, 0, 1, 5, 6, 3, 4, 1, 2, 6],
        "star face filled segment source-edge lineage"
    );
}

module test_ps_face_boundary_span_sites__classifies_full_and_partial_source_spans() {
    place_on_faces(_test_punch_poly_angle0()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            sites = _ps_face_boundary_span_sites(
                $ps_face_pts3d_local,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                EPS
            );

            assert_int_eq(len(sites), 3, "simple triangle should expose three boundary spans");
            assert_int_eq(_test_span_kind_count(sites, "source_edge"), 3, "simple triangle spans should be full source edges");
            assert_int_eq(_test_span_kind_count(sites, "source_partial"), 0, "simple triangle should not expose partial source spans");
        }
    }

    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == STAR_FACE_IDX) {
            sites = _ps_face_boundary_span_sites(
                $ps_face_pts3d_local,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                EPS
            );

            assert_int_eq(len(sites), 14, "star face should expose split boundary spans");
            assert_int_eq(_test_span_kind_count(sites, "source_edge"), 0, "star face should not treat split spans as full source edges");
            assert_int_eq(_test_span_kind_count(sites, "source_partial"), 14, "star face split spans should be source_partial");
        }
    }

    assert(
        _ps_seg_boundary_span_public_kind("cut", undef, undef, EPS) == "generated_cut",
        "future non-source raw spans should map to generated_cut"
    );
}

module test_ps_face_filled_boundary_source_edges__7_3_15_star_groups_surviving_spans() {
    site = _test_face_site(_test_punch_poly(), STAR_FACE_IDX);
    source_edges = ps_face_filled_boundary_source_edges(ps_face_site_pts3d_local(site));

    assert_int_eq(len(source_edges), 7, "star face should expose one filled-boundary record per source edge");
    assert_list_eq([for (e = source_edges) e[0]], [0, 1, 2, 3, 4, 5, 6], "star face source-edge ids");
    assert_list_eq([for (e = source_edges) len(e[2])], [2, 2, 2, 2, 2, 2, 2], "star face surviving span count per source edge");
    assert_list_eq(
        [for (e = source_edges) [for (span = e[2]) span[8]]],
        [[-1, -1], [-1, -1], [-1, -1], [-1, -1], [-1, -1], [-1, -1], [-1, -1]],
        "star face filled side per surviving span"
    );
    assert_near(source_edges[0][2][0][3], 0, EPS, "star face source edge 0 first span t0");
    assert_near(source_edges[0][2][0][4], 0.356896, 1e-6, "star face source edge 0 first span t1");
    assert_near(source_edges[0][2][1][3], 0.643104, 1e-6, "star face source edge 0 second span t0");
    assert_near(source_edges[0][2][1][4], 1, EPS, "star face source edge 0 second span t1");
}

module test_ps_face_geom_cut_entries__7_3_15_triangle_records_foreign_cutters() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    cuts = ps_face_geom_cut_entries(
        ps_face_site_pts3d_local(site),
        ps_face_site_idx(site),
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        filter_parent = true
    );

    assert_int_eq(len(cuts), 6, "triangle punch-through cut count");
    assert_list_eq(
        [for (c = cuts) c[1]],
        [3, 8, 9, 10, 14, 15],
        "triangle punch-through cutter face ids"
    );
    assert(
        min([for (c = cuts) c[2]]) > 90 && max([for (c = cuts) c[2]]) < 140,
        str("triangle punch-through cut dihedrals should stay in expected range: ", [for (c = cuts) c[2]])
    );
}

module test_ps_face_geom_cut_entries__7_3_prism_merges_foreign_quad_fragments() {
    p = poly_prism(7, 3);
    place_on_faces(p) {
        if ($ps_face_idx == 2) {
            enriched = ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context);
            cuts = ps_face_geom_cut_entries(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                EPS,
                true,
                enriched
            );

            assert_int_eq(len(cuts), 4, "7/3 prism side should have one cut per foreign quad");
            assert_list_eq(
                [for (c = cuts) c[1]],
                [4, 5, 6, 7],
                "7/3 prism side foreign cutters should not be split by triangulation"
            );
        }
    }
}

module test_ps_face_foreign_intrusion_records__7_3_15_triangle_wraps_exact_face_cuts() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    records = ps_face_foreign_intrusion_records(
        ps_face_site_pts3d_local(site),
        ps_face_site_idx(site),
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        filter_parent = true
    );

    assert_int_eq(len(records), 6, "triangle punch-through intrusion count");
    for (record = records)
        assert(
            is_object(record)
                && has_key(record, "kind")
                && has_key(record, "target_face_idx")
                && has_key(record, "segment2d_local"),
            "intrusion record schema"
        );
    assert_list_eq(
        [for (r = records) ps_intrusion_kind(r)],
        ["face_plane_cut", "face_plane_cut", "face_plane_cut", "face_plane_cut", "face_plane_cut", "face_plane_cut"],
        "triangle intrusion kinds"
    );
    assert_list_eq(
        [for (r = records) ps_intrusion_target_face_idx(r)],
        [TRI_FACE_IDX, TRI_FACE_IDX, TRI_FACE_IDX, TRI_FACE_IDX, TRI_FACE_IDX, TRI_FACE_IDX],
        "triangle intrusion target face ids"
    );
    assert_list_eq(
        [for (r = records) ps_intrusion_foreign_kind(r)],
        ["face", "face", "face", "face", "face", "face"],
        "triangle intrusion foreign kinds"
    );
    assert_list_eq(
        [for (r = records) ps_intrusion_foreign_idx(r)],
        [3, 8, 9, 10, 14, 15],
        "triangle intrusion foreign face ids"
    );
    assert_list_eq(
        [for (r = records) ps_intrusion_confidence(r)],
        ["exact", "exact", "exact", "exact", "exact", "exact"],
        "triangle intrusion confidence"
    );
    assert_list_eq([for (r = records) len(ps_intrusion_segment2d_local(r))], [2, 2, 2, 2, 2, 2], "triangle intrusion segment arities");
    assert(
        min([for (r = records) ps_intrusion_dihedral(r)]) > 90 && max([for (r = records) ps_intrusion_dihedral(r)]) < 140,
        str("triangle intrusion dihedrals should stay in expected range: ", [for (r = records) ps_intrusion_dihedral(r)])
    );
}

module test_ps_intrusion_describe_str__summary() {
    record = _ps_intrusion_record("face_plane_cut", TRI_FACE_IDX, "face", 3, [[-1, 0], [1, 0]], 120, "exact");
    s = ps_intrusion_describe_str(record);
    assert(s == "Intrusion(kind=face_plane_cut, target_face_idx=12, foreign_kind=face, foreign_idx=3)", "intrusion summary string");
}

module test_ps_face_foreign_intrusion_records__preserves_coincident_foreign_face_provenance() {
    face_pts2d = [[-2, -2], [2, -2], [2, 2], [-2, 2]];
    records = ps_face_foreign_intrusion_records(
        face_pts2d,
        0,
        _test_coincident_intrusion_faces_idx(),
        _test_coincident_intrusion_verts_local(),
        filter_parent = true
    );

    assert_int_eq(len(records), 2, "coincident cuts from distinct foreign faces should both survive");
    assert_list_eq([for (r = records) ps_intrusion_foreign_idx(r)], [1, 2], "coincident intrusion foreign face ids");
    assert_list_eq(
        [for (r = records) ps_intrusion_segment2d_local(r)],
        [ps_intrusion_segment2d_local(records[0]), ps_intrusion_segment2d_local(records[0])],
        "coincident intrusion segments remain geometrically identical"
    );
}

module test_ps_face_foreign_face_replay_sites__7_3_15_triangle_builds_target_local_frames() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    replay = ps_face_foreign_face_replay_sites(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );

    assert_int_eq(len(replay), 6, "triangle foreign face replay site count");
    for (s = replay) {
        assert(is_object(s), "replay site should be an object");
        assert(has_key(s, "idx") && has_key(s, "frame") && has_key(s, "face_site"), "triangle replay site schema");
    }
    assert_list_eq(
        [for (s = replay) ps_replay_site_foreign_idx(s)],
        [3, 8, 9, 10, 14, 15],
        "triangle replay foreign face ids"
    );
    assert_list_eq(
        [for (s = replay) ps_replay_site_foreign_kind(s)],
        ["face", "face", "face", "face", "face", "face"],
        "triangle replay foreign kinds"
    );
    assert_list_eq(
        [for (s = replay) len(ps_replay_site_intrusion_segment2d_local(s))],
        [2, 2, 2, 2, 2, 2],
        "triangle replay keeps target-local intrusion segment"
    );
    assert_list_eq(
        [for (s = replay) len(ps_replay_site_face_pts2d(s))],
        [3, 3, 3, 3, 3, 3],
        "triangle replay face point arities"
    );

    for (s = replay) {
        assert(is_object(s), "replay site should be an object");
        assert(ps_replay_site_frame(s) == s["frame"], "replay frame should be stored in named member");
        assert_near(norm(ps_replay_site_ex_local(s)), 1, EPS, "replay ex is unit");
        assert_near(norm(ps_replay_site_ey_local(s)), 1, EPS, "replay ey is unit");
        assert_near(norm(ps_replay_site_ez_local(s)), 1, EPS, "replay ez is unit");
        assert_near(v_dot(ps_replay_site_ex_local(s), ps_replay_site_ey_local(s)), 0, EPS, "replay ex/ey orthogonal");
        assert_near(v_dot(ps_replay_site_ex_local(s), ps_replay_site_ez_local(s)), 0, EPS, "replay ex/ez orthogonal");
        assert_near(v_dot(ps_replay_site_ey_local(s), ps_replay_site_ez_local(s)), 0, EPS, "replay ey/ez orthogonal");
        assert(max([for (p = ps_replay_site_face_pts3d_local(s)) abs(p[2])]) <= 1e-6, "planar replay face lies near local z=0");
    }
}

module test_ps_face_foreign_replay_context_helpers__match_public_wrappers() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    face_public = ps_face_foreign_face_replay_sites(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );
    face_ctx = ps_face_foreign_face_replay_sites(face_pts2d, ps_face_site_idx(site), target_ctx, EPS, true);
    proxy_public = ps_face_foreign_proxy_replay_sites(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );
    proxy_ctx = ps_face_foreign_proxy_replay_sites(face_pts2d, ps_face_site_idx(site), target_ctx, EPS, true);

    assert(face_ctx == face_public, "context face replay helper should match public wrapper output");
    assert(proxy_ctx == proxy_public, "context proxy replay helper should match public wrapper output");
    assert_int_eq(_test_replay_kind_count(proxy_ctx, "face"), 6, "context proxy replay face count");
    assert(_test_replay_kind_count(proxy_ctx, "edge") > 0, "context proxy replay should include edge candidates");
    assert(_test_replay_kind_count(proxy_ctx, "vertex") > 0, "context proxy replay should include vertex candidates");
}

module test_ps_face_foreign_proxy_replay_sites__7_3_15_triangle_includes_edge_and_vertex_candidates() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    replay = ps_face_foreign_proxy_replay_sites(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );

    assert_int_eq(_test_replay_kind_count(replay, "face"), 6, "triangle proxy replay exact face count");
    assert(_test_replay_kind_count(replay, "edge") > 0, "triangle proxy replay should include edge candidates");
    assert(_test_replay_kind_count(replay, "vertex") > 0, "triangle proxy replay should include vertex candidates");

    for (s = replay) {
        assert(is_object(s), "proxy replay site should be an object");
        assert(has_key(s, "idx") && has_key(s, "frame") && has_key(s, "foreign_kind"), "proxy replay site schema");
        assert(ps_replay_site_frame(s) == s["frame"], "proxy replay frame should be stored in named member");
        assert_near(norm(ps_replay_site_ex_local(s)), 1, EPS, "proxy replay ex is unit");
        assert_near(norm(ps_replay_site_ey_local(s)), 1, EPS, "proxy replay ey is unit");
        assert_near(norm(ps_replay_site_ez_local(s)), 1, EPS, "proxy replay ez is unit");
        if (ps_replay_site_foreign_kind(s) == "face")
            assert(ps_replay_site_intrusion_confidence(s) == "exact", "face replay confidence");
        if (ps_replay_site_foreign_kind(s) != "face")
            assert(ps_replay_site_intrusion_confidence(s) == "candidate", "edge/vertex replay confidence");
    }
}

module test_ps_face_foreign_proxy_replay_sites__5_2_15_triangle_includes_all_intruding_face_boundary_edges() {
    site = _test_face_site(_test_penta_punch_poly(), 2);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    replay = ps_face_foreign_proxy_replay_sites(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );

    assert_int_eq(_test_replay_kind_count(replay, "face"), 3, "pentagram triangle proxy replay exact face count");
    assert_int_eq(_test_replay_kind_count(replay, "edge"), 7, "pentagram triangle proxy replay boundary edge candidate count");
    assert_int_eq(_test_replay_kind_count(replay, "vertex"), 5, "pentagram triangle proxy replay boundary vertex candidate count");
}

module test_ps_face_foreign_proxy_replay_sites__preserves_duplicate_exact_face_cut_records() {
    records = [
        _ps_intrusion_record("face_plane_cut", 0, "face", 1, [[-1, -0.5], [1, -0.5]], 90, "exact"),
        _ps_intrusion_record("face_plane_cut", 0, "face", 1, [[-1, 0.5], [1, 0.5]], 90, "exact")
    ];
    replay = _ps_face_foreign_proxy_replay_sites_from_records(
        0,
        records,
        _test_duplicate_face_cut_faces_idx(),
        _test_duplicate_face_cut_verts_local(),
        [0, 0, 0]
    );
    face_sites = [for (s = replay) if (ps_replay_site_foreign_kind(s) == "face") s];

    assert_int_eq(_test_replay_kind_count(replay, "face"), 2, "duplicate exact face records should both replay");
    assert_int_eq(_test_replay_kind_count(replay, "edge"), 4, "duplicate face records should share deduped edge candidates");
    assert_int_eq(_test_replay_kind_count(replay, "vertex"), 4, "duplicate face records should share deduped vertex candidates");
    assert_list_eq(
        [for (s = face_sites) ps_replay_site_intrusion_segment2d_local(s)],
        [ps_intrusion_segment2d_local(records[0]), ps_intrusion_segment2d_local(records[1])],
        "duplicate exact face records should preserve distinct cut segments"
    );
}

module test_ps_face_foreign_proxy_volume_groups__7_3_15_triangle_groups_exact_face_cuts() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    groups = ps_face_foreign_proxy_volume_groups(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );

    assert(len(groups) > 0, "triangle proxy volume groups should be present");
    for (group = groups)
        assert(
            is_object(group)
            && has_key(group, "kind")
            && has_key(group, "face_idxs")
            && has_key(group, "records"),
            "proxy volume group schema"
        );
    assert_list_eq(
        [for (g = groups) ps_proxy_volume_group_face_idxs(g)],
        [[3, 9, 10], [8, 14, 15]],
        "triangle proxy volume groups should split into connected foreign face groups"
    );
    assert_list_eq(
        [for (g = groups) ps_proxy_volume_group_record_idxs(g)],
        [[0, 2, 3], [1, 4, 5]],
        "triangle proxy volume groups should preserve exact record ids"
    );

    for (g = groups) {
        assert(ps_proxy_volume_group_kind(g) == "foreign_proxy_volume_group", "volume group kind");
        assert_int_eq(ps_proxy_volume_group_target_face_idx(g), TRI_FACE_IDX, "volume group target face id");
        assert(len(ps_proxy_volume_group_edge_idxs(g)) > 0, "volume group should expose source edge provenance");
        assert(len(ps_proxy_volume_group_vertex_idxs(g)) > 0, "volume group should expose source vertex provenance");
        assert(len(ps_proxy_volume_group_records(g)) == len(ps_proxy_volume_group_record_idxs(g)), "volume group record arity");
    }
}

module test_ps_face_foreign_proxy_volume_groups__preserves_duplicate_exact_face_cut_records() {
    records = [
        _ps_intrusion_record("face_plane_cut", 0, "face", 1, [[-1, -0.5], [1, -0.5]], 90, "exact"),
        _ps_intrusion_record("face_plane_cut", 0, "face", 1, [[-1, 0.5], [1, 0.5]], 90, "exact")
    ];
    groups = _ps_face_foreign_proxy_volume_groups_from_records(
        0,
        records,
        _test_duplicate_face_cut_faces_idx(),
        _test_duplicate_face_cut_verts_local()
    );

    assert_int_eq(len(groups), 1, "duplicate exact records from one face should form one volume group");
    assert_list_eq(ps_proxy_volume_group_face_idxs(groups[0]), [1], "duplicate volume group face ids");
    assert_list_eq(ps_proxy_volume_group_record_idxs(groups[0]), [0, 1], "duplicate volume group should preserve both record ids");
    assert_int_eq(len(ps_proxy_volume_group_records(groups[0])), 2, "duplicate volume group should preserve both records");
    assert_int_eq(len(ps_proxy_volume_group_edge_idxs(groups[0])), 4, "duplicate volume group edge provenance");
    assert_int_eq(len(ps_proxy_volume_group_vertex_idxs(groups[0])), 4, "duplicate volume group vertex provenance");
}

module test_ps_proxy_volume_group_face_replay_sites__7_3_15_triangle_builds_renderable_units() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    groups = ps_face_foreign_proxy_volume_groups(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );
    group_sites = [
        for (g = groups)
            ps_proxy_volume_group_face_replay_sites(
                g,
                target_ctx
            )
    ];

    assert_list_eq([for (sites = group_sites) len(sites)], [3, 3], "volume groups should build grouped face replay units");
    assert_list_eq(
        [for (sites = group_sites) [for (s = sites) ps_replay_site_foreign_idx(s)]],
        [[3, 9, 10], [8, 14, 15]],
        "volume group face replay units should preserve group face ids"
    );

    for (sites = group_sites)
        for (s = sites) {
            assert(is_object(s), "volume group replay site should be an object");
            assert(has_key(s, "idx") && has_key(s, "frame") && has_key(s, "face_site"), "volume group replay site schema");
            assert(ps_replay_site_frame(s) == s["frame"], "volume group replay unit frame should be stored in named member");
            assert(ps_replay_site_foreign_kind(s) == "face", "volume group replay unit kind");
            assert(ps_replay_site_intrusion_confidence(s) == "exact", "volume group replay unit confidence");
            assert_int_eq(len(ps_replay_site_face_pts2d(s)), 3, "volume group replay unit face arity");
        }
}

module test_ps_proxy_volume_group_context_helpers__match_public_wrappers() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    face_pts2d = ps_face_site_pts2d(site);
    target_ctx = ps_target_local_poly_context(
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        ps_face_site_poly_center_local(site)
    );
    groups_public = ps_face_foreign_proxy_volume_groups(
        face_pts2d,
        ps_face_site_idx(site),
        target_ctx,
        filter_parent = true
    );
    groups_ctx = ps_face_foreign_proxy_volume_groups(face_pts2d, ps_face_site_idx(site), target_ctx, EPS, true);
    group_sites_public = [
        for (g = groups_public)
            ps_proxy_volume_group_face_replay_sites(g, target_ctx)
    ];
    group_sites_ctx = [
        for (g = groups_ctx)
            ps_proxy_volume_group_face_replay_sites(g, target_ctx)
    ];

    assert(groups_ctx == groups_public, "context volume group helper should match public wrapper output");
    assert(group_sites_ctx == group_sites_public, "context volume group face replay helper should match public wrapper output");
}

module test_ps_replay_and_proxy_describe_str__summary() {
    frame = ps_placement_frame([0, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]);
    intrusion = _ps_intrusion_record("face_plane_cut", TRI_FACE_IDX, "face", 3, [[-1, 0], [1, 0]], 120, "exact");
    replay = object(
        idx=0,
        intrusion_record=intrusion,
        frame=frame,
        foreign_idx=3,
        face_pts2d=[[0, 0], [1, 0], [0, 1]],
        face_pts3d_local=[[0, 0, 0], [1, 0, 0], [0, 1, 0]],
        poly_verts_local=[[0, 0, 0], [1, 0, 0], [0, 1, 0]],
        poly_center_local=[0, 0, -1],
        face_verts_idx=[0, 1, 2],
        foreign_kind="face",
        intrusion_segment2d_local=[[-1, 0], [1, 0]],
        intrusion_dihedral=120,
        intrusion_confidence="exact",
        face_site=undef,
        edge_site=undef,
        vertex_site=undef
    );
    group = object(
        kind="foreign_proxy_volume_group",
        target_face_idx=TRI_FACE_IDX,
        idx=1,
        face_idxs=[3, 9],
        record_idxs=[0, 2],
        records=[intrusion],
        edge_idxs=[7, 8],
        vertex_idxs=[2, 4],
        support_face_idxs=[10]
    );

    replay_s = ps_replay_site_describe_str(replay);
    group_s = ps_proxy_volume_group_describe_str(group);

    assert(replay_s == "ReplaySite(idx=0, foreign_kind=face, foreign_idx=3, confidence=exact)", "replay summary string");
    assert(group_s == "ProxyVolumeGroup(target_face_idx=12, idx=1, face_count=2, edge_count=2, vertex_count=2)", "proxy volume group summary string");
}

module test_place_on_face_foreign_proxy_volume_groups__7_3_15_triangle_exposes_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_proxy_volume_groups() {
                assert($ps_proxy_volume_group_count > 0, "volume-group iterator count");
                assert($ps_proxy_volume_group_idx >= 0 && $ps_proxy_volume_group_idx < $ps_proxy_volume_group_count, "volume-group iterator idx bounds");
                assert($ps_proxy_volume_group_kind == "foreign_proxy_volume_group", "volume-group iterator kind");
                assert_int_eq($ps_proxy_volume_group_target_face_idx, TRI_FACE_IDX, "volume-group iterator target face id");
                assert($ps_proxy_kind == "foreign_volume_group", "volume-group proxy kind alias");
                assert($ps_proxy_source_kind == "volume_group", "volume-group proxy source-kind alias");
                assert_int_eq($ps_proxy_source_idx, $ps_proxy_volume_group_idx, "volume-group proxy source index alias");
                assert(len($ps_proxy_volume_group_face_idxs) > 0, "volume-group face ids");
                assert(len($ps_proxy_volume_group_records) == len($ps_proxy_volume_group_record_idxs), "volume-group record ids");
                assert(len($ps_proxy_volume_group_edge_idxs) > 0, "volume-group edge provenance");
                assert(len($ps_proxy_volume_group_vertex_idxs) > 0, "volume-group vertex provenance");
            }
        }
    }
}

module _test_assert_volume_group_face_render_context() {
    assert_int_eq($ps_proxy_volume_group_count, 2, "volume-group face iterator group count");
    assert_int_eq($ps_proxy_volume_unit_count, 3, "volume-group face iterator unit count");
    assert($ps_proxy_volume_unit_kind == "foreign_face", "volume-group face iterator unit kind");
    assert($ps_proxy_kind == "foreign_face", "volume-group face iterator proxy kind");
    assert($ps_proxy_source_kind == "face", "volume-group face iterator source kind");
    assert($ps_proxy_intrusion_confidence == "exact", "volume-group face iterator confidence");
    assert_int_eq($ps_proxy_volume_unit_record_idx, $ps_proxy_volume_group_record_idxs[$ps_proxy_volume_unit_idx], "volume-group face iterator record id");
    assert_int_eq($ps_face_idx, $ps_proxy_source_idx, "volume-group face iterator should run in source face context");
    assert_list_eq($ps_face_pts2d, $ps_proxy_face_pts2d, "volume-group face iterator face pts alias");
    assert_int_eq(len($ps_proxy_face_pts2d), 3, "volume-group face iterator face arity");
}

module test_place_on_face_foreign_proxy_volume_group_faces__7_3_15_triangle_exposes_render_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_proxy_volume_group_faces() {
                _test_assert_volume_group_face_render_context();
                assert(false, "volume-group face iterator should not dispatch child slot 1");
                assert(false, "volume-group face iterator should not dispatch child slot 2");
            }
        }
    }
}

module test_place_on_face_foreign_proxy_volume_group_hulls__7_3_15_triangle_exposes_hull_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_proxy_volume_group_hulls(point_r = 0.01, point_fn = 4) {
                assert_int_eq($ps_proxy_volume_group_count, 2, "volume-group hull iterator group count");
                assert($ps_proxy_kind == "foreign_volume_group_hull", "volume-group hull proxy kind");
                assert($ps_proxy_source_kind == "volume_group", "volume-group hull source kind");
                assert_int_eq($ps_proxy_source_idx, $ps_proxy_volume_group_idx, "volume-group hull source index alias");
                assert_int_eq($ps_proxy_volume_hull_vertex_count, len($ps_proxy_volume_group_vertex_idxs), "volume-group hull vertex count");
                assert(_ps_list_contains($ps_proxy_volume_group_vertex_idxs, $ps_proxy_volume_hull_vertex_idx), "volume-group hull vertex id belongs to group");
                assert_list_eq(
                    $ps_proxy_volume_hull_vertex_pos_local,
                    $ps_poly_verts_local[$ps_proxy_volume_hull_vertex_idx],
                    "volume-group hull vertex position"
                );
                sphere(r = 0.01, $fn = 4);
            }
        }
    }
}

module test_ps_face_visible_segments__7_3_15_triangle_splits_into_visible_cells() {
    site = _test_face_site(_test_punch_poly(), TRI_FACE_IDX);
    visible = ps_face_visible_segments(
        ps_face_site_pts3d_local(site),
        ps_face_site_idx(site),
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        filter_parent = true
    );

    assert_int_eq(len(visible), 3, "triangle punch-through visible segment count");
    assert_list_eq([for (seg = visible) len(seg[0])], [8, 3, 3], "triangle visible segment arities");
    assert_list_eq(
        [for (seg = visible) seg[3]],
        [
            ["parent", "parent", "parent", "cut", "cut", "cut", "cut", "cut"],
            ["parent", "cut", "cut"],
            ["parent", "parent", "cut"]
        ],
        "triangle visible segment edge-kind lineage"
    );
}

module test_ps_face_visible_segments__7_3_0_triangle_catches_meeting_cut_edges() {
    site = _test_face_site(_test_punch_poly_angle0(), TRI_FACE_IDX);
    face_pts3d_local = ps_face_site_pts3d_local(site);
    cuts = ps_face_geom_cut_entries(
        face_pts3d_local,
        ps_face_site_idx(site),
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        filter_parent = true
    );
    visible = ps_face_visible_segments(
        face_pts3d_local,
        ps_face_site_idx(site),
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        filter_parent = true
    );

    assert_int_eq(len(cuts), 6, "angle=0 triangle punch-through cut count");
    assert_list_eq(
        [for (c = cuts) c[1]],
        [3, 8, 9, 10, 14, 15],
        "angle=0 triangle punch-through cutter face ids"
    );
    assert_int_eq(len(visible), 5, "angle=0 triangle should split into five visible cells");
    assert_list_eq([for (seg = visible) len(seg[0])], [4, 3, 3, 3, 3], "angle=0 triangle visible segment arities");
    assert_list_eq(
        [for (seg = visible) seg[3]],
        [
            ["parent", "parent", "cut", "cut"],
            ["cut", "parent", "cut"],
            ["parent", "cut", "cut"],
            ["parent", "parent", "cut"],
            ["cut", "parent", "parent"]
        ],
        "angle=0 triangle visible segment edge-kind lineage"
    );
}

module test_ps_face_visible_segments__atut_past_zero_area_uses_semantic_target_winding() {
    p = poly_truncate(tetrahedron(), t = -1);
    site = _test_face_site(p, ANTI_FACE_IDX);
    face_pts3d_local = ps_face_site_pts3d_local(site);
    raw_sign = (_ps_seg_poly_area2(ps_xy(face_pts3d_local)) >= 0) ? 1 : -1;
    target_sign = _ps_seg_fill_target_sign(ps_face_arrangement(face_pts3d_local, 1e-4), 1e-4);
    bm = ps_face_boundary_model(face_pts3d_local, 1e-4);
    visible = ps_face_visible_segments(
        face_pts3d_local,
        ps_face_site_idx(site),
        ps_face_site_poly_faces_idx(site),
        ps_face_site_poly_verts_local(site),
        1e-4,
        true
    );

    assert(raw_sign != target_sign, "anti-tet regression should exercise raw area sign flip");
    assert_int_eq(len(bm[2]), 4, "anti-tet boundary model should preserve four atom loops past zero-area threshold");
    assert_int_eq(len(visible), 1, "anti-tet visible region should keep one visible atom");
    assert_int_eq(len(visible[0][0]), 3, "anti-tet visible atom should remain triangular");
    assert(
        _ps_seg_poly_area2(visible[0][0]) * target_sign > 1e-8,
        str("anti-tet visible atom should use semantic target winding area=", _ps_seg_poly_area2(visible[0][0]), " target_sign=", target_sign)
    );
}

module test_ps_face_seam_clearance_loops__5_2_15_triangle_faces_emit_hidden_cut_loops() {
    place_on_faces(_test_penta_punch_poly()) {
        if ($ps_face_idx == 2 || $ps_face_idx == 9) {
            loops = ps_face_seam_clearance_loops($ps_face_local_context, EPS, true);
            reversed_ctx = _test_reversed_face_context($ps_face_local_context);
            reversed_loops = ps_face_seam_clearance_loops(reversed_ctx, EPS, true);

            assert_int_eq(len(loops), 1, str("5/2+15 face ", $ps_face_idx, " should emit one seam-clearance loop"));
            assert(is_object(loops[0]) && loops[0]["record_kind"] == "seam_clearance_loop", "seam-clearance loop schema");
            assert(_test_loop_matches_face_winding(loops[0], EPS), "seam-clearance loop should match target-face winding");
            assert(len([for (k = ps_seam_clearance_loop_edge_kinds(loops[0])) if (k == "cut") 1]) > 0, "seam-clearance loop should contain cut edges");
            assert(len([for (d = ps_seam_clearance_loop_edge_dihedrals(loops[0])) if (!is_undef(d)) 1]) > 0, "seam-clearance loop should preserve cut dihedrals");
            assert(len(_test_loop_self_hits(ps_seam_clearance_loop_pts2d(loops[0]), EPS)) == 0, "seam-clearance loop should be simple");
            assert_int_eq(len(reversed_loops), len(loops), str("5/2+15 reversed face ", $ps_face_idx, " should preserve seam-clearance loops"));
            assert(_test_loop_matches_context_winding(reversed_loops[0], reversed_ctx, EPS), "reversed seam-clearance loop should match reversed target winding");
        }
    }
}

module test_ps_face_seam_clearance_loops__7_3_15_triangle_emits_ordered_cut_loops() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            loops = ps_face_seam_clearance_loops($ps_face_local_context, EPS, true);

            assert_int_eq(len(loops), 5, "7/3+15 triangle should emit hidden seam-clearance loops");
            for (loop = loops) {
                assert(is_object(loop) && loop["record_kind"] == "seam_clearance_loop", "seam-clearance loop schema");
                assert(_test_loop_matches_face_winding(loop, EPS), "7/3+15 clearance loop should match target-face winding");
                assert(len([for (k = ps_seam_clearance_loop_edge_kinds(loop)) if (k == "cut") 1]) > 0, "7/3+15 clearance loop should contain cut edges");
                assert(len([for (d = ps_seam_clearance_loop_edge_dihedrals(loop)) if (!is_undef(d)) 1]) > 0, "7/3+15 clearance loop should preserve cut dihedrals");
                assert(len(_test_loop_self_hits(ps_seam_clearance_loop_pts2d(loop), EPS)) == 0, "7/3+15 clearance loop should be simple");
            }
        }
    }
}

module test_ps_face_seam_clearance_loops__crossed_antiprism_keeps_exposed_cells() {
    eps = 1e-4;
    place_on_faces(poly_antiprism(7, 4), inter_radius = 20, indices = [2, 9]) {
        pts = $ps_face_pts2d;
        fi = $ps_face_idx;
        faces = $ps_poly_faces_idx;
        verts = $ps_poly_verts_local;
        area = abs(_ps_seg_poly_area2(pts));
        partition = _ps_face_cut_material_partition($ps_face_local_context, eps, true);
        material = partition.cells;
        loops = ps_face_seam_clearance_loops($ps_face_local_context, eps);

        assert(partition.has_material_rule, "closed crossed antiprism uses the material partition");
        assert_int_eq(len(material), 22, "crossed triangle has one record per bounded cell");
        assert_int_eq(len([for (r = material) if (is_undef(r.exposure_sign)) 1]), 0, "all 22 cells classify");
        for (expected = [[1, 0.129923], [-1, 0.478764], [0, 0.391313]]) {
            fraction = ps_sum([for (r = material) if (r.exposure_sign == expected[0]) abs(_ps_seg_poly_area2(r.cell[0]))]) / area;
            assert_near(fraction, expected[1], 1e-5, "crossed triangle exposure area fraction");
        }
        assert(len([
            for (r = material)
                if (r.exposure_sign == 1 && _ps_seg_pt_occluded(_ps_seg_cycle_probe_point(r.cell[0], eps), fi, faces, verts, eps))
                    1
        ]) > 0, "a remotely occluded patch still has an exposed +Z side");
        assert_near(ps_sum([for (loop = loops) abs(ps_seam_clearance_loop_area(loop))]) / area, 0.391313, 1e-5,
            "seam clearance only covers the buried fraction");
    }
}

module test_ps_face_seam_clearance_shells__stress_cases_emit_simple_caps() {
    place_on_faces(_test_penta_punch_poly()) {
        if ($ps_face_idx == 2 || $ps_face_idx == 9) {
            shells = ps_face_seam_clearance_shells(
                    $ps_face_local_context, -1.2, 1.2, 0.05, EPS, true,
                    max_slope_offset = 0.05);

            assert_int_eq(len(shells), 1, str("5/2+15 face ", $ps_face_idx, " clearance shell count"));
            for (shell = shells) {
                assert(_test_shell_caps_are_simple(shell, EPS), "5/2+15 clearance shell caps should be simple");
                assert(_test_shell_caps_differ(shell, EPS), "5/2+15 clearance shell should angle between caps");
            }
        }
    }

    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            shells = ps_face_seam_clearance_shells(
                    $ps_face_local_context, -1.2, 1.2, 0.05, EPS, true,
                    max_slope_offset = 0.05);

            assert_int_eq(len(shells), 5, "7/3+15 triangle clearance shell count");
            for (shell = shells) {
                assert(_test_shell_caps_are_simple(shell, EPS), "7/3+15 clearance shell caps should be simple");
            }
            assert(len([for (shell = shells) if (_test_shell_caps_differ(shell, EPS)) 1]) > 0,
                "7/3+15 clearance should still bevel exposed seams");
        }
    }
}

function _test_shared_clearance_edges(caps) =
    [
        for (i = [0:1:len(caps)-1], j = [i+1:1:len(caps)-1])
            let(a = caps[i], b = caps[j])
            for (k = [0:1:len(a)-1], m = [0:1:len(b)-1])
                if (_ps_seg2_eq([a[k], a[(k + 1) % len(a)]], [b[m], b[(m + 1) % len(b)]], EPS))
                    [a[k], a[(k + 1) % len(a)]]
    ];

module test_ps_face_seam_clearance_shells__7_3_prism_keeps_hidden_cells_joined() {
    place_on_faces(poly_prism(7, 3), inter_radius = 15, indices = 2) {
        shells = ps_face_seam_clearance_shells($ps_face_local_context, -0.8, 1.4, eps = EPS);
        assert_int_eq(len(shells), 3, "7/3 prism side hidden cell count");

        bottom = _test_shared_clearance_edges([for (shell = shells) ps_loop_shell_bottom_loop2d(shell)]);
        top = _test_shared_clearance_edges([for (shell = shells) ps_loop_shell_top_loop2d(shell)]);
        assert_int_eq(len(bottom), 2, "hidden shell joins must stay closed below the face");
        assert_int_eq(len(top), 2, "hidden shells should share their joins above the face");
        for (edge = bottom)
            assert(len([for (e = top) if (_ps_seg2_eq(e, edge, EPS)) 1]) == 1, "each interior join must stay vertical");
        assert_int_eq(len([for (shell = shells) if (_test_shell_caps_differ(shell, EPS)) 1]), 2,
            "only the shells on exposed seams should have a bevel");
    }
}

module test_ps_face_seam_clearance_shells__default_slope_refs_face_plane() {
    dihedral = 116.579;

    assert_near(_ps_scl_edge_z_offset(0, dihedral, undef), 0, EPS, "seam slope should have zero offset at face plane");
    assert(_ps_scl_edge_z_offset(1, dihedral, undef) > 0, "seam slope should grow above the face plane");
    assert(_ps_scl_edge_z_offset(-1, dihedral, undef) < 0, "seam slope should retreat below the face plane");
}

module test_ps_face_filled_boundary_source_edges__7_3_0_triangle_is_simple_boundary() {
    site = _test_face_site(_test_punch_poly_angle0(), TRI_FACE_IDX);
    source_edges = ps_face_filled_boundary_source_edges(ps_face_site_pts3d_local(site));

    assert_int_eq(len(source_edges), 3, "simple triangle should expose three filled-boundary source edges");
    assert_list_eq([for (e = source_edges) e[0]], [0, 1, 2], "simple triangle source-edge ids");
    assert_list_eq([for (e = source_edges) len(e[2])], [1, 1, 1], "simple triangle surviving span count per source edge");
    assert_list_eq(
        [for (e = source_edges) [for (span = e[2]) span[8]]],
        [[-1], [-1], [-1]],
        "simple triangle filled side per source edge"
    );
    assert_list_eq(
        [for (e = source_edges) [for (span = e[2]) [span[3], span[4]]]],
        [[[0, 1]], [[0, 1]], [[0, 1]]],
        "simple triangle boundary span ranges are oriented to boundary traversal"
    );
}

module test_place_on_face_filled_boundary_source_edges__7_3_15_star_exposes_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == STAR_FACE_IDX) {
            place_on_face_filled_boundary_source_edges() {
                assert_int_eq($ps_boundary_source_edge_count, 7, "placed source-edge record count");
                assert_int_eq($ps_boundary_source_edge_span_count, 2, "placed source-edge span count");
                assert(
                    $ps_boundary_source_edge_idx >= 0 && $ps_boundary_source_edge_idx < 7,
                    str("placed source-edge idx in range: ", $ps_boundary_source_edge_idx)
                );
                assert_int_eq(
                    len($ps_boundary_source_edge_boundary_span_idxs),
                    $ps_boundary_source_edge_span_count,
                    "placed source-edge boundary-span id arity"
                );
                assert_int_eq(
                    len($ps_boundary_source_edge_sides),
                    $ps_boundary_source_edge_span_count,
                    "placed source-edge filled-side arity"
                );
                assert_int_eq(
                    $ps_boundary_source_edge_frame_side,
                    -1,
                    "placed source-edge frame normalizes filled side to local right"
                );
                assert_int_eq(
                    len($ps_boundary_source_edge_span_t_ranges_local),
                    $ps_boundary_source_edge_span_count,
                    "placed source-edge frame-local t-range arity"
                );
                assert_int_eq(
                    len($ps_boundary_source_edge_span_sides_local),
                    $ps_boundary_source_edge_span_count,
                    "placed source-edge frame-local filled-side arity"
                );
            }
        }
    }
}

module test_place_on_face_filled_boundary_source_edges__antitet_uses_span_direction() {
    place_on_faces(_test_antitet_poly()) {
        if ($ps_face_idx == ANTI_FACE_IDX) {
            place_on_face_filled_boundary_source_edges() {
                if ($ps_boundary_source_edge_idx == 1) {
                    assert_list_eq(
                        $ps_boundary_source_edge_span_sides_local,
                        [-1, 1, 1],
                        "antitet long source edge has middle/end spans on opposite frame sides"
                    );
                }
                if ($ps_boundary_source_edge_idx == 0) {
                    assert_list_eq(
                        $ps_boundary_source_edge_span_sides_local,
                        [-1],
                        "antitet short end source edge normalizes from source-param direction"
                    );
                }
            }
        }
    }
}

module test_place_on_face_foreign_intrusions__7_3_15_triangle_exposes_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_intrusions() {
                assert_int_eq($ps_intrusion_count, 6, "triangle intrusion iterator count");
                assert($ps_intrusion_idx >= 0 && $ps_intrusion_idx < $ps_intrusion_count, "triangle intrusion iterator idx bounds");
                assert_int_eq($ps_intrusion_target_face_idx, TRI_FACE_IDX, "triangle intrusion iterator target face id");
                assert($ps_intrusion_kind == "face_plane_cut", "triangle intrusion iterator kind");
                assert($ps_intrusion_foreign_kind == "face", "triangle intrusion iterator foreign kind");
                assert($ps_intrusion_confidence == "exact", "triangle intrusion iterator confidence");
                assert_int_eq(len($ps_intrusion_segment2d_local), 2, "triangle intrusion iterator segment arity");
            }
        }
    }
}

module test_ps_face_seam_segment_sites__triangle_builds_boundary_edge_records() {
    place_on_faces(_test_punch_poly_angle0()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            face_ctx_site = $ps_face_local_context;
            face_ctx_raw = ps_face_local_context(
                $ps_face_pts3d_local,
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                $ps_poly_center_local
            );
            sites = ps_face_seam_segment_sites(face_ctx_site, EPS, "source_edge", true, false);
            boundary_only_sites = ps_face_seam_segment_sites(
                face_ctx_site,
                EPS,
                "source_edge",
                true,
                false,
                true,
                false
            );
            ctx_sites = ps_face_seam_segment_sites(face_ctx_raw, EPS, "source_edge", true, false);

            assert_int_eq(len(sites), 3, "triangle source-edge seam site count");
            assert(boundary_only_sites == sites, "boundary-only requests preserve the boundary records");
            assert(ctx_sites == sites, "context seam-site builder should match public wrapper");
            for (site = sites) {
                frame = ps_seam_site_frame(site);

                assert(is_object(site), "boundary seam site should be an object record");
                assert(site["record_kind"] == "seam_site", "boundary seam site record kind");
                assert(ps_seam_site_source(site) == "boundary", "boundary seam site source");
                assert(ps_seam_site_source_kind(site) == "source_edge", "boundary seam site kind");
                assert_int_eq(len(ps_seam_site_edge_pts_local(site)), 2, "boundary seam edge point arity");
                assert_int_eq(len(ps_seam_site_current_normal_seam_local(site)), 3, "boundary seam current normal arity");
                assert_near(norm(ps_seam_site_ex_local(site)), 1, EPS, "boundary seam ex unit");
                assert_near(norm(ps_seam_site_ey_local(site)), 1, EPS, "boundary seam ey unit");
                assert_near(norm(ps_seam_site_ez_local(site)), 1, EPS, "boundary seam ez unit");
                assert_near(norm(ps_seam_site_current_normal_seam_local(site)), 1, EPS, "boundary seam current normal unit");
                assert_near(v_dot(ps_seam_site_ex_local(site), ps_seam_site_ey_local(site)), 0, EPS, "boundary seam ex/ey orthogonal");
                assert_near(v_dot(ps_seam_site_ex_local(site), ps_seam_site_ez_local(site)), 0, EPS, "boundary seam ex/ez orthogonal");
                assert(frame == site["frame"], "boundary seam frame should be stored by name");
                assert(ps_placement_frame_center(frame) == ps_seam_site_center_local(site), "boundary seam frame center accessor");
                assert(ps_placement_frame_ex(frame) == ps_seam_site_ex_local(site), "boundary seam frame ex accessor");
                assert(ps_placement_frame_ey(frame) == ps_seam_site_ey_local(site), "boundary seam frame ey accessor");
                assert(ps_placement_frame_ez(frame) == ps_seam_site_ez_local(site), "boundary seam frame ez accessor");
                assert(ps_placement_frame_matrix(frame) == ps_frame_matrix(
                    ps_seam_site_center_local(site),
                    ps_seam_site_ex_local(site),
                    ps_seam_site_ey_local(site),
                    ps_seam_site_ez_local(site)
                ), "boundary seam frame matrix");
                assert(ps_seam_site_len(site) > EPS, "boundary seam length positive");
            }
        }
    }
}

module test_ps_boundary_and_seam_describe_str__summary() {
    frame = ps_placement_frame([1, 0, 0], [1, 0, 0], [0, 1, 0], [0, 0, 1]);
    span_site = object(
        record_kind="boundary_span_site",
        idx=0,
        frame=frame,
        len=2,
        segment2d_local=[[0, 0], [2, 0]],
        loop_idx=1,
        source_edge_idx=5,
        source_t0=0,
        source_t1=1,
        raw_kind="source",
        filled_cell_idx=7,
        other_cell_idx=8,
        adj_face_idx=9,
        dihedral=120,
        adj_face_normal_local=[0, 0, 1],
        filled_side=1,
        adj_face_dir_span_local=[0, 1, 0],
        kind="generated_cut"
    );
    seam_site = _ps_face_seam_segment_site(
        0,
        [[0, 0], [2, 0]],
        "boundary",
        "generated_cut",
        "face",
        9,
        [0, 0, 1],
        120,
        "exact",
        span_site,
        "generated_cut",
        "generated_cut",
        [0, 0, 0]
    );

    span_s = ps_boundary_span_site_describe_str(span_site);
    seam_s = ps_seam_site_describe_str(seam_site);

    assert(span_s == "BoundarySpanSite(idx=0, kind=generated_cut, source_edge_idx=5, len=2)", "boundary span summary string");
    assert(seam_s == "SeamSite(idx=0, source=boundary, source_kind=generated_cut, len=2)", "seam site summary string");
}

module test_place_on_face_seam_segments__triangle_exposes_foreign_edge_aliases() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            records = ps_face_foreign_intrusion_records($ps_face_pts2d, $ps_face_idx, $ps_poly_faces_idx, $ps_poly_verts_local, EPS, true);
            first_foreign = ps_intrusion_foreign_idx(records[0]);
            expected_count = len([for (r = records) if (ps_intrusion_foreign_idx(r) == first_foreign) 1]);

            place_on_face_seam_segments(
                eps = EPS,
                coords = "parent",
                include_boundary = false,
                include_foreign = true,
                foreign_indices = first_foreign
            ) {
                assert_int_eq($ps_seam_count, expected_count, "filtered foreign seam count");
                assert_int_eq($ps_seam_foreign_idx, first_foreign, "filtered foreign seam idx");
                assert($ps_seam_source == "foreign", "foreign seam source");
                assert($ps_seam_source_kind == "face_plane_cut", "foreign seam source kind");
                assert($ps_seam_confidence == "exact", "foreign seam confidence");
                assert_int_eq(len($ps_seam_current_normal_seam_local), 3, "foreign seam current normal arity");
                assert_near(norm($ps_seam_current_normal_seam_local), 1, EPS, "foreign seam current normal unit");
                assert_list_eq($ps_edge_pts_local, $ps_seam_edge_pts_local, "foreign seam edge alias points");
                assert_near($ps_edge_len, $ps_seam_len, EPS, "foreign seam edge alias len");
                assert_int_eq(len($ps_edge_adj_faces_idx), 2, "foreign seam edge adjacent-face alias arity");
            }
        }
    }
}

module test_place_on_face_seam_segments__element_coords_exposes_frame_backed_edge_aliases() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_seam_segments(
                eps = EPS,
                coords = "element",
                include_boundary = false,
                include_foreign = true,
                support_only = true
            ) {
                assert($ps_seam_is_support_candidate, "element seam should be support candidate");
                assert($ps_seam_source == "foreign", "element seam source");
                assert($ps_seam_support_kind == "foreign_simple_face_cut", "element seam support kind");
                assert_list_eq($ps_edge_pts_local, $ps_seam_edge_pts_local, "element seam edge alias points");
                assert_near($ps_edge_len, $ps_seam_len, EPS, "element seam edge alias len");
                assert_int_eq(len($ps_edge_adj_faces_idx), 2, "element seam edge adjacent-face alias arity");
            }
        }
    }
}

module test_ps_face_seam_segment_sites__source_partial_spans_are_not_support_candidates() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == STAR_FACE_IDX) {
            face_ctx = ps_face_local_context(
                $ps_face_pts3d_local,
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                $ps_poly_center_local
            );
            sites = ps_face_seam_segment_sites(face_ctx, EPS, "generated", true, false);
            support_sites = [for (site = sites) if (ps_seam_site_is_support_candidate(site)) site];

            assert_int_eq(len(sites), 14, "star generated seam site count includes source_partial spans");
            assert_int_eq(len(support_sites), 0, "source_partial star spans are not printable support candidates");
        }
    }
}

module test_ps_face_seam_segment_sites__5_2_triangle_cuts_are_support_candidates() {
    place_on_faces(poly_antiprism(5, 2, angle = 0)) {
        if ($ps_face_idx == 7) {
            face_ctx = ps_face_local_context(
                $ps_face_pts3d_local,
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                $ps_poly_center_local
            );
            sites = ps_face_seam_segment_sites(face_ctx, EPS, "generated_cut", false, true);
            support_sites = [for (site = sites) if (ps_seam_site_is_support_candidate(site)) site];

            assert_int_eq(len(sites), 3, "5/2 triangle exact foreign seam count");
            assert_int_eq(len(support_sites), 3, "5/2 triangle exact foreign seams classify as printable supports");
            for (site = support_sites) {
                assert(ps_seam_site_support_kind(site) == "foreign_simple_face_cut", "5/2 support kind");
                assert(ps_seam_site_support_reason(site) == "simple_face_cut", "5/2 support reason");
                assert_int_eq(len(ps_seam_site_foreign_normal_local(site)), 3, "5/2 support foreign normal arity");
            }
        }
    }
}

module test_ps_face_seam_segment_sites__7_4_supports_follow_material_side() {
    place_on_faces(poly_antiprism(7, 4), inter_radius = 20, indices = [2, 9]) {
        sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            EPS,
            "generated_cut",
            false,
            true,
            true,
            true,
            true
        );
        support_sites = [for (site = sites) if (ps_seam_site_is_support_candidate(site)) site];
        negative_support_sites = [
            for (site = support_sites)
                if (ps_seam_site_material_exposure_sign(site) == -1) site
        ];
        undirected_support_sites = [
            for (site = support_sites)
                if (is_undef(ps_seam_site_material_exposure_sign(site))) site
        ];

        assert_int_eq(len(sites), 27, "7/4 side seam arrangement interval count");
        assert(len(support_sites) > 4, "7/4 support candidates include both exposed material directions");
        assert(len(negative_support_sites) > 0, "7/4 negative-exposure spans remain support candidates");
        assert_int_eq(len(undirected_support_sites), 0, "7/4 support sites have one explicit material direction");
        for (site = sites) {
            material_exposures = _ps_face_cut_support_material_exposures(
                _ps_face_cut_material_partition($ps_face_local_context, EPS, true),
                ps_seam_site_segment2d_local(site),
                EPS
            );
            assert(!is_undef(material_exposures), "7/4 seam should have material exposure data");
            assert(
                ps_seam_site_is_support_candidate(site)
                    == (len([for (sign = material_exposures) if (abs(sign) == 1) sign]) == 1),
                "7/4 support candidate should match either directed material exposure"
            );
            directed_exposures = [for (sign = material_exposures) if (abs(sign) == 1) sign];
            if (len(directed_exposures) == 1)
                assert(
                    ps_seam_site_material_exposure_sign(site) == directed_exposures[0],
                    "7/4 seam site preserves its single-span material direction"
                );
        }
    }
}

module test_ps_face_seam_segment_sites__atut_foreign_normals_follow_material_winding() {
    poly = poly_truncate(tetrahedron(), t = -0.5);

    place_on_faces(poly, inter_radius = 30, indices = 0) {
        enriched = ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context);
        material_faces = _ps_enriched_poly_faces_material(enriched);
        sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            EPS,
            "all",
            true,
            true
        );
        normal_sites = [
            for (site = sites)
                if (!is_undef(ps_seam_site_foreign_normal_local(site))) site
        ];

        assert(len(normal_sites) > 0, "atut should expose foreign seam normals");
        for (site = normal_sites) {
            foreign_idx = ps_seam_site_foreign_idx(site);
            expected = ps_face_frame_normal($ps_poly_verts_local, material_faces[foreign_idx], EPS);
            assert(
                v_dot(ps_seam_site_foreign_normal_local(site), expected) >= 1 - 1e-7,
                str("atut foreign normal follows material winding face=", foreign_idx)
            );
        }
    }
}

module test_ps_face_seam_segment_sites__6_2_cap_excludes_component_crossings_from_foreign() {
    p = poly_prism(6, p = 2);

    assert_list_eq(
        [for (i = [0:1]) poly_faces(p)[i]],
        [[0, 2, 4], [1, 3, 5]],
        "6/2 prism cap cycles should remain separate source components"
    );
    assert_list_eq(
        _ps_enriched_poly_face_topology_component_ids(_ps_enriched_poly(p)),
        [0, 1, 0, 1, 0, 0, 0, 1, 1, 1],
        "6/2 derived topology component ids"
    );

    place_on_faces(p) {
        if ($ps_face_idx == 0 || $ps_face_idx == 1) {
            expected_foreign = $ps_face_idx == 0 ? [7, 8, 9] : [4, 5, 6];
            enriched = _ps_enriched_poly_with_face_crossings(
                ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context),
                $ps_face_idx,
                EPS
            );
            target_ctx = ps_target_local_poly_context(
                poly_faces_idx = $ps_poly_faces_idx,
                poly_verts_local = $ps_poly_verts_local,
                poly_center_local = $ps_poly_center_local,
                enriched_poly = enriched
            );
            face_ctx = ps_face_local_context(
                $ps_face_pts3d_local,
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                $ps_poly_center_local,
                enriched
            );
            cuts = ps_face_geom_cut_entries(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                EPS,
                true,
                enriched
            );
            records = ps_face_foreign_intrusion_records(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                EPS,
                true,
                enriched
            );
            sites = ps_face_seam_segment_sites(face_ctx, EPS, "source_edge", true, true);
            proxy_sites = ps_face_foreign_proxy_replay_sites(
                $ps_face_pts2d,
                $ps_face_idx,
                target_ctx,
                EPS,
                true
            );
            proxy_groups = ps_face_foreign_proxy_volume_groups(
                $ps_face_pts2d,
                $ps_face_idx,
                target_ctx,
                EPS,
                true
            );
            visible_cached = ps_face_visible_segments(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                EPS,
                true,
                enriched
            );
            visible_direct = ps_face_visible_segments(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                EPS,
                true
            );
            foreign_sites = [for (site = sites) if (ps_seam_site_source(site) == "foreign") site];
            crossing_sites = [for (site = sites) if (ps_seam_site_source(site) == "crossing") site];
            foreign_support_sites = [for (site = foreign_sites) if (ps_seam_site_is_support_candidate(site)) site];
            crossing_support_sites = [for (site = crossing_sites) if (ps_seam_site_is_support_candidate(site)) site];

            assert_list_eq(
                [for (cut = cuts) cut[1]],
                expected_foreign,
                str("6/2 cap ", $ps_face_idx, " foreign crossing faces")
            );
            assert_list_eq(
                [for (record = records) ps_intrusion_foreign_idx(record)],
                [],
                str("6/2 cap ", $ps_face_idx, " component crossings are not foreign")
            );
            assert(
                _ps_enriched_poly_crossing_face_idxs(enriched) == [$ps_face_idx],
                str("6/2 cap ", $ps_face_idx, " consumers share target-scoped crossing cache")
            );
            assert_int_eq(len(visible_cached), len(visible_direct), str("6/2 cap ", $ps_face_idx, " cached visibility cell count"));
            for (ci = [0:1:len(visible_cached)-1]) {
                assert_int_eq(len(visible_cached[ci][0]), len(visible_direct[ci][0]), str("6/2 cap ", $ps_face_idx, " cached visibility cell arity"));
                assert(visible_cached[ci][3] == visible_direct[ci][3], str("6/2 cap ", $ps_face_idx, " cached visibility edge policy"));
                for (pi = [0:1:len(visible_cached[ci][0])-1])
                    assert(
                        norm(visible_cached[ci][0][pi] - visible_direct[ci][0][pi]) <= 1e-12,
                        str("6/2 cap ", $ps_face_idx, " cached visibility geometry")
                    );
            }
            assert_int_eq(len(sites), 6, str("6/2 cap ", $ps_face_idx, " seam site count"));
            assert_int_eq(len(foreign_sites), 0, str("6/2 cap ", $ps_face_idx, " foreign seam count"));
            assert_int_eq(len(crossing_sites), 3, str("6/2 cap ", $ps_face_idx, " crossing seam count"));
            assert_int_eq(len(foreign_support_sites), 0, str("6/2 cap ", $ps_face_idx, " foreign support count"));
            assert_int_eq(len(crossing_support_sites), 3, str("6/2 cap ", $ps_face_idx, " crossing support count"));
            for (site = crossing_sites) {
                assert(ps_seam_site_source_kind(site) == "face_component_crossing", "6/2 crossing seam kind");
                assert(ps_seam_site_support_kind(site) == "geometric_crossing", "6/2 crossing support kind");
                assert(ps_seam_site_support_reason(site) == "component_crossing", "6/2 crossing support reason");
            }
            assert_int_eq(len(proxy_sites), 0, str("6/2 cap ", $ps_face_idx, " foreign proxy site count"));
            assert_int_eq(len(proxy_groups), 0, str("6/2 cap ", $ps_face_idx, " foreign proxy group count"));
        }
    }
}

module test_ps_face_seam_segment_sites__6_2_side_exposes_component_crossings() {
    p = poly_prism(6, p = 2);

    place_on_faces(p) {
        if ($ps_face_idx == 4) {
            face_ctx = ps_face_local_context(
                $ps_face_pts3d_local,
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                $ps_poly_center_local,
                ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context)
            );
            sites = ps_face_seam_segment_sites(face_ctx, EPS, "source_edge", false, true, true);
            sites_without_crossings = ps_face_seam_segment_sites(face_ctx, EPS, "source_edge", false, true, true, false);

            assert_int_eq(len(sites), 4, "6/2 side component crossing seam count");
            assert_int_eq(len(sites_without_crossings), 0, "6/2 side crossings can be disabled");
            assert_list_eq(
                [for (site = sites) ps_seam_site_foreign_idx(site)],
                [7, 7, 9, 9],
                "6/2 side crossing face indices"
            );
            for (site = sites) {
                assert(ps_seam_site_source(site) == "crossing", "6/2 side seam source");
                assert(ps_seam_site_source_kind(site) == "face_component_crossing", "6/2 side seam kind");
                assert(ps_seam_site_support_kind(site) == "geometric_crossing", "6/2 side support kind");
            }
        }
    }
}

module test_ps_face_foreign_face_replay_sites__10_4_preserves_component_context() {
    p = poly_prism(10, p = 4);
    expected_component_ids = _ps_enriched_poly_face_topology_component_ids(_ps_enriched_poly(p));

    place_on_faces(p) {
        if ($ps_face_idx == 4) {
            sites = ps_face_foreign_face_replay_sites(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_target_local_poly_context,
                EPS,
                true
            );

            assert_int_eq(len(sites), 2, "10/4 side face replay count");
            assert_list_eq(
                [for (site = sites) ps_replay_site_foreign_idx(site)],
                [6, 7],
                "10/4 side face should replay each same-component foreign face once"
            );
            for (site = sites) {
                foreign_idx = ps_replay_site_foreign_idx(site);
                replay_face_site = ps_replay_site_face_site(site);
                replay_ctx = ps_face_site_target_local_poly_context(replay_face_site);

                assert(
                    expected_component_ids[foreign_idx] == expected_component_ids[$ps_face_idx],
                    str("10/4 replay should retain same-component foreign face: ", foreign_idx)
                );
                assert_list_eq(
                    ps_target_local_poly_context_topology_component_ids(replay_ctx),
                    expected_component_ids,
                    "10/4 replay face context should preserve component ids"
                );
            }
        }
    }
}

module test_ps_face_seam_segment_sites__5_2_15_canonicalizes_current_face_side() {
    place_on_faces(_test_penta_punch_poly()) {
        if ($ps_face_idx == 2 || $ps_face_idx == 9) {
            face_ctx = ps_face_local_context(
                $ps_face_pts3d_local,
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                $ps_face_neighbors_idx,
                $ps_face_dihedrals,
                $ps_poly_center_local
            );
            sites = ps_face_seam_segment_sites(face_ctx, EPS, "generated_cut", false, true);

            assert_int_eq(len(sites), 3, str("5/2+15 face ", $ps_face_idx, " exact foreign seam count"));
            for (site = sites) {
                current_n = ps_seam_site_current_normal_seam_local(site);
                ex = ps_seam_site_ex_local(site);
                ey = ps_seam_site_ey_local(site);
                ez = ps_seam_site_ez_local(site);

                assert(current_n[1] >= -EPS, str("5/2+15 face ", $ps_face_idx, " current normal should be on seam +Y side"));
                assert_near(v_dot(v_cross(ex, ey), ez), 1, EPS, "canonical seam frame should remain right-handed");
            }
        }
    }
}

module test_place_on_face_foreign_face_replay_sites__7_3_15_triangle_exposes_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_face_replay_sites(coords = "parent") {
                assert_int_eq($ps_replay_count, 6, "triangle replay iterator count");
                assert($ps_replay_idx >= 0 && $ps_replay_idx < $ps_replay_count, "triangle replay iterator idx bounds");
                assert($ps_replay_kind == "foreign_face", "triangle replay iterator kind");
                assert($ps_replay_foreign_kind == "face", "triangle replay iterator foreign kind");
                assert($ps_replay_intrusion_confidence == "exact", "triangle replay iterator confidence");
                assert_int_eq(len($ps_replay_intrusion_segment2d_local), 2, "triangle replay intrusion segment arity");
                assert_int_eq(len($ps_replay_face_pts2d), 3, "triangle replay face point arity");
                assert_near(norm($ps_replay_ex_local), 1, EPS, "triangle replay ex unit");
                assert_near(norm($ps_replay_ey_local), 1, EPS, "triangle replay ey unit");
                assert_near(norm($ps_replay_ez_local), 1, EPS, "triangle replay ez unit");
            }
        }
    }
}

module _test_assert_triangle_proxy_face_child(expected_child_idx) {
    assert($ps_proxy_count > 6, str("triangle proxy iterator should include face plus candidates, count=", $ps_proxy_count));
    assert($ps_proxy_idx >= 0 && $ps_proxy_idx < $ps_proxy_count, "triangle proxy iterator idx bounds");
    assert($ps_proxy_kind == "foreign_face", "triangle proxy kind");
    assert($ps_proxy_source_kind == "face", "triangle proxy source kind");
    assert_int_eq($ps_proxy_child_idx, expected_child_idx, "triangle face proxy child slot");
    assert_int_eq($ps_proxy_target_face_idx, TRI_FACE_IDX, "triangle proxy target face id");
    assert_int_eq(len($ps_proxy_intrusion_segment2d_local), 2, "triangle proxy intrusion segment arity");
    assert($ps_proxy_intrusion_confidence == "exact", "triangle proxy intrusion confidence");
    assert_int_eq(len($ps_proxy_face_pts2d), 3, "triangle proxy face point arity");
    assert_near(norm($ps_proxy_ex_local), 1, EPS, "triangle proxy ex unit");
    assert_near(norm($ps_proxy_ey_local), 1, EPS, "triangle proxy ey unit");
    assert_near(norm($ps_proxy_ez_local), 1, EPS, "triangle proxy ez unit");
}

module _test_assert_triangle_proxy_edge_child(expected_child_idx) {
    assert($ps_proxy_idx >= 0 && $ps_proxy_idx < $ps_proxy_count, "triangle edge proxy idx bounds");
    assert($ps_proxy_kind == "foreign_edge", "triangle edge proxy kind");
    assert($ps_proxy_source_kind == "edge", "triangle edge proxy source kind");
    assert_int_eq($ps_proxy_child_idx, expected_child_idx, "triangle edge proxy child slot");
    assert_int_eq($ps_proxy_target_face_idx, TRI_FACE_IDX, "triangle edge proxy target face id");
    assert($ps_proxy_intrusion_confidence == "candidate", "triangle edge proxy confidence");
    assert_int_eq($ps_edge_idx, $ps_proxy_source_idx, "triangle edge proxy child edge id");
    assert_list_eq($ps_edge_pts_local, $ps_proxy_edge_pts_local, "triangle edge proxy child edge points");
    assert_list_eq($ps_edge_verts_idx, $ps_proxy_edge_verts_idx, "triangle edge proxy child edge vertices");
    assert_near(norm($ps_proxy_ex_local), 1, EPS, "triangle edge proxy ex unit");
    assert_near(norm($ps_proxy_ey_local), 1, EPS, "triangle edge proxy ey unit");
    assert_near(norm($ps_proxy_ez_local), 1, EPS, "triangle edge proxy ez unit");
}

module _test_assert_triangle_proxy_vertex_child(expected_child_idx) {
    assert($ps_proxy_idx >= 0 && $ps_proxy_idx < $ps_proxy_count, "triangle vertex proxy idx bounds");
    assert($ps_proxy_kind == "foreign_vertex", "triangle vertex proxy kind");
    assert($ps_proxy_source_kind == "vertex", "triangle vertex proxy source kind");
    assert_int_eq($ps_proxy_child_idx, expected_child_idx, "triangle vertex proxy child slot");
    assert_int_eq($ps_proxy_target_face_idx, TRI_FACE_IDX, "triangle vertex proxy target face id");
    assert($ps_proxy_intrusion_confidence == "candidate", "triangle vertex proxy confidence");
    assert_int_eq($ps_vertex_idx, $ps_proxy_source_idx, "triangle vertex proxy child vertex id");
    assert_int_eq($ps_vertex_valence, $ps_proxy_vertex_valence, "triangle vertex proxy child valence");
    assert_list_eq($ps_vertex_neighbors_idx, $ps_proxy_vertex_neighbors_idx, "triangle vertex proxy child neighbors");
    assert(!is_undef($ps_vertex_figure), "triangle vertex proxy child should expose vertex figure");
    assert_list_eq($ps_vertex_figure, $ps_proxy_vertex_figure, "triangle vertex proxy child vertex figure");
    assert_list_eq($ps_vertex_figure, $ps_replay_vertex_figure, "triangle vertex replay child vertex figure");
    assert_list_eq($ps_vertex_figure_faces_idx, $ps_proxy_vertex_figure_faces_idx, "triangle vertex proxy child figure faces");
    assert_list_eq($ps_vertex_figure_edges_idx, $ps_proxy_vertex_figure_edges_idx, "triangle vertex proxy child figure edges");
    assert_list_eq($ps_vertex_figure_neighbors_idx, $ps_proxy_vertex_figure_neighbors_idx, "triangle vertex proxy child figure neighbors");
    assert_list_eq($ps_vertex_figure_faces_idx, $ps_replay_vertex_figure_faces_idx, "triangle vertex replay child figure faces");
    assert_list_eq($ps_vertex_figure_edges_idx, $ps_replay_vertex_figure_edges_idx, "triangle vertex replay child figure edges");
    assert_list_eq($ps_vertex_figure_neighbors_idx, $ps_replay_vertex_figure_neighbors_idx, "triangle vertex replay child figure neighbors");
    assert_list_eq($ps_vertex_figure_neighbors_idx, $ps_vertex_neighbors_idx, "triangle vertex proxy figure neighbors should match vertex neighbors");
    pts = ps_current_vertex_figure_points(
        t = 0.18,
        vertex_figure = $ps_vertex_figure,
        neighbor_pts_local = $ps_vertex_neighbor_pts_local,
        poly_center_local = $ps_poly_center_local
    );
    assert_int_eq(len(pts), len($ps_vertex_figure_neighbors_idx), "triangle vertex proxy child current vertex polygon arity");
    assert_near(norm($ps_proxy_ex_local), 1, EPS, "triangle vertex proxy ex unit");
    assert_near(norm($ps_proxy_ey_local), 1, EPS, "triangle vertex proxy ey unit");
    assert_near(norm($ps_proxy_ez_local), 1, EPS, "triangle vertex proxy ez unit");
}

module _test_assert_triangle_proxy_face_child_element_context(expected_child_idx) {
    _test_assert_triangle_proxy_face_child(expected_child_idx);

    assert_int_eq($ps_face_idx, $ps_proxy_source_idx, "triangle proxy child face id should be foreign face id");
    assert_int_eq(len($ps_face_pts2d), len($ps_proxy_face_pts2d), "triangle proxy child face point arity");
    assert_list_eq($ps_face_pts2d, $ps_proxy_face_pts2d, "triangle proxy child face points should match proxy face points");
    assert_list_eq($ps_face_pts3d_local, $ps_proxy_face_pts3d_local, "triangle proxy child local 3d face points should match proxy face points");
    assert_list_eq($ps_poly_faces_idx[$ps_face_idx], $ps_proxy_face_verts_idx, "triangle proxy child face vertex ids should match proxy source face");
    assert_int_eq(len($ps_face_neighbors_idx), len($ps_face_pts2d), "triangle proxy child neighbor arity");
    assert_int_eq(len($ps_face_dihedrals), len($ps_face_pts2d), "triangle proxy child dihedral arity");
}

module test_place_on_face_foreign_proxy_sites__7_3_15_triangle_dispatches_face_child() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_proxy_sites(coords = "parent") {
                _test_assert_triangle_proxy_face_child(0);
            }

            place_on_face_foreign_proxy_sites(coords = "parent", face_child = 1, edge_child = 0, vertex_child = 2) {
                assert($ps_proxy_source_kind == "edge", "remapped child 0 should receive edge proxies");
                _test_assert_triangle_proxy_face_child(1);
                assert($ps_proxy_source_kind == "vertex", "remapped child 2 should receive vertex proxies");
            }
        }
    }
}

module test_place_on_face_foreign_proxy_sites__7_3_15_triangle_element_child_uses_source_face_context() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_proxy_sites() {
                _test_assert_triangle_proxy_face_child_element_context(0);
            }
        }
    }
}

module test_place_on_face_foreign_proxy_sites__7_3_15_triangle_dispatches_edge_and_vertex_children() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_foreign_proxy_sites() {
                _test_assert_triangle_proxy_face_child_element_context(0);
                _test_assert_triangle_proxy_edge_child(1);
                _test_assert_triangle_proxy_vertex_child(2);
            }
        }
    }
}

module test_face_local_iterators__parent_coords_preserve_metadata() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == STAR_FACE_IDX) {
            place_on_face_filled_boundary_source_edges(coords = "parent") {
                assert_int_eq($ps_boundary_source_edge_count, 7, "parent-coords source-edge record count");
                assert_int_eq(len($ps_boundary_source_edge_segment2d_local), 2, "parent-coords source edge segment arity");
                assert_int_eq(
                    len($ps_boundary_source_edge_span_segments2d_local),
                    $ps_boundary_source_edge_span_count,
                    "parent-coords source-edge span segment arity"
                );
            }

            place_on_face_boundary_spans(coords = "parent") {
                assert($ps_boundary_span_count > 0, "parent-coords boundary span count");
                assert_int_eq(len($ps_boundary_span_segment2d_local), 2, "parent-coords boundary span segment arity");
            }
        }
    }
}

module test_place_on_face_boundary_spans__kind_filter_exposes_generated_seams() {
    place_on_faces(_test_punch_poly()) {
        if ($ps_face_idx == STAR_FACE_IDX) {
            place_on_face_boundary_spans(kind = "generated") {
                assert_int_eq($ps_boundary_span_count, 14, "generated filter should keep all split star spans");
                assert_int_eq($ps_boundary_span_total_count, 14, "generated filter total count");
                assert($ps_boundary_span_kind == "source_partial", "generated star seam should be source_partial");
                assert($ps_boundary_span_raw_kind == "source", "source_partial star seam should preserve raw source kind");
                assert($ps_boundary_span_is_generated, "source_partial spans should be generated-seam candidates");
            }
        }
    }

    place_on_faces(_test_punch_poly_angle0()) {
        if ($ps_face_idx == TRI_FACE_IDX) {
            place_on_face_boundary_spans(kind = "source_edge") {
                assert_int_eq($ps_boundary_span_count, 3, "source_edge filter should keep simple triangle edges");
                assert_int_eq($ps_boundary_span_total_count, 3, "source_edge filter total count");
                assert($ps_boundary_span_kind == "source_edge", "simple triangle spans should be source_edge");
                assert(!$ps_boundary_span_is_generated, "full source edges should not be generated-seam candidates");
            }
        }
    }
}

module test_boundary_crossings__scale_rotation_and_cycle() {
    loop = [[0,0,0],[3,2,0],[0,2,0],[2,0,0]];
    u = [1,2,2] / 3;
    v = [2,1,-2] / 3;
    eps = 1e-9;
    for (scale = [1, 1e-7, 1e5]) {
        verts = [for (p = loop) [10,10,10] + scale * (p[0]*u + p[1]*v)];
        for (f = [[0,1,2,3],[2,3,0,1],[0,3,2,1]]) {
            frame = ps_face_frame(verts, f, eps);
            center = ps_placement_frame_center(frame);
            ex = ps_placement_frame_ex(frame);
            ey = ps_placement_frame_ey(frame);
            local = [
                for (vi = f)
                    let(p = verts[vi] - center)
                    [v_dot(p, ex), v_dot(p, ey), 0]
            ];

            assert_int_eq(_ps_face_self_intersections(verts, f, eps), 1, "proper crossing survives scale and reindexing");
            assert_int_eq(len(ps_face_arrangement(local, eps)[1]), 1, "arrangement uses the same boundary test");
            assert(v_dot(ps_placement_frame_ez(frame), ps_face_frame_normal(loop, f)[2] * v_cross(u, v)) > 1 - 1e-8,
                "signed frame normal survives tilt, scale and translation");
        }
    }
}

module test_boundary_crossings__ignore_contacts_and_near_parallel_edges() {
    eps = 1e-6;
    assert(is_undef(_ps_boundary_crossing_params([0,0], [2,0], [1,0], [1,1], eps)), "endpoint touch");
    assert(is_undef(_ps_boundary_crossing_params([0,0], [2,0], [1,0], [3,0], eps)), "collinear overlap");
    assert(is_undef(_ps_boundary_crossing_params([0,0], [2,0], [1e-7,-1], [1e-7,1], eps)), "near endpoint");
    assert(is_undef(_ps_boundary_crossing_params([-1,0], [1,0], [-1,-1e-8], [1,1e-8], eps)), "near parallel");

    skew = [[0,0,0],[2,2,0],[0,2,1],[2,0,1]];
    assert_int_eq(_ps_face_projected_crossing_count(skew, [0,1,2,3], [0,0,1], eps), 1,
        "skew edges at different heights can have a projected crossing");
}

module test_boundary_crossings__closed_validation_rejects_tiny_star_caps() {
    source = poly_prism(5, p=2);
    tiny = _ps_poly_object(source.verts * 1e-5, source.faces, source.e_over_ir);
    assert(poly_valid(tiny, "star_ok"), "small star prism stays structurally valid");
    assert(!poly_valid(tiny, "closed"), "small star caps still have proper boundary crossings");
}

module test_face_cut_split_cells__preserve_source_edge_ids() {
    pts = [for (i = [0:4]) [cos(i * 144), sin(i * 144)]];
    cuts = [[[-2, 0.2], [2, 0.2]]];
    cells = _ps_face_cut_split_cells_from_cuts(pts, cuts, EPS);
    kinds = [for (cell = cells) each cell[3]];
    assert(len([for (kind = kinds) if (kind == "parent") 1]) > 0
        && len([for (kind = kinds) if (kind == "cut") 1]) > 0,
        "split pentagram has both original boundary and foreign cut spans");

    for (cell = cells, i = [0:1:len(cell[0])-1]) {
        id = cell[2][i];
        source = cell[3][i] == "parent" ? [pts[id], pts[(id + 1) % len(pts)]] : cuts[id];
        for (pt = [cell[0][i], cell[0][(i + 1) % len(cell[0])]])
            assert(!is_undef(_ps_seg_point_param_on_segment(pt, source[0], source[1], EPS)),
                str("split span endpoint must lie on its recorded ", cell[3][i], " edge ", id));
    }
}

module run_TestSelfCrossing() {
    test_boundary_crossings__scale_rotation_and_cycle();
    test_boundary_crossings__ignore_contacts_and_near_parallel_edges();
    test_boundary_crossings__closed_validation_rejects_tiny_star_caps();
    test_ps_face_arrangement__7_3_15_star_has_stable_structure();
    test_ps_face_frame_normal__anti_and_retro_caps_are_cyclic_invariant();
    test_ps_face_boundary_model__7_3_15_star_has_true_nonzero_boundary();
    test_ps_face_boundary_span_sites__classifies_full_and_partial_source_spans();
    test_ps_face_filled_boundary_source_edges__7_3_15_star_groups_surviving_spans();
    test_ps_face_geom_cut_entries__7_3_15_triangle_records_foreign_cutters();
    test_ps_face_geom_cut_entries__7_3_prism_merges_foreign_quad_fragments();
    test_face_cut_split_cells__preserve_source_edge_ids();
    test_ps_face_foreign_intrusion_records__7_3_15_triangle_wraps_exact_face_cuts();
    test_ps_intrusion_describe_str__summary();
    test_ps_face_foreign_intrusion_records__preserves_coincident_foreign_face_provenance();
    test_ps_face_foreign_face_replay_sites__7_3_15_triangle_builds_target_local_frames();
    test_ps_face_foreign_replay_context_helpers__match_public_wrappers();
    test_ps_face_foreign_proxy_replay_sites__7_3_15_triangle_includes_edge_and_vertex_candidates();
    test_ps_face_foreign_proxy_replay_sites__5_2_15_triangle_includes_all_intruding_face_boundary_edges();
    test_ps_face_foreign_proxy_replay_sites__preserves_duplicate_exact_face_cut_records();
    test_ps_face_foreign_proxy_volume_groups__7_3_15_triangle_groups_exact_face_cuts();
    test_ps_face_foreign_proxy_volume_groups__preserves_duplicate_exact_face_cut_records();
    test_ps_proxy_volume_group_face_replay_sites__7_3_15_triangle_builds_renderable_units();
    test_ps_proxy_volume_group_context_helpers__match_public_wrappers();
    test_ps_replay_and_proxy_describe_str__summary();
    test_ps_face_visible_segments__7_3_15_triangle_splits_into_visible_cells();
    test_ps_face_visible_segments__7_3_0_triangle_catches_meeting_cut_edges();
    test_ps_face_visible_segments__atut_past_zero_area_uses_semantic_target_winding();
    test_ps_face_seam_clearance_loops__5_2_15_triangle_faces_emit_hidden_cut_loops();
    test_ps_face_seam_clearance_loops__7_3_15_triangle_emits_ordered_cut_loops();
    test_ps_face_seam_clearance_loops__crossed_antiprism_keeps_exposed_cells();
    test_ps_face_seam_clearance_shells__stress_cases_emit_simple_caps();
    test_ps_face_seam_clearance_shells__7_3_prism_keeps_hidden_cells_joined();
    test_ps_face_seam_clearance_shells__default_slope_refs_face_plane();
    test_ps_face_filled_boundary_source_edges__7_3_0_triangle_is_simple_boundary();
    test_place_on_face_filled_boundary_source_edges__7_3_15_star_exposes_context();
    test_place_on_face_filled_boundary_source_edges__antitet_uses_span_direction();
    test_place_on_face_boundary_spans__kind_filter_exposes_generated_seams();
    test_place_on_face_foreign_intrusions__7_3_15_triangle_exposes_context();
    test_ps_face_seam_segment_sites__triangle_builds_boundary_edge_records();
    test_ps_boundary_and_seam_describe_str__summary();
    test_place_on_face_seam_segments__triangle_exposes_foreign_edge_aliases();
    test_place_on_face_seam_segments__element_coords_exposes_frame_backed_edge_aliases();
    test_ps_face_seam_segment_sites__source_partial_spans_are_not_support_candidates();
    test_ps_face_seam_segment_sites__5_2_triangle_cuts_are_support_candidates();
    test_ps_face_seam_segment_sites__7_4_supports_follow_material_side();
    test_ps_face_seam_segment_sites__atut_foreign_normals_follow_material_winding();
    test_ps_face_seam_segment_sites__6_2_cap_excludes_component_crossings_from_foreign();
    test_ps_face_seam_segment_sites__6_2_side_exposes_component_crossings();
    test_ps_face_foreign_face_replay_sites__10_4_preserves_component_context();
    test_ps_face_seam_segment_sites__5_2_15_canonicalizes_current_face_side();
    test_place_on_face_foreign_face_replay_sites__7_3_15_triangle_exposes_context();
    test_place_on_face_foreign_proxy_sites__7_3_15_triangle_dispatches_face_child();
    test_place_on_face_foreign_proxy_sites__7_3_15_triangle_element_child_uses_source_face_context();
    test_place_on_face_foreign_proxy_sites__7_3_15_triangle_dispatches_edge_and_vertex_children();
    test_place_on_face_foreign_proxy_volume_groups__7_3_15_triangle_exposes_context();
    test_place_on_face_foreign_proxy_volume_group_faces__7_3_15_triangle_exposes_render_context();
    test_place_on_face_foreign_proxy_volume_group_hulls__7_3_15_triangle_exposes_hull_context();
    test_face_local_iterators__parent_coords_preserve_metadata();
}

run_TestSelfCrossing();
