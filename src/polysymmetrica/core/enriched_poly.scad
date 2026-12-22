/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/enriched_poly.scad
//
// Private derived-facts record for core polyhedral operations.  This first
// layer defines the stable record boundary; individual fact collections are
// populated by later enrichment work.

use <funcs.scad>
use <validate.scad>

function _ps_enriched_poly_build_face_edges(faces, edges) =
    [
        for (f = faces)
            [
                for (edge = ps_cyclic_pairs(f))
                    ps_find_edge_index(edges, edge[0], edge[1])
            ]
    ];

function _ps_enriched_poly_build_vertex_faces(faces, vertex_count) =
    [
        for (vi = [0:1:vertex_count-1])
            [
                for (fi = [0:1:len(faces)-1])
                    if (len(search(vi, faces[fi])) > 0) fi
            ]
    ];

function _ps_enriched_poly_build_vertex_edges(edges, vertex_count) =
    [
        for (vi = [0:1:vertex_count-1])
            [
                for (ei = [0:1:len(edges)-1])
                    if (edges[ei][0] == vi || edges[ei][1] == vi) ei
            ]
    ];

function _ps_enriched_poly_face_vertex_neighbors(faces, fi) =
    [
        for (fj = [0:1:len(faces)-1])
            if (fj != fi && len([
                for (vi = faces[fi])
                    if (_ps_list_contains(faces[fj], vi)) vi
            ]) > 0)
                fj
    ];

function _ps_enriched_poly_face_component_queue(faces, component, queue) =
    (len(queue) == 0) ? component :
    let(
        fi = queue[0],
        component2 = _ps_list_contains(component, fi) ? component : concat(component, [fi]),
        queue_tail = [for (i = [1:1:len(queue)-1]) if (i < len(queue)) queue[i]],
        nbrs = [
            for (fj = _ps_enriched_poly_face_vertex_neighbors(faces, fi))
                if (!_ps_list_contains(component2, fj) && !_ps_list_contains(queue_tail, fj)) fj
        ]
    )
    _ps_enriched_poly_face_component_queue(faces, component2, concat(queue_tail, nbrs));

function _ps_enriched_poly_face_vertex_components(faces, seen=[]) =
    let(
        seeds = [for (i = [0:1:len(faces)-1]) if (!_ps_list_contains(seen, i)) i]
    )
    (len(seeds) == 0) ? [] :
    let(
        component = _ps_enriched_poly_face_component_queue(faces, [], [seeds[0]])
    )
    concat(
        [component],
        _ps_enriched_poly_face_vertex_components(faces, concat(seen, component))
    );

function _ps_enriched_poly_face_topology_ids_from_components(faces, components) =
    [
        for (fi = [0:1:len(faces)-1])
            [
                for (ci = [0:1:len(components)-1])
                    if (_ps_list_contains(components[ci], fi)) ci
            ][0]
    ];

function _ps_enriched_poly_build_edge_component_facts(
    verts,
    source_faces,
    oriented_faces,
    edges,
    edge_faces,
    components,
    eps
) =
    [
        for (ci = [0:1:len(components)-1])
            let(
                face_idxs = components[ci],
                source_component_faces = [for (fi = face_idxs) source_faces[fi]],
                oriented_component_faces = [for (fi = face_idxs) oriented_faces[fi]],
                edge_idxs = [
                    for (ei = [0:1:len(edges)-1])
                        if (len([
                            for (fi = edge_faces[ei])
                                if (_ps_list_contains(face_idxs, fi)) fi
                        ]) > 0)
                            ei
                ],
                closed = len(edge_idxs) > 0
                    && min([for (ei = edge_idxs) len(edge_faces[ei]) == 2 ? 1 : 0]) == 1,
                source_winding_consistent = _ps_faces_winding_consistent(source_component_faces),
                winding_consistent = _ps_faces_winding_consistent(oriented_component_faces),
                all_faces_planar = len(face_idxs) > 0
                    && max([for (fi = face_idxs) _ps_face_planarity_err(verts, source_faces[fi], eps)]) <= eps
            )
            object(
                component_idx=ci,
                face_idxs=face_idxs,
                edge_idxs=edge_idxs,
                closed=closed,
                source_winding_consistent=source_winding_consistent,
                winding_consistent=winding_consistent,
                all_faces_planar=all_faces_planar,
                source_signed_volume6_rhr=_ps_faces_signed_volume6_rhr(verts, source_component_faces),
                signed_volume6_rhr=_ps_faces_signed_volume6_rhr(verts, oriented_component_faces)
            )
    ];

function _ps_enriched_poly_face_facts(verts, faces, topology_component_ids, self_crossing_counts, eps, normal_eps) =
    [
        for (fi = [0:1:len(faces)-1])
            let(
                f = faces[fi],
                frame = ps_face_frame(verts, f, normal_eps),
                center = ps_placement_frame_center(frame),
                normal = ps_placement_frame_ez(frame),
                ex = ps_placement_frame_ex(frame),
                ey = ps_placement_frame_ey(frame)
            )
            object(
                face_idx=fi,
                center=center,
                normal=normal,
                ex=ex,
                ey=ey,
                planarity_error=_ps_face_planarity_err(verts, f, eps),
                self_intersection_count=self_crossing_counts[fi],
                topology_component_id=topology_component_ids[fi]
            )
    ];

function _ps_enriched_poly_edge_facts(verts, edges, edge_faces, face_facts) =
    [
        for (ei = [0:1:len(edges)-1])
            let(
                edge = edges[ei],
                a = verts[edge[0]],
                b = verts[edge[1]],
                delta = b - a,
                adjacent_faces = edge_faces[ei],
                n0 = len(adjacent_faces) < 1 ? undef : face_facts[adjacent_faces[0]]["normal"],
                n1 = len(adjacent_faces) < 2 ? undef : face_facts[adjacent_faces[1]]["normal"],
                dotn = is_undef(n0) || is_undef(n1) ? undef : ps_clamp(v_dot(n0, n1), -1, 1)
            )
            object(
                edge_idx=ei,
                vertex_idxs=edge,
                endpoints=[a, b],
                length=norm(delta),
                midpoint=(a + b) / 2,
                direction=v_norm(delta),
                face_idxs=adjacent_faces,
                dihedral=is_undef(dotn) ? undef : 180 - acos(dotn)
            )
    ];

function _ps_enriched_poly_vertex_facts(verts, vertex_faces, vertex_edges, edges, edge_faces) =
    [
        for (vi = [0:1:len(verts)-1])
            let(
                incident_edges = vertex_edges[vi],
                neighbor_idxs = [
                    for (ei = incident_edges)
                        edges[ei][0] == vi ? edges[ei][1] : edges[ei][0]
                ],
                boundary = len([
                    for (ei = incident_edges)
                        if (len(edge_faces[ei]) < 2) ei
                ]) > 0
            )
            object(
                vertex_idx=vi,
                point=verts[vi],
                face_idxs=vertex_faces[vi],
                edge_idxs=incident_edges,
                neighbor_idxs=neighbor_idxs,
                valence=len(incident_edges),
                boundary=boundary
            )
    ];

function _ps_enriched_poly_build_structural_facts(faces, edge_faces) =
    object(
        face_arities=[for (f = faces) len(f)],
        face_distinct_indices=[for (f = faces) _ps_face_has_distinct_indices(f)],
        edge_face_counts=[for (incident_faces = edge_faces) len(incident_faces)],
        boundary_edge_idxs=[
            for (ei = [0:1:len(edge_faces)-1])
                if (len(edge_faces[ei]) == 1) ei
        ],
        overfull_edge_idxs=[
            for (ei = [0:1:len(edge_faces)-1])
                if (len(edge_faces[ei]) > 2) ei
        ]
    );

// Function: _ps_enriched_poly_record()
// Usage:
//   result = _ps_enriched_poly_record(poly, edges, edge_faces, face_edges, vertex_faces, vertex_edges, face_geometry, edge_geometry, vertex_geometry, crossings);
// Description:
//   Build the private enriched-poly record with named derived-fact fields.
//   The source poly remains the sole authority for vertices, face cycles, and
//   scale.  Edges and all other fields are derived or reserved fact collections.
//   .
//   - Returns: immutable enriched-poly record
// Arguments:
//   poly = source poly descriptor
//   edges = canonical undirected edges derived from face cycles
//   edge_faces = face indices incident to each edge
//   face_edges = edge indices used by each face cycle
//   vertex_faces = face indices incident to each vertex
//   vertex_edges = edge indices incident to each vertex
//   face_geometry = per-face intrinsic geometry facts
//   edge_geometry = per-edge intrinsic geometry facts
//   vertex_geometry = per-vertex intrinsic geometry facts
//   crossings = raw geometric face-crossing events
//   faces_oriented = coherent topology/frame face cycles
//   faces_material = face cycles used for material-side normals
function _ps_enriched_poly_record(
    poly,
    edges=undef,
    edge_faces=undef,
    face_edges=undef,
    vertex_faces=undef,
    vertex_edges=undef,
    face_geometry=undef,
    edge_geometry=undef,
    vertex_geometry=undef,
    crossings=undef,
    faces_oriented=undef,
    faces_material=undef,
    crossing_face_idxs=undef,
    crossing_eps=undef,
    crossing_frame_eps=undef,
    topology_components=undef,
    face_topology_component_ids=undef,
    structural_facts=undef,
    edge_components=undef,
    face_edge_component_ids=undef,
    edge_component_facts=undef
) =
    let(
        _poly_ok = assert(is_object(poly), "_ps_enriched_poly_record: poly must be an object")
    )
    object(
        record_kind="enriched_poly",
        poly=poly,
        verts=poly.verts,
        faces=poly.faces,
        faces_oriented=faces_oriented,
        faces_material=faces_material,
        e_over_ir=poly.e_over_ir,
        edges=edges,
        edge_faces=edge_faces,
        face_edges=face_edges,
        vertex_faces=vertex_faces,
        vertex_edges=vertex_edges,
        face_geometry=face_geometry,
        edge_geometry=edge_geometry,
        vertex_geometry=vertex_geometry,
        crossings=crossings,
        crossing_face_idxs=crossing_face_idxs,
        crossing_eps=crossing_eps,
        crossing_frame_eps=crossing_frame_eps,
        topology_components=topology_components,
        face_topology_component_ids=face_topology_component_ids,
        structural_facts=structural_facts,
        edge_components=edge_components,
        face_edge_component_ids=face_edge_component_ids,
        edge_component_facts=edge_component_facts
    );

// Function: _ps_enriched_poly_with_crossings()
// Usage:
//   result = _ps_enriched_poly_with_crossings(enriched, crossings);
// Description:
//   Return an enriched-poly record with its neutral geometric crossing-event
//   collection attached.  The existing intrinsic facts are preserved.
//   .
//   - Returns: enriched-poly record
// Arguments:
//   enriched = existing enriched-poly record
//   crossings = raw geometric face-crossing events in intrinsic face frames
function _ps_enriched_poly_with_crossings(
    enriched,
    crossings,
    crossing_face_idxs=undef,
    crossing_eps=undef,
    crossing_frame_eps=undef,
    topology_components=undef,
    face_topology_component_ids=undef,
    structural_facts=undef,
    edge_components=undef,
    face_edge_component_ids=undef,
    edge_component_facts=undef
) =
    _ps_enriched_poly_record(
        poly=_ps_enriched_poly_poly(enriched),
        edges=_ps_enriched_poly_edges(enriched),
        edge_faces=_ps_enriched_poly_edge_faces(enriched),
        face_edges=_ps_enriched_poly_face_edges(enriched),
        vertex_faces=_ps_enriched_poly_vertex_faces(enriched),
        vertex_edges=_ps_enriched_poly_vertex_edges(enriched),
        face_geometry=_ps_enriched_poly_face_geometry(enriched),
        edge_geometry=_ps_enriched_poly_edge_geometry(enriched),
        vertex_geometry=_ps_enriched_poly_vertex_geometry(enriched),
        crossings=crossings,
        faces_oriented=_ps_enriched_poly_faces_oriented(enriched),
        faces_material=_ps_enriched_poly_faces_material(enriched),
        crossing_face_idxs=crossing_face_idxs,
        crossing_eps=crossing_eps,
        crossing_frame_eps=crossing_frame_eps,
        topology_components=is_undef(topology_components)
            ? _ps_enriched_poly_topology_components(enriched)
            : topology_components,
        face_topology_component_ids=is_undef(face_topology_component_ids)
            ? _ps_enriched_poly_face_topology_component_ids(enriched)
            : face_topology_component_ids,
        structural_facts=is_undef(structural_facts)
            ? _ps_enriched_poly_structural_facts(enriched)
            : structural_facts,
        edge_components=is_undef(edge_components)
            ? _ps_enriched_poly_edge_components(enriched)
            : edge_components,
        face_edge_component_ids=is_undef(face_edge_component_ids)
            ? _ps_enriched_poly_face_edge_component_ids(enriched)
            : face_edge_component_ids,
        edge_component_facts=is_undef(edge_component_facts)
            ? _ps_enriched_poly_edge_component_facts(enriched)
            : edge_component_facts
    );

// Function: _ps_enriched_poly()
// Usage:
//   result = _ps_enriched_poly(poly, eps, normal_eps);
// Description:
//   Build a private enriched-poly snapshot from a source poly.  This first
//   builder covers intrinsic topology and local geometry only; it does not
//   derive crossing events or operation-specific classifications.
//   .
//   - Returns: enriched-poly record
// Arguments:
//   poly = source poly descriptor
//   eps = geometric tolerance for intrinsic measurements
//   normal_eps = degeneracy tolerance for placement-frame normals
function _ps_enriched_poly(poly, eps=1e-8, normal_eps=1e-12) =
    let(
        verts = poly.verts,
        faces = poly.faces,
        // A proper-crossing count describes the source boundary's projection
        // and can be reused when the prepared cycle reverses.
        self_crossing_counts = [for (f = faces) _ps_face_self_intersections(verts, f, eps)],
        // Repair topology first. Signed-volume orientation is used for
        // ordinary inputs whose source cycles do not provide a material-side
        // direction, while crossed faces retain their source component seed.
        use_source_sides = _ps_faces_individually_outward(verts, faces, eps),
        faces_oriented = (use_source_sides || max(self_crossing_counts) > 0)
            ? _ps_fix_winding_all(faces)
            : ps_orient_all_faces_outward(verts, faces, eps),
        faces_material = use_source_sides ? faces : faces_oriented,
        edges = _ps_edges_from_faces(faces),
        edge_faces = ps_edge_faces_table(faces_oriented, edges),
        face_edges = _ps_enriched_poly_build_face_edges(faces_oriented, edges),
        vertex_faces = _ps_enriched_poly_build_vertex_faces(faces, len(verts)),
        vertex_edges = _ps_enriched_poly_build_vertex_edges(edges, len(verts)),
        topology_components = _ps_enriched_poly_face_vertex_components(faces_oriented),
        face_topology_component_ids = _ps_enriched_poly_face_topology_ids_from_components(faces_oriented, topology_components),
        edge_components = _ps_face_components(faces_oriented),
        face_edge_component_ids = _ps_enriched_poly_face_topology_ids_from_components(faces_oriented, edge_components),
        face_geometry = _ps_enriched_poly_face_facts(
            verts,
            faces_oriented,
            face_topology_component_ids,
            self_crossing_counts,
            eps,
            normal_eps
        ),
        edge_geometry = _ps_enriched_poly_edge_facts(verts, edges, edge_faces, face_geometry),
        vertex_geometry = _ps_enriched_poly_vertex_facts(verts, vertex_faces, vertex_edges, edges, edge_faces),
        structural_facts = _ps_enriched_poly_build_structural_facts(faces, edge_faces),
        edge_component_facts = _ps_enriched_poly_build_edge_component_facts(
            verts,
            faces,
            faces_oriented,
            edges,
            edge_faces,
            edge_components,
            eps
        )
    )
    _ps_enriched_poly_record(
        poly,
        edges,
        edge_faces,
        face_edges,
        vertex_faces,
        vertex_edges,
        face_geometry,
        edge_geometry,
        vertex_geometry,
        undef,
        faces_oriented,
        faces_material,
        topology_components=topology_components,
        face_topology_component_ids=face_topology_component_ids,
        structural_facts=structural_facts,
        edge_components=edge_components,
        face_edge_component_ids=face_edge_component_ids,
        edge_component_facts=edge_component_facts
    );

// Function: _ps_enriched_poly_is_record()
// Usage:
//   result = _ps_enriched_poly_is_record(enriched);
// Description:
//   Test whether a value is a private enriched-poly record.
// Arguments:
//   enriched = candidate record
function _ps_enriched_poly_is_record(enriched) =
    is_object(enriched) && enriched["record_kind"] == "enriched_poly";

// Function: _ps_enriched_poly_poly()
// Usage:
//   result = _ps_enriched_poly_poly(enriched);
// Description:
//   Return the source poly descriptor.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_poly(enriched) = enriched["poly"];

// Function: _ps_enriched_poly_verts()
// Usage:
//   result = _ps_enriched_poly_verts(enriched);
// Description:
//   Return source vertices in the poly's intrinsic coordinate system.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_verts(enriched) = enriched["verts"];

// Function: _ps_enriched_poly_faces()
// Usage:
//   result = _ps_enriched_poly_faces(enriched);
// Description:
//   Return source face cycles; these remain the topology authority.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_faces(enriched) = enriched["faces"];

// Function: _ps_enriched_poly_faces_oriented()
// Usage:
//   result = _ps_enriched_poly_faces_oriented(enriched);
// Description:
//   Return derived outward-oriented face cycles for geometric consumers.
//   The source face cycles remain available through `_ps_enriched_poly_faces()`.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_faces_oriented(enriched) = enriched["faces_oriented"];

// Function: _ps_enriched_poly_faces_material()
// Usage:
//   result = _ps_enriched_poly_faces_material(enriched);
// Description:
//   Return face cycles used for material-side normals. Individually outward
//   source cycles are retained for crossed transforms; otherwise this falls
//   back to the coherent topology cycles.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_faces_material(enriched) = enriched["faces_material"];

// Function: _ps_enriched_poly_e_over_ir()
// Usage:
//   result = _ps_enriched_poly_e_over_ir(enriched);
// Description:
//   Return the source poly scale ratio.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_e_over_ir(enriched) = enriched["e_over_ir"];

// Function: _ps_enriched_poly_topology_components()
// Usage:
//   result = _ps_enriched_poly_topology_components(enriched);
// Description:
//   Return face-index groups derived from indexed face/vertex incidence.
//   Geometric crossings do not join groups.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_topology_components(enriched) = enriched["topology_components"];

// Function: _ps_enriched_poly_face_topology_component_ids()
// Usage:
//   result = _ps_enriched_poly_face_topology_component_ids(enriched);
// Description:
//   Return derived current-component labels aligned with source faces.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_topology_component_ids(enriched) = enriched["face_topology_component_ids"];

// Function: _ps_enriched_poly_edge_components()
// Usage:
//   result = _ps_enriched_poly_edge_components(enriched);
// Description:
//   Return face-index groups connected through shared indexed edges.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edge_components(enriched) = enriched["edge_components"];

// Function: _ps_enriched_poly_face_edge_component_ids()
// Usage:
//   result = _ps_enriched_poly_face_edge_component_ids(enriched);
// Description:
//   Return edge-connected component labels aligned with source faces.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_edge_component_ids(enriched) = enriched["face_edge_component_ids"];

// Function: _ps_enriched_poly_edge_component_facts()
// Usage:
//   result = _ps_enriched_poly_edge_component_facts(enriched);
// Description:
//   Return closure, winding, planarity and signed-volume facts for each
//   edge-connected component.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edge_component_facts(enriched) = enriched["edge_component_facts"];

// Function: _ps_enriched_poly_edges()
// Usage:
//   result = _ps_enriched_poly_edges(enriched);
// Description:
//   Return canonical undirected edges, when the topology fact collection has
//   been populated; otherwise return undef.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edges(enriched) = enriched["edges"];

// Function: _ps_enriched_poly_edge_faces()
// Usage:
//   result = _ps_enriched_poly_edge_faces(enriched);
// Description:
//   Return edge-to-face incidence facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edge_faces(enriched) = enriched["edge_faces"];

// Function: _ps_enriched_poly_face_edges()
// Usage:
//   result = _ps_enriched_poly_face_edges(enriched);
// Description:
//   Return face-to-edge indices in face-cycle order.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_edges(enriched) = enriched["face_edges"];

// Function: _ps_enriched_poly_vertex_faces()
// Usage:
//   result = _ps_enriched_poly_vertex_faces(enriched);
// Description:
//   Return vertex-to-face incidence facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_vertex_faces(enriched) = enriched["vertex_faces"];

// Function: _ps_enriched_poly_vertex_edges()
// Usage:
//   result = _ps_enriched_poly_vertex_edges(enriched);
// Description:
//   Return vertex-to-edge incidence facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_vertex_edges(enriched) = enriched["vertex_edges"];

// Function: _ps_enriched_poly_face_geometry()
// Usage:
//   result = _ps_enriched_poly_face_geometry(enriched);
// Description:
//   Return per-face intrinsic geometry facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_face_geometry(enriched) = enriched["face_geometry"];

// Function: _ps_enriched_poly_edge_geometry()
// Usage:
//   result = _ps_enriched_poly_edge_geometry(enriched);
// Description:
//   Return per-edge intrinsic geometry facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_edge_geometry(enriched) = enriched["edge_geometry"];

// Function: _ps_enriched_poly_vertex_geometry()
// Usage:
//   result = _ps_enriched_poly_vertex_geometry(enriched);
// Description:
//   Return per-vertex intrinsic geometry facts.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_vertex_geometry(enriched) = enriched["vertex_geometry"];

// Function: _ps_enriched_poly_structural_facts()
// Usage:
//   result = _ps_enriched_poly_structural_facts(enriched);
// Description:
//   Return exact index/incidence facts derived from face cycles.  These facts
//   contain no geometric tolerance or validation-mode verdict.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_structural_facts(enriched) = enriched["structural_facts"];

// Function: _ps_enriched_poly_crossings()
// Usage:
//   result = _ps_enriched_poly_crossings(enriched);
// Description:
//   Return raw geometric face-crossing events.
//   Crossings are not topology edges or adjacency relationships by default.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_crossings(enriched) = enriched["crossings"];

// Function: _ps_enriched_poly_crossing_face_idxs()
// Usage:
//   result = _ps_enriched_poly_crossing_face_idxs(enriched);
// Description:
//   Get the optional target-face scope of cached crossing events.  `undef`
//   means that a non-undef event collection covers all target faces.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_crossing_face_idxs(enriched) = enriched["crossing_face_idxs"];

// Function: _ps_enriched_poly_crossing_eps()
// Usage:
//   result = _ps_enriched_poly_crossing_eps(enriched);
// Description:
//   Return the intrinsic tolerance used to derive cached crossing events.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_crossing_eps(enriched) = enriched["crossing_eps"];

// Function: _ps_enriched_poly_crossing_frame_eps()
// Usage:
//   result = _ps_enriched_poly_crossing_frame_eps(enriched);
// Description:
//   Return the intrinsic frame tolerance used to derive cached crossing events.
// Arguments:
//   enriched = enriched-poly record
function _ps_enriched_poly_crossing_frame_eps(enriched) = enriched["crossing_frame_eps"];

// Function: _ps_enriched_poly_crossing_target_face_idx()
// Usage:
//   result = _ps_enriched_poly_crossing_target_face_idx(event);
// Description:
//   Get the target face index from an enriched-poly crossing event.
// Arguments:
//   event = raw enriched-poly crossing event
function _ps_enriched_poly_crossing_target_face_idx(event) = event["target_face_idx"];

// Function: _ps_enriched_poly_crossing_foreign_face_idx()
// Usage:
//   result = _ps_enriched_poly_crossing_foreign_face_idx(event);
// Description:
//   Get the foreign face index from an enriched-poly crossing event.
// Arguments:
//   event = raw enriched-poly crossing event
function _ps_enriched_poly_crossing_foreign_face_idx(event) = event["foreign_face_idx"];

// Function: _ps_enriched_poly_crossing_segment2d()
// Usage:
//   result = _ps_enriched_poly_crossing_segment2d(event);
// Description:
//   Get the crossing segment in the target face's intrinsic frame.
// Arguments:
//   event = raw enriched-poly crossing event
function _ps_enriched_poly_crossing_segment2d(event) = event["segment2d_intrinsic"];

// Function: _ps_enriched_poly_crossing_dihedral()
// Usage:
//   result = _ps_enriched_poly_crossing_dihedral(event);
// Description:
//   Get the crossing cut dihedral from an enriched-poly crossing event.
// Arguments:
//   event = raw enriched-poly crossing event
function _ps_enriched_poly_crossing_dihedral(event) = event["dihedral"];

// Function: _ps_enriched_poly_crossing_confidence()
// Usage:
//   result = _ps_enriched_poly_crossing_confidence(event);
// Description:
//   Get the geometric confidence from an enriched-poly crossing event.
// Arguments:
//   event = raw enriched-poly crossing event
function _ps_enriched_poly_crossing_confidence(event) = event["confidence"];
