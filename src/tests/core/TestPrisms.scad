/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/prisms.scad>
use <../../polysymmetrica/core/duals.scad>
use <../../polysymmetrica/core/truncation.scad>
use <../../polysymmetrica/core/validate.scad>

EPS = 1e-8;

module assert_int_eq(a, b, msg="") {
    assert(a == b, str(msg, " expected=", b, " got=", a));
}

module assert_near(a, b, eps=EPS, msg="") {
    assert(abs(a-b) <= eps, str(msg, " expected=", b, " got=", a));
}

module assert_true(v, msg="") {
    assert(v == true, msg);
}

function _count_faces_of_size(poly, k) =
    ps_sum([for (f = poly_faces(poly)) (len(f) == k) ? 1 : 0]);

function _edge_rel_spread(poly) =
    let(
        verts = poly_verts(poly),
        edges = poly_edges(poly),
        lens = [for (e = edges) norm(verts[e[0]] - verts[e[1]])],
        avg = (len(lens) == 0) ? 0 : ps_sum(lens) / len(lens)
    )
    (len(lens) == 0 || avg == 0) ? 0 : ((max(lens) - min(lens)) / avg);

function _dedup_sorted(list, i=0, acc=[]) =
    (i >= len(list)) ? acc :
    _dedup_sorted(
        list,
        i + 1,
        (i > 0 && list[i] == list[i - 1]) ? acc : concat(acc, [list[i]])
    );

function _sorted_unique(list) =
    _dedup_sorted(_ps_sort(list));

function _top_bottom_neighbors(poly, n, top_i) =
    _sorted_unique([
        for (f = poly_faces(poly))
            if (len([for (v = f) if (v == n + top_i) 1]) > 0)
                for (v = f)
                    if (v < n) v
    ]);

function _xy2(p) = [p[0], p[1]];

function _face_vertex_set(face) = _ps_sort(face);

function _face_radial_dot(poly, fi) =
    let(
        f = poly_faces(poly)[fi],
        c = ps_face_centroid(poly_verts(poly), f),
        n = ps_face_normal(poly_verts(poly), f)
    )
    v_dot(c, n);

function _cap_steps(face, n) =
    [for (i = [0:1:len(face)-1]) (n + face[(i + 1) % len(face)] - face[i]) % n];

// The axis pierces a triangle when the origin lies strictly inside its XY projection.
function _side_triangles_crossing_axis(poly) =
    len([
        for (face = poly.faces)
            if (len(face) == 3)
                let(cross_z = [for (i = [0:2]) v_cross(poly.verts[face[i]], poly.verts[face[(i + 1) % 3]])[2]])
                if (min(cross_z) > EPS || max(cross_z) < -EPS)
                    1
    ]);

module test_ps_cycle_vertex_infos__wraps_an_arbitrary_cycle() {
    infos = ps_cycle_vertex_infos([10, 4, 7, 2]);

    assert_int_eq(len(infos), 4, "cycle vertex-info count");
    assert_int_eq(ps_cycle_vertex_pos(infos[0]), 0, "cycle first position");
    assert_int_eq(ps_cycle_vertex_prev_idx(infos[0]), 2, "cycle first predecessor");
    assert_int_eq(ps_cycle_vertex_this_idx(infos[0]), 10, "cycle first current vertex");
    assert_int_eq(ps_cycle_vertex_next_idx(infos[0]), 4, "cycle first successor");
    assert_int_eq(ps_cycle_vertex_prev_edge_pos(infos[0]), 3, "cycle first predecessor edge");
    assert_int_eq(ps_cycle_vertex_next_edge_pos(infos[0]), 0, "cycle first successor edge");
}

module test_ps_polygram_source__compound_components_and_incidence() {
    source = _ps_polygram_source(6, 2);
    cycles = _ps_polygram_source_component_cycles(source);
    edges = _ps_polygram_source_edge_infos(source);
    vertices = _ps_polygram_source_vertex_infos(source);

    assert_int_eq(_ps_polygram_source_n(source), 6, "polygram source n");
    assert_int_eq(_ps_polygram_source_p(source), 2, "polygram source p");
    assert_int_eq(_ps_polygram_source_component_count(source), 2, "polygram source component count");
    assert_int_eq(_ps_polygram_source_cycle_len(source), 3, "polygram source cycle length");
    assert_int_eq(_ps_polygram_source_signed_step(source), 2, "polygram source signed step");
    assert(cycles == [[0, 2, 4], [1, 3, 5]], "polygram source component cycles");
    assert_int_eq(len(edges), 6, "polygram source directed edge count");
    assert_int_eq(len(vertices), 6, "polygram source vertex-info count");

    assert_int_eq(_ps_polygram_source_edge_cycle_idx(edges[3]), 1, "second component edge component");
    assert_int_eq(_ps_polygram_source_edge_from_idx(edges[3]), 1, "second component first edge source");
    assert_int_eq(_ps_polygram_source_edge_to_idx(edges[3]), 3, "second component first edge target");

    vertex_info = vertices[0];
    assert_int_eq(ps_cycle_vertex_this_idx(vertex_info), 0, "first source vertex index");
    assert_int_eq(ps_cycle_vertex_prev_idx(vertex_info), 4, "first source vertex predecessor");
    assert_int_eq(ps_cycle_vertex_next_idx(vertex_info), 2, "first source vertex successor");
    assert_int_eq(ps_cycle_vertex_prev_edge_pos(vertex_info), 2, "first source vertex predecessor edge");
    assert_int_eq(ps_cycle_vertex_next_edge_pos(vertex_info), 0, "first source vertex successor edge");
}

module test_ps_polygram_source__retrograde_cycle() {
    source = _ps_polygram_source(7, 4);
    assert_int_eq(_ps_polygram_source_component_count(source), 1, "retrograde source component count");
    assert_int_eq(_ps_polygram_source_signed_step(source), -3, "retrograde source signed step");
    assert(
        _ps_polygram_source_component_cycles(source) == [[0, 4, 1, 5, 2, 6, 3]],
        "retrograde source cycle"
    );
}

module test_poly_star_prism__side_faces_follow_directed_cap_edges() {
    for (p = [2, 3, 4]) {
        n = 7;
        poly = poly_prism(n, p = p);
        source = _ps_polygram_source(n, p);
        edge_infos = _ps_polygram_source_edge_infos(source);
        faces = poly_faces(poly);

        assert_int_eq(len(edge_infos), n, str("star prism {7/", p, "} directed edge count"));
        assert_int_eq(len(faces), n + 2, str("star prism {7/", p, "} face count"));
        assert_int_eq(len(poly_edges(poly)), 3 * n, str("star prism {7/", p, "} edge count"));
        assert_true(poly_valid(poly, "star_ok"), str("star prism {7/", p, "} star_ok valid"));

        for (i = [0:1:n - 1]) {
            edge_info = edge_infos[i];
            a = _ps_polygram_source_edge_from_idx(edge_info);
            b = _ps_polygram_source_edge_to_idx(edge_info);
            expected = _face_vertex_set([a, b, n + b, n + a]);
            assert(
                _face_vertex_set(faces[2 + i]) == expected,
                str("star prism {7/", p, "} side face follows directed cap edge ", i)
            );
        }
    }
}

module test_poly_prism__counts_and_validity() {
    for (n = [3:1:6]) {
        p = poly_prism(n);
        assert_int_eq(len(poly_verts(p)), 2*n, str("prism n=", n, " verts"));
        assert_int_eq(len(poly_faces(p)), n + 2, str("prism n=", n, " faces"));
        assert_int_eq(len(poly_edges(p)), 3*n, str("prism n=", n, " edges"));
        if (n == 4) {
            // Cube case: caps and sides are all quads.
            assert_int_eq(_count_faces_of_size(p, 4), n + 2, "prism n=4 all faces are quads");
        } else {
            assert_int_eq(_count_faces_of_size(p, n), 2, str("prism n=", n, " two n-gons"));
            assert_int_eq(_count_faces_of_size(p, 4), n, str("prism n=", n, " n quads"));
        }
        assert(poly_valid(p, "closed"), str("prism n=", n, " closed valid"));
        assert(_edge_rel_spread(p) < 1e-10, str("prism n=", n, " uniform edges"));
    }
}

module test_poly_antiprism__counts_and_validity() {
    for (n = [3:1:6]) {
        p = poly_antiprism(n);
        assert_int_eq(len(poly_verts(p)), 2*n, str("antiprism n=", n, " verts"));
        assert_int_eq(len(poly_faces(p)), 2*n + 2, str("antiprism n=", n, " faces"));
        assert_int_eq(len(poly_edges(p)), 4*n, str("antiprism n=", n, " edges"));
        if (n == 3) {
            // Tetrahedral case: caps and side faces are all triangles.
            assert_int_eq(_count_faces_of_size(p, 3), 2*n + 2, "antiprism n=3 all faces are triangles");
        } else {
            assert_int_eq(_count_faces_of_size(p, n), 2, str("antiprism n=", n, " two n-gons"));
            assert_int_eq(_count_faces_of_size(p, 3), 2*n, str("antiprism n=", n, " 2n triangles"));
        }
        assert(poly_valid(p, "closed"), str("antiprism n=", n, " closed valid"));
        assert(_edge_rel_spread(p) < 1e-10, str("antiprism n=", n, " uniform edges"));
    }
}

module test_poly_antiprism__angle_and_height_controls() {
    p0 = poly_antiprism(5, edge=1, angle=0);
    p1 = poly_antiprism(5, edge=1, angle=12);
    p2 = poly_antiprism(5, edge=1, angle=0, height=0.7, height_scale=2);
    assert(poly_valid(p0, "closed"), "antiprism angle=0 valid");
    assert(poly_valid(p1, "closed"), "antiprism angle!=0 valid");
    assert(poly_valid(p2, "closed"), "antiprism explicit height valid");
    // angle should change geometry
    assert(abs(poly_verts(p0)[5][0] - poly_verts(p1)[5][0]) > 1e-6, "antiprism angle affects top ring");
    // explicit height*scale should be honored
    zspan = max([for (v = poly_verts(p2)) v[2]]) - min([for (v = poly_verts(p2)) v[2]]);
    assert_near(zspan, 1.4, 1e-9, "antiprism height*height_scale");
}

module test_poly_prism__height_controls() {
    p = poly_prism(6, edge=1, height=0.8, height_scale=1.25);
    assert(poly_valid(p, "closed"), "prism explicit height valid");
    zspan = max([for (v = poly_verts(p)) v[2]]) - min([for (v = poly_verts(p)) v[2]]);
    assert_near(zspan, 1.0, 1e-9, "prism height*height_scale");
}

module test_poly_prism__height_scale_keeps_nominal_edge_normalization() {
    p1 = poly_prism(6, edge=1, height_scale=1);
    p2 = poly_prism(6, edge=1, height_scale=2);
    assert_near(poly_e_over_ir(p1), 1, 1e-10, "prism n=6 baseline e_over_ir");
    assert_near(poly_e_over_ir(p2), 1, 1e-10, "prism n=6 tall e_over_ir");
}

module test_poly_antiprism__height_scale_keeps_nominal_edge_normalization() {
    p1 = poly_antiprism(6, edge=1, angle=0, height_scale=1);
    p2 = poly_antiprism(6, edge=1, angle=0, height_scale=2);
    assert_near(poly_e_over_ir(p1), poly_e_over_ir(p2), 1e-10, "antiprism n=6 e_over_ir invariant vs height_scale");
}

module test_poly_star_prism__counts_and_validity() {
    p = poly_prism(5, p=2);
    assert_int_eq(len(poly_verts(p)), 10, "star prism {5,2} verts");
    assert_int_eq(len(poly_faces(p)), 7, "star prism {5,2} faces");
    assert_int_eq(len(poly_edges(p)), 15, "star prism {5,2} edges");
    assert_int_eq(_count_faces_of_size(p, 5), 2, "star prism {5,2} two 5-gon caps");
    assert_int_eq(_count_faces_of_size(p, 4), 5, "star prism {5,2} five side quads");
    assert_true(poly_valid(p, "star_ok"), "star prism {5,2} star_ok valid");
    assert(_edge_rel_spread(p) < 1e-10, "star prism {5,2} uniform edges");
}

module test_poly_star_antiprism__counts_and_validity() {
    p = poly_antiprism(5, p=2);
    assert_int_eq(len(poly_verts(p)), 10, "star antiprism {5,2} verts");
    assert_int_eq(len(poly_faces(p)), 12, "star antiprism {5,2} faces");
    assert_int_eq(len(poly_edges(p)), 20, "star antiprism {5,2} edges");
    assert_int_eq(_count_faces_of_size(p, 5), 2, "star antiprism {5,2} two 5-gon caps");
    assert_int_eq(_count_faces_of_size(p, 3), 10, "star antiprism {5,2} ten side triangles");
    assert_true(poly_valid(p, "star_ok"), "star antiprism {5,2} star_ok valid");
    assert(_edge_rel_spread(p) < 1e-10, "star antiprism {5,2} uniform edges");
}

module test_poly_retro_prism__counts_and_validity() {
    p = poly_prism(7, p=4);
    forward = poly_prism(7, p=3);
    assert_int_eq(_ps_polygram_signed_step(7, 4), -3, "retro prism signed step");
    assert_int_eq(_ps_polygram_cycle(7, 4)[1], 4, "retro prism keeps requested winding");
    assert_int_eq(len(poly_verts(p)), 14, "retro prism {7,4} verts");
    assert_int_eq(len(poly_faces(p)), 9, "retro prism {7,4} faces");
    assert_int_eq(len(poly_edges(p)), 21, "retro prism {7,4} edges");
    assert_int_eq(_count_faces_of_size(p, 7), 2, "retro prism {7,4} two 7-gon caps");
    assert_int_eq(_count_faces_of_size(p, 4), 7, "retro prism {7,4} seven side quads");
    assert_true(poly_valid(p, "star_ok"), "retro prism {7,4} star_ok valid");
    assert(poly_validate_winding(p), "retro prism has opposite directions along each shared edge");
    assert(_cap_steps(p.faces[0], 7) == [for (i = [0:6]) 3], "straight prism lower cap winds toward -Z");
    assert(_cap_steps(p.faces[1], 7) == [for (i = [0:6]) 4], "straight prism upper cap winds toward +Z");
    assert(_edge_rel_spread(p) < 1e-10, "retro prism {7,4} uniform edges");
    assert(max([for (i = [0:13]) norm(p.verts[i] - forward.verts[i])]) <= EPS,
        "reversing the source step leaves the straight prism's rings in place");
}

module test_poly_retro_antiprism__counts_and_validity() {
    p = poly_antiprism(7, p=4);
    assert_int_eq(len(poly_verts(p)), 14, "retro antiprism {7,4} verts");
    assert_int_eq(len(poly_faces(p)), 16, "retro antiprism {7,4} faces");
    assert_int_eq(len(poly_edges(p)), 28, "retro antiprism {7,4} edges");
    assert_int_eq(_count_faces_of_size(p, 7), 2, "retro antiprism {7,4} two 7-gon caps");
    assert_int_eq(_count_faces_of_size(p, 3), 14, "retro antiprism {7,4} fourteen side triangles");
    assert_true(poly_valid(p, "star_ok"), "retro antiprism {7,4} star_ok valid");
    assert(v_dot(ps_face_normal(p.verts, p.faces[0]), [0, 0, -1]) > 1 - EPS, "crossed lower cap faces outward");
    assert(v_dot(ps_face_normal(p.verts, p.faces[1]), [0, 0, 1]) > 1 - EPS, "crossed upper cap faces outward");
    assert(_edge_rel_spread(p) < 1e-10, "retro antiprism {7,4} uniform edges");
}

module test_poly_antiprism__even_forward_step_phase_keeps_crossed_adjacency() {
    p2 = poly_antiprism(7, p=2);
    v2 = poly_verts(p2);

    // For even forward p, the p/2 top-ring phase places one top vertex over bottom #0.
    // Its side triangles then join the symmetric bottom vertices around #0.
    assert(norm(_xy2(v2[7 + 6]) - _xy2(v2[0])) < 1e-9, "{7,2} top #6 should align over bottom #0");
    assert(_top_bottom_neighbors(p2, 7, 6) == [1, 6], "{7,2} aligned top should join bottom #6 and #1");
}

module test_poly_retro_antiprism__7_4_crosses_axis_and_preserves_pairing() {
    forward = poly_antiprism(7, 3);
    crossed = poly_antiprism(7, 4);
    cycle = [0, 4, 1, 5, 2, 6, 3];
    verts = crossed.verts;

    assert_int_eq(_side_triangles_crossing_axis(forward), 0, "7/3 side triangles miss the axis");
    assert_int_eq(_side_triangles_crossing_axis(crossed), 14, "7/4 side triangles pierce the axis");
    assert(_cap_steps(crossed.faces[0], 7) == [for (i = [0:6]) 3], "crossed lower cap winds toward -Z");
    assert(_cap_steps(crossed.faces[1], 7) == [for (i = [0:6]) 4], "crossed upper cap winds toward +Z");

    // Unit-edge cap separation of the heptagrammic crossed antiprism.
    cap_height = 2 * sqrt(cos(180 / 7) * (1 - cos(180 / 7)));
    twist = 720 / 7;
    assert_near(verts[7][2] - verts[0][2], cap_height, EPS, "7/4 height");
    for (i = [0:6]) {
        a = cycle[i];
        b = cycle[(i + 1) % len(cycle)];
        assert(_face_vertex_set(crossed.faces[2 + i]) == _face_vertex_set([a, b, 7 + a]), "bottom side triangle");
        assert(_face_vertex_set(crossed.faces[9 + i]) == _face_vertex_set([b, 7 + b, 7 + a]), "top side triangle");

        v = verts[i];
        expected = [v[0] * cos(twist) - v[1] * sin(twist), v[0] * sin(twist) + v[1] * cos(twist)];
        assert(norm(_xy2(verts[7 + i]) - expected) <= EPS, "7/4 top vertex follows the crossed half-step");
    }
}

module test_poly_retro_antiprism__explicit_height_allows_nonuniform_crossing() {
    p = poly_antiprism(5, p = 4, height = 0.6, height_scale = 1.5);
    assert(poly_valid(p, "star_ok"), "explicit-height 5/4 crossed antiprism is structurally valid");
    assert_int_eq(_side_triangles_crossing_axis(p), 10, "5/4 side triangles pierce the axis");
    assert_near(p.verts[5][2] - p.verts[0][2], 0.9, EPS, "explicit crossed antiprism height scale");
}

module test_poly_retro_antiprism__retrograde_faces_point_outward() {
    control = poly_antiprism(7, p = 3);
    assert(min([for (fi = [0:len(poly_faces(control))-1]) _face_radial_dot(control, fi)]) > EPS,
        "forward antiprism faces point outward");

    cases = [[4, undef], [5, 1], [6, 1]];
    for (spec = cases) {
        p = poly_antiprism(7, p = spec[0], height = spec[1]);
        assert(poly_valid(p, "star_ok"), str("retrograde {7/", spec[0], "} is structurally valid"));
        assert(min([for (fi = [0:len(poly_faces(p))-1]) _face_radial_dot(p, fi)]) > EPS,
            str("retrograde {7/", spec[0], "} faces point outward"));
    }
}

module test_poly_compound_prism__non_coprime_step_splits_cap_cycles() {
    p = poly_prism(6, p=2);
    cycles = _ps_polygram_cycles(6, 2);
    assert_int_eq(len(cycles), 2, "compound prism {6,2} cycle count");
    assert_int_eq(len(cycles[0]), 3, "compound prism {6,2} cycle size");
    assert_int_eq(len(poly_verts(p)), 12, "compound prism {6,2} verts");
    assert_int_eq(len(poly_faces(p)), 10, "compound prism {6,2} faces");
    assert_int_eq(len(poly_edges(p)), 18, "compound prism {6,2} edges");
    assert_int_eq(_count_faces_of_size(p, 3), 4, "compound prism {6,2} four triangular caps");
    assert_int_eq(_count_faces_of_size(p, 4), 6, "compound prism {6,2} six side quads");
    assert_true(poly_valid(p, "closed"), "compound prism {6,2} closed valid");
    assert(_edge_rel_spread(p) < 1e-10, "compound prism {6,2} uniform edges");
}

module test_poly_compound_antiprism__non_coprime_step_splits_cap_cycles() {
    p = poly_antiprism(6, p=2);
    assert_int_eq(len(poly_verts(p)), 12, "compound antiprism {6,2} verts");
    assert_int_eq(len(poly_faces(p)), 16, "compound antiprism {6,2} faces");
    assert_int_eq(len(poly_edges(p)), 24, "compound antiprism {6,2} edges");
    assert_int_eq(_count_faces_of_size(p, 3), 16, "compound antiprism {6,2} triangular faces");
    assert_true(poly_valid(p, "closed"), "compound antiprism {6,2} closed valid");
    assert(_edge_rel_spread(p) < 1e-10, "compound antiprism {6,2} uniform edges");
}

module test_poly_star_prism__dual_and_rectify_validity() {
    p = poly_prism(5, p=2);
    qd = poly_dual(p);
    qr = poly_rectify(p);
    assert_true(poly_valid(qd, "star_ok"), "dual(star prism {5,2}) star_ok valid");
    assert_true(poly_valid(qr, "star_ok"), "rectify(star prism {5,2}) star_ok valid");
    assert(len(poly_faces(qd)) > 0 && len(poly_verts(qd)) > 0, "dual(star prism {5,2}) non-empty");
    assert(len(poly_faces(qr)) > 0 && len(poly_verts(qr)) > 0, "rectify(star prism {5,2}) non-empty");
}

module run_TestPrisms() {
    test_ps_cycle_vertex_infos__wraps_an_arbitrary_cycle();
    test_ps_polygram_source__compound_components_and_incidence();
    test_ps_polygram_source__retrograde_cycle();
    test_poly_star_prism__side_faces_follow_directed_cap_edges();
    test_poly_prism__counts_and_validity();
    test_poly_antiprism__counts_and_validity();
    test_poly_antiprism__angle_and_height_controls();
    test_poly_prism__height_controls();
    test_poly_prism__height_scale_keeps_nominal_edge_normalization();
    test_poly_antiprism__height_scale_keeps_nominal_edge_normalization();
    test_poly_star_prism__counts_and_validity();
    test_poly_star_antiprism__counts_and_validity();
    test_poly_retro_prism__counts_and_validity();
    test_poly_retro_antiprism__counts_and_validity();
    test_poly_antiprism__even_forward_step_phase_keeps_crossed_adjacency();
    test_poly_retro_antiprism__7_4_crosses_axis_and_preserves_pairing();
    test_poly_retro_antiprism__explicit_height_allows_nonuniform_crossing();
    test_poly_retro_antiprism__retrograde_faces_point_outward();
    test_poly_compound_prism__non_coprime_step_splits_cap_cycles();
    test_poly_compound_antiprism__non_coprime_step_splits_cap_cycles();
    test_poly_star_prism__dual_and_rectify_validity();
}

run_TestPrisms();
