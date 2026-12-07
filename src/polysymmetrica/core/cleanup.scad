/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/cleanup.scad

// ---------------------------------------------------------------------------
// PolySymmetrica - Polyhedral Geometry Engine
// Structural mesh cleanup helpers.
//
// poly_cleanup(poly, eps=1e-8, fix_winding=true, drop_degenerate=true,
//              triangulate_nonplanar=false, merge_vertices=true,
//              remove_unreferenced=true, return_report=false)
//
// Notes.
// - This is a structural normalizer, not a full topology repair tool.
// - It does not resolve self-intersections or non-manifold surgery.
// - It is useful after parameterized transforms that can produce coincident
//   or near-coincident indices/faces.

use <funcs.scad>

function _ps_face_fan_area_mag(verts, f) =
    (len(f) < 3) ? 0 :
    ps_sum([
        for (i = [1:1:len(f)-2])
            norm(v_cross(verts[f[i]] - verts[f[0]], verts[f[i+1]] - verts[f[0]])) / 2
    ]);

function _ps_face_has_cleanup_area(verts, f, eps) =
    // Projected boundary area handles simple concave faces; fan area preserves
    // folded and self-crossing loops whose signed boundary area cancels.
    (_ps_face_area_mag(verts, f) > (eps * eps)) ||
    (_ps_face_fan_area_mag(verts, f) > (eps * eps));

function _ps_face_is_degenerate(verts, f, eps) =
    (len(f) < 3) ||
    (_ps_distinct_count(f) < 3) ||
    (_ps_distinct_count(f) != len(f)) ||
    // Area is quadratic in length, so compare against eps^2 (eps is linear tol).
    !_ps_face_has_cleanup_area(verts, f, eps);

function _ps_faces_drop_degenerate(verts, faces, eps) =
    [for (f = faces) if (!_ps_face_is_degenerate(verts, f, eps)) f];

function _ps_face_triangulate_fan(f) =
    (len(f) < 3) ? [] : [for (i = [1:1:len(f)-2]) [f[0], f[i], f[i+1]]];

function _ps_face_is_planar(verts, f, eps) =
    _ps_face_planarity_err(verts, f, eps) <= eps;

function _ps_faces_triangulate_nonplanar(verts, faces, eps) =
    [
        for (f = faces)
            for (tri = (_ps_face_is_planar(verts, f, eps) ? [f] : _ps_face_triangulate_fan(f)))
                tri
    ];

function _ps_old_to_rep_by_eps(verts, eps) =
    [
        for (i = [0:1:len(verts)-1])
            let(idxs = [for (j = [0:1:i-1]) if (ps_point_eq(verts[j], verts[i], eps)) j])
            (len(idxs) == 0) ? i : idxs[0]
    ];

function _ps_merge_vertices_eps(verts, eps) =
    let(
        old_to_rep = _ps_old_to_rep_by_eps(verts, eps),
        rep_idxs = [for (i = [0:1:len(verts)-1]) if (old_to_rep[i] == i) i],
        old_to_new = [for (i = [0:1:len(verts)-1]) _ps_index_of(rep_idxs, old_to_rep[i])],
        verts_new = [for (ri = rep_idxs) verts[ri]]
    )
    [verts_new, old_to_new];

function _ps_compact_unreferenced(verts, faces) =
    let(
        used = [for (f = faces) for (vi = f) vi],
        used_unique = [for (i = [0:1:len(used)-1]) if (_ps_index_of(used, used[i]) == i) used[i]],
        old_to_new = [for (i = [0:1:len(verts)-1]) _ps_index_of(used_unique, i)],
        verts_new = [for (oi = used_unique) verts[oi]],
        faces_new = _ps_faces_remap(faces, old_to_new)
    )
    [verts_new, faces_new, old_to_new];

// Function: poly_cleanup()
// Usage:
//   result = poly_cleanup(poly, eps=1e-8, fix_winding=true, drop_degenerate=true,
//       triangulate_nonplanar=false, merge_vertices=true,
//       remove_unreferenced=true, return_report=false);
// Description:
//   Structurally normalize a poly descriptor after transforms or topology edits.
//   This removes trivial degeneracies, can merge coincident vertices, can
//   triangulate non-planar faces, and can optionally re-run winding cleanup.
// Arguments:
//   poly = source poly descriptor
//   eps = linear cleanup tolerance
//   fix_winding = whether to normalize face winding after cleanup
//   drop_degenerate = whether to remove degenerate faces
//   triangulate_nonplanar = whether to fan-triangulate non-planar faces
//   merge_vertices = whether to merge coincident vertices within `eps`
//   remove_unreferenced = whether to drop vertices no longer used by any face
//   return_report = whether to return `[cleaned_poly, report]`
function poly_cleanup(
    poly,
    eps=1e-8,
    fix_winding=true,
    drop_degenerate=true,
    triangulate_nonplanar=false,
    merge_vertices=true,
    remove_unreferenced=true,
    return_report=false
) =
    let(
        verts0 = poly_verts(poly),
        faces0 = poly_faces(poly),
        prov0 = poly_provenance(poly),

        faces1 = _ps_faces_clean_cycles(faces0),
        fprov1 = is_undef(prov0) ? undef : [for (i = [0:1:len(faces0)-1]) _ps_prov_faces(prov0)[i]],

        merged = merge_vertices ? _ps_merge_vertices_eps(verts0, eps) : [verts0, _ps_identity_map(len(verts0))],
        verts2 = merged[0],
        map2 = merged[1],
        faces2 = _ps_faces_clean_cycles(_ps_faces_remap(faces1, map2)),
        vprov2 = is_undef(prov0)
            ? undef
            : [
                for (ri = [0:1:len(verts2)-1])
                    let(records = [
                        for (i = [0:1:len(verts0)-1])
                            if (map2[i] == ri) _ps_prov_vertices(prov0)[i]
                    ])
                    len(records) == 1
                        ? records[0]
                        : _ps_prov_merge_records(records, ["merged_vertex", ri])
            ],
        fprov2 = fprov1,

        faces3 = drop_degenerate ? _ps_faces_drop_degenerate(verts2, faces2, eps) : faces2,
        fprov3 = is_undef(prov0)
            ? undef
            : [
                for (i = [0:1:len(faces2)-1])
                    if (!drop_degenerate || !_ps_face_is_degenerate(verts2, faces2[i], eps)) fprov2[i]
            ],
        max_planarity_before = _ps_faces_max_planarity_err(verts2, faces3, eps),

        faces4 = triangulate_nonplanar ? _ps_faces_triangulate_nonplanar(verts2, faces3, eps) : faces3,
        fprov4 = is_undef(prov0)
            ? undef
            : triangulate_nonplanar
                ? [
                    for (i = [0:1:len(faces3)-1])
                        for (tri = (_ps_face_is_planar(verts2, faces3[i], eps) ? [faces3[i]] : _ps_face_triangulate_fan(faces3[i])))
                            _ps_face_is_planar(verts2, faces3[i], eps)
                                ? fprov3[i]
                                : _ps_prov_merge_records([fprov3[i]], ["triangulated_face"])
                ]
                : fprov3,
        faces5 = drop_degenerate ? _ps_faces_drop_degenerate(verts2, faces4, eps) : faces4,
        fprov5 = is_undef(prov0)
            ? undef
            : [
                for (i = [0:1:len(faces4)-1])
                    if (!drop_degenerate || !_ps_face_is_degenerate(verts2, faces4[i], eps)) fprov4[i]
            ],

        compacted = remove_unreferenced ? _ps_compact_unreferenced(verts2, faces5) : [verts2, faces5, _ps_identity_map(len(verts2))],
        verts6 = compacted[0],
        faces6 = compacted[1],
        vprov6 = is_undef(prov0)
            ? undef
            : remove_unreferenced
                ? [
                    for (ni = [0:1:len(verts6)-1])
                        let(oi = [for (i = [0:1:len(verts2)-1]) if (compacted[2][i] == ni) i][0])
                        vprov2[oi]
                ]
                : vprov2,
        max_planarity_after = _ps_faces_max_planarity_err(verts6, faces6, eps),

        // poly_make recomputes e_over_ir from current geometry.
        p0 = is_undef(prov0)
            ? poly_make(verts6, faces6)
            : poly_make(
                verts6,
                faces6,
                undef,
                object(
                    version="ps_provenance_v1",
                    vertex_records=vprov6,
                    face_records=fprov5,
                    history=_ps_prov_history(prov0)
                )
            ),
        p = fix_winding ? poly_fix_winding(p0) : p0,

        report = [
            len(faces0),
            len(faces6),
            len(faces0) - len(faces6),
            len(faces4) - len(faces3),
            len(verts0),
            len(verts6),
            len(verts0) - len(verts2),
            len(verts2) - len(verts6),
            max_planarity_before,
            max_planarity_after
        ]
    )
    return_report ? [p, report] : p;
