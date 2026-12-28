/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/enriched_poly.scad>
use <../../polysymmetrica/core/face_regions.scad>
use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/core/loop_shells.scad>
use <../../polysymmetrica/core/placement.scad>
use <../../polysymmetrica/core/prisms.scad>
use <../../polysymmetrica/core/render.scad>
use <../../polysymmetrica/core/segments.scad>
use <../../polysymmetrica/core/solvers.scad>
use <../../polysymmetrica/core/truncation.scad>
use <../../polysymmetrica/core/transform_util.scad>
use <../../polysymmetrica/core/validate.scad>
use <../../polysymmetrica/models/platonics_all.scad>
use <../testing_util.scad>

function _test_material_shell_pair(poly0, poly1, offset=[0, 0, 0], reverse1=false) =
    let(
        verts0 = poly_verts(poly0),
        verts1 = [for (v = poly_verts(poly1)) v + offset],
        faces0 = poly_faces(poly0),
        faces1 = [
            for (f = poly_faces(poly1))
                reverse1
                    ? [for (i = [len(f)-1:-1:0]) len(verts0) + f[i]]
                    : [for (i = [0:1:len(f)-1]) len(verts0) + f[i]]
        ]
    )
    _ps_poly_object(concat(verts0, verts1), concat(faces0, faces1), poly_e_over_ir(poly0));

function _test_unit_cube() =
    let(base = hexahedron())
    _ps_poly_object(
        [for (v = base.verts) [v[0] < 0 ? -1 : 1, v[1] < 0 ? -1 : 1, v[2] < 0 ? -1 : 1]],
        base.faces,
        base.e_over_ir
    );

function _test_shared_vertex_count(poly, split_idx, eps=1e-8) =
    len([
        for (i = [0:1:split_idx-1])
            if (len([
                    for (j = [split_idx:1:len(poly.verts)-1])
                        if (norm(poly.verts[i] - poly.verts[j]) <= eps) 1
                ]) > 0)
                poly.verts[i]
    ]);

function _test_cube_positive_x_face_idx(poly) =
    [
        for (fi = [0:1:len(poly.faces)-1])
            if (min([for (vi = poly.faces[fi]) poly.verts[vi][0]]) > 0)
                fi
    ][0];

function _test_segment_has_interior_sample(segment, polygon, eps=1e-8) =
    len([
        for (t = [0.25, 0.5, 0.75])
            let(pt = segment[0] * (1 - t) + segment[1] * t)
            if (_ps_seg_point_in_poly_nonzero(pt, polygon, eps)
                    && !_ps_seg_point_on_poly_boundary(pt, polygon, eps))
                1
    ]) > 0;

function _test_material_shell_triple(poly) =
    let(
        verts = poly_verts(poly),
        faces = poly_faces(poly),
        count = len(verts),
        middle_verts = [for (v = verts) v * 0.4 + [0, 0, 0.5]],
        narrow_verts = [for (v = verts) [v[0] * 1e-5, v[1] * 0.46, v[2] * 0.3] + [0.2, 0, 0.53]],
        middle_faces = [for (f = faces) [for (i = f) count + i]],
        narrow_faces = [for (f = faces) [for (i = f) 2 * count + i]]
    )
    _ps_poly_object(
        concat(verts, middle_verts, narrow_verts),
        concat(faces, middle_faces, narrow_faces),
        poly_e_over_ir(poly)
    );

function _test_material_component_faces(faces, component) =
    [for (fi = component) faces[fi]];

function _test_material_components_are_closed(faces, components) =
    len(components) > 0
        && min([
            for (component = components)
                _ps_faces_winding_consistent(_test_material_component_faces(faces, component)) ? 1 : 0
        ]) == 1;

function _test_point_in_triangle_2d(pt, tri, eps=1e-8) =
    let(
        a = _ps_seg_orient2(tri[0], tri[1], pt),
        b = _ps_seg_orient2(tri[1], tri[2], pt),
        c = _ps_seg_orient2(tri[2], tri[0], pt)
    )
    (min([a, b, c]) >= -eps || max([a, b, c]) <= eps);

function _test_shell_bottom_triangles(shell, z0, eps=1e-8) =
    let(points = ps_loop_shell_points(shell))
    [
        for (face = ps_loop_shell_faces(shell))
            if (len(face) == 3
                    && max([for (idx = face) abs(points[idx][2] - z0)]) <= eps)
                [for (idx = face) [points[idx][0], points[idx][1]]]
    ];

module test_enriched_poly_record_schema() {
    source = hexahedron();
    enriched = _ps_enriched_poly(source);

    assert(_ps_enriched_poly_is_record(enriched), "enriched-poly record kind");
    assert(_ps_enriched_poly_poly(enriched) == source, "source poly preserved");
    assert(_ps_enriched_poly_verts(enriched) == source.verts, "vertices accessor");
    assert(_ps_enriched_poly_faces(enriched) == source.faces, "faces accessor");
    assert(_ps_enriched_poly_e_over_ir(enriched) == source.e_over_ir, "scale accessor");
    assert(
        _ps_enriched_poly_face_topology_component_ids(enriched) == [0, 0, 0, 0, 0, 0],
        "cube topology component labels"
    );

    assert(len(_ps_enriched_poly_edges(enriched)) == 12, "cube edges");
    assert(len(_ps_enriched_poly_edge_faces(enriched)) == 12, "cube edge incidence");
    assert(len(_ps_enriched_poly_face_edges(enriched)) == 6, "cube face incidence");
    assert(len(_ps_enriched_poly_face_geometry(enriched)) == 6, "cube face geometry");
    assert(len(_ps_enriched_poly_vertex_geometry(enriched)) == 8, "cube vertex geometry");
    assert(is_undef(_ps_enriched_poly_crossings(enriched)), "empty crossings are not guessed");

    for (edge_faces = _ps_enriched_poly_edge_faces(enriched))
        assert(len(edge_faces) == 2, "cube edges are bivalent in face incidence");

    for (face_fact = _ps_enriched_poly_face_geometry(enriched)) {
        assert(face_fact["self_intersection_count"] == 0, "cube faces are simple");
        assert(face_fact["planarity_error"] <= 1e-8, "cube faces are planar");
    }

    for (vertex_fact = _ps_enriched_poly_vertex_geometry(enriched)) {
        assert(vertex_fact["valence"] == 3, "cube vertex valence");
        assert(!vertex_fact["boundary"], "cube vertices are not boundary vertices");
    }
}

module test_enriched_poly_intrinsic_fixture__self_crossing() {
    source = poly_prism(5, p = 2);
    enriched = _ps_enriched_poly(source);
    face_facts = _ps_enriched_poly_face_geometry(enriched);
    topology_ids = _ps_enriched_poly_face_topology_component_ids(enriched);

    assert(len(_ps_enriched_poly_edges(enriched)) > 0, "star prism edges");
    assert(
        len([for (fact = face_facts) if (fact["self_intersection_count"] > 0) fact]) >= 2,
        "star prism retains self-crossing cap facts"
    );
    assert(
        max(topology_ids) == 0,
        "star prism topology remains one component"
    );
}

module test_enriched_poly_intrinsic_fixture__compound_6_2() {
    source = poly_prism(6, p = 2);
    enriched = _ps_enriched_poly(source);
    topology_ids = _ps_enriched_poly_face_topology_component_ids(enriched);

    assert(len(_ps_enriched_poly_edges(enriched)) == 18, "6/2 compound edge count");
    assert(max(topology_ids) == 1, "6/2 topology component count");
    assert(
        len(search(0, topology_ids)) > 0 && len(search(1, topology_ids)) > 0,
        "6/2 topology components remain separate"
    );
    assert(
        len([for (fact = _ps_enriched_poly_face_geometry(enriched)) fact["topology_component_id"]]) == len(topology_ids),
        "6/2 face component facts"
    );
}

module test_enriched_poly_components__open_and_nonmanifold_incidence() {
    vertex_touching = _ps_poly_object(
        [[0,0,0], [1,0,0], [0,1,0], [-1,0,0], [0,-1,0]],
        [[0,1,2], [0,3,4]],
        1
    );
    open_facts = _ps_enriched_poly(vertex_touching);
    open_edge_components = _ps_enriched_poly_edge_component_facts(open_facts);
    nonmanifold = _ps_poly_object(
        [[0,0,0], [1,0,0], [0,1,0], [0,-1,0], [0,0,1]],
        [[0,1,2], [1,0,3], [0,1,4]],
        1
    );
    nonmanifold_facts = _ps_enriched_poly(nonmanifold);
    nonmanifold_edge_faces = _ps_enriched_poly_edge_faces(nonmanifold_facts);
    nonmanifold_edge_components = _ps_enriched_poly_edge_component_facts(nonmanifold_facts);

    assert(
        max(_ps_enriched_poly_face_topology_component_ids(open_facts)) == 0,
        "faces touching at one vertex share a vertex-connected component"
    );
    assert(len(open_edge_components) == 2, "faces touching at one vertex remain separate edge components");
    assert(min([for (fact = open_edge_components) fact.closed ? 1 : 0]) == 0, "open component facts remain open");
    assert(max([for (incidence = nonmanifold_edge_faces) len(incidence)]) == 3,
        "three incident faces remain visible at a non-manifold edge");
    assert(len(nonmanifold_edge_components) == 1 && !nonmanifold_edge_components[0].closed,
        "non-manifold shared edge joins one component without being marked closed");
}

module test_enriched_poly_transform_context__retains_topology_groups() {
    source = poly_prism(6, p = 2);
    context = _ps_transform_context(source);

    assert(
        _ps_enriched_poly_face_topology_component_ids(_ps_enriched_poly(source))
            == _ps_enriched_poly_face_topology_component_ids(_ps_transform_context_enriched(context)),
        "transform context retains current topology classification only"
    );
}

module test_enriched_poly_intrinsic_fixture__retrograde() {
    enriched = _ps_enriched_poly(poly_prism(7, p = 4));
    face_facts = _ps_enriched_poly_face_geometry(enriched);

    assert(len(_ps_enriched_poly_edges(enriched)) > 0, "retrograde prism edges");
    assert(
        len([for (fact = face_facts) if (fact["self_intersection_count"] > 0) fact]) >= 2,
        "retrograde cap facts retain crossings"
    );
    assert(max(_ps_enriched_poly_face_topology_component_ids(enriched)) == 0, "retrograde topology component count");
}

module test_enriched_poly_retro_antiprism__preserves_coherent_winding() {
    for (p = [4:6]) {
        source = poly_antiprism(7, p=p, height=p == 4 ? undef : 1);
        context = _ps_transform_context(source);
        base = _ps_poly_base(source);
        staged = _ps_poly_base(source, context);
        sites = ps_face_sites(source);

        assert(context.faces == source.faces, str("retain cap-seeded cycles for {7/", p, "}"));
        assert(base.faces == staged.faces && base.edges == staged.edges &&
            base.edge_faces == staged.edge_faces && base.face_n == staged.face_n &&
            base.poly0.verts == staged.poly0.verts, "standalone and staged transform bases agree");
        assert(poly_validate_winding(base.poly0), "transform cycles remain winding-consistent");
        assert(ps_placement_frame_ez(ps_face_site_frame(sites[0]))[2] < -0.99, "lower cap frame points down");
        assert(ps_placement_frame_ez(ps_face_site_frame(sites[1]))[2] > 0.99, "upper cap frame points up");
    }
}

module test_cantitruncate_profile__uses_crossed_transform_edge_ids() {
    source = poly_antiprism(7, p=4);
    // Put a side triangle first so the first-seen edge IDs are sensitive to reversal.
    faces = concat([for (fi = [2:1:len(source.faces)-1]) source.faces[fi]], [source.faces[0],source.faces[1]]);
    poly = _ps_poly_object(source.verts, faces, source.e_over_ir);
    context = _ps_transform_context(poly);
    rows = ps_cantitruncate_profile_rows(poly, [[3,0],[7,0]], c_edge_by_pair=[[3,7,0.2]]);
    cap_edge_ids = _ps_cantitruncate_edge_ids_of_pair(context.faces, context.edges, context.edge_faces, 3, 7);
    global_faces = ps_orient_all_faces_outward(poly.verts, faces);
    global_edges = _ps_edges_from_faces(global_faces);
    old_ids = _ps_cantitruncate_edge_ids_of_pair(global_faces, global_edges, ps_edge_faces_table(global_faces, global_edges), 3, 7);

    assert(old_ids != cap_edge_ids, "fixture distinguishes the old and new edge IDs");
    assert(rows[len(rows)-1][2] == cap_edge_ids, "profile rows address the transform's actual cap edges");
}

module test_enriched_poly_embedded_concave_shell__chooses_outside() {
    loop = [[0,0],[3,0],[3,1],[1,1],[1,3],[0,3]];
    verts = [for (z = [0,1]) for (pt = loop) [pt[0]+10, pt[1], z]];
    faces = concat([[0,1,2,3,4,5],[11,10,9,8,7,6]],
        [for (i = [0:5]) let(j = (i+1)%6) [j,i,i+6,j+6]]);
    source = _ps_poly_object(verts, [for (f = faces) _ps_reverse(f)], 1);
    base = _ps_poly_base(source);
    sites = ps_face_sites(source);
    mesh = ps_render_mesh(base.poly0);

    assert(base.verts == verts && base.poly0.verts == verts, "transform preparation preserves coordinates");
    assert(base.faces == faces && poly_validate_winding(base.poly0), "embedded concave shell is repaired outward");
    assert(ps_placement_frame_ez(ps_face_site_frame(sites[0]))[2] < -0.99, "placed lower cap normal is outward");
    assert(_ps_faces_winding_consistent(mesh[1]), "triangulated concave shell remains closed and coherent");
    assert(abs(_ps_faces_signed_volume6_rhr(mesh[0], mesh[1]) + 30) < 1e-8,
        "triangulation preserves L-prism volume");
}

module test_cantitruncate_solver__translation_preserves_reference() {
    source = hexahedron();
    shifted = _ps_poly_object([for (v = source.verts) v + [10,7,-5]], source.faces, source.e_over_ir);
    ref = solve_cantitruncate_trig(source);
    translated = solve_cantitruncate_trig(shifted);

    assert(norm(ref - translated) < 1e-10, "solver parameters depend on intrinsic geometry");
}

module test_material_exposure_fixtures__topology_does_not_choose_policy() {
    cube = hexahedron();
    disjoint = _test_material_shell_pair(cube, cube, [5, 0, 0]);
    compound = poly_prism(6, 2);
    disjoint_components = _ps_face_components(disjoint.faces);
    compound_components = _ps_face_components(compound.faces);
    disjoint_facts = _ps_enriched_poly_edge_component_facts(_ps_enriched_poly(disjoint));
    compound_facts = _ps_enriched_poly_edge_component_facts(_ps_enriched_poly(compound));

    assert(len(disjoint_components) == 2, "disjoint cubes have two edge components");
    assert(len(compound_components) == 2, "{6/2} prism has two edge components");
    assert(_test_material_components_are_closed(disjoint.faces, disjoint_components), "disjoint cubes are coherent shell components");
    assert(_test_material_components_are_closed(compound.faces, compound_components), "{6/2} components are coherent shell components");
    assert(len(disjoint_facts) == 2 && len(compound_facts) == 2, "enrichment preserves both shell component fact sets");
    assert(min([for (fact = disjoint_facts) fact.closed && fact.source_winding_consistent ? 1 : 0]) == 1, "disjoint shell facts are closed and coherent");
    assert(min([for (fact = compound_facts) fact.closed && fact.source_winding_consistent ? 1 : 0]) == 1, "compound shell facts are closed and coherent");
}

module test_material_exposure_fixtures__nested_reversed_shell_is_component_local() {
    outer = hexahedron();
    inner = _ps_poly_object(
        [for (v = outer.verts) v * 0.4],
        [for (f = outer.faces) _ps_reverse(f)],
        outer.e_over_ir
    );
    nested = _test_material_shell_pair(outer, inner);
    components = _ps_face_components(nested.faces);
    outer_faces = _test_material_component_faces(nested.faces, components[0]);
    inner_faces = _test_material_component_faces(nested.faces, components[1]);
    facts = _ps_enriched_poly_edge_component_facts(_ps_enriched_poly(nested));

    assert(len(components) == 2, "nested shells have two edge components");
    assert(_test_material_components_are_closed(nested.faces, components), "nested shells are individually coherent");
    assert(min([for (fact = facts) fact.closed && fact.source_winding_consistent ? 1 : 0]) == 1, "nested shell facts retain component coherence");
    assert(max([for (v = inner.verts) norm(v)]) < min([for (v = outer.verts) norm(v)]), "nested inner shell is smaller than the outer shell");
    assert(
        _ps_faces_signed_volume6_rhr(nested.verts, outer_faces)
            * _ps_faces_signed_volume6_rhr(nested.verts, inner_faces) < 0,
        "nested cavity shell reverses its signed orientation"
    );
}

module test_material_exposure_fixtures__overlap_is_not_a_topology_fact() {
    cube = hexahedron();
    overlap = _test_material_shell_pair(cube, cube, [0.75, 0, 0]);
    components = _ps_face_components(overlap.faces);

    assert(len(components) == 2, "overlapping cubes retain two edge components");
    assert(_test_material_components_are_closed(overlap.faces, components), "overlapping cubes retain coherent shell components");
}

module test_material_exposure_policy__signed_shell_is_explicit() {
    outer = hexahedron();
    inner = _ps_poly_object(
        [for (v = outer.verts) v * 0.4],
        [for (f = outer.faces) _ps_reverse(f)],
        outer.e_over_ir
    );
    nested = _test_material_shell_pair(outer, inner);
    enriched = _ps_enriched_poly(nested);
    facts = _ps_enriched_poly_edge_component_facts(enriched);
    signed_faces = _ps_seg_material_ray_faces(
        nested.verts,
        nested.faces,
        1e-8,
        "signed_shell",
        facts
    );

    assert(
        len(signed_faces) == len(nested.faces),
        "signed-shell policy accepts multiple coherent shell components"
    );
    assert(
        is_undef(_ps_seg_material_ray_faces(nested.verts, nested.faces, 1e-8, "single_shell", facts)),
        "single-shell policy rejects multiple components"
    );
    assert(
        is_undef(_ps_seg_material_ray_faces(nested.verts, nested.faces, 1e-8, "raw_compound", facts)),
        "raw-compound policy disables material winding"
    );
}

module test_material_exposure_contact_fixtures__preserve_separate_shells() {
    cube = _test_unit_cube();
    face_touch = _test_material_shell_pair(cube, cube, [2, 0, 0]);
    edge_touch = _test_material_shell_pair(cube, cube, [2, 2, 0]);
    vertex_touch = _test_material_shell_pair(cube, cube, [2, 2, 2]);
    coincident = _test_material_shell_pair(cube, cube);

    for (fixture = [face_touch, edge_touch, vertex_touch, coincident])
        assert(len(_ps_face_components(fixture.faces)) == 2, "contact fixtures preserve separate edge components");

    assert(_test_shared_vertex_count(face_touch, len(cube.verts)) == 4, "face contact shares four geometric vertices");
    assert(_test_shared_vertex_count(edge_touch, len(cube.verts)) == 2, "edge contact shares two geometric vertices");
    assert(_test_shared_vertex_count(vertex_touch, len(cube.verts)) == 1, "vertex contact shares one geometric vertex");
    assert(_test_shared_vertex_count(coincident, len(cube.verts)) == 8, "coincident shells share all geometric vertices");
}

module test_material_exposure_contact_fixtures__ray_hits_are_ambiguous_on_boundaries() {
    square = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    above = object(pts=square, normal=[0, 0, 1], offset=1);
    coincident = object(pts=square, normal=[0, 0, 1], offset=0);

    assert(!is_undef(_ps_seg_material_ray_hit([0, 0], above, 1e-8)), "interior ray hit is classifiable");
    assert(is_undef(_ps_seg_material_ray_hit([0, 1], above, 1e-8)), "edge ray hit is ambiguous");
    assert(is_undef(_ps_seg_material_ray_hit([1, 1], above, 1e-8)), "vertex ray hit is ambiguous");
    assert(is_undef(_ps_seg_material_ray_hit([0, 0], coincident, 1e-8)), "coincident ray hit is ambiguous");
}

module test_face_seam_segments__clip_strictly_to_face_interiors() {
    square = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    concave = [[0, 0], [3, 0], [3, 3], [2, 3], [2, 1], [1, 1], [1, 3], [0, 3]];

    assert(
        _ps_seg_clip_to_poly_interior([[-2, 0], [2, 0]], square) == [[[-1, 0], [1, 0]]],
        "crossing segment is clipped to target interior"
    );
    assert(
        let(long_clip = _ps_seg_clip_to_poly_interior([[-1.000001, 0], [999, 0]], square))
        len(long_clip) == 1
            && norm(long_clip[0][0] - [-1, 0]) < 1e-8
            && norm(long_clip[0][1] - [1, 0]) < 1e-8,
        "long segment uses spatial clipping tolerance"
    );
    small_square = [[-1e-5, -1e-5], [1e-5, -1e-5], [1e-5, 1e-5], [-1e-5, 1e-5]];
    assert(
        _ps_seg_clip_to_poly_interior([[-5e-6, 0], [5e-6, 0]], small_square)
            == [[[-5e-6, 0], [5e-6, 0]]],
        "small interior segment uses spatial midpoint tolerance"
    );
    diagonal_clip = _ps_seg_clip_to_poly_interior([[-2e-5, -2e-5], [2e-5, 2e-5]], small_square);
    assert(
        len(diagonal_clip) == 1
            && norm(diagonal_clip[0][0] - [-1e-5, -1e-5]) < 1e-8
            && norm(diagonal_clip[0][1] - [1e-5, 1e-5]) < 1e-8,
        "short segment is clipped at face-vertex intersections"
    );
    assert(
        _ps_seg_clip_to_poly_interior([[-5e-6, -1e-5], [5e-6, -1e-5]], small_square) == [],
        "short boundary-overlap segment is omitted"
    );
    assert(
        _ps_seg_clip_to_poly_interior([[-1, -1], [1, -1]], square) == [],
        "segment coincident with face edge is omitted"
    );
    assert(
        _ps_seg_clip_to_poly_interior([[2, -1], [2, 1]], square) == [],
        "outside segment tangent to face edge is omitted"
    );
    assert(
        _ps_seg_clip_to_poly_interior([[-1, 2], [4, 2]], concave)
            == [[[0, 2], [1, 2]], [[2, 2], [3, 2]]],
        "concave target emits each separate interior span"
    );
}

module test_material_exposure_contacts__public_consumers_omit_unsupported_geometry() {
    cube = _test_unit_cube();
    fixtures = [
        _test_material_shell_pair(cube, cube, [2, 0, 0]),
        _test_material_shell_pair(cube, cube, [2, 2, 0]),
        _test_material_shell_pair(cube, cube, [2, 2, 2]),
        _test_material_shell_pair(cube, cube)
    ];
    target_face = _test_cube_positive_x_face_idx(cube);

    for (fixture_idx = [0:1:len(fixtures)-1])
        let(fixture = fixtures[fixture_idx])
        place_on_faces(fixture, indices=target_face) {
            loops = ps_face_seam_clearance_loops(
                $ps_face_local_context,
                material_policy="signed_shell"
            );
            sites = ps_face_seam_segment_sites(
                $ps_face_local_context,
                include_boundary=false,
                include_foreign=true,
                include_crossings=true,
                material_policy="signed_shell"
            );
            supports = [for (site = sites) if (ps_seam_site_is_support_candidate(site)) site];
            face_pts = ps_face_local_context_pts2d($ps_face_local_context);
            segments_outside_face = [
                for (site = sites)
                    if (!_test_segment_has_interior_sample(
                            ps_seam_site_segment2d_local(site),
                            face_pts
                        ))
                        site
            ];
            in_face_supports = [
                for (site = supports)
                    if (_test_segment_has_interior_sample(
                            ps_seam_site_segment2d_local(site),
                            face_pts
                        ))
                        site
            ];

            assert(len(loops) == 0, "contact creates no material-aware clearance loop");
            assert(len(segments_outside_face) == 0, "foreign and crossing seam sites cross target face interior");
            assert(len(in_face_supports) == 0, "contact creates no support span inside target material");
        }
}

module test_material_exposure_policy__signed_shell_uses_source_cycles_in_placement() {
    outer = hexahedron();
    inner = _ps_poly_object(
        [for (v = outer.verts) v * 0.4],
        [for (f = outer.faces) _ps_reverse(f)],
        outer.e_over_ir
    );
    nested = _test_material_shell_pair(outer, inner);

    place_on_faces(nested, indices = 6) {
        enriched = ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context);
        partition = _ps_face_cut_material_partition(
            $ps_face_local_context,
            1e-8,
            true,
            enriched,
            "signed_shell"
        );

        assert(partition.has_material_rule, "nested placement accepts signed-shell material rule");
        assert(
            len([for (record = partition.cells) if (record.exposure_sign == -1) 1]) > 0,
            "nested placement exposes the cavity wall on the material side"
        );
        assert(
            len([for (record = partition.cells) if (is_undef(record.exposure_sign)) 1]) == 0,
            "nested placement classifies every cavity cell"
        );
    }
}

module test_material_exposure_policy__default_uses_repaired_cycles() {
    source = hexahedron();
    faces = poly_faces(source);
    miswound = _ps_poly_object(
        poly_verts(source),
        concat([_ps_reverse(faces[0])], [for (i = [1:1:len(faces)-1]) faces[i]]),
        poly_e_over_ir(source)
    );
    enriched = _ps_enriched_poly(miswound);
    facts = _ps_enriched_poly_edge_component_facts(enriched);
    repaired = _ps_enriched_poly_faces_oriented(enriched);
    ray_faces = _ps_seg_material_ray_faces(
        miswound.verts,
        repaired,
        1e-8,
        "single_shell",
        facts
    );

    assert(len(ray_faces) == len(repaired), "default material policy accepts repaired winding");
}

module test_material_exposure_policy__crossing_only_still_partitions_signed_shell() {
    outer = hexahedron();
    overlap = _ps_poly_object(
        concat(outer.verts, [for (v = outer.verts) v + [0.25, 0.33, 0.4]]),
        concat(outer.faces, [for (f = outer.faces) [for (i = f) i + len(outer.verts)]]),
        outer.e_over_ir
    );

    place_on_faces(overlap, indices = 0) {
        enriched = ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context);
        partition = _ps_face_cut_material_partition(
            $ps_face_local_context,
            1e-8,
            true,
            enriched,
            "signed_shell"
        );
        signed_sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            1e-8,
            "generated_cut",
            false,
            false,
            true,
            true,
            true,
            "signed_shell"
        );
        signed_supports = [for (site = signed_sites) if (ps_seam_site_is_support_candidate(site)) site];

        assert(partition.has_material_rule, "crossing-only signed-shell request builds material partition");
        assert(len(signed_sites) > 0, "crossing-only signed-shell request retains crossing sites");
        assert(len(signed_supports) == 3, "crossing-only signed-shell retains three in-face support spans");
    }
}

module test_material_exposure_policy__public_seams_preserve_source_shell_signs() {
    outer = hexahedron();
    same = _test_material_shell_pair(outer, outer, [0.25, 0.33, 0.4]);
    reversed = _test_material_shell_pair(outer, outer, [0.25, 0.33, 0.4], true);

    place_on_faces(same, indices = 0) {
        loops = ps_face_seam_clearance_loops($ps_face_local_context, material_policy = "signed_shell");
        assert(len(loops) == 1, "matching shell orientations retain a buried signed-shell loop");
    }

    place_on_faces(reversed, indices = 0) {
        loops = ps_face_seam_clearance_loops($ps_face_local_context, material_policy = "signed_shell");
        assert(len(loops) == 0, "reversing the second shell removes the signed-shell loop");
    }

    place_on_faces(reversed, indices = 0) {
        signed_sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            1e-8,
            "generated_cut",
            false,
            true,
            true,
            true,
            true,
            "signed_shell"
        );
        raw_sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            1e-8,
            "generated_cut",
            false,
            true,
            true,
            true,
            true,
            "raw_compound"
        );
        signed_supports = [for (site = signed_sites) if (ps_seam_site_is_support_candidate(site)) site];
        raw_supports = [for (site = raw_sites) if (ps_seam_site_is_support_candidate(site)) site];

        assert(len(signed_supports) == 3, "reversed overlapping shell signed support count");
        assert(len(raw_supports) == 3, "raw compound support retains the three in-face spans");
    }
}

module test_material_regions__classify_uncut_nested_shell_face() {
    outer = hexahedron();
    inner = _ps_poly_object(
        [for (v = outer.verts) v * 0.4],
        outer.faces,
        outer.e_over_ir
    );
    nested = _test_material_shell_pair(outer, inner);
    inner_face_idx = len(poly_faces(outer)) + _test_cube_positive_x_face_idx(outer);

    place_on_faces(nested, indices = inner_face_idx) {
        geometry = ps_face_render_geometry(-0.1, 0.1, material_policy="signed_shell");
        regions = geometry.regions;

        assert(len(regions) == 1, "uncut inner cube face has one region");
        assert(ps_face_material_region_exposure_sign(regions[0]) == 0,
            "same-oriented nested shells bury the inner face");
        assert(len(_ps_fr_feature_caps(geometry, "exposed", 0)) == 0, "buried uncut face emits no exposed feature");
    }
}

module test_material_regions__nested_cavity_cycles() {
    cube = hexahedron();
    count = len(cube.verts);
    compound = _ps_poly_object(
        concat(
            cube.verts,
            [for (v = cube.verts) v * 0.4 + [0, 0, 0.5]],
            [for (v = cube.verts) v * 0.15 + [0, 0, 0.54]]
        ),
        concat(
            cube.faces,
            [for (f = cube.faces) [for (i = f) count + i]],
            [for (f = cube.faces) [for (i = _ps_reverse(f)) 2 * count + i]]
        ),
        cube.e_over_ir
    );

    place_on_faces(compound, indices = 4) {
        geometry = ps_face_render_geometry(-0.01, 0.01, material_policy="signed_shell");
        regions = geometry.regions;
        buried = [for (region = regions) if (ps_face_material_region_exposure_sign(region) == 0) region];
        exposed = [for (region = regions) if (ps_face_material_region_exposure_sign(region) == 1) region];
        features = _ps_fr_feature_caps(geometry, "exposed", 0);

        assert(len(regions) == 3, "nested cut cycles retain the enclosing face region");
        assert(len(buried) == 1, "nested cavity ring is classified as buried");
        assert(len(ps_face_material_region_contours(buried[0])) == 2,
            "buried nested ring keeps its inner boundary as a hole");
        assert(len(exposed) == 2, "the enclosing region and nested island remain exposed");
        assert(len([for (r = exposed) if (len(r.contours) == 1) 1]) == 1,
            "the nested island keeps a single outer contour");
        assert(len([for (r = exposed) if (len(r.contours) == 2) 1]) == 1,
            "the exposed enclosing region has one hole");
        assert(len(features) == 2 && [for (cap = features) cap.region.region_idx] == [for (r = exposed) r.region_idx],
            "only the exposed regions emit feature caps, with their region identities");
    }
}

module test_material_regions__feature_around_buried_island() {
    cube = _test_unit_cube();
    small = _ps_poly_object([for (v = cube.verts) v * 0.4], cube.faces, cube.e_over_ir);
    compound = _test_material_shell_pair(cube, small, [1, 0, 0]);

    place_on_faces(compound, indices=_test_cube_positive_x_face_idx(cube)) {
        geometry = ps_face_render_geometry(-0.1, 0.1, material_policy="signed_shell");
        features = _ps_fr_feature_caps(geometry, "exposed", 0);
        assert(len(geometry.regions) == 2 && len(features) == 1,
            "penetrating cube buries an island and leaves one exposed feature region");
        assert([for (contour = features[0].region.contours) contour.role] == ["outer", "hole"],
            "exposed region retains the hole bounded by the crossing");

        place_on_face_regions(geometry)
            linear_extrude(height=0.1)
                ps_face_region_footprint();
    }
}

module test_material_exposure_policy__crossing_loop_keeps_exposed_support_spans() {
    outer = hexahedron();
    small = _ps_poly_object(
        [for (v = outer.verts) v * 0.4 + [0, 0, 0.5]],
        outer.faces,
        outer.e_over_ir
    );
    piercing = _test_material_shell_pair(outer, small);

    place_on_faces(piercing, indices = 4) {
        loops = ps_face_seam_clearance_loops($ps_face_local_context, material_policy = "signed_shell");
        sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            1e-8,
            "generated_cut",
            false,
            false,
            true,
            true,
            true,
            "signed_shell"
        );
        support_sites = [for (site = sites) if (ps_seam_site_is_support_candidate(site)) site];

        assert(len(loops) == 1, "piercing cube retains one buried clearance loop");
        assert(len(support_sites) == 8, "piercing cube retains exposed support spans on all four sides");
    }
}

module test_material_exposure_policy__signed_shell_preserves_nested_cavity_clearance() {
    cube = hexahedron();
    for (cx = [0, 0.1]) {
        count = len(cube.verts);
        compound = _ps_poly_object(
            concat(
                cube.verts,
                [for (v = cube.verts) v * 0.4 + [0, 0, 0.5]],
                [for (v = cube.verts) v * 0.15 + [cx, 0, 0.54]]
            ),
            concat(
                cube.faces,
                [for (f = cube.faces) [for (i = f) count + i]],
                [for (f = cube.faces) [for (i = _ps_reverse(f)) 2 * count + i]]
            ),
            cube.e_over_ir
        );

        place_on_faces(compound, indices = 4) {
            loops = ps_face_seam_clearance_loops(
                $ps_face_local_context,
                material_policy = "signed_shell"
            );
            for (clearance = [0, 0.02]) {
                shells = ps_face_seam_clearance_shells(
                    $ps_face_local_context,
                    -0.01,
                    0.01,
                    clearance = clearance,
                    max_slope_offset = 0,
                    material_policy = "signed_shell"
                );
            cavity_pt = ps_centroid2d([
                for (entry = _ps_face_cut_material_partition(
                    $ps_face_local_context,
                    1e-8,
                    true,
                    material_policy = "signed_shell"
                ).cut_entries)
                    if (entry[1] >= 12) each entry[0]
            ]);

            assert(len(loops) == 1, str("nested cavity offset ", cx, " emits one clearance region"));
            assert(len(ps_seam_clearance_loop_holes(loops[0])) == 1,
                str("nested cavity offset ", cx, " retains one exposed hole"));
            assert(
                abs(abs(ps_seam_clearance_loop_area(loops[0])) - 0.275) <= 1e-8,
                str("nested cavity offset ", cx, " clearance area")
            );

                assert(len(shells) == 1, str("nested cavity offset ", cx, " clearance ", clearance, " emits one clearance shell"));
                assert(
                    poly_valid(
                        _ps_poly_object(ps_loop_shell_points(shells[0]), ps_loop_shell_faces(shells[0]), 1),
                        "closed"
                    ),
                    str("nested cavity offset ", cx, " clearance ", clearance, " shell is closed")
                );
                shell_triangles = _test_shell_bottom_triangles(shells[0], -0.01);
                assert(
                    len([for (tri = shell_triangles) if (_test_point_in_triangle_2d([0, -0.25], tri)) 1]) > 0,
                    str("nested cavity offset ", cx, " clearance ", clearance, " shell covers buried ring")
                );
                if (clearance > 0)
                    assert(
                        len([for (tri = shell_triangles) if (_test_point_in_triangle_2d([0, -0.16], tri)) 1]) > 0,
                        str("nested cavity offset ", cx, " positive clearance contracts exposed hole")
                    );
                assert(
                    len([for (tri = shell_triangles) if (_test_point_in_triangle_2d(cavity_pt, tri)) 1]) == 0,
                    str("nested cavity offset ", cx, " clearance ", clearance, " shell leaves exposed cavity open")
                );
            }

            ps_face_seam_clearance_volume(
                -0.01,
                0.01,
                clearance = 0,
                max_slope_offset = 0,
                material_policy = "signed_shell"
            );
        }
    }
}

module test_material_exposure_policy__signed_shell_supports_multiple_holes() {
    cube = hexahedron();
    count = len(cube.verts);
    components = [
        [1, [0, 0, 0], false],
        [0.4, [0, 0, 0.5], false],
        [0.1, [-0.1, 0, 0.54], true],
        [0.1, [0.1, 0, 0.54], true]
    ];
    compound = _ps_poly_object(
        [for (component = components, v = cube.verts) v * component[0] + component[1]],
        [for (j = [0:1:len(components)-1], f = cube.faces)
            [for (i = components[j][2] ? _ps_reverse(f) : f) j * count + i]],
        cube.e_over_ir
    );

    place_on_faces(compound, indices = 4) {
        loops = ps_face_seam_clearance_loops(
            $ps_face_local_context,
            material_policy = "signed_shell"
        );
        assert(len(loops) == 1, "two buried cavities remain one clearance region");
        assert(len(ps_seam_clearance_loop_holes(loops[0])) == 2, "two buried cavities remain two holes");
        assert(abs(abs(ps_seam_clearance_loop_area(loops[0])) - 0.28) <= 1e-8,
            "two-hole clearance area is the net region area");

        for (clearance = [0, 0.02]) {
            shells = ps_face_seam_clearance_shells(
                $ps_face_local_context,
                -0.01,
                0.01,
                clearance = clearance,
                max_slope_offset = 0,
                material_policy = "signed_shell"
            );
            partition = _ps_face_cut_material_partition(
                $ps_face_local_context,
                1e-8,
                true,
                material_policy = "signed_shell"
            );
            hole_centers = [
                for (j = [2:1:3])
                    ps_centroid2d([for (entry = partition.cut_entries)
                        if (floor(entry[1] / len(cube.faces)) == j) each entry[0]])
            ];
            triangles = [for (shell = shells) each _test_shell_bottom_triangles(shell, -0.01)];

            assert(len(shells) == 1, str("two-hole clearance ", clearance, " emits one shell"));
            assert(
                len([for (pt = hole_centers, tri = triangles)
                    if (_test_point_in_triangle_2d(pt, tri)) 1]) == 0,
                str("two-hole clearance ", clearance, " excludes both holes")
            );
            assert(len([for (tri = triangles) if (_test_point_in_triangle_2d([0, -0.25], tri)) 1]) > 0,
                str("two-hole clearance ", clearance, " covers the buried ring"));
            assert(_ps_faces_winding_consistent(ps_loop_shell_faces(shells[0])),
                str("two-hole clearance ", clearance, " winding is consistent"));
            assert(poly_valid(
                _ps_poly_object(ps_loop_shell_points(shells[0]), ps_loop_shell_faces(shells[0]), 1),
                "closed"
            ), str("two-hole clearance ", clearance, " shell is closed"));
        }
    }
}

module test_loop_shells__supports_more_holes_than_outer_vertices() {
    outer = [[0, 0], [10, 0], [10, 10], [0, 10]];
    holes = [for (x = [1, 2.5, 4, 5.5, 7]) [[x, 1], [x + 1, 1], [x + 1, 2], [x, 2]]];
    shell = ps_loop_shell_from_projected_lines_with_holes(
        [for (i = [0:1:len(outer)-1]) [outer[i], outer[(i + 1) % len(outer)] - outer[i]]],
        [for (i = [0:1:len(outer)-1]) [outer[i], outer[(i + 1) % len(outer)] - outer[i]]],
        [for (hole = holes) [for (i = [0:1:len(hole)-1]) [hole[i], hole[(i + 1) % len(hole)] - hole[i]]]],
        [for (hole = holes) [for (i = [0:1:len(hole)-1]) [hole[i], hole[(i + 1) % len(hole)] - hole[i]]]],
        0,
        1
    );
    triangles = _test_shell_bottom_triangles(shell, 0);
    hole_centers = [for (hole = holes) ps_centroid2d(hole)];
    cap_area = ps_sum([for (triangle = triangles) abs(_ps_ls_poly_area2(triangle))]);

    assert(len(ps_loop_shell_bottom_hole_loops2d(shell)) == len(holes), "shell retains bottom cap hole loops");
    assert(len(ps_loop_shell_top_hole_loops2d(shell)) == len(holes), "shell retains top cap hole loops");
    assert(abs(cap_area - 95) <= 1e-8, "five-hole cap preserves the net area");
    assert(len([for (center = hole_centers, triangle = triangles)
        if (_test_point_in_triangle_2d(center, triangle)) 1]) == 0,
        "five-hole cap leaves every cavity open");
    assert(len([for (triangle = triangles) if (_test_point_in_triangle_2d([8, 8], triangle)) 1]) > 0,
        "five-hole cap retains material");
    assert(poly_valid(
        _ps_poly_object(ps_loop_shell_points(shell), ps_loop_shell_faces(shell), 1),
        "closed"
    ), "five-hole shell is closed");
}

module test_material_exposure_policy__narrow_nested_gap_probes() {
    parent = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    child = [[-0.99999, -0.99999], [0.99999, -0.99999], [0.99999, 0.99999], [-0.99999, 0.99999]];
    fixed_probes = _ps_seg_cycle_probe_candidates(parent, 1e-8);
    gap_probes = _ps_seg_cycle_gap_probe_candidates(parent, child, 1e-8);

    assert(len(fixed_probes) > 0 && min([for (probe = fixed_probes)
        _ps_seg_point_in_poly_evenodd(probe, child, 1e-8) ? 1 : 0]) == 1,
        "fixed probes fall into the narrow child");
    assert(len(gap_probes) == 4, "gap probes sample each narrow nested side");
    assert(min([for (probe = gap_probes)
        _ps_seg_point_in_poly_evenodd(probe, parent, 1e-8)
            && !_ps_seg_point_in_poly_evenodd(probe, child, 1e-8) ? 1 : 0]) == 1,
        "gap probes remain in the parent and outside the child");
}

module test_seam_clearance_shells__drops_collapsed_holes() {
    outer_pts = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    hole_pts = [[-0.1, -0.1], [0.1, -0.1], [0.1, 0.1], [-0.1, 0.1]];
    outer_cell = [outer_pts, [], [0, 1, 2, 3], ["parent", "parent", "parent", "parent"]];
    hole_cell = [hole_pts, [], [0, 1, 2, 3], ["parent", "parent", "parent", "parent"]];
    loop = _ps_scl_record(0, 0, outer_cell, [], [_ps_scl_record(1, 1, hole_cell, [])]);

    retained = _ps_scl_shell(loop, [undef, undef, undef, undef], 0, 1, 0.09, 0, 1e-8);
    collapsed = _ps_scl_shell(loop, [undef, undef, undef, undef], 0, 1, 0.15, 0, 1e-8);
    retained_triangles = _test_shell_bottom_triangles(retained, 0);
    collapsed_triangles = _test_shell_bottom_triangles(collapsed, 0);

    assert(len([for (triangle = retained_triangles)
        if (_test_point_in_triangle_2d([0, 0], triangle)) 1]) == 0,
        "subcritical clearance retains the cavity hole");
    assert(len([for (triangle = collapsed_triangles)
        if (_test_point_in_triangle_2d([0, 0], triangle)) 1]) > 0,
        "collapsed clearance removes the cavity hole");
    assert(poly_valid(
        _ps_poly_object(ps_loop_shell_points(collapsed), ps_loop_shell_faces(collapsed), 1),
        "closed"
    ), "collapsed-hole shell remains closed");
}

module test_loop_shells__concave_hole_uses_interior_bridge_probe() {
    outer = [[0, 0], [5, 0], [5, 5], [0, 5]];
    hole = [[1, 1], [4, 1], [4, 4], [3, 4], [3, 2], [2, 2], [2, 4], [1, 4]];
    hole_center = [2.5, 2.75];
    interior_probe = _ps_ls_loop_interior_point(hole);
    oriented_hole = _ps_ls_reverse_loop(hole);
    pair = _ps_ls_choose_bridge_pair(outer, oriented_hole, 1e-8, [], [oriented_hole], []);
    candidate = _ps_ls_bridge_candidate(outer, oriented_hole, pair[0], pair[1]);
    outer_lines = [
        for (i = [0:1:len(outer)-1])
            let(d = outer[(i + 1) % len(outer)] - outer[i]) [outer[i], d / norm(d), false, i]
    ];
    hole_lines = [
        for (i = [0:1:len(hole)-1])
            let(d = hole[(i + 1) % len(hole)] - hole[i]) [hole[i], d / norm(d), false, i]
    ];
    shell = ps_loop_shell_from_projected_lines_with_holes(
        outer_lines,
        outer_lines,
        [hole_lines],
        [hole_lines],
        0,
        1
    );
    poly = _ps_poly_object(ps_loop_shell_points(shell), ps_loop_shell_faces(shell), 1);

    assert(!_ps_ls_point_in_poly_evenodd(hole_center, hole),
        "the vertex mean falls outside the concave U-shaped hole");
    assert(_ps_ls_point_in_poly_evenodd(interior_probe, hole),
        "the scanline probe is inside the concave hole");
    assert(_ps_ls_bridge_candidate_valid(outer, oriented_hole, pair[0], pair[1], 1e-8, [oriented_hole], []),
        "a valid bridge can be selected for a concave hole");
    assert(len(_ps_ls_loop_self_hits(candidate, 1e-8)) == 0,
        "the selected bridged boundary is simple");
    assert(poly_valid(poly, "closed"),
        "the concave cavity builds a closed loop shell");
}

module test_loop_shells__disjoint_holes_bridge_to_outer_boundary() {
    outer = [[0, 0], [100, 0], [100, 100], [0, 100]];
    hole0 = [[28, 43], [42, 43], [42, 55], [28, 55]];
    hole1 = [[17, 17], [23, 17], [23, 22], [17, 22]];
    outer_lines = [
        for (i = [0:1:len(outer)-1])
            let(d = outer[(i + 1) % len(outer)] - outer[i]) [outer[i], d / norm(d), false, i]
    ];
    hole_lines0 = [
        for (i = [0:1:len(hole0)-1])
            let(d = hole0[(i + 1) % len(hole0)] - hole0[i]) [hole0[i], d / norm(d), false, i]
    ];
    hole_lines1 = [
        for (i = [0:1:len(hole1)-1])
            let(d = hole1[(i + 1) % len(hole1)] - hole1[i]) [hole1[i], d / norm(d), false, i]
    ];
    shell = ps_loop_shell_from_projected_lines_with_holes(
        outer_lines,
        outer_lines,
        [hole_lines0, hole_lines1],
        [hole_lines0, hole_lines1],
        0,
        1
    );
    poly = _ps_poly_object(ps_loop_shell_points(shell), ps_loop_shell_faces(shell), 1);
    triangles = _test_shell_bottom_triangles(shell, 0);

    assert(poly_valid(poly, "closed"),
        "two disjoint rectangular cavities produce a closed shell");
    assert(len([for (triangle = triangles)
        if (_test_point_in_triangle_2d([35, 49], triangle)
                || _test_point_in_triangle_2d([20, 19.5], triangle)) 1]) == 0,
        "both rectangular cavities remain open");
}

module test_seam_clearance_shells__prunes_collapsed_bevel() {
    outer_pts = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    hole_pts = [[-0.1, -0.1], [0.1, -0.1], [0.1, 0.09], [0.09, 0.1], [-0.1, 0.1]];
    outer_cell = [outer_pts, [], [0, 1, 2, 3], ["parent", "parent", "parent", "parent"]];
    hole_cell = [hole_pts, [], [0, 1, 2, 3, 4], ["parent", "parent", "parent", "parent", "parent"]];
    loop = _ps_scl_record(0, 0, outer_cell, [], [_ps_scl_record(1, 1, hole_cell, [])]);
    clearance = 0.04;
    raw_lines = _ps_scl_offset_lines(hole_pts, [undef, undef, undef, undef, undef], 0, clearance, 0, 1e-8, -1);
    offset_lines = _ps_scl_prune_collapsed_offset_lines(raw_lines, 1e-8);
    offset_hole = ps_loop_shell_projected_loop(offset_lines, 1e-8);
    shell = _ps_scl_shell(loop, [undef, undef, undef, undef], 0, 1, clearance, 0, 1e-8);
    shell_triangles = _test_shell_bottom_triangles(shell, 0);

    assert(len(offset_hole) == 4, "collapsed bevel is removed from the offset boundary");
    assert(abs(abs(_ps_seg_poly_area2(offset_hole)) - 0.12 * 0.12) <= 1e-8,
        "bevel-collapsed hole retains the expected square area");
    assert(len([for (triangle = shell_triangles)
        if (_test_point_in_triangle_2d([0, 0], triangle)) 1]) == 0,
        "bevel-collapsed offset preserves the cavity");
    assert(poly_valid(_ps_poly_object(ps_loop_shell_points(shell), ps_loop_shell_faces(shell), 1), "closed"),
        "bevel-collapsed hole shell remains closed");
}

module test_seam_clearance_shells__sloped_bevel_keeps_cap_correspondence() {
    outer_pts = [[-1, -1], [1, -1], [1, 1], [-1, 1]];
    hole_pts = [[-0.1, -0.1], [0.1, -0.1], [0.1, 0.09], [0.09, 0.1], [-0.1, 0.1]];
    outer = object(
        record_kind="seam_clearance_loop",
        idx=0,
        pts2d=outer_pts,
        edge_ids=[0, 1, 2, 3],
        edge_kinds=["parent", "parent", "parent", "parent"],
        edge_dihedrals=[undef, undef, undef, undef],
        source_cell_idx=0,
        holes=[],
        area=4
    );
    hole = object(
        record_kind="seam_clearance_loop",
        idx=1,
        pts2d=hole_pts,
        edge_ids=[0, 1, 2, 3, 4],
        edge_kinds=["cut", "cut", "cut", "cut", "cut"],
        edge_dihedrals=[90, 90, 90, 90, 90],
        source_cell_idx=1,
        holes=[],
        area=0.039
    );
    loop = object(
        record_kind="seam_clearance_loop",
        idx=0,
        pts2d=outer_pts,
        edge_ids=[0, 1, 2, 3],
        edge_kinds=["parent", "parent", "parent", "parent"],
        edge_dihedrals=[undef, undef, undef, undef],
        source_cell_idx=0,
        holes=[hole],
        area=4 - hole.area
    );
    shell = _ps_scl_shell(loop, [undef, undef, undef, undef], 0, 0.04, 0, undef, 1e-8);
    poly = _ps_poly_object(ps_loop_shell_points(shell), ps_loop_shell_faces(shell), 1);

    assert(len(ps_loop_shell_bottom_loop2d(shell)) == 4
            && len(ps_loop_shell_top_loop2d(shell)) == 4,
        "both caps use the same pruned source-edge correspondence");
    assert(poly_valid(poly, "closed"),
        "slope-collapsed hole bevel produces a closed clearance shell");
}

module test_material_exposure_policy__signed_shell_preserves_buried_island_topology() {
    cube = hexahedron();
    count = len(cube.verts);
    components = [
        [1, [0, 0, 0], false],
        [0.4, [0, 0, 0.5], false],
        [0.15, [0, 0, 0.54], true],
        [0.05, [0, 0, 0.52], false]
    ];
    compound = _ps_poly_object(
        [for (component = components, v = cube.verts) v * component[0] + component[1]],
        [for (j = [0:1:len(components)-1], f = cube.faces)
            [for (i = components[j][2] ? _ps_reverse(f) : f) j * count + i]],
        cube.e_over_ir
    );

    place_on_faces(compound, indices = 4) {
        loops = ps_face_seam_clearance_loops(
            $ps_face_local_context,
            material_policy = "signed_shell"
        );
        assert(len(loops) == 2, "buried island remains an independent clearance loop");
        assert(len(ps_seam_clearance_loop_holes(loops[0])) == 1, "buried island retains the enclosing cavity hole");
        assert(len(ps_seam_clearance_loop_holes(loops[1])) == 0, "buried island has no hole");
        assert(abs(abs(ps_seam_clearance_loop_area(loops[0])) - 0.275) <= 1e-8,
            "enclosing clearance net area");
        assert(abs(abs(ps_seam_clearance_loop_area(loops[1])) - 0.005) <= 1e-8,
            "buried island clearance area");

        shells = ps_face_seam_clearance_shells(
            $ps_face_local_context,
            -0.01,
            0.01,
            clearance = 0,
            max_slope_offset = 0,
            material_policy = "signed_shell"
        );
        triangles = [for (shell = shells) each _test_shell_bottom_triangles(shell, -0.01)];
        assert(len(shells) == 2, "buried island emits two clearance shells");
        assert(len([for (tri = triangles) if (_test_point_in_triangle_2d([0, -0.25], tri)) 1]) > 0,
            "buried island fixture covers the outer ring");
        assert(len([for (tri = triangles) if (_test_point_in_triangle_2d([0, -0.08], tri)) 1]) == 0,
            "buried island fixture leaves cavity around island open");
        assert(len([for (tri = triangles) if (_test_point_in_triangle_2d([0, 0], tri)) 1]) > 0,
            "buried island fixture covers the island");
        for (shell = shells) {
            assert(_ps_faces_winding_consistent(ps_loop_shell_faces(shell)), "buried island shell winding");
            assert(poly_valid(
                _ps_poly_object(ps_loop_shell_points(shell), ps_loop_shell_faces(shell), 1),
                "closed"
            ), "buried island shell is closed");
        }
    }
}

module test_material_exposure_policy__crossing_support_stays_inside_arrangement_cells() {
    compound = _test_material_shell_triple(hexahedron());

    place_on_faces(compound, inter_radius = 100, indices = 4) {
        sites = ps_face_seam_segment_sites(
            $ps_face_local_context,
            1e-8,
            "generated_cut",
            false,
            false,
            true,
            true,
            true,
            "signed_shell"
        );
        narrow_crossings = [
            for (site = sites)
                if (ps_seam_site_source(site) == "crossing"
                        && ps_seam_site_foreign_idx(site) == 6)
                    site
        ];
        narrow_supports = [
            for (site = narrow_crossings)
                if (ps_seam_site_is_support_candidate(site)) site
        ];

        assert(len(narrow_crossings) == 2, "narrow shell crossing fixture retains both split spans");
        assert(len(narrow_supports) == 0, "buried narrow shell crossing spans remain unsupported");
    }
}

module test_cantitruncate__translation_preserves_geometry() {
    source = hexahedron();
    shift = [10, 7, -5];
    shifted = _ps_poly_object([for (v = source.verts) v + shift], source.faces, source.e_over_ir);
    reference = poly_cantitruncate(source);
    translated = poly_cantitruncate(shifted);

    assert(
        len(reference.verts) == len(translated.verts)
            && len(reference.faces) == len(translated.faces),
        "translated cantitruncate keeps topology"
    );
    assert(
        max([for (i = [0:1:len(reference.verts)-1]) norm(translated.verts[i] - reference.verts[i])]) < 1e-10,
        "translated cantitruncate keeps normalized generated geometry"
    );
    assert(
        translated.faces == reference.faces,
        "translated cantitruncate keeps face cycles"
    );
}

module test_enriched_poly_repaired_closed_input__orientation_is_seed_independent() {
    source = hexahedron();
    faces = poly_faces(source);
    reversed_face = [for (i = [len(faces[0]) - 1:-1:0]) faces[0][i]];
    p = _ps_poly_object(
        poly_verts(source),
        concat([reversed_face], [for (i = [1:1:len(faces)-1]) faces[i]]),
        poly_e_over_ir(source)
    );
    enriched = _ps_enriched_poly(p);
    expected = ps_orient_all_faces_outward(poly_verts(source), p.faces);

    assert(
        _ps_enriched_poly_faces_oriented(enriched) == expected,
        "ordinary repaired input should choose outward winding independently of seed face"
    );
    assert(
        poly_validate_winding(_ps_poly_object(poly_verts(source), _ps_enriched_poly_faces_oriented(enriched), poly_e_over_ir(source))),
        "ordinary repaired input should remain winding-consistent"
    );
}

module test_enriched_poly_material_winding__atut_preserves_face_sides() {
    source = poly_truncate(tetrahedron(), t = -0.5);
    enriched = _ps_enriched_poly(source);

    assert(_ps_faces_individually_outward(source.verts, source.faces), "atut source faces are individually outward");
    assert(
        _ps_enriched_poly_faces_material(enriched) == source.faces,
        "atut material winding preserves source face sides"
    );
    assert(
        _ps_enriched_poly_faces_oriented(enriched) != source.faces,
        "atut topology winding remains a distinct coherent view"
    );
}

module test_enriched_poly_crossing_fixture__compound_6_2() {
    p = poly_prism(6, p = 2);
    expected_component_ids = _ps_enriched_poly_face_topology_component_ids(_ps_enriched_poly(p));

    place_on_faces(p) {
        if ($ps_face_idx == 0) {
            enriched0 = ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context);
            enriched = _ps_enriched_poly_with_face_crossings(enriched0, $ps_face_idx);
            events = [
                for (event = _ps_enriched_poly_crossings(enriched))
                    if (_ps_enriched_poly_crossing_target_face_idx(event) == $ps_face_idx)
                        event
            ];
            cuts = ps_face_geom_cut_entries(
                $ps_face_pts2d,
                $ps_face_idx,
                $ps_poly_faces_idx,
                $ps_poly_verts_local,
                1e-8,
                true,
                enriched
            );

            assert(!is_undef(enriched0), "placement carries enriched-poly snapshot");
            assert(
                ps_target_local_poly_context_topology_component_ids($ps_target_local_poly_context) == expected_component_ids,
                "placement derives current component labels from topology"
            );
            assert(len(events) > 0, "compound prism caches target-face crossing events");
            assert(len(cuts) == 3, "cached compound prism crossings project to three cuts");
        }
    }
}

module test_enriched_poly_crossing_fixture__repaired_face_frame() {
    source = poly_antiprism(5, p = 2, height = 0.2);
    raw_faces = poly_faces(source);
    reversed_face = [for (i = [len(raw_faces[2]) - 1:-1:0]) raw_faces[2][i]];
    p = _ps_poly_object(
        poly_verts(source),
        concat(
            [for (i = [0:1:1]) raw_faces[i]],
            [reversed_face],
            [for (i = [3:1:len(raw_faces)-1]) raw_faces[i]]
        ),
        poly_e_over_ir(source)
    );

    place_on_faces(p, inter_radius = 15, indices = 2) {
        enriched0 = ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context);
        enriched = _ps_enriched_poly_with_face_crossings(enriched0, $ps_face_idx);
        cached = ps_face_geom_cut_entries(
            $ps_face_pts2d,
            $ps_face_idx,
            $ps_poly_faces_idx,
            $ps_poly_verts_local,
            1e-8,
            true,
            enriched
        );
        direct = ps_face_geom_cut_entries(
            $ps_face_pts2d,
            $ps_face_idx,
            $ps_poly_faces_idx,
            $ps_poly_verts_local,
            1e-8,
            true
        );

        assert(len(cached) > 0, "repaired-face crossing fixture should have cached cuts");
        assert(len(cached) == len(direct), "repaired-face cached/direct cut count");
        for (cached_entry = cached) {
            matches = [
                for (direct_entry = direct)
                    if (_ps_seg2_eq(cached_entry[0], direct_entry[0], 1e-8)) direct_entry
            ];
            assert(len(matches) == 1, "repaired-face cached cut should match direct geometry");
            assert(abs(cached_entry[2] - matches[0][2]) <= 1e-8, "repaired-face cached cut dihedral");
        }
    }
}

module test_enriched_poly_crossing_fixture__small_collinear_face() {
    s = 1e-5;
    verts = [
        [0, 0, 0], [s, 0, 0], [2 * s, 0, 0], [2 * s, 0, s], [0, 0, s],
        [0.5 * s, -s, 0.25 * s], [1.5 * s, s, 0.25 * s], [s, -s, 0.75 * s]
    ];
    faces = [[0, 1, 2, 3, 4], [5, 6, 7]];
    p = _ps_poly_object(verts, faces, 1);
    enriched = _ps_enriched_poly(p);
    events = _ps_enriched_poly_crossing_events(enriched, [0], 1e-8);

    assert(len(events) > 0, "small collinear face retains foreign crossing events");
    assert(
        max(_ps_enriched_poly_face_topology_component_ids(enriched)) == 1,
        "geometrically crossing faces remain topologically disconnected"
    );
}

module test_enriched_poly_crossing_fixture__scaled_frame_tolerance() {
    s = 1e-7;
    verts = [
        [0, 0, 0], [s, 0, 0], [2 * s, 0, 0], [2 * s, 0, s], [0, 0, s],
        [0.5 * s, -s, 0.25 * s], [1.5 * s, s, 0.25 * s], [s, -s, 0.75 * s]
    ];
    faces = [[0, 1, 2, 3, 4], [5, 6, 7]];
    source = _ps_poly_object(verts, faces, 1);
    enriched = _ps_enriched_poly(source);
    scaled = _ps_enriched_poly_with_face_crossings(enriched, 0, 1e-8, 100);

    assert(
        abs(_ps_enriched_poly_crossing_frame_eps(scaled) - 1e-14) < 1e-16,
        "cached crossing frame tolerance follows placement scale"
    );
    assert(
        len(_ps_enriched_poly_crossings(scaled)) > 0,
        "scaled placement frame retains crossings from an intrinsically tiny face"
    );
}

module test_enriched_poly_crossing_frame__matches_placement_x_fallback() {
    verts = [
        [0, 0, 0], [1e-13, 0, 0], [1, 1, 0], [-1, 1, 0], [-1e-13, -2, 0]
    ];
    face = [0, 1, 2, 3, 4];
    source = _ps_poly_object(verts, [face], 1);
    cached_frame = ps_face_frame(verts, face, 1e-12);
    placement_ex = poly_face_ex(source, 0, 1);

    assert(
        norm(ps_placement_frame_ex(cached_frame) - placement_ex) < 1e-12,
        "cached crossing frame uses the placement X-axis fallback"
    );
}

module test_enriched_poly_placement_scale__ignores_tiny_first_edge() {
    source_verts = [
        [0, 0, 0], [1e-9, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0]
    ];
    local_verts = [for (p = source_verts) p * 10];
    face = [0, 1, 2, 3, 4];

    assert(
        abs(_ps_face_geom_placement_scale(source_verts, face, local_verts, face) - 10) < 1e-12,
        "placement scale uses a usable corresponding edge"
    );
}

module test_enriched_poly_crossing_fixture__placement_tolerance() {
    source_verts = [
        [0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0],
        [0.25, 0.25, 5e-9], [0.75, 0.25, -5e-9], [0.5, 0.75, 5e-9]
    ];
    faces = [[0, 1, 2, 3], [4, 5, 6]];
    source = _ps_poly_object(source_verts, faces, 1);
    enriched = _ps_enriched_poly(source);
    cached_at_unit_scale = _ps_enriched_poly_with_face_crossings(enriched, 0, 1e-8, 1);
    local_verts = [for (p = source_verts) p * 10];
    local_face_pts2d = [for (vi = faces[0]) [local_verts[vi][0], local_verts[vi][1]]];
    cuts = ps_face_geom_cut_entries(
        local_face_pts2d,
        0,
        faces,
        local_verts,
        1e-8,
        true,
        cached_at_unit_scale
    );

    assert(
        abs(_ps_enriched_poly_crossing_eps(cached_at_unit_scale) - 1e-8) < 1e-15,
        "cached crossing tolerance records its intrinsic scale"
    );
    assert(
        len(cuts) > 0,
        "placed crossing recomputes cached events at the effective intrinsic tolerance"
    );
}

module test_enriched_poly_record_named_fact_fields() {
    source = tetrahedron();
    edges = [[0, 1], [1, 2]];
    edge_faces = [[0], [1, 2]];
    face_edges = [[0, 1], [1]];
    face_geometry = [["face-0"]];
    vertex_geometry = [["vertex-0"]];
    crossings = [["crossing-0"]];
    enriched = _ps_enriched_poly_record(
        poly=source,
        edges=edges,
        edge_faces=edge_faces,
        face_edges=face_edges,
        face_geometry=face_geometry,
        vertex_geometry=vertex_geometry,
        crossings=crossings
    );

    assert(_ps_enriched_poly_edges(enriched) == edges, "named edges field");
    assert(_ps_enriched_poly_edge_faces(enriched) == edge_faces, "named edge faces field");
    assert(_ps_enriched_poly_face_edges(enriched) == face_edges, "named face edges field");
    assert(_ps_enriched_poly_face_geometry(enriched) == face_geometry, "named face geometry field");
    assert(_ps_enriched_poly_vertex_geometry(enriched) == vertex_geometry, "named vertex geometry field");
    assert(_ps_enriched_poly_crossings(enriched) == crossings, "named crossings field");
}

module run_TestEnrichedPoly() {
    test_enriched_poly_record_schema();
    test_enriched_poly_record_named_fact_fields();
    test_enriched_poly_transform_context__retains_topology_groups();
    test_enriched_poly_intrinsic_fixture__self_crossing();
    test_enriched_poly_intrinsic_fixture__compound_6_2();
    test_enriched_poly_components__open_and_nonmanifold_incidence();
    test_enriched_poly_intrinsic_fixture__retrograde();
    test_enriched_poly_retro_antiprism__preserves_coherent_winding();
    test_enriched_poly_embedded_concave_shell__chooses_outside();
    test_cantitruncate_profile__uses_crossed_transform_edge_ids();
    test_cantitruncate_solver__translation_preserves_reference();
    test_material_exposure_fixtures__topology_does_not_choose_policy();
    test_material_exposure_fixtures__nested_reversed_shell_is_component_local();
    test_material_exposure_fixtures__overlap_is_not_a_topology_fact();
    test_material_exposure_policy__signed_shell_is_explicit();
    test_material_exposure_contact_fixtures__preserve_separate_shells();
    test_material_exposure_contact_fixtures__ray_hits_are_ambiguous_on_boundaries();
    test_face_seam_segments__clip_strictly_to_face_interiors();
    test_material_exposure_contacts__public_consumers_omit_unsupported_geometry();
    test_material_exposure_policy__signed_shell_uses_source_cycles_in_placement();
    test_material_exposure_policy__default_uses_repaired_cycles();
    test_material_exposure_policy__crossing_only_still_partitions_signed_shell();
    test_material_exposure_policy__public_seams_preserve_source_shell_signs();
    test_material_regions__classify_uncut_nested_shell_face();
    test_material_regions__nested_cavity_cycles();
    test_material_regions__feature_around_buried_island();
    test_material_exposure_policy__crossing_loop_keeps_exposed_support_spans();
    test_material_exposure_policy__signed_shell_preserves_nested_cavity_clearance();
    test_material_exposure_policy__signed_shell_supports_multiple_holes();
    test_loop_shells__supports_more_holes_than_outer_vertices();
    test_material_exposure_policy__narrow_nested_gap_probes();
    test_seam_clearance_shells__drops_collapsed_holes();
    test_loop_shells__concave_hole_uses_interior_bridge_probe();
    test_loop_shells__disjoint_holes_bridge_to_outer_boundary();
    test_seam_clearance_shells__prunes_collapsed_bevel();
    test_seam_clearance_shells__sloped_bevel_keeps_cap_correspondence();
    test_material_exposure_policy__signed_shell_preserves_buried_island_topology();
    test_material_exposure_policy__crossing_support_stays_inside_arrangement_cells();
    test_cantitruncate__translation_preserves_geometry();
    test_enriched_poly_repaired_closed_input__orientation_is_seed_independent();
    test_enriched_poly_material_winding__atut_preserves_face_sides();
    test_enriched_poly_crossing_fixture__compound_6_2();
    test_enriched_poly_crossing_fixture__repaired_face_frame();
    test_enriched_poly_crossing_fixture__small_collinear_face();
    test_enriched_poly_crossing_fixture__scaled_frame_tolerance();
    test_enriched_poly_crossing_frame__matches_placement_x_fallback();
    test_enriched_poly_placement_scale__ignores_tiny_first_edge();
    test_enriched_poly_crossing_fixture__placement_tolerance();
}

run_TestEnrichedPoly();
