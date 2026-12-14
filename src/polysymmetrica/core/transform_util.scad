/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/transform_util.scad

// ---------------------------------------------------------------------------
// PolySymmetrica - transform utilities
// Shared helpers for transform-style operators.

use <funcs.scad>
use <enriched_poly.scad>
use <vertex.scad>
use <cleanup.scad>

// Function: ps_finalize_poly()
// Usage:
//   result = ps_finalize_poly(poly, cleanup=false, cleanup_eps=1e-8);
// Description:
//   Finalize a transform result, optionally applying narrow cleanup while
//   preserving the operator-computed `e_over_ir`.
// Arguments:
//   poly = transformed poly descriptor
//   cleanup = whether to run cleanup
//   cleanup_eps = cleanup tolerance
function ps_finalize_poly(
    poly,
    cleanup=false,
    cleanup_eps=1e-8
) =
    cleanup
        ? let(
            cleaned = poly_cleanup(
                poly,
                eps=cleanup_eps,
                // Keep operator-integrated cleanup narrowly focused on degeneracy.
                fix_winding=false,
                drop_degenerate=true,
                triangulate_nonplanar=false,
                merge_vertices=true,
                remove_unreferenced=false
            )
        )
        // Preserve the operator's e_over_ir descriptor to avoid re-scaling
        // regressions when transformed meshes carry large coordinates.
        poly_make(
            cleaned.verts,
            cleaned.faces,
            poly.e_over_ir
        )
        : poly;

// Index k where edge f[k]->f[k+1] matches (v0->v1), or -1 if not found.
function _ps_face_edge_index(f, v0, v1) =
    let(
        n = len(f),
        hits = [for (k = [0:1:n-1]) if (f[k] == v0 && f[(k+1)%n] == v1) k]
    )
    (len(hits) == 0) ? -1 : hits[0];

function _ps_face_edge_site(base, k, near_next=false) =
    base + 2*k + (near_next ? 1 : 0);

// Return [s_near_v0, s_near_v1] for edge (v0,v1) on face fidx.
function _ps_face_edge_sites_for_face_edge(faces, fidx, v0, v1, base) =
    let(
        f = faces[fidx],
        k_dir = _ps_face_edge_index(f, v0, v1),
        k = (k_dir >= 0) ? k_dir : _ps_face_edge_index(f, v1, v0),
        flip = (k_dir < 0)
    )
    assert(k >= 0, "cantitruncate: edge not found in face")
    [
        flip ? _ps_face_edge_site(base, k, true) : _ps_face_edge_site(base, k, false),
        flip ? _ps_face_edge_site(base, k, false) : _ps_face_edge_site(base, k, true)
    ];

// Build the private operation context once for a transform chain.  The public
// poly descriptor remains unchanged; this is only shared internal state.
function _ps_transform_context(poly, enriched=undef) =
    let(
        facts = is_undef(enriched)
            ? _ps_enriched_poly(poly, normal_eps=1e-12)
            : enriched,
        verts0 = _ps_enriched_poly_verts(facts),
        faces0 = _ps_enriched_poly_faces_oriented(facts),
        edges = _ps_enriched_poly_edges(facts),
        edge_faces = _ps_enriched_poly_edge_faces(facts),
        face_geometry = _ps_enriched_poly_face_geometry(facts),
        face_n = [for (fact = face_geometry) fact["normal"]],
        poly0 = _ps_poly_object(
            verts0,
            faces0,
            _ps_enriched_poly_e_over_ir(facts)
        )
    )
    object(
        context_kind="transform_context",
        enriched=facts,
        verts=verts0,
        faces=faces0,
        edges=edges,
        edge_faces=edge_faces,
        face_n=face_n,
        poly0=poly0
    );

function _ps_transform_context_enriched(context) =
    is_undef(context) ? undef : context["enriched"];

function _ps_transform_context_verts(context) = context["verts"];
function _ps_transform_context_faces(context) = context["faces"];
function _ps_transform_context_edges(context) = context["edges"];
function _ps_transform_context_edge_faces(context) = context["edge_faces"];
function _ps_transform_context_face_normals(context) = context["face_n"];
function _ps_transform_context_poly(context) = context["poly0"];

// Common poly prep: oriented faces, edges, edge->faces, normals, poly0.
// A supplied context reuses all of those facts and is retained as metadata for
// callers which need to carry the shared transform context forward.
function _ps_poly_base(poly, context=undef) =
    is_undef(context)
        ? let(
            verts0 = poly.verts,
            faces0 = ps_orient_all_faces_outward(verts0, poly.faces),
            edges = _ps_edges_from_faces(faces0),
            edge_faces = ps_edge_faces_table(faces0, edges),
            face_n = [ for (f = faces0) ps_face_frame_normal(verts0, f) ],
            poly0 = poly_make(verts0, faces0, poly.e_over_ir)
        )
        object(
            record_kind="poly_base",
            verts=verts0,
            faces=faces0,
            edges=edges,
            edge_faces=edge_faces,
            face_n=face_n,
            poly0=poly0
        )
        : object(
            record_kind="poly_base",
            verts=_ps_transform_context_verts(context),
            faces=_ps_transform_context_faces(context),
            edges=_ps_transform_context_edges(context),
            edge_faces=_ps_transform_context_edge_faces(context),
            face_n=_ps_transform_context_face_normals(context),
            poly0=_ps_transform_context_poly(context),
            context=context
        );

// Edge points: two per edge, located at fraction t along each edge.
function _ps_edge_points(verts0, edges, t) =
    [
        for (ei = [0:1:len(edges)-1])
            let(
                a = edges[ei][0],
                b = edges[ei][1],
                A = verts0[a],
                B = verts0[b]
            )
            [ A + t * (B - A), B + t * (A - B) ]
    ];

// Edge points with per-vertex truncation factors.
// For edge [a,b], first point is near a using t_by_vert[a], second near b using t_by_vert[b].
function _ps_edge_points_by_vert_t(verts0, edges, t_by_vert) =
    [
        for (ei = [0:1:len(edges)-1])
            let(
                a = edges[ei][0],
                b = edges[ei][1],
                A = verts0[a],
                B = verts0[b],
                ta = t_by_vert[a],
                tb = t_by_vert[b]
            )
            [ A + ta * (B - A), B + tb * (A - B) ]
    ];

// Face cycles from face-edge sites (2n-gons).
function _ps_face_cycles_from_face_edge_sites(faces0, face_edge_offsets) =
    [
        for (fi = [0:1:len(faces0)-1])
            let(n = len(faces0[fi]), base = face_edge_offsets[fi])
            [
                for (k = [0:1:n-1])
                    let(
                        s0 = _ps_face_edge_site(base, k, false),
                        s1 = _ps_face_edge_site(base, k, true)
                    )
                    each [[1, s0], [1, s1]]
            ]
    ];

// Edge cycles from face-edge sites (quads).
function _ps_edge_cycles_from_face_edge_sites(faces0, edges, edge_faces, face_edge_offsets) =
    [
        for (ei = [0:1:len(edges)-1])
            let(
                e = edges[ei],
                fpair = edge_faces[ei],
                f0 = fpair[0],
                f1 = fpair[1],
                v0 = e[0],
                v1 = e[1],
                b0 = face_edge_offsets[f0],
                b1 = face_edge_offsets[f1],
                s_pair0 = _ps_face_edge_sites_for_face_edge(faces0, f0, v0, v1, b0),
                s_pair1 = _ps_face_edge_sites_for_face_edge(faces0, f1, v1, v0, b1)
            )
            [
                [1, s_pair0[0]],
                [1, s_pair0[1]],
                [1, s_pair1[0]],
                [1, s_pair1[1]]
            ]
    ];

// Vertex cycles from face-edge sites (2*valence-gons).
function _ps_vert_cycles_from_face_edge_sites(verts0, faces0, edges, edge_faces, face_edge_offsets, poly0, context=undef) =
    [
        for (vi = [0:1:len(verts0)-1])
            let(fc = ps_vertex_fan_faces_idx(ps_vertex_fan(
                poly0,
                vi,
                edges,
                edge_faces,
                _ps_transform_context_enriched(context)
            )))
            [
                for (fi = fc)
                    let(
                        f = faces0[fi],
                        n = len(f),
                        pos = _ps_index_of(f, vi),
                        k_prev = (pos - 1 + n) % n,
                        base = face_edge_offsets[fi],
                        s_prev = _ps_face_edge_site(base, k_prev, true),
                        s_next = _ps_face_edge_site(base, pos, false)
                    )
                    each [[1, s_prev], [1, s_next]]
            ]
    ];
