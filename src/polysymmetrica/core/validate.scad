/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/validate.scad

// ---------------------------------------------------------------------------
// PolySymmetrica - Polyhedral Geometry Engine
// Validation helpers (structural + geometric)

use <funcs.scad>

// ---- basic helpers ----

function _ps_face_has_distinct_indices(f) =
    let(n = len(f))
    n == len([ for (i=[0:n-1]) if (len([for (j=[0:n-1]) if (f[j]==f[i]) 1]) == 1) 1 ]);

function _ps_faces_min_arity(faces, min_k=3) =
    min([ for (f=faces) len(f) ]) >= min_k;

function _ps_face_edges(f) =
    ps_cyclic_pairs(f);

function _ps_face_has_edge(f, a, b) =
    let(n = len(f))
    max([
        for (i=[0:1:n-1])
            let(u=f[i], v=f[(i+1)%n])
            ((u==a && v==b) || (u==b && v==a)) ? 1 : 0
    ]) == 1;

function _ps_edge_len_ok(verts, e, eps) =
    norm(verts[e[1]] - verts[e[0]]) > eps;

function _ps_faces_edges_nonzero(verts, faces, eps) =
    min([
        for (f=faces)
            min([ for (e=_ps_face_edges(f)) _ps_edge_len_ok(verts, e, eps) ? 1 : 0 ])
    ]) == 1;

// ---- winding consistency ----

function _ps_edges_winding_ok(faces, strict=true) =
    _ps_faces_winding_consistent(faces, strict);

// ---- planarity & intersections ----

function _ps_face_planar(verts, f, eps) =
    let(
        n = ps_face_frame_normal(verts, f, eps),
        nlen = norm(n),
        d = v_dot(n, verts[f[0]])
    )
    (nlen > eps) && (min([
        for (vid = f)
            abs(v_dot(n, verts[vid]) - d) <= eps ? 1 : 0
    ]) == 1);

function _ps_faces_planar(verts, faces, eps) =
    min([ for (f = faces) _ps_face_planar(verts, f, eps) ? 1 : 0 ]) == 1;

// Count proper crossings of the face's projected boundary. Touches and
// overlaps are separate cases. For a skew face this is a projection fact.
function _ps_face_self_intersections(verts, f, eps=1e-9) =
    (len(f) < 4) ? 0 :
    _ps_face_projected_crossing_count(verts, f, ps_face_frame_normal(verts, f, eps), eps);

function _ps_faces_no_self_intersections(verts, faces, eps) =
    max([ for (f = faces) _ps_face_self_intersections(verts, f, eps) ]) == 0;

// ---- manifoldness & convexity ----

function _ps_edges_manifold(verts, faces) =
    let(edges = _ps_edges_from_faces(faces))
    min([
        for (e = edges)
            let(count = len([for (f = faces) if (_ps_face_has_edge(f, e[0], e[1])) 1]))
            count == 2 ? 1 : 0
    ]) == 1;

function _ps_faces_outward(verts, faces, eps=1e-9) =
    _ps_faces_signed_volume6_normalized_rhr(verts, faces) < -eps;

function _ps_poly_convex(verts, faces, eps=1e-9) =
    let(faces_out = ps_orient_all_faces_outward(verts, faces))
    min([
        for (f = faces_out)
            let(n = ps_face_frame_normal(verts, f, eps),
                d = v_dot(n, verts[f[0]]))
            min([ for (v = verts) v_dot(n, v) <= d + eps ? 1 : 0 ]) == 1 ? 1 : 0
    ]) == 1;

// ---- public validators ----

// Validation modes:
// - `"struct"`: structural + planarity checks only
// - `"closed"`: structural + planarity + edge manifoldness + coherent winding + no proper crossings within faces
// - `"star_ok"`: structural + planarity + manifoldness
// - `"convex"`: closed + outward orientation + convexity
// Function: poly_valid()
// Usage:
//   result = poly_valid(poly, mode="closed", eps=1e-9);
// Description:
//   Validate a poly descriptor against one of the library validation modes.
//   `closed` checks each face boundary for proper crossings. It does not
//   check whether different faces intersect or establish shell embedding.
// Arguments:
//   poly = source poly descriptor
//   mode = validation mode
//   eps = geometric tolerance, also used as the relative cutoff for proper boundary crossings
function poly_valid(poly, mode="closed", eps=1e-9) =
    let(
        verts = poly.verts,
        faces = poly.faces,
        base_ok =
            len(verts) >= 4 &&
            len(faces) >= 4 &&
            ps_faces_valid(verts, faces) &&
            _ps_faces_min_arity(faces, 3) &&
            min([for (f=faces) _ps_face_has_distinct_indices(f) ? 1 : 0]) == 1 &&
            _ps_faces_edges_nonzero(verts, faces, eps) &&
            _ps_faces_planar(verts, faces, eps),
        manifold_ok = _ps_edges_manifold(verts, faces),
        winding_ok = _ps_edges_winding_ok(faces, true),
        outward_ok = _ps_faces_outward(verts, faces, eps),
        convex_ok = _ps_poly_convex(verts, faces, eps),
        no_self_intersect = _ps_faces_no_self_intersections(verts, faces, eps),
        winding_required = (mode != "struct" && mode != "star_ok")
    )
    (mode == "struct") ? base_ok :
    base_ok &&
    manifold_ok &&
    (winding_required ? winding_ok : true) &&
    (mode == "convex" ? (outward_ok && convex_ok && no_self_intersect) :
     mode == "closed" ? no_self_intersect : true);

// Function: poly_validate_winding()
// Usage:
//   result = poly_validate_winding(poly, strict=true);
// Description:
//   Check that every undirected edge appears with opposing directed windings.
// Arguments:
//   poly = source poly descriptor
//   strict = whether each undirected edge must appear exactly twice
function poly_validate_winding(poly, strict=true) =
    _ps_edges_winding_ok(poly.faces, strict);

// Module: ps_assert_poly_valid_mode()
// Usage:
//   ps_assert_poly_valid_mode(poly, mode="closed", eps=1e-9);
// Description:
//   Assert that a poly descriptor satisfies one validation mode.
// Arguments:
//   poly = source poly descriptor
//   mode = validation mode
//   eps = geometric tolerance
module ps_assert_poly_valid_mode(poly, mode="closed", eps=1e-9) {
    assert(poly_valid(poly, mode, eps), str("poly invalid (mode=", mode, ")"));
}
