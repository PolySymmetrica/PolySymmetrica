/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/cleanup.scad>
use <../../polysymmetrica/core/profile.scad>
use <../../polysymmetrica/core/validate.scad>
use <../../polysymmetrica/models/platonics_all.scad>
use <../testing_util.scad>

EPS = 1e-9;

module assert_near(a, b, eps=EPS, msg="") {
    assert(abs(a-b) <= eps, str(msg, " expected=", b, " got=", a));
}

module assert_vec3_near(v, w, eps=EPS, msg="") {
    assert(len(v)==3 && len(w)==3, str(msg, " not vec3"));
    for (i=[0:2]) assert_near(v[i], w[i], eps, str(msg, " i=", i));
}

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

function _count_faces_of_size(poly, k) =
    ps_sum([for (f = poly_faces(poly)) (len(f) == k) ? 1 : 0]);

function _cube_with_cycle_noise() =
    let(
        p = hexahedron(),
        v = poly_verts(p),
        f = poly_faces(p),
        f0 = f[0],
        f0_noisy = [f0[0], f0[1], f0[1], f0[2], f0[3], f0[0]],
        f_new = concat([f0_noisy], [for (i = [1:1:len(f)-1]) f[i]])
    )
    _ps_poly_object(v, f_new, poly_e_over_ir(p));

function _cube_with_degenerate_extra_face() =
    let(
        p = hexahedron(),
        v = poly_verts(p),
        f = poly_faces(p)
    )
    _ps_poly_object(v, concat(f, [[0,1,0]]), poly_e_over_ir(p));

function _cube_with_collinear_extra_face() =
    let(
        p = hexahedron(),
        v0 = poly_verts(p),
        f = poly_faces(p),
        base = len(v0),
        v = concat(v0, [[0,0,0], [1,0,1], [2,0,2], [3,0,3]])
    )
    _ps_poly_object(v, concat(f, [[base, base + 1, base + 2, base + 3]]), poly_e_over_ir(p));

function _pyramid_with_nonplanar_base() =
    let(
        v = [[1,1,0],[-1,1,0],[-1,-1,0.2],[1,-1,0],[0,0,1]],
        f = [[0,1,2,3],[0,4,1],[1,4,2],[2,4,3],[3,4,0]]
    )
    _ps_poly_object(v, f, 1);

function _folded_face_with_zero_boundary_area_vector() =
    _ps_poly_object(
        [[-1,0,1],[-1,-1,-1],[1,0,1],[1,0,0],[1,-1,0],[-1,0,0]],
        [[0,1,2,3,4,5]],
        1
    );

function _cube_with_bowtie_extra_face() =
    let(
        p = hexahedron(),
        v0 = poly_verts(p),
        f = poly_faces(p),
        base = len(v0),
        v = concat(v0, [[0,0,0], [1,1,0], [0,1,0], [1,0,0]])
    )
    _ps_poly_object(v, concat(f, [[base, base + 1, base + 2, base + 3]]), poly_e_over_ir(p));

function _tetra_with_duplicate_vertex() =
    let(
        p = _tetra_poly(),
        v0 = poly_verts(p),
        v = concat(v0, [v0[0]]),
        f = [[4,1,2],[4,3,1],[4,2,3],[1,3,2]]
    )
    _ps_poly_object(v, f, poly_e_over_ir(p));

function _poly_scaled(poly, s) =
    [for (v = poly_verts(poly)) v * s];


// --- poly accessors ---
module test_poly_accessors__basic() {
    verts = [[0,0,0],[1,0,0],[0,1,0],[0,0,1]];
    faces = [[0,1,2],[0,1,3],[0,2,3],[1,2,3]];
    p = poly_make(verts, faces, 2.0);
    assert(is_object(p), "poly descriptor should be an object");
    assert(has_key(p, "verts") && has_key(p, "faces") && has_key(p, "e_over_ir"), "poly object fields");
    assert(has_key(p, "edges"), "poly object methods");
    assert_int_eq(len(poly_verts(p)), 4, "poly_verts");
    assert_int_eq(len(poly_faces(p)), 4, "poly_faces");
    assert_near(poly_e_over_ir(p), 2.0, 0, "poly_e_over_ir");
    assert(p.edges() == poly_edges(p), "poly edges method");
}


// --- ps_indices_in_range / ps_faces_valid ---
module test_all_indices_in_range__true_false() {
    assert(ps_indices_in_range([0,1,2], 3), "in range");
    assert(!ps_indices_in_range([0,1,3], 3), "out of range");
}

module test_all_faces_valid__true_false() {
    verts = [[0,0,0],[1,0,0],[0,1,0],[0,0,1]];
    faces_ok  = [[0,1,2],[0,1,3],[0,2,3],[1,2,3]];
    faces_bad = [[0,1,2],[0,1,3],[0,2,3],[1,2,9]];
    assert(ps_faces_valid(verts, faces_ok), "faces valid");
    assert(!ps_faces_valid(verts, faces_bad), "faces invalid");
}


// --- poly_make (positive path) ---
module test_poly_make__valid_tetra_computes_e_over_ir() {
    verts = [[1,1,1],[-1,-1,1],[-1,1,-1],[1,-1,-1]];
    faces = [[0,1,2],[0,3,1],[0,2,3],[1,3,2]];
    p = poly_make(verts, faces);
    assert_int_eq(len(poly_verts(p)), 4, "verts");
    assert_int_eq(len(poly_faces(p)), 4, "faces");
    assert(poly_e_over_ir(p) > 0, "e_over_ir > 0");
}

module test_poly_make__recenters_off_origin_mesh_by_edge_midpoints() {
    base = hexahedron();
    shift = [3, -2, 5];
    verts = [for (v = poly_verts(base)) v + shift];
    faces = poly_faces(base);
    p = poly_make(verts, faces);
    mids = [for (e = poly_edges(p)) (poly_verts(p)[e[0]] + poly_verts(p)[e[1]]) / 2];
    mid_avg = v_scale(v_sum(mids), 1 / len(mids));
    assert_vec3_near(mid_avg, [0,0,0], 1e-9, "poly_make recenter by edge-midpoints");
    assert_near(poly_e_over_ir(p), poly_e_over_ir(base), 1e-9, "poly_make preserves e_over_ir under translation");
}

// --- poly_fix_winding ---
module test_poly_fix_winding__repairs_edge_dirs() {
    verts = [[1,1,1],[-1,-1,1],[-1,1,-1],[1,-1,-1]];
    // Two faces share edge (0,3) in the same direction -> winding mismatch.
    faces = [[0,2,1],[0,3,1],[0,3,2],[1,2,3]];
    p = _ps_poly_object(verts, faces, 1);
    assert(!poly_validate_winding(p), "winding mismatch");
    fixed = poly_fix_winding(p);
    assert(poly_validate_winding(fixed), "winding repaired");
}

// --- vector helpers ---
module test_v_ops__dot_cross_norm() {
    assert_near(v_dot([1,2,3],[4,5,6]), 32, 0, "v_dot");
    assert_vec3_near(v_cross([1,0,0],[0,1,0]), [0,0,1], EPS, "v_cross");
    assert_near(v_len([3,4,0]), 5, EPS, "v_len");
    assert_vec3_near(v_norm([0,0,0]), [0,0,0], 0, "v_norm zero");
    assert_vec3_near(v_norm([3,0,0]), [1,0,0], EPS, "v_norm axis");
}

// internal helpers: v_ordered
module test_v_ordered() {
    assert(v_ordered(1,2) == [1,2], "sorted 1,2");
    assert(v_ordered(2,1) == [1,2], "sorted 2,1");
}

// --- ps_edge_equal ---
module test_ps_edge_equal__ordered() {
    assert(ps_edge_equal([0,1],[0,1]), "ordered equal");
    assert(!ps_edge_equal([0,1],[1,0]), "reverse not equal");
}


// --- ps_sum / v_sum ---
module test_ps_sum__numbers() {
    assert_near(ps_sum([1,2,3,4]), 10, 0, "ps_sum ints");
    assert_near(ps_sum([0.1,0.2,0.3]), 0.6, 1e-12, "ps_sum floats");
}

module test_v_sum__vec3_list() {
    assert_vec3_near(v_sum([[1,2,3],[4,5,6]]), [5,7,9], EPS, "v_sum");
}

module test_ps_centroid2d__basic() {
    c0 = ps_centroid2d([]);
    assert_near(c0[0], 0, EPS, "centroid2d empty x");
    assert_near(c0[1], 0, EPS, "centroid2d empty y");

    c1 = ps_centroid2d([[0,0],[2,0],[2,2],[0,2]]);
    assert_near(c1[0], 1, EPS, "centroid2d square x");
    assert_near(c1[1], 1, EPS, "centroid2d square y");

    c2 = ps_centroid2d([[1,1],[4,1],[1,7]]);
    assert_near(c2[0], 2, EPS, "centroid2d tri x");
    assert_near(c2[1], 3, EPS, "centroid2d tri y");
}

module test_ps_segment_midpoint2d__basic() {
    assert(ps_segment_midpoint2d([[0,0],[2,4]]) == [1,2], "segment midpoint");
    assert(ps_segment_midpoint2d([[-1,3],[3,-1]]) == [1,1], "segment midpoint mixed signs");
}

module test_ps_xy__projects_points() {
    assert(ps_xy([]) == [], "xy empty");
    assert(ps_xy([[1,2,3], [4,5,6]]) == [[1,2], [4,5]], "xy from vec3");
    assert(ps_xy([[7,8], [9,10]]) == [[7,8], [9,10]], "xy from vec2");
}

module test_ps_cyclic_pairs__basic() {
    assert(ps_cyclic_pairs([]) == [], "cyclic pairs empty");
    assert(ps_cyclic_pairs([5]) == [], "cyclic pairs singleton");
    assert(
        ps_cyclic_pairs([0,1,2,3]) == [[0,1],[1,2],[2,3],[3,0]],
        "cyclic pairs quad"
    );
}

// --- _ps_ordered_pair ---
module test_ps_ordered_pair__basic() {
    assert(_ps_ordered_pair(1,2) == [1,2], "ordered 1,2");
    assert(_ps_ordered_pair(2,1) == [1,2], "ordered 2,1");
}

// --- _ps_reverse ---
module test_ps_reverse__edge_cases() {
    assert(_ps_reverse([]) == [], "reverse empty");
    assert(_ps_reverse([1]) == [1], "reverse singleton");
    assert(_ps_reverse([1,2,3]) == [3,2,1], "reverse list");
}

module test_ps_identity_map__basic() {
    assert(_ps_identity_map(0) == [], "identity map empty");
    assert(_ps_identity_map(4) == [0,1,2,3], "identity map 4");
}

module test_ps_distinct_count__basic() {
    assert_int_eq(_ps_distinct_count([]), 0, "distinct empty");
    assert_int_eq(_ps_distinct_count([1,1,1]), 1, "distinct all same");
    assert_int_eq(_ps_distinct_count([1,2,1,3,2]), 3, "distinct mixed");
}

module test_ps_face_clean_cycle__basic() {
    assert(_ps_face_clean_cycle([]) == [], "clean cycle empty");
    assert(_ps_face_clean_cycle([0,1,1,2,0]) == [1,2,0], "clean cycle drops cyclic dup + closure");
    assert(_ps_face_clean_cycle([0,0,0]) == [], "clean cycle all same collapses");
}

module test_ps_faces_remap__basic() {
    faces = [[0,1,2],[2,3,0]];
    map = [0,2,1,3];
    assert(_ps_faces_remap(faces, map) == [[0,2,1],[1,3,0]], "faces remap");
}

// --- _ps_list_contains / _ps_index_of ---
module test_ps_list_contains_index__basic() {
    assert(_ps_list_contains([1,2,3], 2), "contains 2");
    assert(!_ps_list_contains([1,2,3], 4), "not contains 4");
    assert_int_eq(_ps_index_of([1,2,3], 3), 2, "index of 3");
    assert_int_eq(_ps_index_of([1,2,3], 4), -1, "index missing");
}

// --- ps_point_eq ---
module test_ps_point_eq__eps() {
    assert(ps_point_eq([0,0,0], [0,0,1e-6], 1e-5), "point eq within eps");
    assert(!ps_point_eq([0,0,0], [0,0,1e-3], 1e-5), "point eq outside eps");
}

// --- prefix offsets / face edge helpers ---
module test__ps_prefix_offsets__basic() {
    counts = [3, 2, 4];
    offs = _ps_prefix_offsets(counts, [0]);
    assert(offs == [0,3,5,9], "prefix offsets");
}

module test__ps_face_offsets__basic() {
    faces = [[0,1,2],[0,1,2,3]];
    offs = _ps_face_offsets(faces);
    assert(offs == [0,3,7], "face offsets");
}

module test__ps_face_edge_offsets__basic() {
    faces = [[0,1,2],[0,1,2,3]];
    offs = _ps_face_edge_offsets(faces);
    assert(offs == [0,6,14], "face edge offsets");
}

module test__ps_face_edge_site__basic() {
    assert(_ps_face_edge_site(10, 2, false) == 14, "edge site base+2k");
    assert(_ps_face_edge_site(10, 2, true) == 15, "edge site base+2k+1");
}

module test__ps_face_edge_sites_for_face_edge__square() {
    faces = [[0,1,2,3]];
    base = 0;
    s = _ps_face_edge_sites_for_face_edge(faces, 0, 1, 2, base);
    assert(s == [2,3], "edge sites for v1->v2");
    s2 = _ps_face_edge_sites_for_face_edge(faces, 0, 2, 1, base);
    assert(s2 == [3,2], "edge sites for reversed edge");
}

module test__ps_project_edge_pts_for_face_edge__square_xy() {
    verts = [[0,0,0],[1,0,0],[1,1,0],[0,1,0]];
    faces = [[0,1,2,3]];
    edges = _ps_edges_from_faces(faces);
    edge_pts = [
        for (ei = [0:1:len(edges)-1])
            let(a = edges[ei][0], b = edges[ei][1], A = verts[a], B = verts[b])
                [A + 0.25 * (B - A), B + 0.25 * (A - B)]
    ];
    n_f = [0,0,1];
    p0 = [0,0,0];
    pair = _ps_project_edge_pts_for_face_edge(verts, edges, edge_pts, n_f, p0, 0, 1);
    // ordered along +X (edge 0->1)
    assert(pair[0][0] < pair[1][0], "project edge pts order");
}


module test_find_edge_index__finds() {
    faces = poly_faces(_tetra_poly());
    edges = _ps_edges_from_faces(faces);
    i = ps_find_edge_index(edges, 0, 1);
    assert(i >= 0, "edge exists");
    assert(edges[i] == [0,1], "stored sorted");
}

// --- polygon helpers ---
module test_calc_edge_radius_roundtrip() {
    for (n=[3,4,5,6]) {
        R=2.5;
        e = ps_calc_edge(n, R);
        R2 = ps_calc_radius(n, e);
        assert_near(R2, R, 1e-9, str("roundtrip n=", n));
    }
}

module test_calc_edge__known_values() {
    assert_near(ps_calc_edge(3,1), sqrt(3), 1e-9, "triangle R=1");
    assert_near(ps_calc_edge(4,1), sqrt(2), 1e-9, "square R=1");
}


// --- ps_face_centroid / ps_face_normal ---
module test_face_centroid__triangle() {
    verts = [[0,0,0],[2,0,0],[0,2,0]];
    c = ps_face_centroid(verts, [0,1,2]);
    assert_vec3_near(c, [2/3, 2/3, 0], 1e-12, "centroid");
}

module test_face_normal__orientation() {
    verts = [[0,0,0],[1,0,0],[0,1,0]];
    n1 = ps_face_normal(verts, [0,1,2]);
    n2 = ps_face_normal(verts, [0,2,1]);
    assert_vec3_near(n1, [0,0,-1], 1e-12, "normal ccw");
    assert_vec3_near(n2, [0,0,1], 1e-12, "normal cw");
}

module test_ps_face_area_mag__triangle_unit_half() {
    verts = [[0,0,0],[1,0,0],[0,1,0]];
    a = _ps_face_area_mag(verts, [0,1,2]);
    assert_near(a, 0.5, 1e-12, "face area triangle");
}

module test_ps_face_area_mag__concave_polygon_uses_boundary_area() {
    verts = [[0,0,0],[2,0,0],[2,2,0],[1,1,0],[0,2,0]];
    a = _ps_face_area_mag(verts, [0,1,2,3,4]);

    assert_near(a, 3, 1e-12, "concave face area should not overcount triangle fan");
}

module test_ps_face_area_mag__tilted_concave_polygon_uses_boundary_area() {
    verts = [[0,0,0],[2,0,2],[2,2,4],[1,1,2],[0,2,2]];
    a = _ps_face_area_mag(verts, [0,1,2,3,4]);

    assert_near(a, 3 * sqrt(3), 1e-12, "tilted concave face area");
}

module test_ps_face_area_mag__small_collinear_first_face_uses_boundary_area() {
    s = 1e-7;
    verts = [[0,0,0],[s,0,0],[2*s,0,0],[2*s,s,0],[0,s,0]];
    a = _ps_face_area_mag(verts, [0,1,2,3,4]);

    assert_near(a, 2e-14, 1e-20, "small collinear-first face area");
}

module test_ps_face_area_mag__far_from_origin_uses_local_differences() {
    o = [1e8, 1e8, 0];
    verts = [o, o + [1,0,0], o + [1,1,0], o + [0,1,0]];
    a = _ps_face_area_mag(verts, [0,1,2,3]);

    assert_near(a, 1, 1e-12, "far-from-origin face area");
}

module test_ps_face_planarity_err__planar_and_nonplanar() {
    planar = [[0,0,0],[1,0,0],[1,1,0],[0,1,0]];
    nonplanar = [[0,0,0],[1,0,0],[1,1,0.2],[0,1,0]];
    e0 = _ps_face_planarity_err(planar, [0,1,2,3], 1e-12);
    e1 = _ps_face_planarity_err(nonplanar, [0,1,2,3], 1e-12);
    assert_near(e0, 0, 1e-12, "planarity err planar");
    assert(e1 > 0, "planarity err nonplanar > 0");
}

module test_ps_face_planarity_err__first_three_collinear_planar_face() {
    verts = [[0,0,0],[1,0,0],[2,0,0],[2,0,1],[0,0,1]];
    e = _ps_face_planarity_err(verts, [0,1,2,3,4], 1e-12);
    assert_near(e, 0, 1e-12, "planarity should use the full face loop normal");
}

module test_face_frame_normal__planar_matches_face_normal() {
    verts = [[0,0,0],[1,0,0],[1,1,0],[0,1,0]];
    f = [0,1,2,3];
    n_topo = ps_face_normal(verts, f);
    n_frame = ps_face_frame_normal(verts, f);
    assert_vec3_near(n_frame, n_topo, 1e-12, "frame normal equals topo normal for planar face");
}

module test_face_frame_normal__nonplanar_is_unit_and_oriented() {
    verts = [[0,0,0],[1,0,0],[1,1,0.2],[0,1,0]];
    f = [0,1,2,3];
    n_frame = ps_face_frame_normal(verts, f);
    n_topo = ps_face_normal(verts, f);
    n_rev = ps_face_frame_normal(verts, _ps_reverse(f));

    assert_near(v_len(n_frame), 1, 1e-9, "frame normal unit");
    assert(v_dot(n_frame, n_topo) > 0, "frame normal aligned with topo orientation");
    assert_near(v_dot(n_frame, n_rev), -1, 1e-9, "frame normal flips with reversed winding");
}

module test_face_frame_normal__first_three_collinear_follows_lhr_winding() {
    verts = [[0,0,0],[1,0,0],[2,0,0],[2,1,0],[0,1,0]];
    f = [0,1,2,3,4];
    n_frame = ps_face_frame_normal(verts, f);
    n_rev = ps_face_frame_normal(verts, _ps_reverse(f));

    assert_vec3_near(n_frame, [0,0,-1], 1e-12, "collinear first-three face normal should follow LHR");
    assert_vec3_near(n_rev, [0,0,1], 1e-12, "reversed collinear first-three face normal should flip");
}

module test_face_frame_normal__small_non_degenerate_face_keeps_normal() {
    s = 1e-7;
    verts = [[0,0,0],[s,0,0],[s,s,0],[0,s,0]];
    n = ps_face_frame_normal(verts, [0,1,2,3]);

    assert(v_len(n) > 0.99, "small non-degenerate face normal should remain unit length");
    assert_vec3_near(n, [0,0,-1], 1e-12, "small non-degenerate face should retain its LHR normal");
}

module test_face_frame_normal__skinny_non_degenerate_face_keeps_normal() {
    verts = [[0,0,0],[10000,0,0],[20000,1e-6,0]];
    n = ps_face_frame_normal(verts, [0,1,2], 1e-9);

    assert(v_len(n) > 0.99, "skinny non-degenerate face normal should remain unit length");
    assert_vec3_near(n, [0,0,-1], 1e-12, "skinny non-degenerate face should retain its LHR normal");
}

module test_face_frame_normal__translated_small_face_recentered_before_newell() {
    base = [[0,0,0],[2,2,0.6],[0,2,0.4],[2,0,0.2]];
    scale = 1e-7;
    translated = [for (p = base) p * scale + [10,10,10]];
    f = [0,1,2,3];
    n = ps_face_frame_normal(base, f, 1e-9);
    n_translated = ps_face_frame_normal(translated, f, 1e-9);

    assert(v_dot(n_translated, n) > 1 - 1e-9,
        "translated small face should retain its local normal");
    assert(_ps_face_planarity_err(translated, f, 1e-9) < 1e-9,
        "translated small face should remain planar");
}

module test_face_frame_normal__cyclic_concave_face_keeps_signed_normal() {
    verts = [[0,0,0],[3,0,0],[3,1,0],[1,1,0],[1,3,0],[0,3,0]];
    f = [0,1,2,3,4,5];
    f_rot = [2,3,4,5,0,1];
    f_rev = [5,4,3,2,1,0];
    n = ps_face_frame_normal(verts, f);
    n_rot = ps_face_frame_normal(verts, f_rot);
    n_rev = ps_face_frame_normal(verts, f_rev);

    assert_vec3_near(n, [0,0,-1], 1e-12, "concave face follows its directed cycle");
    assert_vec3_near(n_rot, n, 1e-12, "cyclic concave reindex preserves normal");
    assert_vec3_near(n_rev, -n, 1e-12, "reversed concave cycle flips normal");
}

module test_face_frame_normal__cancelled_self_crossing_has_cyclic_side_policy() {
    verts = [[0,0,0],[2,2,0],[0,2,0],[2,0,0]];
    verts_rotated = [for (p = verts) [-p[0], -p[1], p[2]]];
    f = [0,1,2,3];
    f_rot = [2,3,0,1];
    f_rev = [3,2,1,0];
    n = ps_face_frame_normal(verts, f);
    n_rot = ps_face_frame_normal(verts, f_rot);
    n_rev = ps_face_frame_normal(verts, f_rev);
    n_rigid = ps_face_frame_normal(verts_rotated, f);

    assert_vec3_near(n_rot, n, 1e-12, "cancelled self-crossing cyclic reindex preserves normal");
    assert_vec3_near(n_rev, -n, 1e-12, "cancelled self-crossing reversal flips normal");
    assert_vec3_near(n_rigid, n, 1e-12, "cancelled self-crossing rigid rotation preserves normal");
}

module test_face_frame_normal__tiny_concave_face_keeps_newell_side() {
    verts = [[1,1,0],[1,3,0],[0,3,0],[0,0,0],[3,0,0],[3,1,0]];
    f = [1,2,3,4,5,0];
    scale = 1e-7;
    tiny_verts = [for (p = verts) p * scale];
    n = ps_face_frame_normal(verts, f);
    n_tiny = ps_face_frame_normal(tiny_verts, f);

    assert_vec3_near(n, [0,0,-1], 1e-12, "ordinary concave face follows Newell side");
    assert_vec3_near(n_tiny, n, 1e-12, "tiny ordinary concave face keeps Newell side");
}

module test_face_frame_normal__fallback_anchor_survives_reversal_when_lowest_is_collinear() {
    verts = [[1,1,0],[2,2,0],[0,2,0],[2,0,0],[0,0,0]];
    f = [0,1,2,3,4];
    f_rev = [3,2,1,0,4];
    n = ps_face_frame_normal(verts, f);
    n_rev = ps_face_frame_normal(verts, f_rev);

    assert(v_dot(n, n_rev) < -1 + 1e-9, "fallback anchor should preserve reversal semantics");
}

module test_face_frame_normal__cancellation_residual_uses_corner_plane() {
    verts = [[0,0,0],[2,2,0.6],[0,2,0.4],[2,0,0.2]];
    f = [0,1,2,3];
    n = ps_face_frame_normal(verts, f);

    assert(_ps_face_planarity_err(verts, f, 1e-12) < 1e-9, "cancelled Newell residual should not tilt the face plane");
    assert(v_len(n) > 0.99, "cancelled Newell residual should retain a unit corner normal");
}

module test_face_frame_normal__crossing_side_is_scale_invariant() {
    verts = [[0,0,0],[3,2,0],[0,2,0],[2,0,0]];
    f = [0,1,2,3];
    scale = 1e-7;
    n = ps_face_frame_normal(verts, f);
    n_scaled = ps_face_frame_normal([for (p = verts) p * scale], f);

    assert_vec3_near(n_scaled, n, 1e-12, "self-crossing side should survive uniform scaling");
}

module test_face_frame_normal__canonical_turn_rejects_roundoff_collinearity() {
    verts = [[0.2,0.2,0.06],[2,2,0.6],[0,2,0.4],[2,0,0.2],[0,0,0]];
    f = [1,2,3,4,0];

    assert(_ps_face_planarity_err(verts, f, 1e-12) < 1e-9, "roundoff-only canonical turn should not tilt the plane");
}

// --- _ps_edges_from_faces / ps_face_has_edge / ps_edge_faces_table ---
module test_edges_from_faces__tetra_counts() {
    faces = [[0,1,2],[0,1,3],[0,2,3],[1,2,3]];
    edges = _ps_edges_from_faces(faces);
    assert_int_eq(len(edges), 6, "tetra edges=6");
}

module test_edges_from_faces__quad_edges() {
    faces = [[0,1,2,3]];
    edges = _ps_edges_from_faces(faces);
    assert_int_eq(len(edges), 4, "quad edges=4");
}

module test_face_has_edge__undirected_adjacent_only() {
    f = [0,1,2,3];
    assert(ps_face_has_edge(f, 1,2), "has (1,2)");
    assert(ps_face_has_edge(f, 2,1), "has (2,1)");
    assert(!ps_face_has_edge(f, 0,2), "no diagonal (0,2)");
}

module test_edge_faces_table__tetra_each_edge_two_faces() {
    faces = [[0,1,2],[0,1,3],[0,2,3],[1,2,3]];
    edges = _ps_edges_from_faces(faces);
    t = ps_edge_faces_table(faces, edges);
    for (ei=[0:len(edges)-1]) assert_int_eq(len(t[ei]), 2, str("edge ", ei, " has 2 faces"));
}


// --- face-frame helpers ---
module test_poly_face_center__matches_centroid_for_triangle() {
    verts = [[0,0,0],[2,0,0],[0,2,0],[0,0,2]];
    faces = [[0,1,2],[0,1,3],[0,2,3],[1,2,3]];
    p = poly_make(verts, faces, 1);
    c = poly_face_center(p, 0, 1);
    expect = ps_face_centroid(poly_verts(p), poly_faces(p)[0]);
    assert_vec3_near(c, expect, 1e-12, "face center");
}

module test_poly_face_axes__orthonormalish() {
    verts = [[0,0,0],[2,0,0],[0,2,0],[0,0,2]];
    faces = [[0,1,2],[0,1,3],[0,2,3],[1,2,3]];
    p = poly_make(verts, faces, 1);

    ex = poly_face_ex(p, 0, 1);
    ey = poly_face_ey(p, 0, 1);
    ez = poly_face_ez(p, 0, 1);

    assert_near(v_len(ex), 1, 1e-9, "ex unit");
    assert_near(v_len(ez), 1, 1e-9, "ez unit");
    assert_near(v_dot(ex, ez), 0, 1e-8, "ex ⟂ ez");
    // ey depends on cross(ez,ex) so should be orthogonal
    assert_near(v_dot(ey, ez), 0, 1e-8, "ey ⟂ ez");
}

module test_poly_face_ez__uses_frame_normal_for_nonplanar_face() {
    p = _pyramid_with_nonplanar_base();
    verts = poly_verts(p);
    f = poly_faces(p)[0];
    ez = poly_face_ez(p, 0, 1);
    n_frame = ps_face_frame_normal(verts, f);
    assert_vec3_near(ez, n_frame, 1e-9, "poly_face_ez should use frame normal");
}


// --- ps_orient_face_outward / ps_orient_all_faces_outward ---
module test_orient_face_outward__makes_centroid_dot_normal_nonnegative() {
    verts = [[1,0,1],[0,1,1],[-1,0,1]];
    f_ccw = [0,1,2];
    f_cw  = [0,2,1];

    g1 = ps_orient_face_outward(verts, f_ccw);
    g2 = ps_orient_face_outward(verts, f_cw);

    // invariant we actually care about:
    c1 = ps_face_centroid(verts, g1);
    n1 = ps_face_normal(verts, g1);
    assert(v_dot(c1, n1) >= -1e-12, "oriented face has centroid·normal >= 0");

    c2 = ps_face_centroid(verts, g2);
    n2 = ps_face_normal(verts, g2);
    assert(v_dot(c2, n2) >= -1e-12, "flipped face has centroid·normal >= 0");
}

module test_orient_all_faces_outward__length_preserved() {
    verts = [[0,0,0],[1,0,0],[0,1,0],[0,0,1]];
    faces = [[0,2,1],[0,1,3],[0,3,2],[1,2,3]];
    out = ps_orient_all_faces_outward(verts, faces);
    assert_int_eq(len(out), len(faces), "face count preserved");
}

module test_faces_winding_consistent__sorted_edge_counts() {
    p = hexahedron();
    faces = poly_faces(p);
    faces_bad = [for (i = [0:1:len(faces)-1]) i == 0 ? _ps_reverse(faces[i]) : faces[i]];
    open_faces = [faces[0], faces[1]];
    repeated_faces = [[0,1], [1,0], [0,1], [1,0]];

    assert(_ps_faces_winding_consistent(faces), "closed outward cube should have balanced unique directed edges");
    assert(!_ps_faces_winding_consistent(faces_bad), "one reversed cube face should break edge winding");
    assert(!_ps_faces_winding_consistent(open_faces), "open patch should fail strict edge winding");
    assert(_ps_faces_winding_consistent(open_faces, true, true), "open patch should pass when boundary edges are allowed");
    assert(_ps_faces_winding_consistent(repeated_faces, false), "non-strict winding should allow balanced repeated edges");
    assert(!_ps_faces_winding_consistent(repeated_faces, true, true), "boundary mode should reject repeated same-direction edges");
}

module test_orient_all_faces_outward__open_patch_keeps_seed() {
    verts = [[0,0,5],[1,0,5],[0,1,5],[1,1,5]];
    faces = [[0,1,2],[1,2,3]];
    expected = [faces[0], _ps_reverse(faces[1])];
    fixed = poly_fix_winding(_ps_poly_object(verts, faces, 1));
    assert(fixed.faces == expected, "repair allows boundary edges and preserves the seed");
    assert(ps_orient_all_faces_outward(verts, faces) == expected,
        "an open patch's origin-dependent volume must not reverse its seed");
}

module test_orient_all_faces_outward__translated_closed_mesh_keeps_consistent_winding() {
    p = hexahedron();
    verts = [for (v = poly_verts(p)) v + [10, 0, 0]];
    faces = poly_faces(p);
    out = ps_orient_all_faces_outward(verts, faces);
    q = _ps_poly_object(verts, out, poly_e_over_ir(p));

    assert(out == faces, "translated outward shell should not be reoriented face-by-face");
    assert(poly_validate_winding(q), "translated shell winding remains consistent");
    assert(poly_valid(q, "convex"), "translated shell remains convex-valid");
}

module test_orient_all_faces_outward__repairs_one_reversed_face_off_origin() {
    p = hexahedron();
    verts = [for (v = poly_verts(p)) v + [10, 0, 0]];
    faces = poly_faces(p);
    faces_bad = [
        for (i = [0:1:len(faces)-1])
            (i == 0) ? _ps_reverse(faces[i]) : faces[i]
    ];
    out = ps_orient_all_faces_outward(verts, faces_bad);

    assert(out == faces, "single reversed face should be repaired topologically");
    assert(_ps_faces_signed_volume6_rhr(verts, out) < -EPS, "repaired shell is LHR outward");
}

module test_orient_all_faces_outward__reverses_whole_inward_shell_off_origin() {
    p = hexahedron();
    verts = [for (v = poly_verts(p)) v + [10, 0, 0]];
    faces = poly_faces(p);
    faces_in = [for (f = faces) _ps_reverse(f)];
    out = ps_orient_all_faces_outward(verts, faces_in);

    assert(out == faces, "inward shell should be reversed globally");
    assert(_ps_faces_signed_volume6_rhr(verts, out) < -EPS, "globally reversed shell is LHR outward");
}

module test_orient_all_faces_outward__normalizes_volume_for_tiny_inward_shell() {
    p = hexahedron();
    s = 1e-4;
    verts = [for (v = poly_verts(p)) v * s + [10, 0, 0]];
    faces = poly_faces(p);
    faces_in = [for (f = faces) _ps_reverse(f)];
    out = ps_orient_all_faces_outward(verts, faces_in);
    q = _ps_poly_object(verts, out, poly_e_over_ir(p));

    assert(out == faces, "tiny inward shell should be reversed by normalized volume sign");
    assert(_ps_faces_signed_volume6_normalized_rhr(verts, out) < -EPS, "normalized volume sign is LHR outward");
    assert(poly_valid(q, "convex"), "tiny translated shell remains convex-valid");
}

module test_orient_all_faces_outward__normalizes_volume_for_high_aspect_inward_shell() {
    p = hexahedron();
    verts = [for (v = poly_verts(p)) [v[0] + 10, v[1], v[2] * 1e6]];
    faces = poly_faces(p);
    faces_in = [for (f = faces) _ps_reverse(f)];
    out = ps_orient_all_faces_outward(verts, faces_in);
    q = _ps_poly_object(verts, out, poly_e_over_ir(p));

    assert(out == faces, "high-aspect inward shell should be reversed by normalized volume sign");
    assert(_ps_faces_signed_volume6_normalized_rhr(verts, out) < -EPS, "high-aspect normalized volume sign is LHR outward");
    assert(poly_valid(q, "convex"), "high-aspect translated shell remains convex-valid");
}

module test_poly_valid__accepts_high_aspect_outward_shell() {
    p = hexahedron();
    q = _ps_poly_object(
        [for (v = poly_verts(p)) [v[0], v[1], v[2] * 1e6]],
        poly_faces(p),
        poly_e_over_ir(p)
    );

    assert(poly_valid(q, "convex"), "high-aspect outward shell should remain convex-valid");
}

module test_poly_valid__accepts_tiny_structural_cube() {
    p = hexahedron();
    s = 1e-5;
    q = _ps_poly_object(
        [for (v = poly_verts(p)) v * s],
        poly_faces(p),
        poly_e_over_ir(p)
    );

    assert(poly_valid(q, "struct"), "tiny non-degenerate cube should remain structurally valid");
}

module test_orient_all_faces_outward__orients_disconnected_shells_independently() {
    p = hexahedron();
    verts0 = [for (v = poly_verts(p)) v + [10, 0, 0]];
    verts1 = [for (v = poly_verts(p)) v + [13, 0, 0]];
    faces0 = poly_faces(p);
    faces1 = [for (f = faces0) [for (vi = f) vi + len(verts0)]];
    faces1_in = [for (f = faces1) _ps_reverse(f)];
    verts = concat(verts0, verts1);
    faces = concat(faces0, faces1_in);
    expected = concat(faces0, faces1);
    out = ps_orient_all_faces_outward(verts, faces);
    comps = _ps_face_components(out);

    assert(out == expected, "disconnected inward shell should be reversed independently");
    assert_int_eq(len(comps), 2, "compound should have two face components");
    assert(
        min([
            for (comp = comps)
                _ps_faces_signed_volume6_normalized_rhr(verts, _ps_faces_for_indices(out, comp)) < -EPS ? 1 : 0
        ]) == 1,
        "every disconnected shell should be LHR outward"
    );
}

module test_ps_sort__numbers() {
    v = [3,1,4,1,5,9,2];
    s = _ps_sort(v);
    assert(s == [1,1,2,3,4,5,9], "sort ints");
}

module test_ps_sort__floats() {
    v = [0.3, 0.1, 0.2];
    s = _ps_sort(v);
    assert_near(s[0], 0.1, 1e-12, "sort floats 0");
    assert_near(s[1], 0.2, 1e-12, "sort floats 1");
    assert_near(s[2], 0.3, 1e-12, "sort floats 2");
}

module test_ps_sort__empty() {
    s = _ps_sort([]);
    assert_int_eq(len(s), 0, "sort empty");
}

module test_ps_sort__large_numeric_list_and_accumulator() {
    values = concat([for (i = [20:-1:0]) i], [10]);
    expected = concat([for (i = [0:1:10]) i], [10], [for (i = [11:1:20]) i]);

    assert(_ps_sort(values) == expected, "quicksort should order a large numeric list with duplicates");
    assert(_ps_sort(values, [99]) == concat([99], expected), "sort accumulator should remain a leading prefix");
}

// --- _ps_solve3 ---
module test_ps_solve3__identity_and_scale() {
    m1 = [[1,0,0],[0,1,0],[0,0,1]];
    b1 = [1,2,3];
    x1 = _ps_solve3(m1, b1);
    assert_vec3_near(x1, b1, EPS, "solve identity");

    m2 = [[2,0,0],[0,3,0],[0,0,4]];
    b2 = [4,9,8];
    x2 = _ps_solve3(m2, b2);
    assert_vec3_near(x2, [2,3,2], EPS, "solve scale");
}

// --- ps_frame_matrix ---
module test_ps_frame_matrix__basic_layout() {
    m = ps_frame_matrix([1,2,3], [1,0,0], [0,1,0], [0,0,1]);
    assert_vec3_near([m[0][0], m[0][1], m[0][2]], [1,0,0], EPS, "row0 xyz");
    assert_near(m[0][3], 1, EPS, "row0 w");
    assert_vec3_near([m[1][0], m[1][1], m[1][2]], [0,1,0], EPS, "row1 xyz");
    assert_near(m[1][3], 2, EPS, "row1 w");
    assert_vec3_near([m[2][0], m[2][1], m[2][2]], [0,0,1], EPS, "row2 xyz");
    assert_near(m[2][3], 3, EPS, "row2 w");
}

module test_ps_face_local_context__accessors_and_default_center() {
    pts3d_local = [[0, 0, 0], [1, 0, 0], [0, 1, 0]];
    pts2d = [[0, 0], [1, 0], [0, 1]];
    face_idx = 7;
    faces = [[0, 1, 2], [2, 1, 3]];
    verts_local = [[0, 0, 0], [1, 0, 0], [0, 1, 0], [1, 1, 0.2]];
    neighbors_idx = [3, 4, 5];
    dihedrals = [120, 130, 140];
    center_local = [0.2, -0.3, 0.4];
    ctx = ps_face_local_context(pts3d_local, pts2d, face_idx, faces, verts_local, neighbors_idx, dihedrals, center_local);
    ctx_default = ps_face_local_context(pts3d_local, pts2d, face_idx, faces, verts_local);
    target_ctx = ps_face_local_context_target_local_poly_context(ctx);

    assert(ps_face_local_context_pts3d_local(ctx) == pts3d_local, "face-local context pts3d");
    assert(ps_face_local_context_pts2d(ctx) == pts2d, "face-local context pts2d");
    assert_int_eq(ps_face_local_context_idx(ctx), face_idx, "face-local context idx");
    assert(ps_target_local_poly_context_faces_idx(target_ctx) == faces, "face-local context nested target faces");
    assert(ps_face_local_context_poly_faces_idx(ctx) == faces, "face-local context faces");
    assert(ps_face_local_context_poly_verts_local(ctx) == verts_local, "face-local context verts");
    assert(ps_face_local_context_poly_center_local(ctx) == center_local, "face-local context center");
    assert(ps_face_local_context_neighbors_idx(ctx) == neighbors_idx, "face-local context neighbors");
    assert(ps_face_local_context_dihedrals(ctx) == dihedrals, "face-local context dihedrals");
    assert(ps_face_local_context_poly_center_local(ctx_default) == [0, 0, 0], "face-local context default center");
    assert(is_undef(ps_face_local_context_neighbors_idx(ctx_default)), "face-local context default neighbors");
    assert(is_undef(ps_face_local_context_dihedrals(ctx_default)), "face-local context default dihedrals");
}

// --- profile helpers ---
module test_profile__lookup_and_count() {
    pbf = [
        ["face", "family", 0, ["df", 0.1], ["angle", 5], ["df", 0.2]],
        ["face", "family", 0, ["df", undef], ["angle", 7]],
        ["face", "family", 1, ["df", 0.3]],
        ["vert", "family", 0, ["c", 0.4], ["de", 0.5]],
        ["vert", "family", 0, ["c", 0.6]]
    ];

    assert_int_eq(ps_profile_count_kind(pbf, "face"), 3, "params count face rows");
    assert_int_eq(ps_profile_count_kind(pbf, "vert"), 2, "params count vert rows");
    assert_int_eq(ps_profile_count_kind(undef, "face"), 0, "params count undef");

    assert_near(ps_profile_get(pbf, "face", "df", 0, 0), 0.2, EPS, "params get face0 df");
    assert_near(ps_profile_get(pbf, "face", "angle", 0, 0), 7, EPS, "params get face0 angle");
    assert_near(ps_profile_get(pbf, "face", "df", 1, 1), 0.3, EPS, "params get face1 df");
    assert_near(ps_profile_get(pbf, "vert", "c", 0, 0), 0.6, EPS, "params get vert0 c");
    assert_near(ps_profile_get(pbf, "vert", "de", 0, 0), 0.5, EPS, "params get vert0 de");
    assert(is_undef(ps_profile_get(pbf, "face", "df", 2, 2)), "params get missing family -> undef");
    assert(is_undef(ps_profile_get(pbf, "face", "missing", 0, 0)), "params get missing key -> undef");
}

module test_profile__compile_dense_arrays() {
    pbf = [
        ["face", "family", 0, ["df", 0.2], ["angle", 7]],
        ["face", "family", 2, ["angle", 9]],
        ["vert", "family", 1, ["c", 0.6], ["de", 0.7]]
    ];
    compiled = ps_profile_compile_specs(pbf, [
        ["face", "df", 4, [0,1,2,3]],
        ["face", "angle", 4, [0,1,2,3]],
        ["vert", "c", 3, [0,1,2]],
        ["vert", "de", 3, [0,1,2]]
    ]);
    face_df = compiled[0];
    face_angle = compiled[1];
    vert_c = compiled[2];
    vert_de = compiled[3];

    assert_int_eq(len(face_df), 4, "compiled face_df len");
    assert_int_eq(len(face_angle), 4, "compiled face_angle len");
    assert_int_eq(len(vert_c), 3, "compiled vert_c len");
    assert_int_eq(len(vert_de), 3, "compiled vert_de len");

    assert_near(face_df[0], 0.2, EPS, "compiled face_df[0]");
    assert(is_undef(face_df[1]), "compiled face_df[1] undef");
    assert(is_undef(face_df[2]), "compiled face_df[2] undef");
    assert(is_undef(face_df[3]), "compiled face_df[3] undef");

    assert_near(face_angle[0], 7, EPS, "compiled face_angle[0]");
    assert(is_undef(face_angle[1]), "compiled face_angle[1] undef");
    assert_near(face_angle[2], 9, EPS, "compiled face_angle[2]");
    assert(is_undef(face_angle[3]), "compiled face_angle[3] undef");

    assert(is_undef(vert_c[0]), "compiled vert_c[0] undef");
    assert_near(vert_c[1], 0.6, EPS, "compiled vert_c[1]");
    assert(is_undef(vert_c[2]), "compiled vert_c[2] undef");

    assert(is_undef(vert_de[0]), "compiled vert_de[0] undef");
    assert_near(vert_de[1], 0.7, EPS, "compiled vert_de[1]");
    assert(is_undef(vert_de[2]), "compiled vert_de[2] undef");

    assert_near(ps_compiled_param_get(face_angle, 2), 9, EPS, "compiled get in-bounds");
    assert(is_undef(ps_compiled_param_get(face_angle, -1)), "compiled get negative -> undef");
    assert(is_undef(ps_compiled_param_get(face_angle, 4)), "compiled get out-of-bounds -> undef");
    assert(is_undef(ps_compiled_param_get(undef, 0)), "compiled get undef arr -> undef");
}

module test_profile__compile_single_key() {
    pbf = [
        ["face", "family", 0, ["df", 0.2]],
        ["face", "family", 2, ["df", 0.9]]
    ];
    arr = ps_profile_compile_key(pbf, "face", "df", 4, [0,1,2,3]);
    assert_int_eq(len(arr), 4, "compile key len");
    assert_near(arr[0], 0.2, EPS, "compile key face0");
    assert(is_undef(arr[1]), "compile key face1 undef");
    assert_near(arr[2], 0.9, EPS, "compile key face2");
    assert(is_undef(arr[3]), "compile key face3 undef");
}

module test_params__selector_precedence_and_compile() {
    p = [
        ["face", "all", ["df", 0.1], ["angle", 5]],
        ["face", "family", 1, ["df", 0.2]],
        ["face", "id", [3, 4], ["df", 0.4]],
        ["face", "id", 4, ["angle", 11]]
    ];

    // id > family > all
    assert_near(ps_profile_get(p, "face", "df", 2, 1), 0.2, EPS, "params precedence family");
    assert_near(ps_profile_get(p, "face", "df", 3, 1), 0.4, EPS, "params precedence id over family");
    assert_near(ps_profile_get(p, "face", "df", 9, 0), 0.1, EPS, "params precedence all fallback");
    assert_near(ps_profile_get(p, "face", "angle", 4, 1), 11, EPS, "params id scalar selector");
    assert_near(ps_profile_get(p, "face", "angle", 1, 1), 5, EPS, "params all fallback angle");

    fam_ids = [1, 1, 1, 1, 0];
    arr = ps_profile_compile_key(p, "face", "df", 5, fam_ids);
    assert_int_eq(len(arr), 5, "compile key element len");
    assert_near(arr[0], 0.2, EPS, "compile key elem0");
    assert_near(arr[1], 0.2, EPS, "compile key elem1");
    assert_near(arr[2], 0.2, EPS, "compile key elem2");
    assert_near(arr[3], 0.4, EPS, "compile key elem3 id override");
    assert_near(arr[4], 0.4, EPS, "compile key elem4 id override");
}

// --- cleanup ---
module test_poly_cleanup__normalizes_face_cycles() {
    p = _cube_with_cycle_noise();
    q = poly_cleanup(p, eps=1e-8, fix_winding=true, drop_degenerate=true);
    f0 = poly_faces(q)[0];
    assert_int_eq(len(f0), 4, "cleanup normalized noisy face to quad");
    assert(poly_valid(q, "closed"), "cleanup cycle normalization should produce closed-valid poly");
}

module test_poly_cleanup__drops_degenerate_faces() {
    p = _cube_with_degenerate_extra_face();
    q = poly_cleanup(p, eps=1e-8, fix_winding=true, drop_degenerate=true);
    assert_int_eq(len(poly_faces(q)), 6, "cleanup dropped degenerate extra face");
    assert(poly_valid(q, "closed"), "cleanup dropped degenerate face should remain closed-valid");
}

module test_poly_cleanup__drops_collinear_unique_index_face() {
    p = _cube_with_collinear_extra_face();
    q = poly_cleanup(p, eps=1e-8, fix_winding=true, drop_degenerate=true);

    assert_int_eq(len(poly_faces(q)), 6, "cleanup dropped collinear unique-index face");
    assert(poly_valid(q, "closed"), "cleanup dropped collinear face should remain closed-valid");
}

module test_poly_cleanup__preserves_planar_self_crossing_zero_boundary_area_face() {
    p = _cube_with_bowtie_extra_face();
    q = poly_cleanup(p, eps=1e-8, fix_winding=false);
    bowtie = poly_faces(q)[6];

    assert_int_eq(len(poly_faces(q)), 7, "cleanup should preserve planar self-crossing face");
    assert_near(_ps_face_area_mag(poly_verts(q), bowtie), 0, 1e-12,
        "bow-tie projected signed boundary area cancels");
    assert(_ps_face_fan_area_mag(poly_verts(q), bowtie) > 1e-8,
        "bow-tie fan area should be positive");
}

module test_poly_cleanup__triangulates_nonplanar_faces() {
    p = _pyramid_with_nonplanar_base();
    q = poly_cleanup(p, eps=1e-8, triangulate_nonplanar=true, fix_winding=true);
    assert_int_eq(len(poly_faces(q)), 6, "cleanup triangulates nonplanar quad base into two triangles");
    assert_int_eq(_count_faces_of_size(q, 4), 0, "cleanup triangulated nonplanar quads");
    assert(poly_valid(q, "struct"), "cleanup triangulated output should be structurally valid");
}

module test_poly_cleanup__triangulates_folded_zero_boundary_area_face() {
    p = _folded_face_with_zero_boundary_area_vector();
    q = poly_cleanup(p, eps=1e-8, triangulate_nonplanar=true, fix_winding=false);

    assert_int_eq(len(poly_faces(q)), 4, "cleanup should triangulate folded zero-boundary-area face");
    assert_int_eq(_count_faces_of_size(q, 3), 4, "folded face should become four triangles");
    assert(poly_valid(q, "struct"), "folded triangulated output should be structurally valid");
}

module test_poly_cleanup__preserves_folded_zero_boundary_area_face_by_default() {
    p = _folded_face_with_zero_boundary_area_vector();
    q = poly_cleanup(p, eps=1e-8);

    assert_int_eq(len(poly_faces(q)), 1, "default cleanup should preserve folded nonplanar face");
    assert_int_eq(len(poly_faces(q)[0]), 6, "default cleanup should leave folded face untriangulated");
    assert(_ps_face_planarity_err(poly_verts(q), poly_faces(q)[0], 1e-8) > 1e-8,
        "default cleanup should preserve the nonplanar loop when triangulation is disabled");
}

module test_poly_cleanup__merges_and_compacts_vertices() {
    p = _tetra_with_duplicate_vertex();
    q = poly_cleanup(p, eps=1e-8, merge_vertices=true, remove_unreferenced=true, fix_winding=true);
    assert_int_eq(len(poly_verts(q)), 4, "cleanup merged duplicate vertex and compacted unreferenced");
    assert(poly_valid(q, "closed"), "cleanup merge/compact should yield closed-valid tetra");
}

module test_poly_cleanup__tiny_uniform_scale_not_dropped_by_area_tol() {
    p = hexahedron();
    s = 1e-4;
    v = _poly_scaled(p, s);
    tiny = _ps_poly_object(v, poly_faces(p), poly_e_over_ir(p));
    q = poly_cleanup(tiny, eps=1e-8, fix_winding=true, drop_degenerate=true);
    assert_int_eq(len(poly_faces(q)), len(poly_faces(p)), "cleanup should not drop valid tiny faces");
    assert(poly_valid(q, "closed"), "cleanup tiny scale should remain closed-valid");
}


// ---- suite ----
module run_TestFuncs() {
    test_poly_accessors__basic();

    test_all_indices_in_range__true_false();
    test_all_faces_valid__true_false();
    test_poly_make__valid_tetra_computes_e_over_ir();
    test_poly_make__recenters_off_origin_mesh_by_edge_midpoints();
    test_poly_fix_winding__repairs_edge_dirs();

    test_v_ops__dot_cross_norm();
//    test_v_ordered();
    test_ps_edge_equal__ordered();
    test_ps_sum__numbers();
    test_v_sum__vec3_list();
    test_ps_centroid2d__basic();
    test_ps_segment_midpoint2d__basic();
    test_ps_xy__projects_points();
    test_ps_cyclic_pairs__basic();
    test_ps_ordered_pair__basic();
    test_ps_reverse__edge_cases();
    test_ps_identity_map__basic();
    test_ps_distinct_count__basic();
    test_ps_face_clean_cycle__basic();
    test_ps_faces_remap__basic();
    test_ps_list_contains_index__basic();
    test_ps_point_eq__eps();
    test_find_edge_index__finds();

    test_calc_edge_radius_roundtrip();
    test_calc_edge__known_values();

    test_face_centroid__triangle();
    test_face_normal__orientation();
    test_ps_face_area_mag__triangle_unit_half();
    test_ps_face_area_mag__concave_polygon_uses_boundary_area();
    test_ps_face_area_mag__tilted_concave_polygon_uses_boundary_area();
    test_ps_face_area_mag__small_collinear_first_face_uses_boundary_area();
    test_ps_face_area_mag__far_from_origin_uses_local_differences();
    test_ps_face_planarity_err__planar_and_nonplanar();
    test_ps_face_planarity_err__first_three_collinear_planar_face();
    test_face_frame_normal__planar_matches_face_normal();
    test_face_frame_normal__nonplanar_is_unit_and_oriented();
    test_face_frame_normal__first_three_collinear_follows_lhr_winding();
    test_face_frame_normal__small_non_degenerate_face_keeps_normal();
    test_face_frame_normal__skinny_non_degenerate_face_keeps_normal();
    test_face_frame_normal__translated_small_face_recentered_before_newell();
    test_face_frame_normal__cyclic_concave_face_keeps_signed_normal();
    test_face_frame_normal__cancelled_self_crossing_has_cyclic_side_policy();
    test_face_frame_normal__tiny_concave_face_keeps_newell_side();
    test_face_frame_normal__fallback_anchor_survives_reversal_when_lowest_is_collinear();
    test_face_frame_normal__cancellation_residual_uses_corner_plane();
    test_face_frame_normal__crossing_side_is_scale_invariant();
    test_face_frame_normal__canonical_turn_rejects_roundoff_collinearity();

    test_edges_from_faces__tetra_counts();
    test_edges_from_faces__quad_edges();
    test_face_has_edge__undirected_adjacent_only();
    test_edge_faces_table__tetra_each_edge_two_faces();

    test_poly_face_center__matches_centroid_for_triangle();
    test_poly_face_axes__orthonormalish();
    test_poly_face_ez__uses_frame_normal_for_nonplanar_face();

    test_orient_face_outward__makes_centroid_dot_normal_nonnegative();
    test_orient_all_faces_outward__length_preserved();
    test_faces_winding_consistent__sorted_edge_counts();
    test_orient_all_faces_outward__open_patch_keeps_seed();
    test_orient_all_faces_outward__translated_closed_mesh_keeps_consistent_winding();
    test_orient_all_faces_outward__repairs_one_reversed_face_off_origin();
    test_orient_all_faces_outward__reverses_whole_inward_shell_off_origin();
    test_orient_all_faces_outward__normalizes_volume_for_tiny_inward_shell();
    test_orient_all_faces_outward__normalizes_volume_for_high_aspect_inward_shell();
    test_poly_valid__accepts_high_aspect_outward_shell();
    test_poly_valid__accepts_tiny_structural_cube();
    test_orient_all_faces_outward__orients_disconnected_shells_independently();
    test_ps_sort__numbers();
    test_ps_sort__floats();
    test_ps_sort__empty();
    test_ps_sort__large_numeric_list_and_accumulator();
    test_ps_solve3__identity_and_scale();
    test_ps_frame_matrix__basic_layout();
    test_ps_face_local_context__accessors_and_default_center();
    test_profile__lookup_and_count();
    test_profile__compile_dense_arrays();
    test_profile__compile_single_key();
    test_params__selector_precedence_and_compile();
    test_poly_cleanup__normalizes_face_cycles();
    test_poly_cleanup__drops_degenerate_faces();
    test_poly_cleanup__drops_collinear_unique_index_face();
    test_poly_cleanup__preserves_planar_self_crossing_zero_boundary_area_face();
    test_poly_cleanup__triangulates_nonplanar_faces();
    test_poly_cleanup__triangulates_folded_zero_boundary_area_face();
    test_poly_cleanup__preserves_folded_zero_boundary_area_face_by_default();
    test_poly_cleanup__merges_and_compacts_vertices();
    test_poly_cleanup__tiny_uniform_scale_not_dropped_by_area_tol();
}

run_TestFuncs();
