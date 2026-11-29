/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/classify.scad
use <funcs.scad>
use <vertex.scad>

// Polyhedral element classification by families (faces / edges / vertices).
// detail=0: topology only
// detail>=1: adds neighbour refinement; geometry is controlled by include_geom.

// Function: _ps_round()
// Usage:
//   result = _ps_round(v, eps);
// Description:
//   Quantize numeric value to epsilon grid.
//   .
//   - Returns: rounded scalar.
//   .
//   - Purpose: stabilize geometric keys against floating point noise.
// Arguments:
//   v = scalar value.
//   eps = quantization step (<=0 disables quantization).
function _ps_round(v, eps) =
    (eps <= 0) ? v : (round(v / eps) * eps);

// Function: _ps_edge_len()
// Usage:
//   result = _ps_edge_len(verts, e);
// Description:
//   Compute Euclidean length of an edge.
//   .
//   - Returns: edge length.
// Arguments:
//   verts = vertex array.
//   e = edge pair `[a,b]`.
function _ps_edge_len(verts, e) =
    norm(verts[e[0]] - verts[e[1]]);

// Function: _ps_unique_keys()
// Usage:
//   result = _ps_unique_keys(keys);
// Description:
//   Keep first occurrence of each key (stable order).
//   .
//   - Returns: list of unique keys.
//   .
//   - Approach: linear first-seen filter preserving input order.
// Arguments:
//   keys = list of comparable values.
function _ps_unique_keys(keys) =
    [
        for (i = [0:1:len(keys)-1])
            if (len([for (j = [0:1:i-1]) if (keys[j] == keys[i]) 1]) == 0)
                keys[i]
    ];

function _ps_insert_sorted_key_string(xs, x, i=0) =
    (i >= len(xs)) ? concat(xs, [x])
    : (x < xs[i])
        ? let(
            prefix = (i == 0) ? [] : [for (j = [0:1:i-1]) xs[j]],
            suffix = [for (j = [i:1:len(xs)-1]) xs[j]]
        )
            concat(prefix, [x], suffix)
    : _ps_insert_sorted_key_string(xs, x, i + 1);

function _ps_sort_key_strings(xs, acc=[], i=0) =
    (i >= len(xs)) ? acc
    : _ps_sort_key_strings(xs, _ps_insert_sorted_key_string(acc, xs[i]), i + 1);

// Function: _ps_key_str()
// Usage:
//   result = _ps_key_str(k);
// Description:
//   Convert a key to canonical comparable string.
//   .
//   - Returns: string representation.
// Arguments:
//   k = key value (possibly nested list).
function _ps_key_str(k) = str(k);

// Function: _ps_group_by_key()
// Usage:
//   result = _ps_group_by_key(keys);
// Description:
//   Group element indices by identical key.
//   .
//   - Returns: family list `[[key, idxs], ...]`.
//   .
//   - Approach: stringify keys, unique string set, then collect member indices.
// Arguments:
//   keys = per-element key list.
function _ps_group_by_key(keys) =
    let(
        key_strs = [for (k = keys) _ps_key_str(k)],
        // Family ids are an API-visible lookup coordinate. Sort the canonical
        // key strings so reordering cyclic face starts or derived edge scans
        // cannot renumber otherwise identical families.
        uniq_strs = _ps_sort_key_strings(_ps_unique_keys(key_strs))
    )
    [
        for (ks = uniq_strs)
            let(idxs = [for (i = [0:1:len(keys)-1]) if (key_strs[i] == ks) i])
                [keys[idxs[0]], idxs]
    ];

// Function: _ps_family_ids()
// Usage:
//   result = _ps_family_ids(n, fams);
// Description:
//   Build direct element->family-id map.
//   .
//   - Returns: ids array of length `n`; `-1` if unmatched.
// Arguments:
//   n = element count.
//   fams = family list `[[key, idxs], ...]`.
// Map each element index -> family id.
function _ps_family_ids(n, fams) =
    [
        for (i = [0:1:n-1])
            let(hit = [for (fi = [0:1:len(fams)-1]) if (search(i, fams[fi][1]) != []) fi])
            (len(hit) == 0) ? -1 : hit[0]
    ];

// Function: _ps_rotate()
// Usage:
//   result = _ps_rotate(list, k);
// Description:
//   Cyclic left rotation helper.
//   .
//   - Returns: rotated sequence.
// Arguments:
//   list = sequence.
//   k = rotation offset.
function _ps_rotate(list, k) =
    let(n = len(list))
    [for (i = [0:1:n-1]) list[(i + k) % n]];

// Function: _ps_lex_gt()
// Usage:
//   result = _ps_lex_gt(a, b);
// Description:
//   Lexicographic strict-greater comparison.
//   .
//   - Returns: true iff `a > b` lexicographically.
// Arguments:
//   `a` =
//   `b`: equal-length sequences. =
function _ps_lex_gt(a, b) =
    (len(a) == 0) ? false :
    (a[0] > b[0]) ? true :
    (a[0] < b[0]) ? false :
    _ps_lex_gt([for (i = [1:1:len(a)-1]) a[i]], [for (i = [1:1:len(b)-1]) b[i]]);

// Function: _ps_lex_lt()
// Usage:
//   result = _ps_lex_lt(a, b);
// Description:
//   Lexicographic strict-less comparison.
//   .
//   - Returns: true iff `a < b` lexicographically.
// Arguments:
//   `a` =
//   `b`: equal-length sequences. =
function _ps_lex_lt(a, b) =
    (len(a) == 0) ? false :
    (a[0] < b[0]) ? true :
    (a[0] > b[0]) ? false :
    _ps_lex_lt([for (i = [1:1:len(a)-1]) a[i]], [for (i = [1:1:len(b)-1]) b[i]]);

// Function: _ps_lex_best()
// Usage:
//   result = _ps_lex_best(list, mode, acc, idx);
// Description:
//   Pick lexicographic extremum from a sequence set.
//   .
//   - Returns: best sequence by chosen order.
// Arguments:
//   list = candidate sequences.
//   mode = `"max"` or `"min"`.
//   `acc` =
//   `idx`: recursion internals. =
function _ps_lex_best(list, mode="max", acc=undef, idx=0) =
    (len(list) == 0) ? [] :
    (idx >= len(list)) ? acc :
    let(
        cur = list[idx],
        best = is_undef(acc)
            ? cur
            : ((mode == "min") ? (_ps_lex_lt(cur, acc) ? cur : acc)
                               : (_ps_lex_gt(cur, acc) ? cur : acc))
    )
    _ps_lex_best(list, mode, best, idx + 1);

// Function: _ps_cyclic_canonical()
// Usage:
//   result = _ps_cyclic_canonical(seq, mode, allow_reflect);
// Description:
//   Canonical cyclic representation (necklace/bracelet form).
//   .
//   - Returns: canonicalized sequence.
//   .
//   - Approach: enumerate rotations (and optional reflected rotations),
//     then pick lexicographic extremum.
// Arguments:
//   seq = cyclic sequence.
//   mode = `"max"` or `"min"` for canonical representative.
//   allow_reflect = include reversed sequence rotations.
// Canonical cyclic rotation (necklace). If allow_reflect, treats reversed
// sequences as equivalent (bracelet).
function _ps_cyclic_canonical(seq, mode="max", allow_reflect=false) =
    let(
        n = len(seq),
        rots = [for (i = [0:1:n-1]) _ps_rotate(seq, i)],
        rseq = allow_reflect ? [for (i = [0:1:n-1]) _ps_rotate(_ps_reverse(seq), i)] : [],
        all = concat(rots, rseq),
        best = _ps_lex_best(all, mode)
    )
    best;

// Function: _ps_face_keys_from()
// Usage:
//   result = _ps_face_keys_from(verts, faces, detail, eps);
// Description:
//   Build base face keys.
//   .
//   - Returns: per-face key list.
// Arguments:
//   `verts` =
//   `faces`: mesh. =
//   detail = 0 => `[n]`; >0 => `[n, avg_edge_len_rounded]`.
//   eps = geometric rounding epsilon.
function _ps_face_keys_from(verts, faces, detail, eps) =
    [
        for (f = faces)
            let(
                n = len(f),
                lens = [
                    for (k = [0:1:n-1])
                        _ps_edge_len(verts, [f[k], f[(k+1)%n]])
                ],
                avg_len = (n == 0) ? 0 : (ps_sum(lens) / n)
            )
            (detail <= 0)
                ? [n]
                : [n, _ps_round(avg_len, eps)]
    ];

// Function: _ps_edge_keys_from()
// Usage:
//   result = _ps_edge_keys_from(verts, faces, edges, edge_faces, detail, eps);
// Description:
//   Build base edge keys.
//   .
//   - Returns: per-edge key list.
// Arguments:
//   `verts` =
//   `faces` =
//   `edges` =
//   `edge_faces`: mesh + adjacency. =
//   detail = 0 => `[adj_face_n0, adj_face_n1]`;
//   >0 => append rounded edge length. =
//   eps = geometric rounding epsilon.
function _ps_edge_keys_from(verts, faces, edges, edge_faces, detail, eps) =
    [
        for (ei = [0:1:len(edges)-1])
            let(
                e = edges[ei],
                fpair = edge_faces[ei],
                k0 = len(faces[fpair[0]]),
                k1 = len(faces[fpair[1]]),
                ks = (k0 < k1) ? [k0, k1] : [k1, k0],
                el = _ps_edge_len(verts, e)
            )
            (detail <= 0)
                ? [ks[0], ks[1]]
                : [ks[0], ks[1], _ps_round(el, eps)]
    ];

// Function: _ps_edge_keys_list()
// Usage:
//   result = _ps_edge_keys_list(edges, nv);
// Description:
//   Encode undirected edges as sortable scalar keys.
//   .
//   - Returns: numeric key list.
// Arguments:
//   edges = edge pairs `[a,b]`.
//   nv = vertex count (base for pair packing).
function _ps_edge_keys_list(edges, nv) =
    [for (e = edges) min(e[0], e[1]) * nv + max(e[0], e[1])];

// Function: _ps_edge_index()
// Usage:
//   result = _ps_edge_index(edge_keys, a, b, nv);
// Description:
//   Lookup edge index by packed numeric key.
//   .
//   - Returns: edge index.
// Arguments:
//   edge_keys = output of `_ps_edge_keys_list`.
//   `a` =
//   `b`: edge endpoints. =
//   nv = vertex count used for packing.
function _ps_edge_index(edge_keys, a, b, nv) =
    let(e = min(a, b) * nv + max(a, b), idxs = search(e, edge_keys))
    idxs[0];

// Function: _ps_vert_keys_from()
// Usage:
//   result = _ps_vert_keys_from(verts, faces, edges, edge_faces, detail, eps);
// Description:
//   Build base vertex keys from valence and cyclic incident-face sizes.
//   .
//   - Returns: per-vertex key list.
// Arguments:
//   `verts` =
//   `faces` =
//   `edges` =
//   `edge_faces`: mesh + adjacency. =
//   detail = 0 => `[valence, cyclic_face_sizes...]`;
//   >0 => append rounded mean incident edge length. =
//   eps = geometric rounding epsilon.
function _ps_vert_keys_from(verts, faces, edges, edge_faces, detail, eps) =
    let(
        valences = [
            for (vi = [0:1:len(verts)-1])
                len([for (e = edges) if (e[0] == vi || e[1] == vi) 1])
        ]
    )
    [
        for (vi = [0:1:len(verts)-1])
            let(
                fc = ps_vertex_fan_faces_idx(ps_vertex_fan([verts, faces, 0], vi, edges, edge_faces)),
                ks = _ps_cyclic_canonical([for (fi = fc) len(faces[fi])], "max", false),
                elens = [
                    for (e = edges)
                        if (e[0] == vi || e[1] == vi)
                            _ps_edge_len(verts, e)
                ],
                avg_len = (len(elens) == 0) ? 0 : (ps_sum(elens) / len(elens))
            )
            (detail <= 0)
                ? concat([valences[vi]], ks)
                : concat([valences[vi]], ks, [_ps_round(avg_len, eps)])
    ];

// Function: _ps_refine_face_keys()
// Usage:
//   result = _ps_refine_face_keys(poly, face_keys, face_nbr_keys, vert_ids, edges, edge_faces, edge_keys, nv);
// Description:
//   Refine face keys by neighboring face-family and vertex-family context.
//   .
//   - Returns: refined face key list.
//   .
//   - Approach: convert neighbor keys into temporary family ids,
//     collect cyclic neighbor face ids around each edge of face,
//     collect cyclic vertex family ids around each face,
//     append canonicalized signatures to existing key.
// Arguments:
//   poly = descriptor.
//   face_keys = current face keys being refined.
//   face_nbr_keys = keys used to map neighboring faces to temporary ids.
//   vert_ids = vertex family id map.
//   `edges` =
//   `edge_faces` =
//   `edge_keys` =
//   `nv`: adjacency =
//   lookup support. =
// Refine face keys using neighboring face topology (by face_nbr_keys).
function _ps_refine_face_keys(poly, face_keys, face_nbr_keys, vert_ids, edges, edge_faces, edge_keys, nv) =
    let(
        faces = poly_faces(poly),
        face_nbr_fams = _ps_group_by_key(face_nbr_keys),
        face_nbr_ids = _ps_family_ids(len(faces), face_nbr_fams)
    )
    [
        for (fi = [0:1:len(faces)-1])
            let(
                f = faces[fi],
                nbr_ids = [
                    for (k = [0:1:len(f)-1])
                        let(
                            a = f[k],
                            b = f[(k+1)%len(f)],
                            ei = _ps_edge_index(edge_keys, a, b, nv),
                            fpair = edge_faces[ei],
                            f_other = (fpair[0] == fi) ? fpair[1] : fpair[0]
                        )
                        face_nbr_ids[f_other]
                ],
                v_ids = [for (vi = f) vert_ids[vi]],
                // Face neighborhoods are cyclic up to rotation and reflection.
                nbr_key = _ps_cyclic_canonical(nbr_ids, "max", true),
                v_key = _ps_cyclic_canonical(v_ids, "max", true)
            )
            concat(face_keys[fi], [nbr_key, v_key])
    ];

// Function: _ps_refine_edge_keys()
// Usage:
//   result = _ps_refine_edge_keys(poly, edge_keys, face_keys, vert_keys, edges, edge_faces);
// Description:
//   Refine edge keys using current face/vertex family ids.
//   .
//   - Returns: refined edge key list.
// Arguments:
//   poly = descriptor.
//   edge_keys = current edge keys.
//   `face_keys` =
//   `vert_keys`: current face =
//   vertex keys. =
//   `edges` =
//   `edge_faces`: adjacency. =
function _ps_refine_edge_keys(poly, edge_keys, face_keys, vert_keys, edges, edge_faces) =
    let(
        faces = poly_faces(poly),
        face_fams = _ps_group_by_key(face_keys),
        vert_fams = _ps_group_by_key(vert_keys),
        face_ids = _ps_family_ids(len(faces), face_fams),
        vert_ids = _ps_family_ids(len(poly_verts(poly)), vert_fams)
    )
    [
        for (ei = [0:1:len(edges)-1])
            let(
                e = edges[ei],
                fpair = edge_faces[ei],
                f0 = face_ids[fpair[0]],
                f1 = face_ids[fpair[1]],
                v0 = vert_ids[e[0]],
                v1 = vert_ids[e[1]],
                vk = (v0 < v1) ? [v0, v1] : [v1, v0],
                fk = (f0 < f1) ? [f0, f1] : [f1, f0]
            )
            concat(edge_keys[ei], [fk, vk])
    ];

// Function: _ps_refine_vert_keys()
// Usage:
//   result = _ps_refine_vert_keys(poly, vert_keys, face_keys, edges, edge_faces);
// Description:
//   Refine vertex keys using incident face-family ids.
//   .
//   - Returns: refined vertex key list.
// Arguments:
//   poly = descriptor.
//   vert_keys = current vertex keys.
//   face_keys = current face keys.
//   `edges` =
//   `edge_faces`: adjacency. =
function _ps_refine_vert_keys(poly, vert_keys, face_keys, edges, edge_faces) =
    let(
        faces = poly_faces(poly),
        face_fams = _ps_group_by_key(face_keys),
        face_ids = _ps_family_ids(len(faces), face_fams)
    )
    [
        for (vi = [0:1:len(poly_verts(poly))-1])
            let(
                fc = ps_vertex_fan_faces_idx(ps_vertex_fan(poly, vi, edges, edge_faces)),
                nbr_ids = [for (fi = fc) face_ids[fi]],
                nbr_key = _ps_cyclic_canonical(nbr_ids, "max", false)
            )
            concat(vert_keys[vi], [nbr_key])
    ];

// Function: _ps_keys_equal()
// Usage:
//   result = _ps_keys_equal(a, b);
// Description:
//   Exact elementwise key list equality.
//   .
//   - Returns: true when lengths and all elements are equal.
// Arguments:
//   `a` =
//   `b`: key lists. =
function _ps_keys_equal(a, b) =
    (len(a) == len(b)) ? (min([for (i = [0:1:len(a)-1]) a[i] == b[i] ? 1 : 0]) == 1) : false;

// Function: _ps_families_equal()
// Usage:
//   result = _ps_families_equal(keys_a, keys_b);
// Description:
//   Compare partition equality (family membership), ignoring key payload growth.
//   .
//   - Returns: true when induced family-id maps are equal.
// Arguments:
//   `keys_a` =
//   `keys_b`: key lists. =
function _ps_families_equal(keys_a, keys_b) =
    let(
        fam_a = _ps_group_by_key(keys_a),
        fam_b = _ps_group_by_key(keys_b),
        ids_a = _ps_family_ids(len(keys_a), fam_a),
        ids_b = _ps_family_ids(len(keys_b), fam_b)
    )
    _ps_keys_equal(ids_a, ids_b);

// Function: _ps_refine_face_keys_iter()
// Usage:
//   result = _ps_refine_face_keys_iter(poly, keys, vert_ids, edges, edge_faces, edge_keys, nv, max_iter);
// Description:
//   Iterative face-key refinement until stable families or budget exhausted.
//   .
//   - Returns: refined face keys.
// Arguments:
//   poly = descriptor.
//   keys = initial face keys.
//   vert_ids = current vertex family ids.
//   `edges` =
//   `edge_faces` =
//   `edge_keys` =
//   `nv`: adjacency =
//   lookup support. =
//   max_iter = iteration budget.
function _ps_refine_face_keys_iter(poly, keys, vert_ids, edges, edge_faces, edge_keys, nv, max_iter=6) =
    (max_iter <= 0) ? keys :
    let(next = _ps_refine_face_keys(poly, keys, keys, vert_ids, edges, edge_faces, edge_keys, nv))
    _ps_families_equal(next, keys) ? keys : _ps_refine_face_keys_iter(poly, next, vert_ids, edges, edge_faces, edge_keys, nv, max_iter - 1);

// Function: _ps_refine_edge_keys_iter()
// Usage:
//   result = _ps_refine_edge_keys_iter(poly, keys, face_keys, vert_keys, edges, edge_faces, max_iter);
// Description:
//   Iterative edge-key refinement until stable keys or budget exhausted.
//   .
//   - Returns: refined edge keys.
// Arguments:
//   poly = descriptor.
//   keys = initial edge keys.
//   `face_keys` =
//   `vert_keys`: current neighbor keys. =
//   `edges` =
//   `edge_faces`: adjacency. =
//   max_iter = iteration budget.
function _ps_refine_edge_keys_iter(poly, keys, face_keys, vert_keys, edges, edge_faces, max_iter=6) =
    (max_iter <= 0) ? keys :
    let(next = _ps_refine_edge_keys(poly, keys, face_keys, vert_keys, edges, edge_faces))
    _ps_keys_equal(next, keys) ? keys : _ps_refine_edge_keys_iter(poly, next, face_keys, vert_keys, edges, edge_faces, max_iter - 1);

// Function: _ps_refine_vert_keys_iter()
// Usage:
//   result = _ps_refine_vert_keys_iter(poly, keys, face_keys, edges, edge_faces, max_iter);
// Description:
//   Iterative vertex-key refinement until stable families or budget exhausted.
//   .
//   - Returns: refined vertex keys.
// Arguments:
//   poly = descriptor.
//   keys = initial vertex keys.
//   face_keys = current face keys.
//   `edges` =
//   `edge_faces`: adjacency. =
//   max_iter = iteration budget.
function _ps_refine_vert_keys_iter(poly, keys, face_keys, edges, edge_faces, max_iter=6) =
    (max_iter <= 0) ? keys :
    let(next = _ps_refine_vert_keys(poly, keys, face_keys, edges, edge_faces))
    _ps_families_equal(next, keys) ? keys : _ps_refine_vert_keys_iter(poly, next, face_keys, edges, edge_faces, max_iter - 1);

// Function: poly_classify()
// Usage:
//   result = poly_classify(poly, detail, eps, radius, include_geom);
// Description:
//   Classify polyhedral faces/edges/vertices into structural families.
//   .
//   - Returns: classification tuple `[face_families, edge_families, vert_families]`
//     where each families list is `[[key, idxs], ...]`.
//   .
//   - Approach: build topology base keys for each element type,
//     optionally refine keys using neighboring-family context,
//     optionally append geometric signatures (rounded by eps),
//     group equal keys into families.
// Arguments:
//   poly = poly descriptor.
//   detail =
//   0 = topology only.
//   1 = one-pass neighbor refinement.
//   `2+`: iterative neighbor refinement (budget controlled by `radius`). =
//   eps = geometric rounding epsilon for include_geom signatures.
//   radius = iterative refinement depth budget for `detail>=2`.
//   include_geom = append geometric signatures to keys.
function poly_classify(poly, detail=1, eps=1e-6, radius=1, include_geom=false) =
    let(
        radius_eff = is_undef(radius) ? 1 : radius,
        faces = poly_faces(poly),
        edges = _ps_edges_from_faces(faces),
        edge_faces = ps_edge_faces_table(faces, edges),
        verts = poly_verts(poly),
        edge_keys = _ps_edge_keys_list(edges, len(verts)),

        // Topology-only keys
        face_topo = _ps_face_keys_from(verts, faces, 0, eps),
        edge_topo = _ps_edge_keys_from(verts, faces, edges, edge_faces, 0, eps),
        vert_topo = _ps_vert_keys_from(verts, faces, edges, edge_faces, 0, eps),

        // Optional geometry keys (avg edge lengths)
        face_geom = include_geom ? _ps_face_keys_from(verts, faces, 1, eps) : [],
        edge_geom = include_geom ? _ps_edge_keys_from(verts, faces, edges, edge_faces, 1, eps) : [],
        vert_geom = include_geom ? _ps_vert_keys_from(verts, faces, edges, edge_faces, 1, eps) : [],

        // Neighbor refinement (topology only)
        face_ids_topo = _ps_family_ids(len(faces), _ps_group_by_key(face_topo)),
        vert_ids_topo = _ps_family_ids(len(verts), _ps_group_by_key(vert_topo)),

        face_ref = (detail >= 1)
            ? ((detail >= 2)
                ? _ps_refine_face_keys_iter(poly, face_topo, vert_ids_topo, edges, edge_faces, edge_keys, len(verts), radius_eff)
                : _ps_refine_face_keys(poly, face_topo, face_topo, vert_ids_topo, edges, edge_faces, edge_keys, len(verts)))
            : face_topo,
        vert_ref = (detail >= 1)
            ? ((detail >= 2)
                ? _ps_refine_vert_keys_iter(poly, vert_topo, face_ref, edges, edge_faces, radius_eff)
                : _ps_refine_vert_keys(poly, vert_topo, face_topo, edges, edge_faces))
            : vert_topo,
        edge_ref = (detail >= 1)
            ? _ps_refine_edge_keys(poly, edge_topo, face_ref, vert_ref, edges, edge_faces)
            : edge_topo,

        // Add geometry last (optional)
        face_keys = include_geom
            ? [for (i = [0:1:len(face_ref)-1]) concat(face_ref[i], [face_geom[i][1]])]
            : face_ref,
        edge_keys2 = include_geom
            ? [for (i = [0:1:len(edge_ref)-1]) concat(edge_ref[i], [edge_geom[i][2]])]
            : edge_ref,
        vert_keys = include_geom
            ? [for (i = [0:1:len(vert_ref)-1]) concat(vert_ref[i], [vert_geom[i][len(vert_geom[i])-1]])]
            : vert_ref,
        face_fams = _ps_group_by_key(face_keys),
        edge_fams = _ps_group_by_key(edge_keys2),
        vert_fams = _ps_group_by_key(vert_keys)
    )
    [face_fams, edge_fams, vert_fams];

// Function: ps_classify_face_families()
// Usage:
//   result = ps_classify_face_families(cls);
// Description:
//   Safe accessor for face families from classification tuple.
//   .
//   - Returns: face families list or `[]`.
// Arguments:
//   cls = classification tuple.
// Access helpers for classification tuples [face_fams, edge_fams, vert_fams].
function ps_classify_face_families(cls) =
    (is_undef(cls) || len(cls) < 1 || is_undef(cls[0])) ? [] : cls[0];

// Function: ps_classify_edge_families()
// Usage:
//   result = ps_classify_edge_families(cls);
// Description:
//   Safe accessor for edge families from classification tuple.
//   .
//   - Returns: edge families list or `[]`.
// Arguments:
//   cls = classification tuple.
function ps_classify_edge_families(cls) =
    (is_undef(cls) || len(cls) < 2 || is_undef(cls[1])) ? [] : cls[1];

// Function: ps_classify_vert_families()
// Usage:
//   result = ps_classify_vert_families(cls);
// Description:
//   Safe accessor for vertex families from classification tuple.
//   .
//   - Returns: vertex families list or `[]`.
// Arguments:
//   cls = classification tuple.
function ps_classify_vert_families(cls) =
    (is_undef(cls) || len(cls) < 3 || is_undef(cls[2])) ? [] : cls[2];

// Function: ps_classify_counts()
// Usage:
//   result = ps_classify_counts(cls);
// Description:
//   Return family counts for all three element types.
//   .
//   - Returns: `[face_family_count, edge_family_count, vert_family_count]`.
// Arguments:
//   cls = classification tuple.
function ps_classify_counts(cls) =
    let(
        ff = ps_classify_face_families(cls),
        ef = ps_classify_edge_families(cls),
        vf = ps_classify_vert_families(cls)
    )
    [len(ff), len(ef), len(vf)];

// Function: ps_classify_face_ids()
// Usage:
//   result = ps_classify_face_ids(cls, n_faces);
// Description:
//   Build per-face family-id map from classification.
//   .
//   - Returns: id map length `n_faces`.
// Arguments:
//   cls = classification tuple.
//   n_faces = expected face count.
function ps_classify_face_ids(cls, n_faces) =
    _ps_family_ids(n_faces, ps_classify_face_families(cls));

// Function: ps_classify_edge_ids()
// Usage:
//   result = ps_classify_edge_ids(cls, n_edges);
// Description:
//   Build per-edge family-id map from classification.
//   .
//   - Returns: id map length `n_edges`.
// Arguments:
//   cls = classification tuple.
//   n_edges = expected edge count.
function ps_classify_edge_ids(cls, n_edges) =
    _ps_family_ids(n_edges, ps_classify_edge_families(cls));

// Function: ps_classify_vert_ids()
// Usage:
//   result = ps_classify_vert_ids(cls, n_verts);
// Description:
//   Build per-vertex family-id map from classification.
//   .
//   - Returns: id map length `n_verts`.
// Arguments:
//   cls = classification tuple.
//   n_verts = expected vertex count.
function ps_classify_vert_ids(cls, n_verts) =
    _ps_family_ids(n_verts, ps_classify_vert_families(cls));

// Function: ps_classify_face_idxs_by_n()
// Usage:
//   result = ps_classify_face_idxs_by_n(cls, n);
// Description:
//   Convenience selector: collect face indices by face arity.
//   .
//   - Returns: concatenated face index list across all matching face families.
// Arguments:
//   cls = classification tuple.
//   n = desired face vertex count (e.g. 3 for triangles).
function ps_classify_face_idxs_by_n(cls, n) =
    let(ff = ps_classify_face_families(cls))
    [for (fam = ff) if (len(fam[0]) > 0 && fam[0][0] == n) each fam[1]];

// Function: _ps_classification_family_describe_str()
// Usage:
//   result = _ps_classification_family_describe_str(label, idx, fam, detail, kvpair_to_str, field_sep);
// Description:
//   Build a formatted string for one classification family row.
//   .
//   - Returns: formatted string.
// Arguments:
//   label = family label prefix.
//   idx = family index.
//   fam = family record `[key, idxs]`.
//   detail = describe detail level.
//   fmt = optional describe formatter record.
function _ps_classification_family_describe_str(label, idx, fam, detail, kvpair_to_str=undef, field_sep=", ") =
    let(
        fields = concat(
            [
                ps_describe_kvpair_str("family", str(label, "#", idx), kvpair_to_str),
                ps_describe_kvpair_str("key", fam[0], kvpair_to_str),
                ps_describe_kvpair_str("count", len(fam[1]), kvpair_to_str)
            ],
            (detail > 1) ? [ps_describe_kvpair_str("idxs", fam[1], kvpair_to_str)] : []
        )
    )
    ps_join_strs(fields, field_sep);

// Function: ps_classification_describe_str()
// Usage:
//   result = ps_classification_describe_str(cls, detail, kvpair_to_str, field_sep, section_sep);
// Description:
//   Build a formatted string for a classification tuple.
//   .
//   - Returns: formatted string
// Arguments:
//   cls = classification tuple
//   detail = describe detail
//   kvpair_to_str = optional function
//   field_sep = string
//   section_sep = string
function ps_classification_describe_str(cls, detail=1, kvpair_to_str=undef, field_sep=", ", section_sep="\n") =
    let(
        face_fams = ps_classify_face_families(cls),
        edge_fams = ps_classify_edge_families(cls),
        vert_fams = ps_classify_vert_families(cls),
        counts = [
            ps_describe_kvpair_str("face_families", len(face_fams), kvpair_to_str),
            ps_describe_kvpair_str("edge_families", len(edge_fams), kvpair_to_str),
            ps_describe_kvpair_str("vert_families", len(vert_fams), kvpair_to_str)
        ],
        header = str("Classification(", ps_join_strs(counts, field_sep), ")"),
        rows = (detail <= 0)
            ? []
            : concat(
                [for (i = [0:1:len(face_fams)-1]) _ps_classification_family_describe_str("face_family", i, face_fams[i], detail, kvpair_to_str, field_sep)],
                [for (i = [0:1:len(edge_fams)-1]) _ps_classification_family_describe_str("edge_family", i, edge_fams[i], detail, kvpair_to_str, field_sep)],
                [for (i = [0:1:len(vert_fams)-1]) _ps_classification_family_describe_str("vert_family", i, vert_fams[i], detail, kvpair_to_str, field_sep)]
            )
    )
    (len(rows) == 0)
        ? header
        : str(header, section_sep, ps_join_strs(rows, section_sep));

// Module: ps_classification_describe()
// Usage:
//   ps_classification_describe(cls, detail, kvpair_to_str, field_sep, section_sep);
// Description:
//   Echo a formatted description of a classification tuple.
// Arguments:
//   cls = classification tuple
//   detail = describe detail
//   kvpair_to_str = optional function
//   field_sep = string
//   section_sep = string
module ps_classification_describe(cls, detail=1, kvpair_to_str=undef, field_sep=", ", section_sep="\n") {
    echo(ps_classification_describe_str(cls, detail, kvpair_to_str, field_sep, section_sep));
}
