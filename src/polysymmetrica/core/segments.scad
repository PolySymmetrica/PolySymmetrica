/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/segments.scad

// ---------------------------------------------------------------------------
// PolySymmetrica - Face segmentation helpers
// Extracts simple face segments from possibly self-intersecting face loops.
//
// Scope of this file:
// - analyze a face loop into simple cells
// - derive geometry cut entries/segments
// - determine visible cells from face-local +Z
//
// It intentionally stops at data/iteration. 3D keep/cut volumes that consume
// this analysis live elsewhere.

use <funcs.scad>
use <enriched_poly.scad>
use <loop_shells.scad>
include <segments_data.scad>

function _ps_seg_cross2(a, b) = a[0] * b[1] - a[1] * b[0];
function _ps_seg_interp3(a, b, t) = a + (b - a) * t;

function _ps_seg_proper_intersection(a, b, c, d, eps=1e-9) =
    let(
        r = b - a,
        s = d - c,
        den = _ps_seg_cross2([r[0], r[1]], [s[0], s[1]]),
        qmp = c - a,
        ta = (abs(den) <= eps) ? undef : (_ps_seg_cross2([qmp[0], qmp[1]], [s[0], s[1]]) / den),
        tb = (abs(den) <= eps) ? undef : (_ps_seg_cross2([qmp[0], qmp[1]], [r[0], r[1]]) / den),
        ok = !is_undef(ta) && !is_undef(tb) &&
             (ta > eps) && (ta < 1 - eps) &&
             (tb > eps) && (tb < 1 - eps)
    )
    ok ? [ta, tb, _ps_seg_interp3(a, b, ta)] : undef;

function _ps_seg_hits(pts3d, pts2d, eps) =
    [
        for (hit = _ps_boundary_crossings2d(pts2d, eps))
            let(i = hit[0], ta = hit[1], a = pts3d[i], b = pts3d[(i+1)%len(pts3d)])
            concat(hit, [_ps_seg_interp3(a, b, ta)])
    ];

function _ps_seg_sort_uniq(vals, eps=1e-9) =
    let(sv = _ps_sort(vals))
    [
        for (i = [0:1:len(sv)-1])
            if (i == 0 || abs(sv[i] - sv[i-1]) > eps) sv[i]
    ];

function _ps_seg_prefix_sum(vals, count, acc=0) =
    count <= 0 ? acc : _ps_seg_prefix_sum(vals, count - 1, acc + vals[count - 1]);

function _ps_seg_edge_ts(pts3d, hits, eps=1e-9) =
    let(n = len(pts3d))
    [
        for (i = [0:1:n-1])
            _ps_seg_sort_uniq(
                concat(
                    [0, 1],
                    [for (h = hits) if (h[0] == i) h[1]],
                    [for (h = hits) if (h[2] == i) h[3]]
                ),
                eps
            )
    ];

function _ps_seg_unique_nodes(raw_nodes, eps=1e-9, i=0, acc=[]) =
    (i >= len(raw_nodes)) ? acc :
    let(
        p = raw_nodes[i],
        hit = [for (j = [0:1:len(acc)-1]) if (norm([acc[j][0]-p[0], acc[j][1]-p[1]]) <= eps) j],
        acc2 = (len(hit) == 0) ? concat(acc, [p]) : acc
    )
    _ps_seg_unique_nodes(raw_nodes, eps, i + 1, acc2);

function _ps_seg_node_index(nodes, p, eps=1e-9) =
    let(hit = [for (i = [0:1:len(nodes)-1]) if (norm([nodes[i][0]-p[0], nodes[i][1]-p[1]]) <= eps) i])
    (len(hit) == 0) ? undef : hit[0];

function _ps_seg_segments_from_ts(pts3d, edge_ts, nodes, eps=1e-9) =
    let(n = len(pts3d))
    [
        for (ei = [0:1:n-1])
            let(
                a = pts3d[ei],
                b = pts3d[(ei+1)%n],
                ts = edge_ts[ei]
            )
            for (k = [0:1:len(ts)-2])
                let(
                    t0 = ts[k],
                    t1 = ts[k+1],
                    p0 = _ps_seg_interp3(a, b, t0),
                    p1 = _ps_seg_interp3(a, b, t1),
                    u = _ps_seg_node_index(nodes, p0, eps),
                    v = _ps_seg_node_index(nodes, p1, eps)
                )
                if (!is_undef(u) && !is_undef(v) && u != v && (t1 - t0) > eps)
                    [u, v, ei, t0, t1]
    ];

function _ps_seg_min_pair_idx(pairs, idx=0, best=0) =
    (idx >= len(pairs)) ? best :
    _ps_seg_min_pair_idx(pairs, idx + 1, (pairs[idx][0] < pairs[best][0]) ? idx : best);

function _ps_seg_remove_at(list, idx) =
    [for (i = [0:1:len(list)-1]) if (i != idx) list[i]];

function _ps_seg_sort_pairs(pairs, acc=[]) =
    (len(pairs) == 0) ? acc :
    let(mi = _ps_seg_min_pair_idx(pairs))
    _ps_seg_sort_pairs(_ps_seg_remove_at(pairs, mi), concat(acc, [pairs[mi]]));

function _ps_seg_next_hedge(nodes, hedges, cur_hi) =
    let(
        h = hedges[cur_hi],
        v = h[1],
        outs = [for (hi = [0:1:len(hedges)-1]) if (hedges[hi][0] == v) hi],
        pairs = [
            for (hi = outs)
                let(
                    to = hedges[hi][1],
                    dx = nodes[to][0] - nodes[v][0],
                    dy = nodes[to][1] - nodes[v][1]
                )
                [atan2(dy, dx), hi]
        ],
        ord = [for (p = _ps_seg_sort_pairs(pairs)) p[1]],
        rev_hits = [
            for (k = [0:1:len(hedges)-1])
                if (
                    k != cur_hi &&
                    hedges[k][2] == h[2] &&
                    hedges[k][0] == h[1] &&
                    hedges[k][1] == h[0]
                ) k
        ],
        rev = (len(rev_hits) == 0) ? undef : rev_hits[0],
        pos = search(rev, ord),
        m = len(ord)
    )
    (is_undef(rev) || m == 0 || len(pos) == 0) ? undef : ord[(pos[0] - 1 + m) % m];

function _ps_seg_trace_cycle(nodes, hedges, start_hi, cur_hi, acc_h, acc_n, depth, max_depth) =
    (depth > max_depth) ? [[], []] :
    let(
        h = hedges[cur_hi],
        v = h[1],
        acc_h2 = concat(acc_h, [cur_hi]),
        acc_n2 = concat(acc_n, [v]),
        next_hi = _ps_seg_next_hedge(nodes, hedges, cur_hi)
    )
    is_undef(next_hi) ? [[], []] :
    (next_hi == start_hi) ? [acc_h2, acc_n2] :
    _ps_list_contains(acc_h2, next_hi) ? [[], []] :
    _ps_seg_trace_cycle(nodes, hedges, start_hi, next_hi, acc_h2, acc_n2, depth + 1, max_depth);

function _ps_seg_poly_area2(pts2d) =
    let(n = len(pts2d))
    (n < 3) ? 0 :
    ps_sum([for (i = [0:1:n-1]) let(j = (i+1)%n) pts2d[i][0]*pts2d[j][1] - pts2d[j][0]*pts2d[i][1]]) / 2;

function _ps_seg_set_true_many(flags, ids) =
    [for (i = [0:1:len(flags)-1]) flags[i] || _ps_list_contains(ids, i)];

function _ps_seg_extract_cycles(nodes, hedges, input_area_sign, hi=0, visited=undef, cycles=[], eps=1e-9) =
    let(
        vis = is_undef(visited) ? [for (_i = [0:1:len(hedges)-1]) false] : visited
    )
    (hi >= len(hedges)) ? cycles :
    vis[hi] ? _ps_seg_extract_cycles(nodes, hedges, input_area_sign, hi + 1, vis, cycles, eps) :
    let(
        tr = _ps_seg_trace_cycle(nodes, hedges, hi, hi, [], [hedges[hi][0]], 0, len(hedges) + 2),
        hs = tr[0],
        ns_closed = tr[1],
        ns = (len(ns_closed) >= 2) ? [for (i = [0:1:len(ns_closed)-2]) ns_closed[i]] : [],
        pts2d = [for (ni = ns) [nodes[ni][0], nodes[ni][1]]],
        pts3d = [for (ni = ns) nodes[ni]],
        area = _ps_seg_poly_area2(pts2d),
        keep = (len(hs) >= 3) && (len(ns) >= 3) && (abs(area) > eps),
        edge_ids = [for (hidx = hs) hedges[hidx][3]],
        kinds = [for (hidx = hs) (len(hedges[hidx]) > 4 ? hedges[hidx][4] : "parent")],
        span_ids = [for (hidx = hs) hedges[hidx][2]],
        cyc = [pts2d, pts3d, edge_ids, kinds, ns, span_ids],
        vis2 = (len(hs) == 0) ? _ps_list_set(vis, hi, true) : _ps_seg_set_true_many(vis, hs),
        cycles2 = keep ? concat(cycles, [cyc]) : cycles
    )
    _ps_seg_extract_cycles(nodes, hedges, input_area_sign, hi + 1, vis2, cycles2, eps);

function _ps_seg_dedupe_cycles(cycles, i=0, keys=[], acc=[]) =
    (i >= len(cycles)) ? acc :
    let(
        c = cycles[i],
        key = _ps_sort(c[4]),
        seen = len([for (k = keys) if (k == key) 1]) > 0,
        keys2 = seen ? keys : concat(keys, [key]),
        acc2 = seen ? acc : concat(acc, [c])
    )
    _ps_seg_dedupe_cycles(cycles, i + 1, keys2, acc2);

function _ps_seg_point_in_poly_evenodd(pt, poly, eps=1e-9) =
    let(
        x = pt[0],
        y = pt[1],
        n = len(poly),
        hits = [
            for (i = [0:1:n-1])
                let(
                    j = (i + 1) % n,
                    xi = poly[i][0], yi = poly[i][1],
                    xj = poly[j][0], yj = poly[j][1],
                    cond = ((yi > y) != (yj > y)),
                    den = yj - yi,
                    xint = cond ? ((xj - xi) * (y - yi) / (abs(den) <= eps ? ((den >= 0) ? eps : -eps) : den) + xi) : 0
                )
                (cond && x < xint) ? 1 : 0
        ]
    )
    (ps_sum(hits) % 2) == 1;

// Non-zero winding-number containment for self-intersecting loops.
// `eps` is a spatial tolerance; each edge's orientation threshold scales by
// its length so the cross-product comparison stays in squared-length units.
// Returns true when point is inside under non-zero winding rule.
function _ps_seg_point_in_poly_nonzero(pt, poly, eps=1e-9) =
    let(
        x = pt[0],
        y = pt[1],
        n = len(poly),
        wn = ps_sum([
            for (i = [0:1:n-1])
                let(
                    j = (i + 1) % n,
                    a = poly[i],
                    b = poly[j],
                    ay = a[1], by = b[1],
                    orient_eps = eps * norm(b - a),
                    up = (ay <= y) && (by > y),
                    down = (ay > y) && (by <= y),
                    is_left = _ps_seg_orient2(a, b, [x, y])
                )
                up ? ((is_left > orient_eps) ? 1 : 0) :
                down ? ((is_left < -orient_eps) ? -1 : 0) :
                0
        ])
    )
    wn != 0;

function _ps_seg_reverse_keep_first(list) =
    (len(list) <= 1) ? list : concat([list[0]], [for (i = [len(list)-1:-1:1]) list[i]]);

function _ps_seg_orient_cell(cell, target_sign, eps=1e-9) =
    let(
        area = _ps_seg_poly_area2(cell[0]),
        same = (abs(area) <= eps) || (area * target_sign > 0)
    )
    same ? cell : [
        _ps_seg_reverse_keep_first(cell[0]),
        _ps_seg_reverse_keep_first(cell[1]),
        _ps_reverse(cell[2]),
        _ps_reverse(cell[3])
    ];

function _ps_seg_point_seg_dist(pt, a, b, eps=1e-12) =
    let(
        ab = [b[0] - a[0], b[1] - a[1]],
        ap = [pt[0] - a[0], pt[1] - a[1]],
        den = ab[0]*ab[0] + ab[1]*ab[1],
        t = (den <= eps * eps) ? 0 : max(0, min(1, (ap[0]*ab[0] + ap[1]*ab[1]) / den)),
        q = [a[0] + t * ab[0], a[1] + t * ab[1]]
    )
    norm([pt[0] - q[0], pt[1] - q[1]]);

function _ps_seg_point_param_on_segment(pt, a, b, eps=1e-9) =
    let(
        dx = b[0] - a[0],
        dy = b[1] - a[1],
        den = dx * dx + dy * dy,
        apx = pt[0] - a[0],
        apy = pt[1] - a[1],
        cross = abs(apx * dy - apy * dx),
        L = sqrt(max(den, 0)),
        param_eps = eps / max(L, eps),
        t = (L <= eps) ? undef : ((apx * dx + apy * dy) / den)
    )
    (is_undef(t) || cross > eps * L || t < -param_eps || t > 1 + param_eps) ? undef : t;

function _ps_seg_point_on_poly_boundary(pt, poly, eps=1e-9) =
    max([
        for (i = [0:1:len(poly)-1])
            let(a = poly[i], b = poly[(i+1)%len(poly)])
            (_ps_seg_point_seg_dist(pt, a, b, eps) <= eps) ? 1 : 0
    ]) == 1;

// Clip one segment into its positive-length intervals strictly inside a face
// cycle. Boundary-only overlap and tangency produce no interval.
function _ps_seg_clip_intersection_t(a, b, c, d, eps=1e-8) =
    let(
        r = b - a,
        s = d - c,
        r_len = norm(r),
        s_len = norm(s),
        den = _ps_seg_cross2(r, s),
        parallel_eps = eps * max(r_len, s_len, eps),
        ta_eps = eps / max(r_len, eps),
        tb_eps = eps / max(s_len, eps),
        qmp = c - a,
        ta = abs(den) <= parallel_eps ? undef : _ps_seg_cross2(qmp, s) / den,
        tb = abs(den) <= parallel_eps ? undef : _ps_seg_cross2(qmp, r) / den
    )
    !is_undef(ta) && !is_undef(tb)
            && ta > ta_eps && ta < 1 - ta_eps
            && tb > tb_eps && tb < 1 - tb_eps
        ? ta
        : undef;

function _ps_seg_clip_to_poly_interior(segment, poly, eps=1e-8) =
    let(
        a = segment[0],
        b = segment[1],
        length = norm(b - a),
        param_eps = eps / max(length, eps),
        cuts = [
            for (i = [0:1:len(poly)-1])
                let(
                    c = poly[i],
                    d = poly[(i + 1) % len(poly)],
                    hit_t = _ps_seg_clip_intersection_t(a, b, c, d, eps),
                    tc = _ps_seg_point_param_on_segment(c, a, b, eps),
                    td = _ps_seg_point_param_on_segment(d, a, b, eps)
                ) each concat(
                    is_undef(hit_t) ? [] : [hit_t],
                    !is_undef(tc) && tc > param_eps && tc < 1 - param_eps ? [tc] : [],
                    !is_undef(td) && td > param_eps && td < 1 - param_eps ? [td] : []
                )
        ],
        ts = _ps_seg_sort_uniq(concat([0, 1], cuts), param_eps)
    )
    length <= eps ? [] : [
        for (i = [0:1:len(ts)-2])
            let(
                t0 = ts[i],
                t1 = ts[i + 1],
                midpoint = _ps_seg_interp2(a, b, (t0 + t1) / 2)
            )
            if (t1 - t0 > param_eps
                    && _ps_seg_point_in_poly_nonzero(midpoint, poly, eps)
                    && !_ps_seg_point_on_poly_boundary(midpoint, poly, eps))
                [_ps_seg_interp2(a, b, t0), _ps_seg_interp2(a, b, t1)]
    ];

// Return robust interior samples for a cycle (works for concave simple
// polygons): try centroid first, then inward-offset probes from each edge
// midpoint. Callers that need a material classification should inspect all
// candidates; the centroid can fall inside a nested hole.
function _ps_seg_cycle_probe_candidates(poly, eps=1e-9) =
    let(
        n = len(poly),
        cx = ps_sum([for (p = poly) p[0]]) / n,
        cy = ps_sum([for (p = poly) p[1]]) / n,
        centroid = [cx, cy],
        area = _ps_seg_poly_area2(poly),
        sgn = (area >= 0) ? 1 : -1,
        xs = [for (p = poly) p[0]],
        ys = [for (p = poly) p[1]],
        diag = norm([max(xs) - min(xs), max(ys) - min(ys)]),
        delta = max(10 * eps, 1e-4 * max(1, diag)),
        edge_probes = [
            for (i = [0:1:n-1])
                let(
                    a = poly[i],
                    b = poly[(i+1)%n],
                    dx = b[0] - a[0],
                    dy = b[1] - a[1],
                    L = norm([dx, dy]),
                    mx = (a[0] + b[0]) / 2,
                    my = (a[1] + b[1]) / 2,
                    nx = (L <= eps) ? 0 : sgn * (-dy) / L,
                    ny = (L <= eps) ? 0 : sgn * ( dx) / L
                )
                [mx + delta * nx, my + delta * ny]
        ],
        cands = concat([centroid], edge_probes),
        idxs = [
            for (i = [0:1:len(cands)-1])
                if (_ps_seg_point_in_poly_evenodd(cands[i], poly, eps) &&
                    !_ps_seg_point_on_poly_boundary(cands[i], poly, 10*eps))
                    i
        ]
    )
    [for (i = idxs) cands[i]];

// Add samples in the gap between a parent cycle and a direct child cycle.
// Fixed inward offsets are unreliable when the child nearly fills the parent.
function _ps_seg_cycle_gap_probe_candidates(parent, child, eps=1e-9) =
    let(
        n = len(parent),
        area = _ps_seg_poly_area2(parent),
        sgn = area >= 0 ? 1 : -1,
        probes = [
            for (i = [0:1:n-1])
                let(
                    a = parent[i],
                    b = parent[(i + 1) % n],
                    delta = b - a,
                    length = norm(delta),
                    midpoint = (a + b) / 2,
                    direction = length <= eps ? undef : sgn * [-delta[1], delta[0]] / length,
                    distances = is_undef(direction) ? [] : [
                        for (j = [0:1:len(child)-1])
                            let(hit = _ps_face_cut_ray_segment_distance(
                                midpoint,
                                direction,
                                child[j],
                                child[(j + 1) % len(child)],
                                eps
                            ))
                            if (!is_undef(hit)) hit
                    ],
                    distance = len(distances) == 0 ? undef : min(distances),
                    probe = is_undef(distance) || distance <= 2 * eps
                        ? undef
                        : midpoint + direction * distance / 2
                )
                if (!is_undef(probe)
                        && _ps_seg_point_in_poly_evenodd(probe, parent, eps)
                        && !_ps_seg_point_in_poly_evenodd(probe, child, eps)
                        && !_ps_seg_point_on_poly_boundary(probe, parent, 10 * eps)
                        && !_ps_seg_point_on_poly_boundary(probe, child, 10 * eps)) probe
        ]
    )
    probes;

// Pick a robust interior sample for a cycle.
function _ps_seg_cycle_probe_point(poly, eps=1e-9) =
    let(
        candidates = _ps_seg_cycle_probe_candidates(poly, eps),
        n = len(poly),
        centroid = [ps_sum([for (p = poly) p[0]]) / n, ps_sum([for (p = poly) p[1]]) / n]
    )
    len(candidates) > 0 ? candidates[0] : centroid;

function _ps_seg_node_kind(node3d, face_pts3d_local, eps=1e-9) =
    max([
        for (p = face_pts3d_local)
            (norm(node3d - p) <= eps) ? 1 : 0
    ]) == 1 ? "source_vertex" : "crossing";

function _ps_seg_arr_input_sign(arr) =
    (_ps_seg_poly_area2(arr[0]) >= 0) ? 1 : -1;

function _ps_seg_keep_arr_cell_with_target(cell, outer2d, target_sign, eps=1e-8) =
    let(
        pts2d = cell[0],
        area_c = cell[4],
        probe = _ps_seg_cycle_probe_point(pts2d, eps),
        cycle_sign_ok = area_c * target_sign > eps,
        in_nonzero = _ps_seg_point_in_poly_nonzero(probe, outer2d, eps)
    )
    in_nonzero && cycle_sign_ok;

function _ps_seg_keep_arr_cell(cell, outer2d, eps=1e-8) =
    _ps_seg_keep_arr_cell_with_target(
        cell,
        outer2d,
        (_ps_seg_poly_area2(outer2d) >= 0) ? 1 : -1,
        eps
    );

function _ps_seg_orient_arr_cell(cell, target_sign, eps=1e-9) =
    let(
        area = cell[4],
        same = (abs(area) <= eps) || (area * target_sign > 0)
    )
    same ? cell : [
        _ps_seg_reverse_keep_first(cell[0]),
        _ps_seg_reverse_keep_first(cell[1]),
        _ps_seg_reverse_keep_first(cell[2]),
        _ps_reverse(cell[3]),
        -area
    ];

function _ps_seg_fill_cell_ids_from_arr_with_target(arr, target_sign, eps=1e-8) =
    let(
        outer2d = arr[0],
        cells = arr[4]
    )
    [
        for (ci = [0:1:len(cells)-1])
            if (_ps_seg_keep_arr_cell_with_target(cells[ci], outer2d, target_sign, eps))
                ci
    ];

function _ps_seg_boundary_loop_count_for_target(arr, filled_cell_ids, target_sign, eps=1e-8) =
    let(
        boundary_occs = _ps_seg_boundary_occurrences(arr, filled_cell_ids, eps, target_sign),
        loops = _ps_seg_extract_boundary_loops(boundary_occs, arr[2])
    )
    len(loops);

// Self-crossing source-loop area can cross zero while the intended atom
// regions remain stable. Prefer the target sign that preserves atomized
// boundary loops; keep the raw input sign on ties for ordinary faces.
function _ps_seg_nonzero_fill_target_sign(arr, eps=1e-8) =
    let(
        default_sign = _ps_seg_arr_input_sign(arr),
        alt_sign = -default_sign,
        default_ids = _ps_seg_fill_cell_ids_from_arr_with_target(arr, default_sign, eps),
        alt_ids = _ps_seg_fill_cell_ids_from_arr_with_target(arr, alt_sign, eps),
        default_loop_count = _ps_seg_boundary_loop_count_for_target(arr, default_ids, default_sign, eps),
        alt_loop_count = _ps_seg_boundary_loop_count_for_target(arr, alt_ids, alt_sign, eps)
    )
    alt_loop_count > default_loop_count ? alt_sign : default_sign;

function _ps_seg_fill_target_sign(arr, eps=1e-8) =
    _ps_seg_nonzero_fill_target_sign(arr, eps);

function _ps_seg_fill_target_sign_for_face_pts(face_pts, eps=1e-8) =
    _ps_seg_fill_target_sign(
        ps_face_arrangement([for (p = face_pts) [p[0], p[1], 0]], eps),
        eps
    );

function _ps_seg_fill_cell_ids_from_arr(arr, eps=1e-8) =
    let(target_sign = _ps_seg_fill_target_sign(arr, eps))
    _ps_seg_fill_cell_ids_from_arr_with_target(arr, target_sign, eps);

function _ps_seg_arr_occurrences(cells, cell_ids, target_sign, eps=1e-9) =
    [
        for (ci = cell_ids)
            let(
                cell = _ps_seg_orient_arr_cell(cells[ci], target_sign, eps),
                node_ids = cell[2],
                span_ids = cell[3],
                m = len(node_ids)
            )
            for (k = [0:1:m-1])
                [span_ids[k], ci, node_ids[k], node_ids[(k+1)%m]]
    ];

function _ps_seg_occ_count_for_span(occs, span_id) =
    len([for (o = occs) if (o[0] == span_id) 1]);

function _ps_seg_other_cell_for_span(occs, span_id, cell_idx) =
    let(
        hits = [for (o = occs) if (o[0] == span_id && o[1] != cell_idx) o[1]]
    )
    (len(hits) == 0) ? undef : hits[0];

function _ps_seg_boundary_occurrences(arr, filled_cell_ids, eps=1e-9, target_sign=undef) =
    let(
        outer2d = arr[0],
        cells = arr[4],
        input_sign = is_undef(target_sign) ? _ps_seg_arr_input_sign(arr) : target_sign,
        filled_occs = _ps_seg_arr_occurrences(cells, filled_cell_ids, input_sign, eps),
        all_occs = _ps_seg_arr_occurrences(cells, [for (i = [0:1:len(cells)-1]) i], input_sign, eps)
    )
    [
        for (o = filled_occs)
            if (_ps_seg_occ_count_for_span(filled_occs, o[0]) == 1)
                [o[0], o[1], o[2], o[3], _ps_seg_other_cell_for_span(all_occs, o[0], o[1])]
    ];

function _ps_seg_next_boundary_occ(boundary_occs, nodes, cur_idx, used=[]) =
    let(
        cur = boundary_occs[cur_idx],
        u = cur[2],
        v = cur[3],
        pu = nodes[u][0],
        pv = nodes[v][0],
        rev_ang = atan2(pu[1] - pv[1], pu[0] - pv[0]),
        outs = [
            for (i = [0:1:len(boundary_occs)-1])
                if (!_ps_list_contains(used, i) && boundary_occs[i][2] == v)
                    i
        ],
        pairs = [
            for (i = outs)
                let(
                    q = nodes[boundary_occs[i][3]][0],
                    ang = atan2(q[1] - pv[1], q[0] - pv[0]),
                    delta_raw = rev_ang - ang,
                    delta = (delta_raw < 0) ? (delta_raw + 360) : delta_raw
                )
                [delta, i]
        ]
    )
    (len(pairs) == 0) ? undef : pairs[_ps_seg_min_pair_idx(pairs)][1];

function _ps_seg_trace_boundary_loop(boundary_occs, nodes, start_idx, cur_idx, acc=[], depth=0) =
    let(
        max_depth = len(boundary_occs) + 2,
        cur = boundary_occs[cur_idx],
        acc2 = concat(acc, [cur_idx]),
        next_idx = _ps_seg_next_boundary_occ(boundary_occs, nodes, cur_idx, acc2)
    )
    (depth > max_depth) ? [] :
    ((cur[3] == boundary_occs[start_idx][2]) && (len(acc) > 0)) ? acc2 :
    is_undef(next_idx) ? [] :
    _ps_seg_trace_boundary_loop(boundary_occs, nodes, start_idx, next_idx, acc2, depth + 1);

function _ps_seg_extract_boundary_loops(boundary_occs, nodes, idx=0, used=[], loops=[]) =
    (idx >= len(boundary_occs)) ? loops :
    _ps_list_contains(used, idx) ? _ps_seg_extract_boundary_loops(boundary_occs, nodes, idx + 1, used, loops) :
    let(
        loop = _ps_seg_trace_boundary_loop(boundary_occs, nodes, idx, idx),
        used2 = concat(used, loop),
        loops2 = (len(loop) == 0) ? loops : concat(loops, [loop])
    )
    _ps_seg_extract_boundary_loops(boundary_occs, nodes, idx + 1, used2, loops2);

function _ps_seg_boundary_span_ts(span, a, b) =
    (a == span[1] && b == span[2]) ? [span[4], span[5]] :
    (a == span[2] && b == span[1]) ? [span[5], span[4]] :
    [span[4], span[5]];

function _ps_seg_boundary_span_adj_face_normal_local(adj_face_idx, poly_faces_idx, poly_verts_local, material_poly_faces_idx=undef) =
    is_undef(adj_face_idx) ? undef :
    let(faces = is_undef(material_poly_faces_idx) ? poly_faces_idx : material_poly_faces_idx)
    ps_face_frame_normal(poly_verts_local, faces[adj_face_idx]);

function _ps_seg_project_to_plane(v, n) =
    v - n * v_dot(v, n);

function _ps_seg_boundary_span_adj_face_dir_span_local(source_ex, ex, ey, ez, adj_face_normal_local, side_sign=1, eps=1e-9) =
    is_undef(adj_face_normal_local) ? undef :
    let(
        _side_sign = assert(side_sign == 1 || side_sign == -1, "boundary span side_sign must be +1 or -1"),
        side_normal = [adj_face_normal_local[0], adj_face_normal_local[1], side_sign * adj_face_normal_local[2]],
        dir0_world = v_norm(v_cross(side_normal, source_ex)),
        dir1_world = v_scale(dir0_world, -1),
        dir_world =
            (norm(dir0_world) <= eps)
                ? undef
                : (v_dot(dir0_world, ez) >= v_dot(dir1_world, ez))
                    ? dir0_world
                    : dir1_world
    )
    is_undef(dir_world) ? undef : [v_dot(dir_world, ex), v_dot(dir_world, ey), v_dot(dir_world, ez)];

function _ps_seg_boundary_span_filled_side(seg2d, filled_cell, eps=1e-9) =
    let(
        probe = is_undef(filled_cell) ? undef : _ps_seg_cycle_probe_point(filled_cell[0], eps),
        orient = is_undef(probe) ? 0 : _ps_seg_orient2(seg2d[0], seg2d[1], probe)
    )
    (orient > eps) ? 1 : (orient < -eps) ? -1 : 0;

// Function: _ps_seg_source_span_is_full()
// Usage:
//   result = _ps_seg_source_span_is_full(t0, t1, eps);
// Description:
//   Test whether a source-edge parameter range covers the whole parent edge.
//   .
//   - Returns: true when the range is effectively `[0, 1]` in either direction
// Arguments:
//   t0 = source-edge parameters
//   t1 = source-edge parameters
//   eps = tolerance
function _ps_seg_source_span_is_full(t0, t1, eps=1e-8) =
    is_undef(t0) || is_undef(t1) ? false :
    abs(min(t0, t1)) <= eps && abs(max(t0, t1) - 1) <= eps;

// Function: _ps_seg_boundary_span_public_kind()
// Usage:
//   result = _ps_seg_boundary_span_public_kind(raw_kind, source_t0, source_t1, eps);
// Description:
//   Convert raw arrangement span kind into public boundary-span lineage.
//   .
//   - Returns: `"source_edge"`, `"source_partial"`, or `"generated_cut"`
// Arguments:
//   raw_kind = `"source"` or future generated tags
//   source_t0 = source-edge range
//   source_t1 = source-edge range
//   eps = tolerance
function _ps_seg_boundary_span_public_kind(raw_kind, source_t0, source_t1, eps=1e-8) =
    (raw_kind == "source")
        ? (_ps_seg_source_span_is_full(source_t0, source_t1, eps) ? "source_edge" : "source_partial")
        : "generated_cut";

// Function: _ps_seg_boundary_span_kind_matches()
// Usage:
//   result = _ps_seg_boundary_span_kind_matches(public_kind, kind);
// Description:
//   Test whether a public boundary-span kind passes a user-facing filter.
//   .
//   - Returns: boolean
// Arguments:
//   public_kind = `"source_edge"`, `"source_partial"`, or `"generated_cut"`
//   kind = `"all"`, `"source"`, `"source_edge"`, `"source_partial"`, `"generated"`, or `"generated_cut"`
function _ps_seg_boundary_span_kind_matches(public_kind, kind="all") =
    let(
        _valid = assert(
            kind == "all" || kind == "source" || kind == "source_edge"
                || kind == "source_partial" || kind == "generated" || kind == "generated_cut",
            "place_on_face_boundary_spans: kind must be \"all\", \"source\", \"source_edge\", \"source_partial\", \"generated\", or \"generated_cut\""
        )
    )
    (kind == "all") ? true :
    (kind == "source") ? (public_kind == "source_edge" || public_kind == "source_partial") :
    (kind == "generated") ? (public_kind != "source_edge") :
    public_kind == kind;

// Function: _ps_face_boundary_span_sites_from_arr()
// Usage:
//   result = _ps_face_boundary_span_sites_from_arr(face_pts3d_local, face_idx, poly_faces_idx, poly_verts_local, face_neighbors_idx, face_dihedrals, arr, bm, eps, material_poly_faces_idx);
// Description:
//   Build internal dihedral-aware boundary-span site records from an existing face arrangement and boundary model.
//   .
//   - Returns: list of named `boundary_span_site` object records
//   .
//   - Limitations/Gotchas: internal helper for `place_on_face_boundary_spans(...)`; `filled_side` is `+1` when the filled region lies on the left side of `seg2d`, `-1` on the right, and `0` only for degenerate/ambiguous cases
// Arguments:
//   face_pts3d_local = loop in face-local 3D
//   face_idx = current face index
//   poly_faces_idx = full poly in current face-local coordinates
//   poly_verts_local = full poly in current face-local coordinates
//   face_neighbors_idx = current face-edge metadata
//   face_dihedrals = current face-edge metadata
//   arr = face arrangement for `face_pts3d_local`
//   bm = boundary model derived from `arr`
//   eps = geometric tolerance
//   material_poly_faces_idx = optional face cycles used for material-side normals
//   side_sign = local material-side orientation; `-1` reflects adjacent normals before recalculating the projection
function _ps_face_boundary_span_sites_from_arr(
    face_pts3d_local, face_idx, poly_faces_idx, poly_verts_local,
    face_neighbors_idx, face_dihedrals, arr, bm, eps=1e-8,
    material_poly_faces_idx=undef, side_sign=1
) =
    let(
        cells = arr[4],
        spans = bm[3]
    )
    [
        for (si = [0:1:len(spans)-1])
            let(
                span = spans[si],
                seg2d = span[0],
                dx = seg2d[1][0] - seg2d[0][0],
                dy = seg2d[1][1] - seg2d[0][1],
                span_len = norm([dx, dy]),
                ex = (span_len <= eps) ? [1, 0, 0] : [dx / span_len, dy / span_len, 0],
                ey = [-ex[1], ex[0], 0],
                ez = [0, 0, 1],
                center = [(seg2d[0][0] + seg2d[1][0]) / 2, (seg2d[0][1] + seg2d[1][1]) / 2, 0],
                source_edge_idx = span[2],
                source_a = is_undef(source_edge_idx) ? undef : face_pts3d_local[source_edge_idx],
                source_b = is_undef(source_edge_idx) ? undef : face_pts3d_local[(source_edge_idx + 1) % len(face_pts3d_local)],
                source_ex_raw = (is_undef(source_a) || is_undef(source_b)) ? undef : (source_b - source_a),
                source_ex_proj = is_undef(source_ex_raw) ? undef : _ps_seg_project_to_plane(source_ex_raw, ez),
                source_ex = (is_undef(source_ex_proj) || norm(source_ex_proj) <= eps)
                    ? ex
                    : v_norm(source_ex_proj),
                filled_cell_idx = span[6],
                other_cell_idx = span[7],
                adj_face_idx =
                    (span[5] == "source" && !is_undef(source_edge_idx) && !is_undef(face_neighbors_idx) && source_edge_idx < len(face_neighbors_idx))
                        ? face_neighbors_idx[source_edge_idx]
                        : undef,
                dihedral =
                    (span[5] == "source" && !is_undef(source_edge_idx) && !is_undef(face_dihedrals) && source_edge_idx < len(face_dihedrals))
                        ? face_dihedrals[source_edge_idx]
                        : undef,
                adj_face_normal_local = _ps_seg_boundary_span_adj_face_normal_local(
                    adj_face_idx,
                    poly_faces_idx,
                    poly_verts_local,
                    material_poly_faces_idx
                ),
                filled_cell = is_undef(filled_cell_idx) ? undef : cells[filled_cell_idx],
                filled_side = _ps_seg_boundary_span_filled_side(seg2d, filled_cell, eps),
                adj_face_dir_span_local = _ps_seg_boundary_span_adj_face_dir_span_local(source_ex, ex, ey, ez, adj_face_normal_local, side_sign, eps),
                public_kind = _ps_seg_boundary_span_public_kind(span[5], span[3], span[4], eps),
                frame = ps_placement_frame(center, ex, ey, ez)
            )
            _ps_boundary_span_site(
                si,
                frame,
                span_len,
                seg2d,
                span[1],
                source_edge_idx,
                span[3],
                span[4],
                span[5],
                filled_cell_idx,
                other_cell_idx,
                adj_face_idx,
                dihedral,
                adj_face_normal_local,
                filled_side,
                adj_face_dir_span_local,
                public_kind
            )
    ];

function _ps_face_boundary_span_sites(face_pts3d_local, face_idx, poly_faces_idx, poly_verts_local, face_neighbors_idx, face_dihedrals, eps=1e-8, material_poly_faces_idx=undef) =
    let(
        arr = ps_face_arrangement(face_pts3d_local, eps),
        bm = _ps_face_boundary_model_from_arr(arr, eps)
    )
    _ps_face_boundary_span_sites_from_arr(
        face_pts3d_local,
        face_idx,
        poly_faces_idx,
        poly_verts_local,
        face_neighbors_idx,
        face_dihedrals,
        arr,
        bm,
        eps,
        material_poly_faces_idx
    );

// Function: ps_face_arrangement()
// Usage:
//   result = ps_face_arrangement(face_pts3d_local, eps);
// Description:
//   Build the planar arrangement induced by one face loop.
//   .
//   - Returns: `[face_pts2d, crossings, nodes, spans, cells]`
//   .
//   - Limitations/Gotchas: cells are all traced simple arrangement cells before any fill-rule filtering; they are not guaranteed convex
// Arguments:
//   face_pts3d_local = loop in face-local 3D
//   eps = relative tolerance for proper boundary crossings, and face-local
//     distance tolerance for merging arrangement nodes
function ps_face_arrangement(face_pts3d_local, eps=1e-8) =
    let(
        n = len(face_pts3d_local),
        face_pts2d = ps_xy(face_pts3d_local)
    )
    (n < 3) ? [face_pts2d, [], [], [], []] :
    let(
        hits = _ps_seg_hits(face_pts3d_local, face_pts2d, eps),
        ts = _ps_seg_edge_ts(face_pts3d_local, hits, eps),
        raw_nodes = [
            for (ei = [0:1:n-1])
                let(
                    a = face_pts3d_local[ei],
                    b = face_pts3d_local[(ei+1)%n],
                    ts_e = ts[ei]
                )
                for (t = ts_e)
                    _ps_seg_interp3(a, b, t)
        ],
        nodes3d = _ps_seg_unique_nodes(raw_nodes, eps),
        segs = _ps_seg_segments_from_ts(face_pts3d_local, ts, nodes3d, eps),
        hedges = concat(
            [
                for (si = [0:1:len(segs)-1])
                    let(s = segs[si])
                    [s[0], s[1], si, s[2], "parent", s[3], s[4]]
            ],
            [
                for (si = [0:1:len(segs)-1])
                    let(s = segs[si])
                    [s[1], s[0], si, s[2], "parent", s[4], s[3]]
            ]
        ),
        input_area = _ps_seg_poly_area2(face_pts2d),
        input_sign = (input_area >= 0) ? 1 : -1,
        cycles = _ps_seg_extract_cycles(nodes3d, hedges, input_sign, 0, undef, [], eps),
        cycles_u = _ps_seg_dedupe_cycles(cycles),
        crossings = [
            for (h = hits)
                let(node_idx = _ps_seg_node_index(nodes3d, h[4], eps))
                [h[0], h[1], h[2], h[3], [h[4][0], h[4][1]], node_idx]
        ],
        nodes = [
            for (p = nodes3d)
                [[p[0], p[1]], _ps_seg_node_kind(p, face_pts3d_local, eps)]
        ],
        spans = [
            for (s = segs)
                [
                    [[nodes3d[s[0]][0], nodes3d[s[0]][1]], [nodes3d[s[1]][0], nodes3d[s[1]][1]]],
                    s[0],
                    s[1],
                    s[2],
                    s[3],
                    s[4],
                    "source"
                ]
        ],
        cells = [
            for (c = cycles_u)
                [c[0], c[1], c[4], c[5], _ps_seg_poly_area2(c[0])]
        ]
    )
    [face_pts2d, crossings, nodes, spans, cells];

// Function: ps_face_boundary_model()
// Usage:
//   result = ps_face_boundary_model(face_pts3d_local, eps);
// Description:
//   Derive the true filled boundary from a face arrangement.
//   .
//   - Returns: `["nonzero", filled_cell_ids, boundary_loops, boundary_spans]`
//   .
//   - Limitations/Gotchas: boundary spans are currently sourced from arrangement spans only; later synthetic/cut spans can build on this record shape
// Arguments:
//   face_pts3d_local = loop in face-local 3D
//   eps = geometric tolerance
function _ps_face_boundary_model_from_arr(arr, eps=1e-8) =
    let(
        nodes = arr[2],
        spans = arr[3],
        target_sign = _ps_seg_fill_target_sign(arr, eps),
        filled_cell_ids = _ps_seg_fill_cell_ids_from_arr_with_target(arr, target_sign, eps),
        boundary_occs = _ps_seg_boundary_occurrences(arr, filled_cell_ids, eps, target_sign),
        occ_loops = _ps_seg_extract_boundary_loops(boundary_occs, nodes),
        loop_offsets = _ps_prefix_offsets([for (loop = occ_loops) len(loop)], [0]),
        boundary_loops = [
            for (li = [0:1:len(occ_loops)-1])
                let(
                    loop = occ_loops[li],
                    start_node_idx = boundary_occs[loop[0]][2],
                    pts2d = concat(
                        [[nodes[start_node_idx][0][0], nodes[start_node_idx][0][1]]],
                        [for (k = [0:1:len(loop)-2])
                            let(end_idx = boundary_occs[loop[k]][3])
                            [nodes[end_idx][0][0], nodes[end_idx][0][1]]
                        ]
                    ),
                    span_ids = [for (k = [0:1:len(loop)-1]) loop_offsets[li] + k]
                )
                [pts2d, span_ids]
        ],
        boundary_spans = [
            for (li = [0:1:len(occ_loops)-1])
                let(loop = occ_loops[li])
                for (k = [0:1:len(loop)-1])
                    let(
                        occ = boundary_occs[loop[k]],
                        span = spans[occ[0]],
                        a = occ[2],
                        b = occ[3],
                        seg2d = [[nodes[a][0][0], nodes[a][0][1]], [nodes[b][0][0], nodes[b][0][1]]],
                        ts = _ps_seg_boundary_span_ts(span, a, b)
                    )
                    [seg2d, li, span[3], ts[0], ts[1], span[6], occ[1], occ[4]]
        ]
    )
    ["nonzero", filled_cell_ids, boundary_loops, boundary_spans];

function ps_face_boundary_model(face_pts3d_local, eps=1e-8) =
    _ps_face_boundary_model_from_arr(ps_face_arrangement(face_pts3d_local, eps), eps);

// Function: ps_face_filled_boundary_source_edges()
// Usage:
//   result = ps_face_filled_boundary_source_edges(face_pts3d_local, eps);
// Description:
//   Group true filled-boundary spans by their original source edge.
//   .
//   - Returns: `[[source_edge_idx, source_seg2d, source_boundary_spans], ...]`
//   .
//   - Limitations/Gotchas: returns only source edges with at least one surviving filled-boundary span
// Arguments:
//   face_pts3d_local = loop in face-local 3D
//   eps = geometric tolerance
function ps_face_filled_boundary_source_edges(face_pts3d_local, eps=1e-8) =
    let(
        n = len(face_pts3d_local),
        arr = ps_face_arrangement(face_pts3d_local, eps),
        cells = arr[4],
        bm = _ps_face_boundary_model_from_arr(arr, eps),
        spans = bm[3]
    )
    [
        for (ei = [0:1:n-1])
            let(
                source_seg2d = [
                    [face_pts3d_local[ei][0], face_pts3d_local[ei][1]],
                    [face_pts3d_local[(ei + 1) % n][0], face_pts3d_local[(ei + 1) % n][1]]
                ],
                source_boundary_spans = [
                    for (si = [0:1:len(spans)-1])
                        let(
                            span = spans[si],
                            filled_cell_idx = span[6],
                            filled_cell = is_undef(filled_cell_idx) ? undef : cells[filled_cell_idx],
                            filled_side = _ps_seg_boundary_span_filled_side(span[0], filled_cell, eps)
                        )
                        if (span[2] == ei)
                            [
                                si,
                                span[0],
                                span[1],
                                span[3],
                                span[4],
                                span[5],
                                filled_cell_idx,
                                span[7],
                                filled_side
                            ]
                ]
            )
            if (len(source_boundary_spans) > 0)
                [ei, source_seg2d, source_boundary_spans]
    ];

// Function: ps_face_segments()
// Usage:
//   result = ps_face_segments(face_pts3d_local, eps);
// Description:
//   Split a face loop into simple face-local cells.
//   .
//   - Returns: `[[seg_pts2d, seg_pts3d_local, seg_parent_edge_ids, seg_edge_kinds], ...]`
//   .
//   - Limitations/Gotchas: self-crossing loops are filled with nonzero winding semantics
// Arguments:
//   face_pts3d_local = loop in face-local 3D
//   eps = geometric tolerance
function ps_face_segments(face_pts3d_local, eps=1e-8) =
    let(
        n = len(face_pts3d_local),
        arr = ps_face_arrangement(face_pts3d_local, eps),
        outer2d = arr[0],
        spans = arr[3],
        cells = arr[4],
        target_sign = _ps_seg_fill_target_sign(arr, eps)
    )
    (n < 3) ? [] :
    let(
        filtered = [
            for (c = cells)
                let(
                    pts2d = c[0],
                    pts3d = c[1],
                    span_ids = c[3],
                    edge_ids = [for (si = span_ids) spans[si][3]],
                    kinds = [for (si = span_ids) spans[si][6]]
                )
                if (_ps_seg_keep_arr_cell_with_target(c, outer2d, target_sign, eps))
                    [pts2d, pts3d, edge_ids, kinds]
        ]
    )
    (len(filtered) == 0)
        ? [[ps_xy(face_pts3d_local), face_pts3d_local, [for (i = [0:1:n-1]) i], [for (_i = [0:1:n-1]) "parent"]]]
        : filtered;

// Function: _ps_seg_first_nonzero_side()
// Usage:
//   result = _ps_seg_first_nonzero_side(sides, i);
// Description:
//   Return the first nonzero side marker from a list.
//   .
//   - Returns: first nonzero value, or `0` if all values are zero
// Arguments:
//   sides = list of signed side values
//   i = scan index
function _ps_seg_first_nonzero_side(sides, i=0) =
    (i >= len(sides)) ? 0 :
    (sides[i] != 0) ? sides[i] :
    _ps_seg_first_nonzero_side(sides, i + 1);

// Module: place_on_face_segments()
// Usage:
//   place_on_face_segments(eps);
// Description:
//   Iterate simple face-local cells for the current placed face.
//   .
//   - Returns: none; exposes `$ps_seg_*` metadata and calls children once per cell
// Arguments:
//   eps = geometric tolerance
module place_on_face_segments(eps=1e-8) {
    face_pts3d_local = is_undef($ps_face_pts3d_local)
        ? [for (p = $ps_face_pts2d) [p[0], p[1], 0]]
        : $ps_face_pts3d_local;
    segs = ps_face_segments(face_pts3d_local, eps);
    for (si = [0:1:len(segs)-1]) {
        s = segs[si];
        $ps_seg_idx = si;
        $ps_seg_count = len(segs);
        $ps_seg_vertex_count = len(s[0]);
        $ps_seg_pts2d = s[0];
        $ps_seg_pts3d_local = s[1];
        $ps_seg_parent_face_edge_idx = s[2];
        $ps_seg_edge_kind = s[3];
        $ps_face_has_segments = len(segs) > 1;
        children();
    }
}
// Module: place_on_face_filled_boundary_source_edges()
// Usage:
//   place_on_face_filled_boundary_source_edges(eps, coords);
// Description:
//   Iterate source edges that contribute to the current face's true filled boundary.
//   .
//   - Returns: none; exposes `$ps_boundary_source_edge_*` metadata and places children in normalized source-edge coords or parent face coords
// Arguments:
//   eps = geometric tolerance
//   coords = `"element"` or `"parent"`
module place_on_face_filled_boundary_source_edges(eps=1e-8, coords="element") {
    assert(!is_undef($ps_face_pts3d_local), "place_on_face_filled_boundary_source_edges: requires place_on_faces context ($ps_face_pts3d_local)");
    assert(coords == "element" || coords == "parent", "place_on_face_filled_boundary_source_edges: coords must be \"element\" or \"parent\"");
    records = ps_face_filled_boundary_source_edges($ps_face_pts3d_local, eps);
    for (ri = [0:1:len(records)-1]) {
        record = records[ri];
        seg2d = record[1];
        dx = seg2d[1][0] - seg2d[0][0];
        dy = seg2d[1][1] - seg2d[0][1];
        source_len = norm([dx, dy]);
        ex_raw = (source_len <= eps) ? [1, 0, 0] : [dx / source_len, dy / source_len, 0];
        ey_raw = [-ex_raw[1], ex_raw[0], 0];
        ez = [0, 0, 1];
        center = [(seg2d[0][0] + seg2d[1][0]) / 2, (seg2d[0][1] + seg2d[1][1]) / 2, 0];
        spans = record[2];
        source_filled_sides = [
            for (s = spans)
                (s[8] == 0) ? 0 : ((s[4] >= s[3]) ? s[8] : -s[8])
        ];
        frame_source_filled_side = _ps_seg_first_nonzero_side(source_filled_sides);
        frame_reversed = frame_source_filled_side > 0;
        ex = frame_reversed ? -ex_raw : ex_raw;
        ey = frame_reversed ? -ey_raw : ey_raw;
        frame_t_ranges = [
            for (s = spans)
                frame_reversed ? [1 - s[3], 1 - s[4]] : [s[3], s[4]]
        ];
        frame_filled_sides = [
            for (side = source_filled_sides)
                frame_reversed ? -side : side
        ];

        $ps_boundary_source_edge_idx = record[0];
        $ps_boundary_source_edge_count = len(records);
        $ps_boundary_source_edge_len = source_len;
        $ps_boundary_source_edge_segment2d_local = seg2d;
        $ps_boundary_source_edge_span_count = len(spans);
        $ps_boundary_source_edge_spans = spans;
        $ps_boundary_source_edge_boundary_span_idxs = [for (s = spans) s[0]];
        $ps_boundary_source_edge_span_segments2d_local = [for (s = spans) s[1]];
        $ps_boundary_source_edge_span_t_ranges = [for (s = spans) [s[3], s[4]]];
        $ps_boundary_source_edge_sides = [for (s = spans) s[8]];
        $ps_boundary_source_edge_frame_reversed = frame_reversed;
        $ps_boundary_source_edge_frame_source_side = frame_source_filled_side;
        $ps_boundary_source_edge_frame_side = (frame_source_filled_side == 0) ? 0 : -1;
        $ps_boundary_source_edge_span_t_ranges_local = frame_t_ranges;
        $ps_boundary_source_edge_span_sides_local = frame_filled_sides;

        if (coords == "element")
            multmatrix(ps_frame_matrix(center, ex, ey, ez))
                children();
        else
            children();
    }
}

// Module: place_on_face_boundary_spans()
// Usage:
//   place_on_face_boundary_spans(eps, coords, kind);
// Description:
//   Iterate dihedral-aware boundary spans for the current placed face.
//   .
//   - Returns: none; exposes `$ps_boundary_span_*` metadata and places children in span coords or parent face coords
// Arguments:
//   eps = geometric tolerance
//   coords = `"element"` or `"parent"`
//   kind = `"all"`, `"source"`, `"source_edge"`, `"source_partial"`, `"generated"`, or `"generated_cut"`
module place_on_face_boundary_spans(eps=1e-8, coords="element", kind="all") {
    assert(!is_undef($ps_face_pts3d_local), "place_on_face_boundary_spans: requires place_on_faces context ($ps_face_pts3d_local)");
    assert(!is_undef($ps_face_idx), "place_on_face_boundary_spans: requires place_on_faces context ($ps_face_idx)");
    assert(!is_undef($ps_poly_faces_idx), "place_on_face_boundary_spans: requires place_on_faces context ($ps_poly_faces_idx)");
    assert(!is_undef($ps_poly_verts_local), "place_on_face_boundary_spans: requires place_on_faces context ($ps_poly_verts_local)");
    assert(!is_undef($ps_face_neighbors_idx), "place_on_face_boundary_spans: requires place_on_faces context ($ps_face_neighbors_idx)");
    assert(!is_undef($ps_face_dihedrals), "place_on_face_boundary_spans: requires place_on_faces context ($ps_face_dihedrals)");
    assert(coords == "element" || coords == "parent", "place_on_face_boundary_spans: coords must be \"element\" or \"parent\"");
    all_sites = _ps_face_boundary_span_sites(
        $ps_face_pts3d_local,
        $ps_face_idx,
        $ps_poly_faces_idx,
        $ps_poly_verts_local,
        $ps_face_neighbors_idx,
        $ps_face_dihedrals,
        eps,
        is_undef(ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context))
            ? undef
            : _ps_enriched_poly_faces_material(
                ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context)
            )
    );
    sites = [
        for (site = all_sites)
            if (_ps_seg_boundary_span_kind_matches(ps_boundary_span_site_kind(site), kind))
                site
    ];
    for (site = sites) {
        $ps_boundary_span_idx = ps_boundary_span_site_idx(site);
        $ps_boundary_span_count = len(sites);
        $ps_boundary_span_total_count = len(all_sites);
        $ps_boundary_span_len = ps_boundary_span_site_len(site);
        $ps_boundary_span_segment2d_local = ps_boundary_span_site_segment2d_local(site);
        $ps_boundary_span_loop_idx = ps_boundary_span_site_loop_idx(site);
        $ps_boundary_span_source_edge_idx = ps_boundary_span_site_source_edge_idx(site);
        $ps_boundary_span_source_t0 = ps_boundary_span_site_source_t0(site);
        $ps_boundary_span_source_t1 = ps_boundary_span_site_source_t1(site);
        $ps_boundary_span_raw_kind = ps_boundary_span_site_raw_kind(site);
        $ps_boundary_span_kind = ps_boundary_span_site_kind(site);
        $ps_boundary_span_is_generated = ps_boundary_span_site_is_generated(site);
        $ps_boundary_span_filled_cell_idx = ps_boundary_span_site_filled_cell_idx(site);
        $ps_boundary_span_other_cell_idx = ps_boundary_span_site_other_cell_idx(site);
        $ps_boundary_span_adj_face_idx = ps_boundary_span_site_adj_face_idx(site);
        $ps_boundary_span_dihedral = ps_boundary_span_site_dihedral(site);
        $ps_boundary_span_adj_face_normal_local = ps_boundary_span_site_adj_face_normal_local(site);
        $ps_boundary_span_filled_side = ps_boundary_span_site_filled_side(site);
        $ps_boundary_span_adj_face_dir_span_local = ps_boundary_span_site_adj_face_dir_span_local(site);

        if (coords == "element")
            multmatrix(ps_placement_frame_matrix(ps_boundary_span_site_frame(site)))
                children();
        else
            children();
    }
}

// Module: ps_polygon()
// Usage:
//   ps_polygon(points, eps);
// Description:
//   Render a safe 2D polygon fill for concave or self-intersecting loops.
//   .
//   - Returns: none; emits 2D filled geometry via the segmented cells
//   .
//   - Limitations/Gotchas: intended as a drop-in replacement for raw `polygon(points=...)` when backend behavior on crossing loops is unreliable
// Arguments:
//   points = 2D loop
//   eps = geometric tolerance
module ps_polygon(points, eps=1e-8) {
    assert(!is_undef(points), "ps_polygon: points must be defined");
    assert(len(points) >= 3, "ps_polygon: need at least 3 points");
    pts3d = [for (p = points) [p[0], p[1], 0]];
    segs = ps_face_segments(pts3d, eps);
    union() {
        for (s = segs)
            polygon(points = s[0]);
    }
}


function _ps_seg_close2(a, b, eps=1e-8) =
    norm([a[0] - b[0], a[1] - b[1]]) <= eps;

function _ps_seg2_eq(s0, s1, eps=1e-8) =
    (_ps_seg_close2(s0[0], s1[0], eps) && _ps_seg_close2(s0[1], s1[1], eps)) ||
    (_ps_seg_close2(s0[0], s1[1], eps) && _ps_seg_close2(s0[1], s1[0], eps));

function _ps_seg_dedupe_segments(segs, eps=1e-8, i=0, acc=[]) =
    (i >= len(segs)) ? acc :
    let(
        s = segs[i],
        hit = len([for (a = acc) if (_ps_seg2_eq(a, s, eps)) 1]) > 0,
        acc2 = hit ? acc : concat(acc, [s])
    )
    _ps_seg_dedupe_segments(segs, eps, i + 1, acc2);

function _ps_seg_is_parent_edge(seg2d, face_pts2d, eps=1e-8) =
    let(
        p = seg2d[0],
        q = seg2d[1],
        n = len(face_pts2d)
    )
    max([
        for (i = [0:1:n-1])
            let(
                a = face_pts2d[i],
                b = face_pts2d[(i+1)%n],
                dx = b[0] - a[0],
                dy = b[1] - a[1],
                L = sqrt(dx*dx + dy*dy),
                ux = (L <= eps) ? 0 : dx / L,
                uy = (L <= eps) ? 0 : dy / L,
                // Signed area (2D cross) against parent edge line.
                cp = abs((p[0]-a[0]) * dy - (p[1]-a[1]) * dx),
                cq = abs((q[0]-a[0]) * dy - (q[1]-a[1]) * dx),
                colinear = (L > eps) && (cp <= eps * max(1, L)) && (cq <= eps * max(1, L)),
                tp = (p[0]-a[0]) * ux + (p[1]-a[1]) * uy,
                tq = (q[0]-a[0]) * ux + (q[1]-a[1]) * uy,
                s0 = min(tp, tq),
                s1 = max(tp, tq),
                ov0 = max(0, s0),
                ov1 = min(L, s1),
                overlaps = (ov1 - ov0) > eps
            )
            (colinear && overlaps) ? 1 : 0
    ]) == 1;

function _ps_seg_orient2(a, b, c) =
    _ps_seg_cross2([b[0] - a[0], b[1] - a[1]], [c[0] - a[0], c[1] - a[1]]);

function _ps_seg_point_in_tri2(p, a, b, c, eps=1e-9) =
    let(
        o0 = _ps_seg_orient2(a, b, p),
        o1 = _ps_seg_orient2(b, c, p),
        o2 = _ps_seg_orient2(c, a, p),
        has_neg = (o0 < -eps) || (o1 < -eps) || (o2 < -eps),
        has_pos = (o0 > eps) || (o1 > eps) || (o2 > eps)
    )
    !(has_neg && has_pos);

function _ps_seg_is_ear(idxs, i, pts2d, sign, eps=1e-9) =
    let(
        m = len(idxs),
        ip = (i - 1 + m) % m,
        in = (i + 1) % m,
        a = pts2d[idxs[ip]],
        b = pts2d[idxs[i]],
        c = pts2d[idxs[in]],
        convex = (sign * _ps_seg_orient2(a, b, c)) > eps,
        inside = len([
            for (j = [0:1:m-1])
                if (j != ip && j != i && j != in)
                    let(p = pts2d[idxs[j]])
                    if (_ps_seg_point_in_tri2(p, a, b, c, eps)) 1
        ]) > 0
    )
    convex && !inside;

function _ps_seg_ear_tris(idxs, pts2d, sign, eps=1e-9, guard=0) =
    let(m = len(idxs))
    (m < 3) ? [] :
    (m == 3) ? [[idxs[0], idxs[1], idxs[2]]] :
    (guard > max(64, m * m))
        ? [for (k = [1:1:m-2]) [idxs[0], idxs[k], idxs[k+1]]]
        : let(
            ear_pos = [for (i = [0:1:m-1]) if (_ps_seg_is_ear(idxs, i, pts2d, sign, eps)) i]
        )
        (len(ear_pos) == 0)
            ? [for (k = [1:1:m-2]) [idxs[0], idxs[k], idxs[k+1]]]
            : let(
                i0 = ear_pos[0],
                tri = [idxs[(i0 - 1 + m) % m], idxs[i0], idxs[(i0 + 1) % m]],
                idxs2 = _ps_seg_remove_at(idxs, i0)
            )
            concat([tri], _ps_seg_ear_tris(idxs2, pts2d, sign, eps, guard + 1));

function _ps_seg_triangulate_simple_poly_idx(pts2d, eps=1e-9) =
    let(
        n = len(pts2d),
        idxs = [for (i = [0:1:n-1]) i],
        area = _ps_seg_poly_area2(pts2d),
        sign = (area >= 0) ? 1 : -1
    )
    (n < 3) ? [] : _ps_seg_ear_tris(idxs, pts2d, sign, eps, 0);

// Triangulate a face in face-local coordinates.
// Unlike a simple fan, this path handles concave/self-intersecting loops by:
// 1) splitting into simple segments via ps_face_segments(...),
// 2) ear-clipping each simple segment.
function _ps_seg_face_tris3(face_idx_loop, poly_verts_local, eps=1e-8) =
    let(
        face_pts3d = [for (vi = face_idx_loop) poly_verts_local[vi]],
        segs = ps_face_segments(face_pts3d, eps)
    )
    [
        for (s = segs)
            let(
                pts2d = s[0],
                pts3d = s[1],
                tris_idx = _ps_seg_triangulate_simple_poly_idx(pts2d, eps)
            )
            for (t = tris_idx)
                [pts3d[t[0]], pts3d[t[1]], pts3d[t[2]]]
    ];

function _ps_seg_unique_pts3(raw_pts, eps=1e-8, i=0, acc=[]) =
    (i >= len(raw_pts)) ? acc :
    let(
        p = raw_pts[i],
        hit = len([for (q = acc) if (norm(p - q) <= eps) 1]) > 0,
        acc2 = hit ? acc : concat(acc, [p])
    )
    _ps_seg_unique_pts3(raw_pts, eps, i + 1, acc2);

function _ps_seg_max_pair_idx(pairs, idx=0, best=0) =
    (idx >= len(pairs)) ? best :
    _ps_seg_max_pair_idx(pairs, idx + 1, (pairs[idx][0] > pairs[best][0]) ? idx : best);

function _ps_seg_farthest_pair(pts) =
    (len(pts) < 2) ? undef :
    (len(pts) == 2) ? [pts[0], pts[1]] :
    let(
        pairs = [
            for (i = [0:1:len(pts)-1])
                for (j = [i+1:1:len(pts)-1])
                    [norm(pts[i] - pts[j]), pts[i], pts[j]]
        ],
        p = pairs[_ps_seg_max_pair_idx(pairs)]
    )
    [p[1], p[2]];

function _ps_seg_plane_edge_hit(a, b, eps=1e-8) =
    let(
        za = a[2],
        zb = b[2],
        den = za - zb
    )
    (abs(za) <= eps && abs(zb) <= eps) ? undef :
    ((za > eps && zb > eps) || (za < -eps && zb < -eps)) ? undef :
    (abs(den) <= eps) ? undef :
    let(
        t = za / den,
        p = a + (b - a) * t
    )
    (t < -eps || t > 1 + eps) ? undef : p;

function _ps_seg_interp2(a, b, t) =
    [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];

function _ps_seg_source_segments2d(poly2d, cut_segs2d) =
    concat(
        [
            for (i = [0:1:len(poly2d)-1])
                [poly2d[i], poly2d[(i+1)%len(poly2d)], true, i]
        ],
        [
            for (i = [0:1:len(cut_segs2d)-1])
                [cut_segs2d[i][0], cut_segs2d[i][1], false, i]
        ]
    );

function _ps_seg_hits_on_segments2d(src_segs, eps=1e-9) =
    [
        for (i = [0:1:len(src_segs)-1])
            for (j = [i+1:1:len(src_segs)-1])
                let(
                    s0 = src_segs[i],
                    s1 = src_segs[j],
                    a0 = s0[0], b0 = s0[1],
                    a1 = s1[0], b1 = s1[1],
                    hit = _ps_seg_proper_intersection(
                        [a0[0], a0[1], 0], [b0[0], b0[1], 0],
                        [a1[0], a1[1], 0], [b1[0], b1[1], 0],
                        eps
                    ),
                    t_a0_on_1 = _ps_seg_point_param_on_segment(a0, a1, b1, eps),
                    t_b0_on_1 = _ps_seg_point_param_on_segment(b0, a1, b1, eps),
                    t_a1_on_0 = _ps_seg_point_param_on_segment(a1, a0, b0, eps),
                    t_b1_on_0 = _ps_seg_point_param_on_segment(b1, a0, b0, eps)
                ) each concat(
                    !is_undef(hit) ? [[i, hit[0], j, hit[1], hit[2]]] : [],
                    (!is_undef(t_a0_on_1) && t_a0_on_1 > eps && t_a0_on_1 < 1 - eps) ? [[i, 0, j, t_a0_on_1, [a0[0], a0[1], 0]]] : [],
                    (!is_undef(t_b0_on_1) && t_b0_on_1 > eps && t_b0_on_1 < 1 - eps) ? [[i, 1, j, t_b0_on_1, [b0[0], b0[1], 0]]] : [],
                    (!is_undef(t_a1_on_0) && t_a1_on_0 > eps && t_a1_on_0 < 1 - eps) ? [[i, t_a1_on_0, j, 0, [a1[0], a1[1], 0]]] : [],
                    (!is_undef(t_b1_on_0) && t_b1_on_0 > eps && t_b1_on_0 < 1 - eps) ? [[i, t_b1_on_0, j, 1, [b1[0], b1[1], 0]]] : []
                )
    ];

function _ps_seg_src_ts(src_segs, hits, eps=1e-9) =
    [
        for (i = [0:1:len(src_segs)-1])
            _ps_seg_sort_uniq(
                concat(
                    [0, 1],
                    [for (h = hits) if (h[0] == i) h[1]],
                    [for (h = hits) if (h[2] == i) h[3]]
                ),
                eps
            )
    ];

function _ps_seg_nodes_from_src(src_segs, src_ts) =
    [
        for (si = [0:1:len(src_segs)-1])
            let(
                a = src_segs[si][0],
                b = src_segs[si][1],
                ts = src_ts[si]
            )
            for (t = ts)
                [_ps_seg_interp2(a, b, t)[0], _ps_seg_interp2(a, b, t)[1], 0]
    ];

function _ps_seg_subsegments_from_src(src_segs, src_ts, nodes, eps=1e-9) =
    [
        for (si = [0:1:len(src_segs)-1])
            let(
                s = src_segs[si],
                a = s[0],
                b = s[1],
                ts = src_ts[si]
            )
            for (k = [0:1:len(ts)-2])
                let(
                    t0 = ts[k],
                    t1 = ts[k+1],
                    p0 = [_ps_seg_interp2(a, b, t0)[0], _ps_seg_interp2(a, b, t0)[1], 0],
                    p1 = [_ps_seg_interp2(a, b, t1)[0], _ps_seg_interp2(a, b, t1)[1], 0],
                    u = _ps_seg_node_index(nodes, p0, eps),
                    v = _ps_seg_node_index(nodes, p1, eps)
                )
                if (!is_undef(u) && !is_undef(v) && u != v && (t1 - t0) > eps)
                    [u, v, si, s[2], s[3], t0, t1]
    ];

function _ps_seg_split_simple_loop(poly2d, cut_segs2d, eps=1e-8, bounded_cycle_sign=undef) =
    (len(poly2d) < 3) ? [] :
    let(
        src = _ps_seg_source_segments2d(poly2d, cut_segs2d),
        hits = _ps_seg_hits_on_segments2d(src, eps),
        src_ts = _ps_seg_src_ts(src, hits, eps),
        nodes = _ps_seg_unique_nodes(_ps_seg_nodes_from_src(src, src_ts), eps),
        segs = _ps_seg_subsegments_from_src(src, src_ts, nodes, eps),
        hedges = concat(
            [for (si = [0:1:len(segs)-1]) let(s = segs[si]) [s[0], s[1], si, s[4], s[3] ? "parent" : "cut", s[5], s[6]]],
            [for (si = [0:1:len(segs)-1]) let(s = segs[si]) [s[1], s[0], si, s[4], s[3] ? "parent" : "cut", s[6], s[5]]]
        ),
        input_area = _ps_seg_poly_area2(poly2d),
        input_sign = (input_area >= 0) ? 1 : -1,
        cycles = _ps_seg_extract_cycles(nodes, hedges, input_sign, 0, undef, [], eps),
        // An isolated contour traces in both directions. Keep its bounded
        // cycle before deduplication when building a containment hierarchy.
        cycles_u = _ps_seg_dedupe_cycles(is_undef(bounded_cycle_sign) ? cycles : concat(
            [for (c = cycles) if (_ps_seg_poly_area2(c[0]) * bounded_cycle_sign > 0) c],
            [for (c = cycles) if (_ps_seg_poly_area2(c[0]) * bounded_cycle_sign <= 0) c]
        )),
        filtered = [
            for (c = cycles_u)
                let(
                    pts2d = c[0],
                    pts3d = c[1],
                    edge_ids = c[2],
                    kinds = c[3],
                    probe = _ps_seg_cycle_probe_point(pts2d, eps),
                    inside = _ps_seg_point_in_poly_evenodd(probe, poly2d, eps),
                    // A foreign closed cycle can surround the whole face and
                    // have its interior probe inside the face by coincidence.
                    within_face = is_undef(bounded_cycle_sign) || len([
                        for (p = pts2d)
                            if (!_ps_seg_point_on_poly_boundary(p, poly2d, eps)
                                && !_ps_seg_point_in_poly_evenodd(p, poly2d, eps)) 1
                    ]) == 0
                )
                if (inside && within_face) [pts2d, pts3d, edge_ids, kinds]
        ]
    )
    (len(filtered) == 0) ? [[poly2d, [for (p = poly2d) [p[0], p[1], 0]], [for (i = [0:1:len(poly2d)-1]) i], [for (_i = [0:1:len(poly2d)-1]) "parent"]]] : filtered;

function _ps_seg_tri_z_at_xy(pt2d, tri, eps=1e-9) =
    let(
        a = tri[0],
        b = tri[1],
        c = tri[2],
        ax = a[0], ay = a[1], az = a[2],
        bx = b[0], by = b[1], bz = b[2],
        cx = c[0], cy = c[1], cz = c[2],
        px = pt2d[0], py = pt2d[1],
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
    )
    (abs(den) <= eps) ? undef :
    let(
        u = ((by - cy) * (px - cx) + (cx - bx) * (py - cy)) / den,
        v = ((cy - ay) * (px - cx) + (ax - cx) * (py - cy)) / den,
        w = 1 - u - v
    )
    ((u < -eps) || (v < -eps) || (w < -eps)) ? undef : (u * az + v * bz + w * cz);

function _ps_seg_pt_occluded(pt2d, face_idx, poly_faces_idx, poly_verts_local, eps=1e-8) =
    len([
        for (fj = [0:1:len(poly_faces_idx)-1])
            if (fj != face_idx)
                let(
                    tris3 = _ps_seg_face_tris3(poly_faces_idx[fj], poly_verts_local, eps)
                )
                for (tri = tris3)
                    let(z = _ps_seg_tri_z_at_xy(pt2d, tri, eps))
                    if (!is_undef(z) && z > eps) 1
    ]) > 0;

function _ps_seg_tri_plane_segment(a, b, c, eps=1e-8) =
    let(
        raw_pts = [
            for (p = [
                _ps_seg_plane_edge_hit(a, b, eps),
                _ps_seg_plane_edge_hit(b, c, eps),
                _ps_seg_plane_edge_hit(c, a, eps)
            ])
                if (!is_undef(p)) p
        ],
        pts = _ps_seg_unique_pts3(raw_pts, eps),
        pair = _ps_seg_farthest_pair(pts)
    )
    (is_undef(pair)) ? undef :
    [[pair[0][0], pair[0][1]], [pair[1][0], pair[1][1]]];

function _ps_seg_cut_dihed_from_tri(tri, eps=1e-9) =
    let(
        a = tri[0],
        b = tri[1],
        c = tri[2],
        n = v_norm(v_cross(b - a, c - a)),
        nz = min(1, max(-1, abs(n[2])))
    )
    180 - acos(nz);

function _ps_seg_cut_entries_dedupe(entries, eps=1e-8, i=0, acc=[]) =
    (i >= len(entries)) ? acc :
    let(
        e = entries[i],
        hit = len([for (a = acc) if (a[1] == e[1] && _ps_seg2_eq(a[0], e[0], eps)) 1]) > 0,
        acc2 = hit ? acc : concat(acc, [e])
    )
    _ps_seg_cut_entries_dedupe(entries, eps, i + 1, acc2);

function _ps_seg_collinear_touching(s0, s1, eps=1e-8) =
    let(
        a = s0[0],
        b = s0[1],
        d = b - a,
        len_d = norm(d),
        tol = eps * max([1, len_d]),
        cross0 = abs(_ps_seg_cross2(d, s1[0] - a)),
        cross1 = abs(_ps_seg_cross2(d, s1[1] - a)),
        t0 = len_d <= eps ? 0 : v_dot(s1[0] - a, d) / (len_d * len_d),
        t1 = len_d <= eps ? 0 : v_dot(s1[1] - a, d) / (len_d * len_d),
        s0_min = 0,
        s0_max = 1,
        s1_min = min(t0, t1),
        s1_max = max(t0, t1),
        touches = abs(s1_min - s0_max) <= eps || abs(s1_max - s0_min) <= eps
    )
    len_d > eps
        && cross0 <= tol
        && cross1 <= tol
        && touches;

function _ps_seg_merge_collinear(s0, s1, eps=1e-8) =
    _ps_seg_collinear_touching(s0, s1, eps)
        ? _ps_seg_farthest_pair(concat(s0, s1))
        : undef;

function _ps_seg_merge_entry_into_acc(entry, acc, eps=1e-8, target_component=undef, component_ids=undef, i=0) =
    (i >= len(acc))
        ? concat(acc, [entry])
        : let(
            current = acc[i],
            same_component = is_undef(component_ids)
                || component_ids[entry[1]] == target_component,
            merged = same_component && current[1] == entry[1]
                ? _ps_seg_merge_collinear(current[0], entry[0], eps)
                : undef
        )
        !is_undef(merged)
            ? [
                for (j = [0:1:len(acc)-1])
                    j == i ? [merged, current[1], current[2]] : acc[j]
            ]
            : _ps_seg_merge_entry_into_acc(entry, acc, eps, target_component, component_ids, i + 1);

function _ps_seg_merge_collinear_entries(entries, eps=1e-8, target_component=undef, component_ids=undef, i=0, acc=[]) =
    (i >= len(entries))
        ? acc
        : _ps_seg_merge_collinear_entries(
            entries,
            eps,
            target_component,
            component_ids,
            i + 1,
            _ps_seg_merge_entry_into_acc(entries[i], acc, eps, target_component, component_ids)
        );

// Derive the uniform placement scale from the longest corresponding source
// face edge.  The first edge may be a tiny or collinear edge, so it must not
// determine whether scale can be recovered.
function _ps_face_geom_placement_scale(source_verts, source_face, local_verts, local_face) =
    let(
        n = min([len(source_face), len(local_face)]),
        source_lens = (n == 0)
            ? []
            : [
                for (k = [0:1:n-1])
                    norm(source_verts[source_face[(k + 1) % len(source_face)]] - source_verts[source_face[k]])
            ],
        usable = len(source_lens) == 0
            ? []
            : [for (k = [0:1:len(source_lens)-1]) if (source_lens[k] > 0) k]
    )
    len(usable) == 0
        ? 1
        : let(
            longest = max([for (k = usable) source_lens[k]]),
            k = [for (i = usable) if (source_lens[i] == longest) i][0]
        )
        norm(local_verts[local_face[(k + 1) % len(local_face)]] - local_verts[local_face[k]]) / source_lens[k];

function _ps_face_geom_intrinsic_eps(eps, scale) =
    eps / max([1e-15, abs(scale)]);

// Function: _ps_enriched_poly_crossing_events()
// Usage:
//   result = _ps_enriched_poly_crossing_events(enriched, target_face_idxs, eps);
// Description:
//   Derive neutral geometric face-crossing events for an enriched-poly
//   snapshot.  Events are retained in the intrinsic target-face frame and
//   carry no segmentation, support, or proxy policy.
//   .
//   - Returns: raw enriched-poly crossing-event records
// Arguments:
//   enriched = enriched-poly snapshot
//   target_face_idxs = optional target face index filter
//   eps = geometric tolerance
//   frame_eps = placement-frame degeneracy tolerance
function _ps_enriched_poly_crossing_events(enriched, target_face_idxs=undef, eps=1e-8, frame_eps=1e-12) =
    let(
        verts = _ps_enriched_poly_verts(enriched),
        faces0 = _ps_enriched_poly_faces_oriented(enriched),
        faces = is_undef(faces0) ? _ps_enriched_poly_faces(enriched) : faces0,
        component_ids = _ps_enriched_poly_face_topology_component_ids(enriched)
    )
    [
        for (fi = [0:1:len(faces)-1])
            if (is_undef(target_face_idxs) || _ps_list_contains(target_face_idxs, fi))
            let(
                f = faces[fi],
                frame = ps_face_frame(verts, f, frame_eps),
                center = ps_placement_frame_center(frame),
                ex = ps_placement_frame_ex(frame),
                ey = ps_placement_frame_ey(frame),
                ez = ps_placement_frame_ez(frame),
                verts_local = [
                    for (p = verts)
                        let(d = p - center)
                            [v_dot(d, ex), v_dot(d, ey), v_dot(d, ez)]
                ],
                face_pts2d = [for (vi = f) [verts_local[vi][0], verts_local[vi][1]]],
                entries = _ps_face_geom_cut_entries_from_geometry(
                    face_pts2d,
                    fi,
                    faces,
                    verts_local,
                    eps,
                    false,
                    component_ids
                )
            )
            for (entry = entries)
                object(
                    record_kind="face_crossing_event",
                    target_face_idx=fi,
                    foreign_face_idx=entry[1],
                    segment2d_intrinsic=entry[0],
                    dihedral=entry[2],
                    confidence="exact",
                    target_component_id=is_undef(component_ids) ? undef : component_ids[fi],
                    foreign_component_id=is_undef(component_ids) ? undef : component_ids[entry[1]]
                )
    ];

// Function: _ps_enriched_poly_with_face_crossings()
// Usage:
//   result = _ps_enriched_poly_with_face_crossings(enriched, face_idx, eps);
// Description:
//   Lazily attach the cached crossing events needed by one target face.  The
//   ordinary placement path therefore retains the cheap intrinsic snapshot;
//   seam and cut consumers pay for crossing analysis only when they request it.
// Arguments:
//   enriched = enriched-poly snapshot
//   face_idx = target face index
//   eps = geometric tolerance
//   scale = target-local placement scale relative to intrinsic coordinates
function _ps_enriched_poly_with_face_crossings(enriched, face_idx, eps=1e-8, scale=1) =
    let(
        scope = is_undef(enriched) ? undef : _ps_enriched_poly_crossing_face_idxs(enriched),
        source_eps = _ps_face_geom_intrinsic_eps(eps, scale),
        source_frame_eps = _ps_face_geom_intrinsic_eps(1e-12, scale),
        cached_eps = is_undef(enriched) ? undef : _ps_enriched_poly_crossing_eps(enriched),
        cached_frame_eps = is_undef(enriched) ? undef : _ps_enriched_poly_crossing_frame_eps(enriched),
        eps_match = !is_undef(cached_eps)
            && abs(cached_eps - source_eps) <= 1e-15 * max([1, abs(cached_eps), abs(source_eps)]),
        frame_eps_match = !is_undef(cached_frame_eps)
            && abs(cached_frame_eps - source_frame_eps) <= 1e-15 * max([1, abs(cached_frame_eps), abs(source_frame_eps)]),
        needs_events = is_undef(enriched)
            ? false
            : is_undef(_ps_enriched_poly_crossings(enriched))
                || (!is_undef(scope) && !_ps_list_contains(scope, face_idx))
                || !eps_match
                || !frame_eps_match
    )
    is_undef(enriched)
        ? undef
        : needs_events
        ? _ps_enriched_poly_with_crossings(
            enriched,
            _ps_enriched_poly_crossing_events(enriched, [face_idx], source_eps, source_frame_eps),
            [face_idx],
            source_eps,
            source_frame_eps
        )
        : enriched;

// Function: _ps_face_geom_cut_entries_from_enriched()
// Usage:
//   result = _ps_face_geom_cut_entries_from_enriched(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, enriched, eps, filter_parent);
// Description:
//   Project cached intrinsic crossing events into the current target-local
//   face frame.  The target-local frame differs only by the placement scale
//   and the later z translation, so the cached XY segments scale directly.
// Arguments:
//   face_pts2d = current face loop
//   face_idx = current face index
//   poly_faces_idx = full poly face loops
//   poly_verts_local = full poly vertices in target-local coordinates
//   enriched = enriched-poly snapshot containing crossing events
//   eps = tolerance
//   filter_parent = drop cuts coincident with parent edges
function _ps_face_geom_cut_entries_from_enriched(
    face_pts2d,
    face_idx,
    poly_faces_idx,
    poly_verts_local,
    enriched,
    eps=1e-8,
    filter_parent=true
) =
    let(
        source_verts = _ps_enriched_poly_verts(enriched),
        source_faces0 = _ps_enriched_poly_faces_oriented(enriched),
        source_faces = is_undef(source_faces0) ? _ps_enriched_poly_faces(enriched) : source_faces0,
        source_face = source_faces[face_idx],
        local_face = poly_faces_idx[face_idx],
        scale = _ps_face_geom_placement_scale(source_verts, source_face, poly_verts_local, local_face),
        source_eps = _ps_face_geom_intrinsic_eps(eps, scale),
        source_frame_eps = _ps_face_geom_intrinsic_eps(1e-12, scale),
        crossing_face_idxs = _ps_enriched_poly_crossing_face_idxs(enriched),
        cached_eps = _ps_enriched_poly_crossing_eps(enriched),
        cached_frame_eps = _ps_enriched_poly_crossing_frame_eps(enriched),
        eps_match = !is_undef(cached_eps)
            && abs(cached_eps - source_eps) <= 1e-15 * max([1, abs(cached_eps), abs(source_eps)]),
        frame_eps_match = !is_undef(cached_frame_eps)
            && abs(cached_frame_eps - source_frame_eps) <= 1e-15 * max([1, abs(cached_frame_eps), abs(source_frame_eps)]),
        has_events = !is_undef(_ps_enriched_poly_crossings(enriched))
            && (is_undef(crossing_face_idxs) || _ps_list_contains(crossing_face_idxs, face_idx))
            && eps_match
            && frame_eps_match,
        events = !has_events
            ? _ps_enriched_poly_crossing_events(enriched, [face_idx], source_eps, source_frame_eps)
            : _ps_enriched_poly_crossings(enriched),
        raw = [
            for (event = events)
                if (_ps_enriched_poly_crossing_target_face_idx(event) == face_idx)
                    [
                        [
                            _ps_enriched_poly_crossing_segment2d(event)[0] * scale,
                            _ps_enriched_poly_crossing_segment2d(event)[1] * scale
                        ],
                        _ps_enriched_poly_crossing_foreign_face_idx(event),
                        _ps_enriched_poly_crossing_dihedral(event)
                    ]
        ],
        out = [
            for (entry = raw)
                if (!(filter_parent && _ps_seg_is_parent_edge(entry[0], face_pts2d, eps)))
                    entry
        ]
    )
    out;

// Function: _ps_face_geom_cut_entries_from_geometry()
// Usage:
//   result = _ps_face_geom_cut_entries_from_geometry(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent);
// Description:
//   Derive geometry cut entries where other faces cross the current face plane.
//   .
//   - Returns: `[[seg2d, cutter_face_idx, cut_dihed], ...]`
// Arguments:
//   face_pts2d = current face loop
//   face_idx = current face index
//   poly_faces_idx = full poly in current face-local coordinates
//   poly_verts_local = full poly in current face-local coordinates
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
function _ps_face_geom_cut_entries_from_geometry(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps=1e-8, filter_parent=true, topology_component_ids=undef) =
    (is_undef(face_pts2d) || is_undef(poly_faces_idx) || is_undef(poly_verts_local)) ? [] :
    let(
        raw = [
            for (fj = [0:1:len(poly_faces_idx)-1])
                if (fj != face_idx)
                    let(
                        f = poly_faces_idx[fj],
                        tris3 = _ps_seg_face_tris3(f, poly_verts_local, eps)
                    )
                    for (tri = tris3)
                        let(
                            seg = _ps_seg_tri_plane_segment(tri[0], tri[1], tri[2], eps),
                            dihed = _ps_seg_cut_dihed_from_tri(tri, eps)
                        )
                        if (!is_undef(seg) && norm([seg[1][0]-seg[0][0], seg[1][1]-seg[0][1]]) > eps)
                            [seg, fj, dihed]
        ],
        // A planar foreign quad is triangulated for general face handling,
        // but its two triangle-plane fragments are one source-face crossing.
        // Merge only collinear, touching fragments from the same source face;
        // distinct cuts and cuts from distinct faces remain separate.
        target_component = is_undef(topology_component_ids) ? undef : topology_component_ids[face_idx],
        merged = _ps_seg_merge_collinear_entries(raw, eps, target_component, topology_component_ids),
        uniq = _ps_seg_cut_entries_dedupe(merged, eps),
        out = [
            for (e = uniq)
                if (!(filter_parent && _ps_seg_is_parent_edge(e[0], face_pts2d, eps)))
                    e
        ]
    )
    out;

// Function: ps_face_geom_cut_entries()
// Usage:
//   result = ps_face_geom_cut_entries(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched);
// Description:
//   Return face-plane crossing entries, using cached enriched-poly crossing
//   events when supplied and retaining the direct geometry path otherwise.
//   .
//   - Returns: `[[seg2d, cutter_face_idx, cut_dihed], ...]`
// Arguments:
//   face_pts2d = current face loop
//   face_idx = current face index
//   poly_faces_idx = full poly in current face-local coordinates
//   poly_verts_local = full poly in current face-local coordinates
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
//   enriched = optional enriched-poly snapshot with cached crossing events
function ps_face_geom_cut_entries(
    face_pts2d,
    face_idx,
    poly_faces_idx,
    poly_verts_local,
    eps=1e-8,
    filter_parent=true,
    enriched=undef
) =
    is_undef(enriched)
        ? _ps_face_geom_cut_entries_from_geometry(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent)
        : _ps_face_geom_cut_entries_from_enriched(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, enriched, eps, filter_parent);

// Function: ps_face_foreign_intrusion_records()
// Usage:
//   result = ps_face_foreign_intrusion_records(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched);
// Description:
//   Derive exact foreign intrusion records for the current face plane.
//   .
//   - Returns: `[[record_kind, target_face_idx, foreign_kind, foreign_idx, seg2d_local, cut_dihed, confidence], ...]`
//   .
//   - Limitations/Gotchas: currently only reports exact foreign face-plane crossings; crossings between disconnected indexed face components are geometric cuts but are not foreign intrusion records
// Arguments:
//   face_pts2d = target face loop
//   face_idx = target face index
//   poly_faces_idx = full poly in target face-local coordinates
//   poly_verts_local = full poly in target face-local coordinates
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
//   enriched = optional enriched-poly snapshot with cached crossing events
function ps_face_foreign_intrusion_records(
    face_pts2d,
    face_idx,
    poly_faces_idx,
    poly_verts_local,
    eps=1e-8,
    filter_parent=true,
    enriched=undef
) =
    let(
        topology_component_ids = is_undef(enriched)
            ? undef
            : _ps_enriched_poly_face_topology_component_ids(enriched),
        target_component = is_undef(topology_component_ids) ? undef : topology_component_ids[face_idx]
    )
    [
        for (e = ps_face_geom_cut_entries(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched))
            if (is_undef(topology_component_ids) || topology_component_ids[e[1]] == target_component)
                _ps_intrusion_record("face_plane_cut", face_idx, "face", e[1], e[0], e[2], "exact")
    ];

// Function: ps_face_component_crossing_records()
// Usage:
//   result = ps_face_component_crossing_records(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched);
// Description:
//   Derive exact geometric crossing records between distinct source components.
//   These records are available to geometric seam consumers but are not foreign
//   intrusion records and must not drive proxy replay or proxy volume grouping.
//   .
//   - Returns: crossing records with the source-indexed fields used by seam sites
// Arguments:
//   face_pts2d = target face loop
//   face_idx = target face index
//   poly_faces_idx = full poly in target face-local coordinates
//   poly_verts_local = full poly in target face-local coordinates
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
//   enriched = optional enriched-poly snapshot with cached crossing events
function ps_face_component_crossing_records(
    face_pts2d,
    face_idx,
    poly_faces_idx,
    poly_verts_local,
    eps=1e-8,
    filter_parent=true,
    enriched=undef
) =
    let(topology_component_ids = is_undef(enriched)
        ? undef
        : _ps_enriched_poly_face_topology_component_ids(enriched))
    is_undef(topology_component_ids)
        ? []
        : [
            for (e = ps_face_geom_cut_entries(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched))
                if (topology_component_ids[e[1]] != topology_component_ids[face_idx])
                    _ps_intrusion_record("face_component_crossing", face_idx, "face", e[1], e[0], e[2], "exact")
        ];

// Function: ps_face_geom_cut_segments()
// Usage:
//   result = ps_face_geom_cut_segments(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched);
// Description:
//   Return only the 2D cut segments from `ps_face_geom_cut_entries(...)`.
//   .
//   - Returns: `[seg2d, ...]`
// Arguments:
//   face_pts2d =
//   face_idx =
//   poly_faces_idx =
//   poly_verts_local =
//   eps =
//   filter_parent =
//   enriched = optional enriched-poly snapshot with cached crossing events
function ps_face_geom_cut_segments(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps=1e-8, filter_parent=true, enriched=undef) =
    [for (e = ps_face_geom_cut_entries(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched)) e[0]];

// Function: ps_face_visible_segments()
// Usage:
//   result = ps_face_visible_segments(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent);
// Description:
//   Split the current face by geometry cuts and keep only the cells visible from local `+Z`.
//   .
//   - Returns: `[[cell_pts2d, cell_pts3d_local, cell_edge_ids, cell_edge_kinds], ...]`
// Arguments:
//   face_pts2d =
//   face_idx =
//   poly_faces_idx =
//   poly_verts_local =
//   eps =
//   filter_parent =
function ps_face_visible_segments(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps=1e-8, filter_parent=true, enriched=undef) =
    let(
        base_segs = ps_face_segments([for (p = face_pts2d) [p[0], p[1], 0]], eps),
        cut_segs = ps_face_geom_cut_segments(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched),
        target_sign = _ps_seg_fill_target_sign_for_face_pts(face_pts2d, eps)
    )
    [
        for (base = base_segs)
            let(
                cells = _ps_seg_split_simple_loop(base[0], cut_segs, eps)
            )
            for (cell = cells)
                let(
                    probe = _ps_seg_cycle_probe_point(cell[0], eps),
                    hidden = _ps_seg_pt_occluded(probe, face_idx, poly_faces_idx, poly_verts_local, eps)
                )
                if (!hidden) _ps_seg_orient_cell(cell, target_sign, eps)
    ];

function _ps_face_cut_split_cells_from_cuts(face_pts2d, cut_segs, eps=1e-8, bounded_cycle_sign=undef) =
    let(
        base_segs = ps_face_segments([for (p = face_pts2d) [p[0], p[1], 0]], eps)
    )
    [
        for (base = base_segs)
            for (cell = _ps_seg_split_simple_loop(base[0], cut_segs, eps, bounded_cycle_sign))
                // Parent IDs are relative to the filled loop. Cut IDs already
                // index the cut list passed by the caller.
                let(edge_ids = [
                    for (i = [0:1:len(cell[2])-1])
                        cell[3][i] == "parent" ? base[2][cell[2][i]] : cell[2][i]
                ])
                [cell[0], cell[1], edge_ids, cell[3]]
    ];

function _ps_face_cut_split_cells(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps=1e-8, filter_parent=true, enriched=undef) =
    let(cut_segs = ps_face_geom_cut_segments(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched))
    _ps_face_cut_split_cells_from_cuts(face_pts2d, cut_segs, eps);

function _ps_scl_cut_edge_count(cell) =
    len([for (kind = cell[3]) if (kind == "cut") 1]);

function _ps_seg_material_domain_exposures(outer, holes, ray_faces, face_idx, eps=1e-8) =
    let(probes = concat(
        _ps_seg_cycle_probe_candidates(outer, eps),
        [for (hole = holes) each _ps_seg_cycle_gap_probe_candidates(outer, hole, eps)]
    ))
    _ps_seg_sort_uniq([
        for (probe = probes)
            if (len([for (hole = holes) if (_ps_seg_point_in_poly_evenodd(probe, hole, eps)) 1]) == 0)
                let(exposure = _ps_seg_cut_cell_exposure(
                    _ps_seg_material_windings_at(probe, ray_faces, face_idx, eps)
                ))
                if (!is_undef(exposure)) exposure
    ], eps);

function _ps_scl_record_exposures(candidate, candidates, partition, eps=1e-8) =
    partition.has_material_rule
        ? _ps_seg_material_domain_exposures(
            candidate.record.cell[0],
            [for (other = candidates) if (other.parent_idx == candidate.record.cell_idx) other.record.cell[0]],
            partition.ray_faces, partition.face_idx, eps
        )
        : [];

function _ps_scl_candidate_parent_idx(candidate, candidates, eps=1e-8) =
    let(
        probe = _ps_seg_cycle_probe_point(candidate.record.cell[0], eps),
        containers = [
            for (other = candidates)
                if (other.record.cell_idx != candidate.record.cell_idx
                        && abs(_ps_seg_poly_area2(other.record.cell[0]))
                            > abs(_ps_seg_poly_area2(candidate.record.cell[0])) + eps
                        && _ps_seg_point_in_poly_evenodd(probe, other.record.cell[0], eps))
                    [abs(_ps_seg_poly_area2(other.record.cell[0])), other.record.cell_idx]
        ]
    )
    len(containers) == 0 ? undef
        : [for (container = containers)
            if (container[0] == min([for (c = containers) c[0]])) container[1]][0];

function _ps_seg_material_ray_faces(verts, faces, eps, material_policy="single_shell", component_facts=undef) =
    let(
        _policy_ok = assert(
            material_policy == "single_shell"
                || material_policy == "signed_shell"
                || material_policy == "raw_compound",
            "material policy must be single_shell, signed_shell, or raw_compound"
        ),
        component_count = is_undef(component_facts)
            ? len(_ps_face_components(faces))
            : len(component_facts),
        facts_ok = is_undef(component_facts)
            ? _ps_faces_winding_consistent(faces)
            : len(component_facts) > 0
                && min([
                    for (fact = component_facts)
                        fact.closed
                            && (
                                material_policy == "signed_shell"
                                    ? fact.source_winding_consistent
                                    : fact.winding_consistent
                            )
                            ? 1
                            : 0
                ]) == 1,
        policy_ok = material_policy == "signed_shell"
            ? facts_ok
            : material_policy == "single_shell"
                ? component_count == 1 && facts_ok
                : false
    )
    !policy_ok ? undef :
    let(
        ray_faces = [
            for (f = faces)
                let(n = ps_face_frame_normal(verts, f),
                    d = v_dot(n, verts[f[0]]))
                object(pts=ps_xy([for (i = f) verts[i]]), normal=n, offset=d,
                    planar=norm(n) > 0 && max([for (i = f) abs(v_dot(n, verts[i]) - d)]) <= eps)
        ]
    )
    len([for (f = ray_faces) if (!f.planar) 1]) > 0 ? undef : ray_faces;

function _ps_seg_signed_winding_2d(pt, loop, eps=0) =
    ps_sum([
        for (i = [0:len(loop)-1])
            let(a = loop[i], b = loop[(i+1) % len(loop)], turn = _ps_seg_orient2(a, b, pt))
            a[1] <= pt[1] && b[1] > pt[1] && turn > eps ? 1 :
            b[1] <= pt[1] && a[1] > pt[1] && turn < -eps ? -1 : 0
    ]);

// An ambiguous hit (edge, vertex, or coincident with the target) requires a
// different sample. A face behind the target contributes nothing to this ray.
function _ps_seg_material_ray_hit(pt, face, eps) =
    let(n = face.normal, delta = face.offset - v_dot(n, [pt[0], pt[1], 0]))
    abs(n[2]) <= 1e-12
        ? (_ps_seg_point_on_poly_boundary(pt, face.pts, eps) ? undef : 0)
        : let(z = delta / n[2])
            z < -eps ? 0 :
            _ps_seg_point_on_poly_boundary(pt, face.pts, eps) ? undef :
            let(w = _ps_seg_signed_winding_2d(pt, face.pts))
            w == 0 ? 0 : z <= eps ? undef : -w;

// Above is the oriented sum to infinity. Crossing the target into the
// lower half-space adds the target's full local winding.
function _ps_seg_material_windings_at(pt, ray_faces, face_idx, eps) =
    let(
        surface = ray_faces[face_idx],
        hits = [for (i = [0:len(ray_faces)-1]) if (i != face_idx) _ps_seg_material_ray_hit(pt, ray_faces[i], eps)],
        jump = _ps_seg_point_on_poly_boundary(pt, surface.pts, eps) ? 0 : -_ps_seg_signed_winding_2d(pt, surface.pts)
    )
    jump == 0 || _ps_index_of_undef(hits) >= 0 ? undef :
    let(above = ps_sum(hits)) [above, above + jump];

function _ps_seg_material_at_cell_probe(pt, pts, ray_faces, face_idx, eps) =
    !_ps_seg_point_in_poly_evenodd(pt, pts, eps) || _ps_seg_point_on_poly_boundary(pt, pts, eps)
        ? undef : _ps_seg_material_windings_at(pt, ray_faces, face_idx, eps);

function _ps_seg_material_windings_for_cell(pts, ray_faces, face_idx, eps) =
    let(w = _ps_seg_material_at_cell_probe(_ps_seg_cycle_probe_point(pts, eps), pts, ray_faces, face_idx, eps))
    !is_undef(w) ? w :
    let(
        alternatives = [
            for (t = _ps_seg_triangulate_simple_poly_idx(pts, eps))
                let(p = pts[t[0]] * 0.2 + pts[t[1]] * 0.3 + pts[t[2]] * 0.5,
                    hit = _ps_seg_material_at_cell_probe(p, pts, ray_faces, face_idx, eps))
                if (!is_undef(hit)) hit
        ]
    )
    len(alternatives) == 0 || len([for (hit = alternatives) if (hit != alternatives[0]) 1]) > 0
        ? undef : alternatives[0];

// 0 marks material on both sides. An indeterminate sample or an empty pair
// has no exposure decision and cannot select a clearance loop.
function _ps_seg_cut_cell_exposure(windings) =
    is_undef(windings) ? undef :
    windings[0] == 0 && windings[1] != 0 ? 1 :
    windings[0] != 0 && windings[1] == 0 ? -1 :
    windings[0] != 0 && windings[1] != 0 ? 0 : undef;

// Keep the indexed cell (including its parent/cut edge lineage) so both
// printable plates and their clearance cutters can consume this partition.
function _ps_seg_cut_cell_material(cells, target_sign, ray_faces, face_idx, eps, target_only=true) =
    [
        for (ci = [0:len(cells)-1])
            let(cell = cells[ci])
            if (!target_only || _ps_seg_poly_area2(cell[0]) * target_sign < -eps)
                let(w = is_undef(ray_faces) ? undef : _ps_seg_material_windings_for_cell(cell[0], ray_faces, face_idx, eps))
                object(cell_idx=ci, cell=cell, windings=w, exposure_sign=_ps_seg_cut_cell_exposure(w))
    ];

function _ps_face_cut_material_partition(
    face_ctx, eps, filter_parent, enriched_override=undef, material_policy="single_shell", bounded_cycles=false
) =
    let(
        pts = ps_face_local_context_pts2d(face_ctx),
        fi = ps_face_local_context_idx(face_ctx),
        faces = ps_face_local_context_poly_faces_idx(face_ctx),
        verts = ps_face_local_context_poly_verts_local(face_ctx),
        enriched0 = ps_face_local_context_target_local_poly_context(face_ctx).enriched_poly,
        enriched = is_undef(enriched_override) ? enriched0 : enriched_override,
        component_facts = is_undef(enriched)
            ? undef
            : _ps_enriched_poly_edge_component_facts(enriched),
        cuts = ps_face_geom_cut_entries(pts, fi, faces, verts, eps, filter_parent, enriched),
        target_sign = _ps_seg_fill_target_sign_for_face_pts(pts, eps),
        cells = len(cuts) == 0 ? [] : _ps_face_cut_split_cells_from_cuts(
            pts, [for (entry = cuts) entry[0]], eps, bounded_cycles ? -target_sign : undef
        ),
        // Signed-shell winding is the one policy whose source orientation is
        // semantic. Prepared cycles remain the placement/frame view used by
        // the cut geometry and by the default single-shell policy.
        ray_faces = len(cells) == 0
            ? undef
            : _ps_seg_material_ray_faces(
                verts,
                material_policy == "signed_shell" && !is_undef(enriched)
                    ? _ps_enriched_poly_faces(enriched)
                    : faces,
                eps,
                material_policy,
                component_facts
            ),
        material_cells = len(cells) == 0
            ? []
            : _ps_seg_cut_cell_material(cells, target_sign, ray_faces, fi, eps, false),
        target_cells = [
            for (record = material_cells)
                if (_ps_seg_poly_area2(record.cell[0]) * target_sign < -eps)
                    record
        ]
    )
    object(cut_entries=cuts, target_sign=target_sign, has_material_rule=!is_undef(ray_faces),
        cells=target_cells,
        support_cells=material_cells,
        ray_faces=ray_faces,
        face_idx=fi);

function _ps_face_cut_support_cells(partition) =
    is_undef(partition.support_cells) ? partition.cells : partition.support_cells;

function _ps_face_cut_entry_material_exposures(partition, cut_idx) =
    let(
        raw = [
            for (record = _ps_face_cut_support_cells(partition))
                for (ei = [0:1:len(record.cell[2])-1])
                    if (record.cell[3][ei] == "cut" && record.cell[2][ei] == cut_idx
                            && !is_undef(record.exposure_sign))
                        record.exposure_sign
        ]
    )
    len(raw) == 0 ? [] : _ps_seg_sort_uniq(raw);

function _ps_face_cut_entry_idx(partition, segment2d, eps=1e-8) =
    let(
        hits = [
            for (ci = [0:1:len(partition.cut_entries)-1])
                if (_ps_seg2_eq(partition.cut_entries[ci][0], segment2d, eps)) ci
        ]
    )
    len(hits) == 0 ? undef : hits[0];

function _ps_face_cut_entry_containing_idx(partition, segment2d, eps=1e-8) =
    let(
        hits = [
            for (ci = [0:1:len(partition.cut_entries)-1])
                let(
                    cut = partition.cut_entries[ci][0],
                    ta = _ps_seg_point_param_on_segment(segment2d[0], cut[0], cut[1], eps),
                    tb = _ps_seg_point_param_on_segment(segment2d[1], cut[0], cut[1], eps)
                )
                if (!is_undef(ta) && !is_undef(tb)
                        && ta >= -eps && ta <= 1 + eps
                        && tb >= -eps && tb <= 1 + eps)
                    ci
        ]
    )
    len(hits) == 0 ? undef : hits[0];

function _ps_face_cut_support_material_exposures(partition, segment2d, eps=1e-8) =
    !partition.has_material_rule ? undef :
    let(
        direct_idx = _ps_face_cut_entry_idx(partition, segment2d, eps),
        cut_idx = is_undef(direct_idx)
            ? _ps_face_cut_entry_containing_idx(partition, segment2d, eps)
            : direct_idx,
        cut = is_undef(cut_idx) ? segment2d : partition.cut_entries[cut_idx][0],
        spans = _ps_face_cut_support_material_spans(partition, cut, eps),
        exact = [
            for (span = spans)
                if (_ps_seg2_eq([span[0], span[1]], segment2d, eps)) span[2]
        ]
    )
    is_undef(cut_idx) ? [] :
    len(exact) > 0 ? exact[0] :
    _ps_face_cut_entry_material_exposures(partition, cut_idx);

function _ps_face_cut_ray_segment_distance(origin, direction, a, b, eps=1e-8) =
    let(
        edge = b - a,
        delta = a - origin,
        denominator = _ps_seg_cross2(direction, edge),
        distance = abs(denominator) <= eps
            ? undef
            : _ps_seg_cross2(delta, edge) / denominator,
        edge_t = abs(denominator) <= eps
            ? undef
            : _ps_seg_cross2(delta, direction) / denominator
    )
    is_undef(distance) || is_undef(edge_t)
        || distance <= eps
        || edge_t < -eps
        || edge_t > 1 + eps
        ? undef
        : distance;

function _ps_face_cut_ray_boundary_distance(origin, direction, arrangement_cells, eps=1e-8) =
    let(
        distances = [
            for (record = arrangement_cells)
                for (i = [0:1:len(record.cell[0])-1])
                    let(
                        a = record.cell[0][i],
                        b = record.cell[0][(i + 1) % len(record.cell[0])],
                        distance = _ps_face_cut_ray_segment_distance(origin, direction, a, b, eps)
                    )
                    if (!is_undef(distance)) distance
        ]
    )
    len(distances) == 0 ? undef : min(distances);

// A crossing cut can bound two arrangement cells with the same winding pair:
// the cell partition still describes the buried loop correctly, but it cannot
// identify the exposed side of the cut.  First identify the arrangement cell
// immediately beside each side, then accept a winding sample only while it
// remains inside that same cell.
function _ps_face_cut_direct_side_exposures(partition, segment2d, arrangement_cells, eps=1e-8) =
    is_undef(partition) || is_undef(partition.ray_faces) || len(arrangement_cells) == 0
        ? []
        : let(
            delta = segment2d[1] - segment2d[0],
            length = norm(delta),
            midpoint = (segment2d[0] + segment2d[1]) / 2,
            perpendicular = length <= eps ? undef : [-delta[1], delta[0]] / length,
            adjacent_amount = length <= eps ? 0 : max(eps * 2, length * 1e-8),
            adjacent_probes = length <= eps
                ? []
                : [
                    for (side = [-1, 1])
                        midpoint + perpendicular * adjacent_amount * side
                ],
            adjacent_hits = [
                for (probe = adjacent_probes)
                    [
                        for (record = arrangement_cells)
                            if (_ps_seg_point_in_poly_evenodd(probe, record.cell[0], eps)
                                    && !_ps_seg_point_on_poly_boundary(probe, record.cell[0], eps))
                                record
                    ]
            ],
            boundary_distances = [
                for (side = [-1, 1])
                    _ps_face_cut_ray_boundary_distance(
                        midpoint,
                        perpendicular * side,
                        arrangement_cells,
                        eps
                    )
            ],
            attempts = length <= eps
                ? []
                : [
                    for (factor = [1e-4, 1e-5, 1e-6, 1e-7, 1e-8])
                        let(
                            amount = max(eps * 2, length * factor),
                            probes = [
                                for (side = [-1, 1])
                                    midpoint + perpendicular * amount * side
                            ],
                            cell_hits = [
                                for (pi = [0:1])
                                    [
                                        for (record = adjacent_hits[pi])
                                            if (_ps_seg_point_in_poly_evenodd(probes[pi], record.cell[0], eps)
                                                    && !_ps_seg_point_on_poly_boundary(probes[pi], record.cell[0], eps))
                                                record
                                    ]
                            ],
                            windings = [
                                for (probe = probes)
                                    _ps_seg_material_windings_at(
                                        probe,
                                        partition.ray_faces,
                                        partition.face_idx,
                                        eps
                                    )
                            ]
                        )
                        if (len(adjacent_hits) == 2
                                && min([for (hits = adjacent_hits) len(hits) > 0 ? 1 : 0]) == 1
                                && min([
                                    for (pi = [0:1])
                                        !is_undef(boundary_distances[pi])
                                            && amount < boundary_distances[pi] - eps
                                            ? 1
                                            : 0
                                ]) == 1
                                && min([for (hits = cell_hits) len(hits) > 0 ? 1 : 0]) == 1
                                && _ps_index_of_undef(windings) < 0)
                            windings
                ],
            windings = len(attempts) == 0 ? [] : attempts[0]
        )
        _ps_seg_sort_uniq([
            for (windings = windings)
                let(exposure = _ps_seg_cut_cell_exposure(windings))
                if (!is_undef(exposure)) exposure
        ], eps);

// Return the material exposure intervals along one geometric cut.  The
// arrangement may split a cut several times, and a whole-cut aggregate is not
// sufficient for support selection: a support bar must not span a buried or
// opposite-side interval merely because another interval is exposed.
function _ps_face_cut_support_material_spans(partition, segment2d, eps=1e-8) =
    is_undef(partition) || !partition.has_material_rule
        ? [[segment2d[0], segment2d[1], undef]]
        : let(
            cut_idx = _ps_face_cut_entry_idx(partition, segment2d, eps),
            edge_spans = is_undef(cut_idx)
                ? []
                : [
                    for (record = _ps_face_cut_support_cells(partition))
                        for (ei = [0:1:len(record.cell[2])-1])
                            if (record.cell[3][ei] == "cut" && record.cell[2][ei] == cut_idx)
                                let(
                                    a = record.cell[0][ei],
                                    b = record.cell[0][(ei + 1) % len(record.cell[0])],
                                    ta = _ps_seg_point_param_on_segment(a, segment2d[0], segment2d[1], eps),
                                    tb = _ps_seg_point_param_on_segment(b, segment2d[0], segment2d[1], eps)
                                )
                                if (!is_undef(ta) && !is_undef(tb) && abs(tb - ta) > eps)
                                    [min(ta, tb), max(ta, tb), record.exposure_sign]
                ],
            ts = _ps_seg_sort_uniq(concat(
                [0, 1],
                concat(
                    [for (span = edge_spans) span[0]],
                    [for (span = edge_spans) span[1]]
                )
            ), eps)
        )
        [
            for (k = [0:1:len(ts)-2])
                let(
                    t0 = ts[k],
                    t1 = ts[k + 1],
                    tm = (t0 + t1) / 2,
                    span_segment = [
                        _ps_seg_interp2(segment2d[0], segment2d[1], t0),
                        _ps_seg_interp2(segment2d[0], segment2d[1], t1)
                    ],
                    edge_exposures = _ps_seg_sort_uniq([
                        for (span = edge_spans)
                            if (tm > span[0] - eps && tm < span[1] + eps && !is_undef(span[2]))
                                span[2]
                    ], eps),
                    direct_exposures = _ps_face_cut_direct_side_exposures(
                        partition,
                        span_segment,
                        _ps_face_cut_support_cells(partition),
                        eps
                    ),
                    exposures = len([for (exposure = edge_exposures) if (exposure != 0) 1]) > 0
                        ? edge_exposures
                        : _ps_seg_sort_uniq(concat(edge_exposures, direct_exposures), eps)
                )
                if (t1 - t0 > eps)
                    [span_segment[0],
                     span_segment[1],
                     exposures]
        ];

function _ps_face_cut_site_material_spans(partition, segment2d, split_material_spans, eps=1e-8) =
    split_material_spans
        ? _ps_face_cut_support_material_spans(partition, segment2d, eps)
        : [[
            segment2d[0],
            segment2d[1],
            _ps_face_cut_support_material_exposures(partition, segment2d, eps)
        ]];

function _ps_face_cut_site_clipped_material_spans(partition, segment2d, face_pts2d, split_material_spans, eps=1e-8) =
    [
        for (span = _ps_face_cut_site_material_spans(partition, segment2d, split_material_spans, eps))
            for (segment = _ps_seg_clip_to_poly_interior([span[0], span[1]], face_pts2d, eps))
                [segment[0], segment[1], span[2]]
    ];

// Function: ps_face_seam_clearance_loops()
// Usage:
//   result = ps_face_seam_clearance_loops(face_ctx, eps, filter_parent);
// Description:
//   Build ordered seam-clearance loop records for a face.
//   .
//   - Returns: seam-clearance loop records for buried cut regions on a closed,
//     planar component; an exposed nested boundary is carried as a hole record
//   .
//   - Limitations/Gotchas: open, inconsistently wound, nonplanar, and compound inputs still use directional visibility
// Arguments:
//   face_ctx = face-local context
//   eps = foreign cut controls
//   filter_parent = foreign cut controls
function ps_face_seam_clearance_loops(
    face_ctx,
    eps=1e-8,
    filter_parent=true,
    material_policy="single_shell"
) =
    let(
        _ctx = assert(!is_undef(face_ctx), "ps_face_seam_clearance_loops: face_ctx must be defined"),
        face_idx = ps_face_local_context_idx(face_ctx),
        poly_faces_idx = ps_face_local_context_poly_faces_idx(face_ctx),
        poly_verts_local = ps_face_local_context_poly_verts_local(face_ctx),
        partition = _ps_face_cut_material_partition(face_ctx, eps, filter_parent, undef, material_policy),
        raw_candidates = [
            for (record = partition.cells)
                object(record=record)
        ],
        parented_candidates = [
            for (candidate = raw_candidates)
                object(
                    record=candidate.record,
                    parent_idx=_ps_scl_candidate_parent_idx(candidate, raw_candidates, eps)
                )
        ],
        candidates = [
            for (candidate = parented_candidates)
                let(
                    exposures = partition.has_material_rule
                        ? _ps_scl_record_exposures(candidate, parented_candidates, partition, eps)
                        : [],
                    buried = partition.has_material_rule
                        ? len([for (exposure = exposures) if (exposure == 0) 1]) > 0
                        : _ps_seg_pt_occluded(_ps_seg_cycle_probe_point(candidate.record.cell[0], eps), face_idx, poly_faces_idx, poly_verts_local, eps)
                )
                object(record=candidate.record, parent_idx=candidate.parent_idx, exposures=exposures, buried=buried)
        ],
        selected = [
            for (candidate = candidates)
                let(
                    record = candidate.record,
                    cell = record.cell,
                    holes = partition.has_material_rule
                        ? [
                            for (hole_candidate = candidates)
                                if (!hole_candidate.buried
                                        && _ps_scl_candidate_parent_idx(hole_candidate, candidates, eps)
                                            == record.cell_idx)
                                _ps_scl_record(
                                    hole_candidate.record.cell_idx,
                                    hole_candidate.record.cell_idx,
                                    _ps_seg_orient_cell(hole_candidate.record.cell, -partition.target_sign, eps),
                                    partition.cut_entries
                                )
                        ]
                        : [],
                    loop = _ps_scl_record(
                        record.cell_idx,
                        record.cell_idx,
                        _ps_seg_orient_cell(cell, partition.target_sign, eps),
                        partition.cut_entries,
                        holes
                    )
                )
                if (candidate.buried && _ps_scl_cut_edge_count(cell) > 0)
                    loop
        ]
    )
    [for (li = [0:1:len(selected)-1]) _ps_scl_reindex(selected[li], li)];

function _ps_scl_edge_z_offset(z, dihedral=undef, max_slope_offset=undef, eps=1e-8) =
    is_undef(dihedral) ? 0 :
    let(
        raw = z * tan((180 - dihedral) / 2),
        limit = is_undef(max_slope_offset) ? undef : abs(max_slope_offset)
    )
    is_undef(limit) ? raw : ps_clamp(raw, -limit, limit);

function _ps_scl_offset_lines(loop_pts2d, edge_dihedrals, z=0, clearance=0, max_slope_offset=undef, eps=1e-8, offset_sign=1) =
    let(
        n = len(loop_pts2d),
        area = _ps_seg_poly_area2(loop_pts2d),
        area_sign = area >= 0 ? 1 : -1
    )
    [
        for (i = [0:1:n-1])
            let(
                a = loop_pts2d[i],
                b = loop_pts2d[(i + 1) % n],
                d = b - a,
                len_d = norm(d),
                _len = assert(len_d > eps, "ps_face_seam_clearance_shells: loop edge length must be positive"),
                dir = d / len_d,
                left = [-dir[1], dir[0]],
                dihedral = is_undef(edge_dihedrals) ? undef : edge_dihedrals[i],
                outward_offset = offset_sign * (clearance + _ps_scl_edge_z_offset(z, dihedral, max_slope_offset, eps)),
                p = a + left * (-area_sign * outward_offset)
            )
            [p, dir, false, i]
    ];

function _ps_scl_prune_collapsed_offset_lines(lines, eps=1e-8, depth=0) =
    len(lines) < 3 || depth > len(lines) ? [] :
    let(
        loop = ps_loop_shell_projected_loop(lines, eps),
        collapsed = [
            for (i = [0:1:len(lines)-1])
                if (v_dot(loop[(i + 1) % len(lines)] - loop[i], lines[i][1]) <= eps)
                    i
        ],
        kept = [for (i = [0:1:len(lines)-1]) if (!_ps_list_contains(collapsed, i)) lines[i]]
    )
    len(collapsed) == 0
        ? (abs(_ps_seg_poly_area2(loop)) > eps && len(_ps_ls_loop_self_hits(loop, eps)) == 0 ? lines : [])
        : _ps_scl_prune_collapsed_offset_lines(kept, eps, depth + 1);

function _ps_scl_shared_offset_lines(lines0, lines1) =
    let(
        source_ids0 = [for (line = lines0) line[3]],
        source_ids1 = [for (line = lines1) line[3]],
        shared_ids = [for (id = source_ids0) if (_ps_list_contains(source_ids1, id)) id]
    )
    [
        [for (line = lines0) if (_ps_list_contains(shared_ids, line[3])) line],
        [for (line = lines1) if (_ps_list_contains(shared_ids, line[3])) line]
    ];

// An inward offset can pass through a convex hole and produce an apparently
// valid loop on the wrong side of its source boundaries.  The directed line
// order is a topology invariant: each projected edge must still advance in
// the direction of its source offset line.  Concave holes retain the existing
// offset behavior until their more general topology is handled.
function _ps_scl_offset_source_is_strictly_convex(source_pts, eps=1e-8) =
    let(
        turns = len(source_pts) < 3 ? [] : [
            for (i = [0:1:len(source_pts)-1])
                _ps_seg_cross2(
                    source_pts[(i + 1) % len(source_pts)] - source_pts[i],
                    source_pts[(i + 2) % len(source_pts)] - source_pts[(i + 1) % len(source_pts)]
                )
        ],
        convex = len(turns) > 0
            && len(_ps_ls_loop_self_hits(source_pts, eps)) == 0
            && min([for (turn = turns) abs(turn)]) > eps
            && (min(turns) >= -eps || max(turns) <= eps)
    )
    convex;

function _ps_scl_offset_loop_valid(source_pts, lines, eps=1e-8) =
    let(
        convex = _ps_scl_offset_source_is_strictly_convex(source_pts, eps),
        convex_lines = convex ? _ps_scl_prune_collapsed_offset_lines(lines, eps) : lines,
        loop = ps_loop_shell_projected_loop(convex_lines, eps)
    )
    !convex || (len(convex_lines) >= 3
        && abs(_ps_seg_poly_area2(loop)) > eps
        && len(_ps_ls_loop_self_hits(loop, eps)) == 0);

// A cut shared by two hidden cells lies inside the clearance region. Moving
// their shared wall in opposite directions can leave a thin strip of material.
function _ps_scl_shell_dihedrals(loops, li, eps) =
    let(
        loop = loops[li],
        pts = ps_seam_clearance_loop_pts2d(loop),
        dihedrals = ps_seam_clearance_loop_edge_dihedrals(loop)
    )
    [
        for (ei = [0:1:len(pts)-1])
            let(
                a = pts[ei],
                b = pts[(ei + 1) % len(pts)],
                shared = !is_undef(dihedrals[ei]) && len([
                    for (lj = [0:1:len(loops)-1])
                        if (lj != li)
                            let(other_pts = ps_seam_clearance_loop_pts2d(loops[lj]))
                            for (ej = [0:1:len(other_pts)-1])
                                if (norm(b - other_pts[ej]) <= eps
                                    && norm(a - other_pts[(ej + 1) % len(other_pts)]) <= eps)
                                    1
                ]) > 0
            )
            shared ? undef : dihedrals[ei]
    ];

function _ps_scl_shell(loop, edge_dihedrals, z0, z1, clearance=0, max_slope_offset=undef, eps=1e-8) =
    let(
        lines0 = _ps_scl_offset_lines(ps_seam_clearance_loop_pts2d(loop), edge_dihedrals, z0, clearance, max_slope_offset, eps),
        lines1 = _ps_scl_offset_lines(ps_seam_clearance_loop_pts2d(loop), edge_dihedrals, z1, clearance, max_slope_offset, eps),
        hole_offsets = [
            for (hole = ps_seam_clearance_loop_holes(loop))
                let(
                    clearance_lines = _ps_scl_offset_lines(
                        ps_seam_clearance_loop_pts2d(hole),
                        ps_seam_clearance_loop_edge_dihedrals(hole),
                        0,
                        clearance,
                        0,
                        eps,
                        -1
                    ),
                    raw_hole_lines0 = _ps_scl_offset_lines(
                        ps_seam_clearance_loop_pts2d(hole),
                        ps_seam_clearance_loop_edge_dihedrals(hole),
                        z0,
                        clearance,
                        max_slope_offset,
                        eps,
                        -1
                    ),
                    raw_hole_lines1 = _ps_scl_offset_lines(
                        ps_seam_clearance_loop_pts2d(hole),
                        ps_seam_clearance_loop_edge_dihedrals(hole),
                        z1,
                        clearance,
                        max_slope_offset,
                        eps,
                        -1
                    ),
                    hole_lines0 = _ps_scl_offset_source_is_strictly_convex(ps_seam_clearance_loop_pts2d(hole), eps)
                        ? _ps_scl_prune_collapsed_offset_lines(raw_hole_lines0, eps)
                        : raw_hole_lines0,
                    hole_lines1 = _ps_scl_offset_source_is_strictly_convex(ps_seam_clearance_loop_pts2d(hole), eps)
                        ? _ps_scl_prune_collapsed_offset_lines(raw_hole_lines1, eps)
                        : raw_hole_lines1,
                    shared_hole_lines = _ps_scl_offset_source_is_strictly_convex(ps_seam_clearance_loop_pts2d(hole), eps)
                        ? _ps_scl_shared_offset_lines(hole_lines0, hole_lines1)
                        : [hole_lines0, hole_lines1],
                    matched_hole_lines0 = shared_hole_lines[0],
                    matched_hole_lines1 = shared_hole_lines[1],
                    lines_valid = len(matched_hole_lines0) >= 3 && len(matched_hole_lines1) >= 3
                )
                object(
                    hole=hole,
                    lines0=matched_hole_lines0,
                    lines1=matched_hole_lines1,
                    shell_valid=lines_valid,
                    clearance_valid=lines_valid && _ps_scl_offset_loop_valid(
                        ps_seam_clearance_loop_pts2d(hole),
                        clearance_lines,
                        eps
                    )
                )
        ],
        valid_hole_offsets = [
            for (offset = hole_offsets)
                if (offset.clearance_valid && offset.shell_valid) offset
        ],
        holes = [for (offset = valid_hole_offsets) offset.hole],
        hole_lines0 = [for (offset = valid_hole_offsets) offset.lines0],
        hole_lines1 = [for (offset = valid_hole_offsets) offset.lines1],
        lineage = [
            for (boundary = concat([loop], holes))
                for (i = [0:1:len(ps_seam_clearance_loop_edge_kinds(boundary))-1])
                    [
                        ps_seam_clearance_loop_source_cell_idx(boundary),
                        ps_seam_clearance_loop_edge_ids(boundary)[i],
                        ps_seam_clearance_loop_edge_kinds(boundary)[i]
                    ]
        ]
    )
    ps_loop_shell_from_projected_lines_with_holes(
        lines0,
        lines1,
        hole_lines0,
        hole_lines1,
        z0,
        z1,
        "seam_clearance",
        ps_seam_clearance_loop_idx(loop),
        lineage,
        undef,
        eps
    );

// Function: ps_face_seam_clearance_shells()
// Usage:
//   result = ps_face_seam_clearance_shells(face_ctx, z0, z1, clearance, eps, filter_parent, max_slope_offset);
// Description:
//   Build seam-clearance loop shells for a face.
//   .
//   - Returns: list of `ps_loop_shell` records
//   .
//   - Limitations/Gotchas: one shell per hidden ordered cut-cell region; nested
//     exposed boundaries remain open in the shell cap
// Arguments:
//   face_ctx = face-local context
//   z0 = cap Z planes
//   z1 = cap Z planes
//   clearance = outward loop offset
//   eps = foreign cut controls
//   filter_parent = foreign cut controls
//   max_slope_offset = optional max extra slope offset
function ps_face_seam_clearance_shells(
    face_ctx,
    z0,
    z1,
    clearance=0,
    eps=1e-8,
    filter_parent=true,
    max_slope_offset=undef,
    material_policy="single_shell"
) =
    let(
        _ctx = assert(!is_undef(face_ctx), "ps_face_seam_clearance_shells: face_ctx must be defined"),
        _z0 = assert(!is_undef(z0), "ps_face_seam_clearance_shells: z0 must be defined"),
        _z1 = assert(!is_undef(z1), "ps_face_seam_clearance_shells: z1 must be defined"),
        _clearance = assert(clearance >= 0, "ps_face_seam_clearance_shells: clearance must be >= 0"),
        _slope_limit = assert(is_undef(max_slope_offset) || max_slope_offset >= 0, "ps_face_seam_clearance_shells: max_slope_offset must be >= 0"),
        loops = ps_face_seam_clearance_loops(face_ctx, eps, filter_parent, material_policy)
    )
    [
        for (li = [0:1:len(loops)-1])
            let(
                dihedrals = _ps_scl_shell_dihedrals(loops, li, eps),
                shell = _ps_scl_shell(loops[li], dihedrals, z0, z1, clearance, max_slope_offset, eps)
            )
            if (len(ps_loop_shell_points(shell)) >= 6 && len(ps_loop_shell_faces(shell)) >= 4)
                shell
    ];

// Module: place_on_face_seam_clearance_loops()
// Usage:
//   place_on_face_seam_clearance_loops(eps, filter_parent);
// Description:
//   Iterate seam-clearance loops for the current placed face.
//   .
//   - Returns: none; exposes `$ps_seam_clearance_loop_*` metadata
// Arguments:
//   eps = foreign cut controls
//   filter_parent = foreign cut controls
module place_on_face_seam_clearance_loops(eps=1e-8, filter_parent=true, material_policy="single_shell") {
    assert(!is_undef($ps_face_local_context), "place_on_face_seam_clearance_loops: requires place_on_faces context ($ps_face_local_context)");
    loops = ps_face_seam_clearance_loops($ps_face_local_context, eps, filter_parent, material_policy);

    for (li = [0:1:len(loops)-1]) {
        loop = loops[li];
        $ps_seam_clearance_loop = loop;
        $ps_seam_clearance_loop_idx = li;
        $ps_seam_clearance_loop_count = len(loops);
        $ps_seam_clearance_loop_pts2d = ps_seam_clearance_loop_pts2d(loop);
        $ps_seam_clearance_loop_edge_ids = ps_seam_clearance_loop_edge_ids(loop);
        $ps_seam_clearance_loop_edge_kinds = ps_seam_clearance_loop_edge_kinds(loop);
        $ps_seam_clearance_loop_edge_dihedrals = ps_seam_clearance_loop_edge_dihedrals(loop);
        $ps_seam_clearance_loop_source_cell_idx = ps_seam_clearance_loop_source_cell_idx(loop);
        $ps_seam_clearance_loop_area = ps_seam_clearance_loop_area(loop);
        $ps_seam_clearance_loop_holes = ps_seam_clearance_loop_holes(loop);
        children();
    }
}

// Module: place_on_face_seam_clearance_shells()
// Usage:
//   place_on_face_seam_clearance_shells(z0, z1, clearance, eps, filter_parent, max_slope_offset);
// Description:
//   Iterate seam-clearance shells for the current placed face.
//   .
//   - Returns: none; exposes `$ps_loop_shell_record` and `$ps_seam_clearance_shell_*` metadata
// Arguments:
//   z0 = see `ps_face_seam_clearance_shells`
//   z1 = see `ps_face_seam_clearance_shells`
//   clearance = see `ps_face_seam_clearance_shells`
//   eps = see `ps_face_seam_clearance_shells`
//   filter_parent = see `ps_face_seam_clearance_shells`
//   max_slope_offset = see `ps_face_seam_clearance_shells`
module place_on_face_seam_clearance_shells(z0, z1, clearance=0, eps=1e-8, filter_parent=true, max_slope_offset=undef, material_policy="single_shell") {
    assert(!is_undef($ps_face_local_context), "place_on_face_seam_clearance_shells: requires place_on_faces context ($ps_face_local_context)");
    shells = ps_face_seam_clearance_shells($ps_face_local_context, z0, z1, clearance, eps, filter_parent, max_slope_offset, material_policy);

    for (si = [0:1:len(shells)-1]) {
        shell = shells[si];
        $ps_loop_shell_record = shell;
        $ps_loop_shell_idx = si;
        $ps_loop_shell_count = len(shells);
        $ps_seam_clearance_shell = shell;
        $ps_seam_clearance_shell_idx = si;
        $ps_seam_clearance_shell_count = len(shells);
        children();
    }
}

// Module: ps_face_seam_clearance_volume()
// Usage:
//   ps_face_seam_clearance_volume(z0, z1, clearance, eps, filter_parent, max_slope_offset, convexity, material_policy);
// Description:
//   Render seam-clearance shells for the current placed face.
//   .
//   - Returns: none
// Arguments:
//   z0 = see `ps_face_seam_clearance_shells`
//   z1 = see `ps_face_seam_clearance_shells`
//   clearance = see `ps_face_seam_clearance_shells`
//   eps = see `ps_face_seam_clearance_shells`
//   filter_parent = see `ps_face_seam_clearance_shells`
//   max_slope_offset = see `ps_face_seam_clearance_shells`
//   convexity = OpenSCAD hint
//   material_policy = see `ps_face_seam_clearance_shells`
module ps_face_seam_clearance_volume(z0, z1, clearance=0, eps=1e-8, filter_parent=true, max_slope_offset=undef, convexity=6, material_policy="single_shell") {
    assert(!is_undef($ps_face_local_context), "ps_face_seam_clearance_volume: requires place_on_faces context ($ps_face_local_context)");
    shells = ps_face_seam_clearance_shells($ps_face_local_context, z0, z1, clearance, eps, filter_parent, max_slope_offset, material_policy);

    for (shell = shells)
        ps_loop_shell(shell, convexity);
}

// Module: place_on_face_geom_cut_segments()
// Usage:
//   place_on_face_geom_cut_segments(eps, filter_parent);
// Description:
//   Iterate geometry-derived cut segments for the current placed face.
//   .
//   - Returns: none; exposes `$ps_face_cut_*` metadata and calls children once per cut segment
// Arguments:
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
module place_on_face_geom_cut_segments(eps=1e-8, filter_parent=true) {
    assert(!is_undef($ps_face_pts2d), "place_on_face_geom_cut_segments: requires place_on_faces context ($ps_face_pts2d)");
    assert(!is_undef($ps_face_idx), "place_on_face_geom_cut_segments: requires place_on_faces context ($ps_face_idx)");
    assert(!is_undef($ps_poly_faces_idx), "place_on_face_geom_cut_segments: requires place_on_faces context ($ps_poly_faces_idx)");
    assert(!is_undef($ps_poly_verts_local), "place_on_face_geom_cut_segments: requires place_on_faces context ($ps_poly_verts_local)");
    segs = ps_face_geom_cut_segments(
        $ps_face_pts2d,
        $ps_face_idx,
        $ps_poly_faces_idx,
        $ps_poly_verts_local,
        eps,
        filter_parent,
        ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context)
    );
    for (si = [0:1:len(segs)-1]) {
        $ps_face_cut_idx = si;
        $ps_face_cut_count = len(segs);
        $ps_face_cut_segment2d_local = segs[si];
        $ps_face_cut_segments2d_local = segs;
        children();
    }
}

// Module: place_on_face_foreign_intrusions()
// Usage:
//   place_on_face_foreign_intrusions(eps, filter_parent);
// Description:
//   Iterate exact foreign intrusion records for the current placed face.
//   .
//   - Returns: none; exposes `$ps_intrusion_*` metadata and calls children once per intrusion record
//   .
//   - Limitations/Gotchas: currently reports only `"face_plane_cut"` records; no clearance/envelope candidates are generated here
// Arguments:
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
module place_on_face_foreign_intrusions(eps=1e-8, filter_parent=true) {
    assert(!is_undef($ps_face_pts2d), "place_on_face_foreign_intrusions: requires place_on_faces context ($ps_face_pts2d)");
    assert(!is_undef($ps_face_idx), "place_on_face_foreign_intrusions: requires place_on_faces context ($ps_face_idx)");
    assert(!is_undef($ps_poly_faces_idx), "place_on_face_foreign_intrusions: requires place_on_faces context ($ps_poly_faces_idx)");
    assert(!is_undef($ps_poly_verts_local), "place_on_face_foreign_intrusions: requires place_on_faces context ($ps_poly_verts_local)");

    records = ps_face_foreign_intrusion_records(
        $ps_face_pts2d,
        $ps_face_idx,
        $ps_poly_faces_idx,
        $ps_poly_verts_local,
        eps,
        filter_parent,
        ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context)
    );
    for (ii = [0:1:len(records)-1]) {
        record = records[ii];
        $ps_intrusion_idx = ii;
        $ps_intrusion_count = len(records);
        $ps_intrusion_record = record;
        $ps_intrusion_kind = ps_intrusion_kind(record);
        $ps_intrusion_target_face_idx = ps_intrusion_target_face_idx(record);
        $ps_intrusion_foreign_kind = ps_intrusion_foreign_kind(record);
        $ps_intrusion_foreign_idx = ps_intrusion_foreign_idx(record);
        $ps_intrusion_segment2d_local = ps_intrusion_segment2d_local(record);
        $ps_intrusion_dihedral = ps_intrusion_dihedral(record);
        $ps_intrusion_confidence = ps_intrusion_confidence(record);
        children();
    }
}

// Function: _ps_seg_face_own_frame_pts3d()
// Usage:
//   result = _ps_seg_face_own_frame_pts3d(verts_local, face, eps);
// Description:
//   Project one indexed face into its own best-fit local frame.
//   .
//   - Returns: face points in that face's own local 3D frame
// Arguments:
//   verts_local = poly vertices in current parent-local coords
//   face = face index loop
//   eps = tolerance
function _ps_seg_face_own_frame_pts3d(verts_local, face, eps=1e-8) =
    let(
        center = ps_face_centroid(verts_local, face),
        ez = ps_face_frame_normal(verts_local, face, eps),
        ex_raw = verts_local[face[0]] - center,
        ex_proj = ex_raw - ez * v_dot(ex_raw, ez),
        edge_raw = (len(face) < 2) ? [1, 0, 0] : verts_local[face[1]] - verts_local[face[0]],
        edge_proj = edge_raw - ez * v_dot(edge_raw, ez),
        ex = norm(ex_proj) > eps
            ? v_norm(ex_proj)
            : norm(edge_proj) > eps
            ? v_norm(edge_proj)
            : _ps_any_perp(ez),
        ey = v_cross(ez, ex)
    )
    [
        for (vid = face)
            let(p = verts_local[vid] - center)
                [v_dot(p, ex), v_dot(p, ey), v_dot(p, ez)]
    ];

// Function: _ps_seg_face_loop_is_simple()
// Usage:
//   result = _ps_seg_face_loop_is_simple(face_pts3d_local, eps);
// Description:
//   Test whether a projected face loop has no self-crossings.
//   .
//   - Returns: true when the loop has no arrangement crossings
// Arguments:
//   face_pts3d_local = face-local loop
//   eps = tolerance
function _ps_seg_face_loop_is_simple(face_pts3d_local, eps=1e-8) =
    len(ps_face_arrangement(face_pts3d_local, eps)[1]) == 0;

// Function: _ps_seg_indexed_face_is_simple()
// Usage:
//   result = _ps_seg_indexed_face_is_simple(poly_verts_local, poly_faces_idx, face_idx, eps);
// Description:
//   Test whether an indexed face is simple in its own local frame.
//   .
//   - Returns: true when the face loop has no self-crossings
// Arguments:
//   poly_verts_local = poly in current parent-local coords
//   poly_faces_idx = poly in current parent-local coords
//   face_idx = face id
//   eps = tolerance
function _ps_seg_indexed_face_is_simple(poly_verts_local, poly_faces_idx, face_idx, eps=1e-8) =
    _ps_seg_face_loop_is_simple(
        _ps_seg_face_own_frame_pts3d(poly_verts_local, poly_faces_idx[face_idx], eps),
        eps
    );

// Function: _ps_seg_foreign_support_kind()
// Usage:
//   result = _ps_seg_foreign_support_kind(target_simple, foreign_simple, foreign_kind, confidence);
// Description:
//   Classify an exact foreign seam as a printable support kind.
//   .
//   - Returns: support kind string, or `"none"`
// Arguments:
//   target_simple = loop simplicity flags
//   foreign_simple = loop simplicity flags
//   foreign_kind = source element kind
//   confidence = record confidence
function _ps_seg_foreign_support_kind(target_simple, foreign_simple, foreign_kind, confidence) =
    foreign_kind == "face" && confidence == "exact" && target_simple && foreign_simple
        ? "foreign_simple_face_cut"
        : "none";

// Function: _ps_seg_foreign_support_reason()
// Usage:
//   result = _ps_seg_foreign_support_reason(target_simple, foreign_simple, foreign_kind, confidence);
// Description:
//   Explain the foreign support classification decision.
//   .
//   - Returns: reason string
// Arguments:
//   target_simple = loop simplicity flags
//   foreign_simple = loop simplicity flags
//   foreign_kind = source element kind
//   confidence = record confidence
function _ps_seg_foreign_support_reason(target_simple, foreign_simple, foreign_kind, confidence) =
    foreign_kind != "face"
        ? "foreign_not_face"
        : confidence != "exact"
        ? "not_exact"
        : !target_simple
        ? "target_self_crossing"
        : !foreign_simple
        ? "foreign_self_crossing"
        : "simple_face_cut";

// Function: _ps_seg_component_crossing_support_kind()
// Usage:
//   result = _ps_seg_component_crossing_support_kind(target_simple, crossing_simple, confidence);
// Description:
//   Classify a cross-component geometric seam as a printable support kind.
//   .
//   - Returns: support kind string, or `"none"`
// Arguments:
//   target_simple = target face loop simplicity flag
//   crossing_simple = crossing face loop simplicity flag
//   confidence = crossing confidence
function _ps_seg_component_crossing_support_kind(target_simple, crossing_simple, confidence) =
    confidence == "exact" && target_simple && crossing_simple
        ? "geometric_crossing"
        : "none";

// Function: _ps_seg_component_crossing_support_reason()
// Usage:
//   result = _ps_seg_component_crossing_support_reason(target_simple, crossing_simple, confidence);
// Description:
//   Explain the cross-component geometric seam support classification.
//   .
//   - Returns: reason string
// Arguments:
//   target_simple = target face loop simplicity flag
//   crossing_simple = crossing face loop simplicity flag
//   confidence = crossing confidence
function _ps_seg_component_crossing_support_reason(target_simple, crossing_simple, confidence) =
    confidence != "exact"
        ? "not_exact"
        : !target_simple
        ? "target_self_crossing"
        : !crossing_simple
        ? "crossing_self_crossing"
        : "component_crossing";

// Function: _ps_seg_boundary_support_kind()
// Usage:
//   result = _ps_seg_boundary_support_kind(source_kind);
// Description:
//   Classify a boundary seam as a printable support kind.
//   .
//   - Returns: support kind string, or `"none"`
// Arguments:
//   source_kind = boundary span public lineage
function _ps_seg_boundary_support_kind(source_kind) =
    source_kind == "generated_cut" ? "generated_cut" : "none";

// Function: _ps_seg_boundary_support_reason()
// Usage:
//   result = _ps_seg_boundary_support_reason(source_kind);
// Description:
//   Explain the boundary support classification decision.
//   .
//   - Returns: reason string
// Arguments:
//   source_kind = boundary span public lineage
function _ps_seg_boundary_support_reason(source_kind) =
    source_kind == "generated_cut" ? "generated_cut" : "not_generated_cut";

// Function: _ps_face_seam_segment_sites_from_context()
// Usage:
//   result = _ps_face_seam_segment_sites_from_context(face_ctx, eps, boundary_kind, include_boundary, include_foreign, filter_parent, include_crossings);
// Description:
//   Build edge-like placement sites for current-face seam segments from a face-local context.
//   .
//   - Returns: seam site records for `place_on_face_seam_segments(...)`
// Arguments:
//   face_ctx = face-local context
//   eps = segmentation controls
//   boundary_kind = boundary span kind filter
//   include_boundary = source controls
//   include_foreign = source controls
//   filter_parent = source controls
//   include_crossings = include cross-component geometric seams
//   split_material_spans = expand foreign/crossing cuts into material-classified arrangement spans
function _ps_face_seam_segment_sites_from_context(
    face_ctx,
    eps=1e-8,
    boundary_kind="generated_cut",
    include_boundary=true,
    include_foreign=true,
    filter_parent=true,
    include_crossings=true,
    split_material_spans=false,
    material_policy="single_shell"
) =
    let(
        face_pts3d_local = ps_face_local_context_pts3d_local(face_ctx),
        face_pts2d = ps_face_local_context_pts2d(face_ctx),
        face_idx = ps_face_local_context_idx(face_ctx),
        poly_faces_idx = ps_face_local_context_poly_faces_idx(face_ctx),
        poly_verts_local = ps_face_local_context_poly_verts_local(face_ctx),
        face_neighbors_idx = ps_face_local_context_neighbors_idx(face_ctx),
        face_dihedrals = ps_face_local_context_dihedrals(face_ctx),
        poly_center_local = ps_face_local_context_poly_center_local(face_ctx),
        target_context = ps_face_local_context_target_local_poly_context(face_ctx),
        enriched0 = ps_target_local_poly_context_enriched_poly(target_context),
        needs_cut_records = include_foreign || include_crossings,
        source_faces = !needs_cut_records || is_undef(enriched0)
            ? undef
            : let(oriented = _ps_enriched_poly_faces_oriented(enriched0))
                is_undef(oriented) ? _ps_enriched_poly_faces(enriched0) : oriented,
        crossing_scale = !needs_cut_records || is_undef(enriched0)
            ? 1
            : _ps_face_geom_placement_scale(
                _ps_enriched_poly_verts(enriched0),
                source_faces[face_idx],
                poly_verts_local,
                poly_faces_idx[face_idx]
            ),
        enriched = needs_cut_records
            ? _ps_enriched_poly_with_face_crossings(enriched0, face_idx, eps, crossing_scale)
            : enriched0,
        material_faces0 = is_undef(enriched)
            ? undef
            : _ps_enriched_poly_faces_material(enriched),
        material_faces_idx = is_undef(material_faces0) ? poly_faces_idx : material_faces0,
        material_partition = include_foreign || (include_crossings && material_policy == "signed_shell")
            ? _ps_face_cut_material_partition(face_ctx, eps, filter_parent, enriched, material_policy)
            : undef,
        boundary_sites = include_boundary
            ? _ps_face_boundary_span_sites(
                face_pts3d_local,
                face_idx,
                poly_faces_idx,
                poly_verts_local,
                face_neighbors_idx,
                face_dihedrals,
                eps,
                material_faces_idx
            )
            : [],
        boundary_filtered = [
            for (site = boundary_sites)
                if (_ps_seg_boundary_span_kind_matches(ps_boundary_span_site_kind(site), boundary_kind))
                    site
        ],
        target_simple = _ps_seg_face_loop_is_simple(face_pts3d_local, eps),
        boundary_out = [
            for (bi = [0:1:len(boundary_filtered)-1])
                let(site = boundary_filtered[bi])
                _ps_face_seam_segment_site(
                    bi,
                    ps_boundary_span_site_segment2d_local(site),
                    "boundary",
                    ps_boundary_span_site_kind(site),
                    is_undef(ps_boundary_span_site_adj_face_idx(site)) ? undef : "face",
                    ps_boundary_span_site_adj_face_idx(site),
                    ps_boundary_span_site_adj_face_normal_local(site),
                    ps_boundary_span_site_dihedral(site),
                    "exact",
                    site,
                    _ps_seg_boundary_support_kind(ps_boundary_span_site_kind(site)),
                    _ps_seg_boundary_support_reason(ps_boundary_span_site_kind(site)),
                    poly_center_local,
                    eps
                )
        ],
        foreign_records = include_foreign
            ? ps_face_foreign_intrusion_records(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched)
            : [],
        foreign_material_spans = [
            for (record = foreign_records)
                _ps_face_cut_site_clipped_material_spans(
                    material_partition,
                    ps_intrusion_segment2d_local(record),
                    face_pts2d,
                    split_material_spans,
                    eps
                )
        ],
        foreign_span_counts = [for (spans = foreign_material_spans) len(spans)],
        foreign_out = [
            for (fi = [0:1:len(foreign_records)-1])
                let(
                    record = foreign_records[fi],
                    foreign_idx = ps_intrusion_foreign_idx(record),
                    foreign_kind = ps_intrusion_foreign_kind(record),
                    confidence = ps_intrusion_confidence(record),
                    material_spans = is_undef(foreign_material_spans[fi]) ? [] : foreign_material_spans[fi],
                    foreign_n = foreign_kind == "face"
                        ? ps_face_frame_normal(poly_verts_local, material_faces_idx[foreign_idx], eps)
                        : undef,
                    foreign_simple = foreign_kind == "face"
                        ? _ps_seg_indexed_face_is_simple(poly_verts_local, poly_faces_idx, foreign_idx, eps)
                        : false
                )
                for (si = [0:1:len(material_spans)-1])
                    let(
                        span = material_spans[si],
                        material_exposures = span[2],
                        directed_exposures = is_undef(material_exposures)
                            ? []
                            : [for (sign = material_exposures) if (abs(sign) == 1) sign],
                        multi_shell_support = (material_policy == "signed_shell"
                                || material_policy == "raw_compound")
                            && !is_undef(material_exposures)
                            && _ps_list_contains(material_exposures, 1),
                        material_side_support = is_undef(material_exposures)
                            || len(directed_exposures) == 1
                            || multi_shell_support,
                        material_exposure_sign = len(directed_exposures) == 1
                            ? directed_exposures[0]
                            : multi_shell_support ? 1
                            : undef
                    )
                    _ps_face_seam_segment_site(
                        len(boundary_out) + _ps_seg_prefix_sum(foreign_span_counts, fi) + si,
                        [span[0], span[1]],
                        "foreign",
                        ps_intrusion_kind(record),
                        foreign_kind,
                        foreign_idx,
                        foreign_n,
                        ps_intrusion_dihedral(record),
                        confidence,
                        record,
                        material_side_support
                            ? _ps_seg_foreign_support_kind(target_simple, foreign_simple, foreign_kind, confidence)
                            : "none",
                        material_side_support
                            ? _ps_seg_foreign_support_reason(target_simple, foreign_simple, foreign_kind, confidence)
                            : "material_side_not_exposed",
                        poly_center_local,
                        eps,
                        material_exposure_sign
                    )
        ],
        crossing_records = include_crossings
            ? ps_face_component_crossing_records(face_pts2d, face_idx, poly_faces_idx, poly_verts_local, eps, filter_parent, enriched)
            : [],
        crossing_material_spans = [
            for (record = crossing_records)
                _ps_face_cut_site_clipped_material_spans(
                    material_partition,
                    ps_intrusion_segment2d_local(record),
                    face_pts2d,
                    split_material_spans,
                    eps
                )
        ],
        crossing_span_counts = [for (spans = crossing_material_spans) len(spans)],
        crossing_out = [
            for (ci = [0:1:len(crossing_records)-1])
                let(
                    record = crossing_records[ci],
                    crossing_idx = ps_intrusion_foreign_idx(record),
                    crossing_simple = _ps_seg_indexed_face_is_simple(poly_verts_local, poly_faces_idx, crossing_idx, eps),
                    material_spans = is_undef(crossing_material_spans[ci]) ? [] : crossing_material_spans[ci]
                )
                for (si = [0:1:len(material_spans)-1])
                    let(
                        span = material_spans[si],
                        material_exposures = span[2],
                        directed_exposures = is_undef(material_exposures)
                            ? []
                            : [for (sign = material_exposures) if (abs(sign) == 1) sign],
                        multi_shell_support = (material_policy == "signed_shell"
                                || material_policy == "raw_compound")
                            && !is_undef(material_exposures)
                            && _ps_list_contains(material_exposures, 1),
                        material_side_support = is_undef(material_exposures)
                            || len(directed_exposures) == 1
                            || multi_shell_support,
                        material_exposure_sign = len(directed_exposures) == 1
                            ? directed_exposures[0]
                            : multi_shell_support ? 1
                            : undef
                    )
                    _ps_face_seam_segment_site(
                        len(boundary_out)
                            + _ps_seg_prefix_sum(foreign_span_counts, len(foreign_span_counts))
                            + _ps_seg_prefix_sum(crossing_span_counts, ci)
                            + si,
                        [span[0], span[1]],
                        "crossing",
                        ps_intrusion_kind(record),
                        "face",
                        crossing_idx,
                        ps_face_frame_normal(poly_verts_local, material_faces_idx[crossing_idx], eps),
                        ps_intrusion_dihedral(record),
                        ps_intrusion_confidence(record),
                        record,
                        material_side_support
                            ? _ps_seg_component_crossing_support_kind(target_simple, crossing_simple, ps_intrusion_confidence(record))
                            : "none",
                        material_side_support
                            ? _ps_seg_component_crossing_support_reason(target_simple, crossing_simple, ps_intrusion_confidence(record))
                            : "material_side_not_exposed",
                        poly_center_local,
                        eps,
                        material_exposure_sign
                    )
        ]
    )
    concat(boundary_out, foreign_out, crossing_out);

// Function: ps_face_seam_segment_sites()
// Usage:
//   result = ps_face_seam_segment_sites(face_ctx, eps, boundary_kind, include_boundary, include_foreign, filter_parent, include_crossings, split_material_spans);
// Description:
//   Build edge-like placement sites for current-face seam segments from a face-local context.
//   .
//   - Returns: seam site records for `place_on_face_seam_segments(...)`
//   .
//   - Limitations/Gotchas: foreign and crossing sites contain only positive-length spans strictly inside the target face; boundary-only contacts are omitted
// Arguments:
//   face_ctx = face-local context
//   eps = segmentation controls
//   boundary_kind = boundary span kind filter
//   include_boundary = source controls
//   include_foreign = source controls
//   filter_parent = source controls
//   include_crossings = include cross-component geometric seams
//   split_material_spans = expand material-aware cuts into arrangement subspans; defaults to false to retain raw geometric seams
function ps_face_seam_segment_sites(
    face_ctx,
    eps=1e-8,
    boundary_kind="generated_cut",
    include_boundary=true,
    include_foreign=true,
    filter_parent=true,
    include_crossings=true,
    split_material_spans=false,
    material_policy="single_shell"
) =
    _ps_face_seam_segment_sites_from_context(
        face_ctx,
        eps,
        boundary_kind,
        include_boundary,
        include_foreign,
        filter_parent,
        include_crossings,
        split_material_spans,
        material_policy
    );

function _ps_seg_optional_idx_selected(idx, indices) =
    is_undef(indices) || is_undef(idx)
        ? true
        : is_list(indices)
            ? _ps_list_contains(indices, idx)
            : idx == indices;

// Module: place_on_face_seam_segments()
// Usage:
//   place_on_face_seam_segments(eps, coords, boundary_kind, include_boundary, include_foreign, filter_parent, foreign_indices, support_only, include_crossings);
// Description:
//   Place children on edge-like seam segments for the current placed face.
//   .
//   - Returns: none; exposes `$ps_seam_*` metadata and edge-compatible `$ps_edge_*` aliases
//   .
//   - Limitations/Gotchas: requires `place_on_faces(...)`; printable support classification is conservative and only promotes simple-face exact cuts plus non-source generated cuts
// Arguments:
//   eps = segmentation controls
//   coords = `"element"` or `"parent"`
//   boundary_kind = boundary span kind filter
//   include_boundary = source controls
//   include_foreign = source controls
//   filter_parent = source controls
//   foreign_indices = optional accepted foreign element id or ids
//   support_only = visit only classified printable support candidates
//   include_crossings = include cross-component geometric seams
module place_on_face_seam_segments(
    eps=1e-8,
    coords="element",
    boundary_kind="generated_cut",
    include_boundary=true,
    include_foreign=true,
    filter_parent=true,
    foreign_indices=undef,
    support_only=false,
    include_crossings=true,
    material_policy="single_shell"
) {
    assert(!is_undef($ps_face_pts3d_local), "place_on_face_seam_segments: requires place_on_faces context ($ps_face_pts3d_local)");
    assert(!is_undef($ps_face_pts2d), "place_on_face_seam_segments: requires place_on_faces context ($ps_face_pts2d)");
    assert(!is_undef($ps_face_idx), "place_on_face_seam_segments: requires place_on_faces context ($ps_face_idx)");
    assert(!is_undef($ps_face_local_context), "place_on_face_seam_segments: requires place_on_faces context ($ps_face_local_context)");
    assert(coords == "element" || coords == "parent", "place_on_face_seam_segments: coords must be \"element\" or \"parent\"");

    face_ctx = $ps_face_local_context;
    all_sites = ps_face_seam_segment_sites(
        face_ctx,
        eps,
        boundary_kind,
        include_boundary,
        include_foreign,
        filter_parent,
        include_crossings,
        support_only,
        material_policy
    );
    sites = [
        for (site = all_sites)
            if (_ps_seg_optional_idx_selected(ps_seam_site_foreign_idx(site), foreign_indices)
                    && (!support_only || ps_seam_site_is_support_candidate(site)))
                site
    ];

    for (site = sites) {
        $ps_seam_idx = ps_seam_site_idx(site);
        $ps_seam_count = len(sites);
        $ps_seam_total_count = len(all_sites);
        $ps_seam_source = ps_seam_site_source(site);
        $ps_seam_source_kind = ps_seam_site_source_kind(site);
        $ps_seam_foreign_kind = ps_seam_site_foreign_kind(site);
        $ps_seam_foreign_idx = ps_seam_site_foreign_idx(site);
        $ps_seam_len = ps_seam_site_len(site);
        $ps_seam_segment2d_local = ps_seam_site_segment2d_local(site);
        $ps_seam_edge_pts_local = ps_seam_site_edge_pts_local(site);
        $ps_seam_dihedral = ps_seam_site_dihedral(site);
        $ps_seam_confidence = ps_seam_site_confidence(site);
        $ps_seam_record = ps_seam_site_record(site);
        $ps_seam_foreign_normal_local = ps_seam_site_foreign_normal_local(site);
        $ps_seam_support_kind = ps_seam_site_support_kind(site);
        $ps_seam_support_reason = ps_seam_site_support_reason(site);
        $ps_seam_current_normal_seam_local = ps_seam_site_current_normal_seam_local(site);
        $ps_seam_material_exposure_sign = ps_seam_site_material_exposure_sign(site);
        $ps_seam_is_support_candidate = ps_seam_site_is_support_candidate(site);

        // Edge-compatible aliases for reusable edge child modules.
        $ps_edge_idx = undef;
        $ps_edge_len = ps_seam_site_len(site);
        $ps_edge_midradius = norm(ps_seam_site_center_local(site) - $ps_poly_center_local);
        $ps_edge_pts_local = ps_seam_site_edge_pts_local(site);
        $ps_edge_verts_idx = undef;
        $ps_edge_adj_faces_idx = is_undef(ps_seam_site_foreign_idx(site)) ? [$ps_face_idx] : [$ps_face_idx, ps_seam_site_foreign_idx(site)];
        $ps_edge_family_id = undef;
        $ps_edge_family_count = undef;

        if (coords == "element")
            multmatrix(ps_placement_frame_matrix(ps_seam_site_frame(site)))
                children();
        else
            children();
    }
}

// Module: place_on_face_visible_segments()
// Usage:
//   place_on_face_visible_segments(eps, filter_parent);
// Description:
//   Iterate the retained visible cells for the current placed face.
//   .
//   - Returns: none; exposes `$ps_vis_seg_*` metadata and calls children once per visible cell
// Arguments:
//   eps = tolerance
//   filter_parent = drop cuts that coincide with parent edges
module place_on_face_visible_segments(eps=1e-8, filter_parent=true) {
    assert(!is_undef($ps_face_pts2d), "place_on_face_visible_segments: requires place_on_faces context ($ps_face_pts2d)");
    assert(!is_undef($ps_face_idx), "place_on_face_visible_segments: requires place_on_faces context ($ps_face_idx)");
    assert(!is_undef($ps_poly_faces_idx), "place_on_face_visible_segments: requires place_on_faces context ($ps_poly_faces_idx)");
    assert(!is_undef($ps_poly_verts_local), "place_on_face_visible_segments: requires place_on_faces context ($ps_poly_verts_local)");

    segs = ps_face_visible_segments(
        $ps_face_pts2d,
        $ps_face_idx,
        $ps_poly_faces_idx,
        $ps_poly_verts_local,
        eps,
        filter_parent,
        ps_target_local_poly_context_enriched_poly($ps_target_local_poly_context)
    );
    for (si = [0:1:len(segs)-1]) {
        s = segs[si];
        $ps_vis_seg_idx = si;
        $ps_vis_seg_count = len(segs);
        $ps_vis_seg_vertex_count = len(s[0]);
        $ps_vis_seg_pts2d = s[0];
        $ps_vis_seg_pts3d_local = s[1];
        $ps_vis_seg_edge_ids = s[2];
        $ps_vis_seg_edge_kinds = s[3];
        children();
    }
}
