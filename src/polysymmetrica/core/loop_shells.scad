/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/loop_shells.scad

// ---------------------------------------------------------------------------
// PolySymmetrica - Generic projected loop shell helpers
// Builds closed polyhedron records from corresponding bottom/top 2D loops.

use <funcs.scad>

function _ps_ls_cross2(a, b) = a[0] * b[1] - a[1] * b[0];

function _ps_ls_orient2(a, b, c) =
    (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);

function _ps_ls_poly_area2(pts2d) =
    let(n = len(pts2d))
    (n < 3) ? 0 :
    ps_sum([for (i = [0:1:n-1]) let(j = (i + 1) % n) pts2d[i][0] * pts2d[j][1] - pts2d[j][0] * pts2d[i][1]]) / 2;

function _ps_ls_nonadj(n, i, j) =
    abs(i - j) > 1 && !(i == 0 && j == n - 1);

function _ps_ls_segment_proper_intersects(a, b, c, d, eps=1e-9) =
    let(
        r = b - a,
        s = d - c,
        den = _ps_ls_cross2(r, s),
        q = c - a,
        ta = (abs(den) <= eps) ? undef : _ps_ls_cross2(q, s) / den,
        tb = (abs(den) <= eps) ? undef : _ps_ls_cross2(q, r) / den
    )
    !is_undef(ta) && !is_undef(tb) && ta > eps && ta < 1 - eps && tb > eps && tb < 1 - eps;

function _ps_ls_loop_self_hits(loop2d, eps=1e-8) =
    let(n = len(loop2d))
    [
        for (i = [0:1:n-1])
            for (j = [i+1:1:n-1])
                if (_ps_ls_nonadj(n, i, j)
                        && _ps_ls_segment_proper_intersects(loop2d[i], loop2d[(i + 1) % n], loop2d[j], loop2d[(j + 1) % n], eps))
                    [i, j]
    ];

function _ps_ls_point_in_tri(p, a, b, c, sign, eps=1e-9) =
    let(
        o0 = sign * _ps_ls_orient2(a, b, p),
        o1 = sign * _ps_ls_orient2(b, c, p),
        o2 = sign * _ps_ls_orient2(c, a, p)
    )
    o0 >= -eps && o1 >= -eps && o2 >= -eps;

function _ps_ls_point_strictly_in_tri(p, a, b, c, sign, eps=1e-9) =
    sign * _ps_ls_orient2(a, b, p) > eps
        && sign * _ps_ls_orient2(b, c, p) > eps
        && sign * _ps_ls_orient2(c, a, p) > eps;

function _ps_ls_any_point_in_tri(pts, idxs, ia, ib, ic, sign, eps=1e-9) =
    len([
        for (idx = idxs)
            if (idx != ia && idx != ib && idx != ic
                    && norm(pts[idx] - pts[ia]) > eps
                    && norm(pts[idx] - pts[ib]) > eps
                    && norm(pts[idx] - pts[ic]) > eps
                    && _ps_ls_point_strictly_in_tri(pts[idx], pts[ia], pts[ib], pts[ic], sign, eps))
                1
    ]) > 0;

function _ps_ls_diagonal_clear(pts, idxs, ia, ic, eps=1e-9, j=0) =
    (j >= len(idxs)) ? true :
    let(
        a = pts[ia],
        b = pts[ic],
        c = pts[idxs[j]],
        d = pts[idxs[(j + 1) % len(idxs)]],
        shares_endpoint = norm(c - a) <= eps || norm(c - b) <= eps
            || norm(d - a) <= eps || norm(d - b) <= eps,
        crosses = !shares_endpoint && (
            _ps_ls_segment_proper_intersects(a, b, c, d, eps)
            || (_ps_ls_point_on_segment(c, a, b, eps) && norm(c - a) > eps && norm(c - b) > eps)
            || (_ps_ls_point_on_segment(d, a, b, eps) && norm(d - a) > eps && norm(d - b) > eps)
        )
    )
    !crosses && _ps_ls_diagonal_clear(pts, idxs, ia, ic, eps, j + 1);

function _ps_ls_ear_index(pts, idxs, sign, eps=1e-9, k=0) =
    (k >= len(idxs)) ? undef :
    let(
        n = len(idxs),
        ia = idxs[(k - 1 + n) % n],
        ib = idxs[k],
        ic = idxs[(k + 1) % n],
        convex = (sign * _ps_ls_orient2(pts[ia], pts[ib], pts[ic])) > eps,
        contains = convex ? _ps_ls_any_point_in_tri(pts, idxs, ia, ib, ic, sign, eps) : true,
        diagonal_clear = convex ? _ps_ls_diagonal_clear(pts, idxs, ia, ic, eps) : false
    )
    (convex && !contains && diagonal_clear) ? k : _ps_ls_ear_index(pts, idxs, sign, eps, k + 1);

function _ps_ls_loop_interior_point(pts, eps=1e-9) =
    let(
        n = len(pts),
        y_bands = [
            for (a = pts, b = pts)
                if (b[1] > a[1] + eps
                        && len([for (p = pts)
                            if (p[1] > a[1] + eps && p[1] < b[1] - eps) 1
                        ]) == 0)
                    (a[1] + b[1]) / 2
        ],
        probes = [
            for (y = y_bands)
                let(
                    crossings = [
                        for (i = [0:1:n-1])
                            let(
                                a = pts[i],
                                b = pts[(i + 1) % n],
                                crosses = (a[1] > y) != (b[1] > y)
                            )
                            if (crosses)
                                a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
                    ]
                )
                for (i = len(crossings) < 2 ? [] : [0:1:len(crossings)-2])
                    for (j = [i+1:1:len(crossings)-1])
                        let(probe = [(crossings[i] + crossings[j]) / 2, y])
                        if (_ps_ls_point_in_poly_evenodd(probe, pts, eps)) probe
        ],
        _probe = assert(n >= 3 && len(probes) > 0,
            "loop-shell interior probe requires a simple nondegenerate loop")
    )
    probes[0];

function _ps_ls_remove_at(list, idx) =
    [for (i = [0:1:len(list)-1]) if (i != idx) list[i]];

function _ps_ls_duplicate_position(pts, idxs, eps=1e-9) =
    let(
        hits = [
            for (k = [0:1:len(idxs)-1])
                if (len([
                    for (j = [0:1:len(idxs)-1])
                        if (j < k && norm(pts[idxs[k]] - pts[idxs[j]]) <= eps) 1
                ]) > 0) k
        ]
    )
    len(hits) == 0 ? undef : hits[0];

function _ps_ls_collinear_position(pts, idxs, eps=1e-9) =
    let(
        n = len(idxs),
        hits = [
            for (k = [0:1:n-1])
                if (abs(_ps_ls_orient2(
                        pts[idxs[(k - 1 + n) % n]],
                        pts[idxs[k]],
                        pts[idxs[(k + 1) % n]]
                    )) <= eps)
                    k
        ]
    )
    len(hits) == 0 ? undef : hits[0];

function _ps_ls_triangulate_idx(pts2d, eps=1e-9, idxs=undef, acc=[]) =
    let(
        ids = is_undef(idxs) ? [for (i = [0:1:len(pts2d)-1]) i] : idxs,
        area = _ps_ls_poly_area2(pts2d),
        sign = area >= 0 ? 1 : -1
    )
    (len(ids) < 3) ? acc :
    (len(ids) == 3) ? concat(acc, [ids]) :
    let(
        ear = _ps_ls_ear_index(pts2d, ids, sign, eps),
        n = len(ids),
        tri = is_undef(ear) ? [ids[0], ids[1], ids[2]] : [ids[(ear - 1 + n) % n], ids[ear], ids[(ear + 1) % n]],
        ids2 = is_undef(ear) ? _ps_ls_remove_at(ids, 1) : _ps_ls_remove_at(ids, ear)
    )
    _ps_ls_triangulate_idx(pts2d, eps, ids2, concat(acc, [tri]));

function _ps_ls_point_on_segment(pt, a, b, eps=1e-9) =
    abs(_ps_ls_orient2(a, b, pt)) <= eps
        && pt[0] >= min(a[0], b[0]) - eps && pt[0] <= max(a[0], b[0]) + eps
        && pt[1] >= min(a[1], b[1]) - eps && pt[1] <= max(a[1], b[1]) + eps;

function _ps_ls_segment_hits_hole(a, b, holes, eps=1e-9) =
    len([
        for (hole = holes)
            for (i = [0:1:len(hole)-1])
                let(c = hole[i], d = hole[(i + 1) % len(hole)])
                if (
                    _ps_ls_segment_proper_intersects(a, b, c, d, eps)
                    || (
                        _ps_ls_point_on_segment(c, a, b, eps)
                            && norm(c - a) > eps && norm(c - b) > eps
                    )
                    || (
                        _ps_ls_point_on_segment(d, a, b, eps)
                            && norm(d - a) > eps && norm(d - b) > eps
                    )
                ) 1
    ]) > 0;

function _ps_ls_point_in_poly_evenodd(pt, poly, eps=1e-9) =
    let(
        x = pt[0],
        y = pt[1],
        hits = [
            for (i = [0:1:len(poly)-1])
                let(
                    a = poly[i],
                    b = poly[(i + 1) % len(poly)],
                    crosses = (a[1] > y) != (b[1] > y),
                    x_at_y = crosses ? a[0] + (y - a[1]) * (b[0] - a[0]) / (b[1] - a[1]) : 0
                )
                if (crosses && x < x_at_y - eps) 1
        ]
    )
    len(hits) % 2 == 1;

function _ps_ls_triangulate_idx_strict(pts2d, eps=1e-9, idxs=undef, acc=[]) =
    let(
        ids = is_undef(idxs) ? [for (i = [0:1:len(pts2d)-1]) i] : idxs,
        area = _ps_ls_poly_area2(pts2d),
        sign = area >= 0 ? 1 : -1
    )
    (len(ids) < 3) ? acc :
    (len(ids) == 3) ? concat(acc, [ids]) :
    let(
        ear = _ps_ls_ear_index(pts2d, ids, sign, eps),
        duplicate = is_undef(ear) ? _ps_ls_duplicate_position(pts2d, ids, eps) : undef,
        collinear = is_undef(ear) && is_undef(duplicate) ? _ps_ls_collinear_position(pts2d, ids, eps) : undef,
        _ear = assert(!is_undef(ear) || !is_undef(duplicate) || !is_undef(collinear), "loop-shell cap triangulation could not find an ear"),
        n = len(ids),
        tri = is_undef(ear) ? [] : [ids[(ear - 1 + n) % n], ids[ear], ids[(ear + 1) % n]],
        ids2 = _ps_ls_remove_at(ids, is_undef(ear) ? (is_undef(duplicate) ? collinear : duplicate) : ear),
        acc2 = is_undef(ear) ? acc : concat(acc, [tri])
    )
    _ps_ls_triangulate_idx_strict(pts2d, eps, ids2, acc2);

function _ps_ls_bridge_candidate(outer, hole, oi, hi) =
    let(
        outer_point = outer[oi],
        current_idx = _ps_ls_first_point_idx(outer, outer_point),
        _idx = assert(!is_undef(current_idx), "loop-shell hole bridge could not locate outer vertex")
    )
    concat(
        [for (i = [0:1:len(outer)-1]) if (i <= current_idx) outer[i]],
        [for (k = [0:1:len(hole)-1]) hole[(hi + k) % len(hole)]],
        [hole[hi], outer_point],
        [for (i = [0:1:len(outer)-1]) if (i > current_idx) outer[i]]
    );

function _ps_ls_bridge_candidate_valid(outer, hole, oi, hi, eps=1e-8, all_holes=[], used_bridges=[]) =
    let(
        bridge = _ps_ls_bridge_candidate(outer, hole, oi, hi),
        hole_probe = _ps_ls_loop_interior_point(hole, eps),
        bridge_clear = !_ps_ls_segment_hits_hole(outer[oi], hole[hi], all_holes, eps),
        hole_clear = !_ps_ls_point_in_poly_evenodd(hole_probe, bridge, eps),
        bridge_crosses = len([
            for (used = used_bridges)
                if (_ps_ls_segment_proper_intersects(outer[oi], hole[hi], used[0], used[1], eps)) 1
        ]) > 0
    )
    bridge_clear && hole_clear && !bridge_crosses && len(_ps_ls_loop_self_hits(bridge, eps)) == 0;

// Prefer independent slits from the original outer boundary when it has
// enough vertices for every hole. For larger hole sets, chained bridges
// remain available so valid shells are not limited by the outer vertex count.
function _ps_ls_choose_bridge_pair(
    outer,
    hole,
    eps=1e-8,
    used_outer_points=[],
    all_holes=[],
    used_bridges=[],
    preferred_points=[]
) =
    let(
        pairs = [
            for (oi = [0:1:len(outer)-1])
                for (hi = [0:1:len(hole)-1]) [norm(outer[oi] - hole[hi]), oi, hi]
        ],
        valid = [
            for (pair = pairs)
                if (_ps_ls_bridge_candidate_valid(outer, hole, pair[1], pair[2], eps, all_holes, used_bridges)) pair
        ],
        valid_unused = [
            for (pair = valid)
                if (len([for (used = used_outer_points) if (norm(outer[pair[1]] - used) <= eps) 1]) == 0) pair
        ],
        valid_preferred = [
            for (pair = valid)
                if (len(all_holes) <= len(preferred_points)
                        && len([for (point = preferred_points) if (norm(outer[pair[1]] - point) <= eps) 1]) > 0)
                    pair
        ],
        valid_preferred_unused = [
            for (pair = valid_preferred)
                if (len([for (used = used_outer_points) if (norm(outer[pair[1]] - used) <= eps) 1]) == 0) pair
        ],
        _bridge_ok = assert(len(valid) > 0, "loop-shell hole bridge could not be constructed"),
        source = len(valid_preferred_unused) > 0 ? valid_preferred_unused
            : len(valid_preferred) > 0 ? valid_preferred
            : len(valid_unused) > 0 ? valid_unused
            : valid,
        best = min([for (pair = source) pair[0]])
    )
    [
        [for (pair = source) if (abs(pair[0] - best) <= 1e-12) pair[1]][0],
        [for (pair = source) if (abs(pair[0] - best) <= 1e-12) pair[2]][0]
    ];

function _ps_ls_line_normal(line) =
    [-line[1][1], line[1][0]];

function _ps_ls_line_intersection(line0, line1, eps=1e-9) =
    let(
        n0 = _ps_ls_line_normal(line0),
        n1 = _ps_ls_line_normal(line1),
        d0 = v_dot(n0, line0[0]),
        d1 = v_dot(n1, line1[0]),
        det = n0[0] * n1[1] - n0[1] * n1[0]
    )
    (abs(det) <= eps) ? undef :
    [
        (d0 * n1[1] - n0[1] * d1) / det,
        (n0[0] * d1 - d0 * n1[0]) / det
    ];

// Function: ps_loop_shell_projected_loop()
// Usage:
//   result = ps_loop_shell_projected_loop(lines, eps);
// Description:
//   Convert a circular list of projected boundary lines into loop vertices.
//   .
//   - Returns: 2D loop from intersections of adjacent lines
// Arguments:
//   lines = `[[point2d, dir2d, ...], ...]`
//   eps = parallel tolerance
function ps_loop_shell_projected_loop(lines, eps=1e-8) =
    let(n = len(lines))
    (n < 3) ? [] :
    [
        for (i = [0:1:n-1])
            let(hit = _ps_ls_line_intersection(lines[(i - 1 + n) % n], lines[i], eps))
            is_undef(hit) ? lines[i][0] : hit
    ];

function _ps_ls_cap_faces(loop2d, offset, target_area_sign, eps=1e-8) =
    [
        for (t = _ps_ls_triangulate_idx(loop2d, eps))
            let(
                area = _ps_ls_orient2(loop2d[t[0]], loop2d[t[1]], loop2d[t[2]]),
                oriented = (area * target_area_sign >= 0) ? t : [t[0], t[2], t[1]]
            )
            [for (idx = oriented) idx + offset]
    ];

function _ps_ls_cap_faces_from_triangles(loop2d, triangles, offset, target_area_sign, eps=1e-8) =
    [
        for (t = triangles)
            let(
                area = _ps_ls_orient2(loop2d[t[0]], loop2d[t[1]], loop2d[t[2]]),
                oriented = (area * target_area_sign >= 0) ? t : [t[0], t[2], t[1]]
            )
            if (abs(area) > eps) [for (idx = oriented) idx + offset]
    ];

function _ps_ls_side_faces(n, loop_area_sign) =
    [
        for (i = [0:1:n-1])
            let(j = (i + 1) % n)
            (loop_area_sign >= 0)
                ? [i, n + i, n + j, j]
                : [i, j, n + j, n + i]
    ];

function _ps_ls_side_faces_mapped(bottom_idxs, top_idxs, loop_area_sign) =
    [
        for (i = [0:1:len(bottom_idxs)-1])
            let(j = (i + 1) % len(bottom_idxs))
            (loop_area_sign >= 0)
                ? [bottom_idxs[i], top_idxs[i], top_idxs[j], bottom_idxs[j]]
                : [bottom_idxs[i], bottom_idxs[j], top_idxs[j], top_idxs[i]]
    ];

function _ps_ls_reverse_loop(pts) = [for (i = [len(pts)-1:-1:0]) pts[i]];

function _ps_ls_first_point_idx(points, point, eps=1e-8) =
    let(hits = [for (i = [0:1:len(points)-1]) if (norm(points[i] - point) <= eps) i])
    len(hits) == 0 ? undef : hits[0];

function _ps_ls_unique_points(points, eps=1e-8) =
    [
        for (i = [0:1:len(points)-1])
            if (_ps_ls_first_point_idx(points, points[i], eps) == i) points[i]
    ];

function _ps_ls_bridge_one(outer_reference, current, hole, eps=1e-8, used_outer_points=[], all_holes=[], used_bridges=[]) =
    let(
        hole_oriented = _ps_ls_poly_area2(hole) * _ps_ls_poly_area2(outer_reference) < 0
            ? hole
            : _ps_ls_reverse_loop(hole),
        pair = _ps_ls_choose_bridge_pair(
            current,
            hole_oriented,
            eps,
            used_outer_points,
            all_holes,
            used_bridges,
            outer_reference
        ),
        outer_point = current[pair[0]],
        current_idx = _ps_ls_first_point_idx(current, outer_point, eps),
        _idx = assert(!is_undef(current_idx), "loop-shell hole bridge could not locate outer vertex")
    )
    concat(
        [for (i = [0:1:len(current)-1]) if (i <= current_idx) current[i]],
        [for (k = [0:1:len(hole_oriented)-1]) hole_oriented[(pair[1] + k) % len(hole_oriented)]],
        [hole_oriented[pair[1]], outer_point],
        [for (i = [0:1:len(current)-1]) if (i > current_idx) current[i]]
    );

function _ps_ls_bridge_holes(outer, holes, eps=1e-8, hi=0, current=undef, used_outer_points=[], used_bridges=[]) =
    (hi >= len(holes)) ? (is_undef(current) ? outer : current) :
    let(
        base = is_undef(current) ? outer : current,
        hole_oriented = _ps_ls_poly_area2(holes[hi]) * _ps_ls_poly_area2(outer) < 0
            ? holes[hi]
            : _ps_ls_reverse_loop(holes[hi]),
        pair = _ps_ls_choose_bridge_pair(
            base,
            hole_oriented,
            eps,
            used_outer_points,
            holes,
            used_bridges,
            outer
        ),
        bridge_outer_point = base[pair[0]],
        bridge_segment = [bridge_outer_point, hole_oriented[pair[1]]]
    )
    _ps_ls_bridge_holes(
        outer,
        holes,
        eps,
        hi + 1,
        _ps_ls_bridge_one(outer, base, holes[hi], eps, used_outer_points, holes, used_bridges),
        concat(used_outer_points, [bridge_outer_point]),
        concat(used_bridges, [bridge_segment])
    );

function _ps_loop_shell_record(
    points,
    faces,
    bottom_loop2d,
    top_loop2d,
    z0,
    z1,
    source_kind,
    source_idx,
    lineage,
    capped_count,
    exposure_sign,
    bottom_hole_loops2d=[],
    top_hole_loops2d=[]
) =
    object(
        record_kind="loop_shell",
        points=points,
        faces=faces,
        bottom_loop2d=bottom_loop2d,
        top_loop2d=top_loop2d,
        z0=z0,
        z1=z1,
        source_kind=source_kind,
        source_idx=source_idx,
        lineage=lineage,
        capped_count=capped_count,
        exposure_sign=exposure_sign,
        bottom_hole_loops2d=bottom_hole_loops2d,
        top_hole_loops2d=top_hole_loops2d
    );

// Function: ps_loop_shell_from_loops()
// Usage:
//   result = ps_loop_shell_from_loops(bottom_loop2d, top_loop2d, z0, z1, source_kind, source_idx, lineage, capped_count, exposure_sign, eps);
// Description:
//   Build a generic projected loop shell record from cap loops.
//   .
//   - Returns: `ps_loop_shell` record
// Arguments:
//   bottom_loop2d = corresponding simple 2D loops
//   top_loop2d = corresponding simple 2D loops
//   z0 = cap Z planes
//   z1 = cap Z planes
//   source_kind = caller-owned metadata
//   source_idx = caller-owned metadata
//   lineage = caller-owned metadata
//   capped_count = optional metadata
//   exposure_sign = optional metadata
//   eps = tolerance
function ps_loop_shell_from_loops(
    bottom_loop2d,
    top_loop2d,
    z0,
    z1,
    source_kind="loop",
    source_idx=undef,
    lineage=[],
    capped_count=0,
    exposure_sign=undef,
    eps=1e-8
) =
    let(
        n = min(len(bottom_loop2d), len(top_loop2d)),
        _arity = assert(n >= 3, "ps_loop_shell_from_loops: loops need at least three vertices"),
        bottom = [for (i = [0:1:n-1]) bottom_loop2d[i]],
        top = [for (i = [0:1:n-1]) top_loop2d[i]],
        _same = assert(len(bottom_loop2d) == len(top_loop2d), "ps_loop_shell_from_loops: bottom/top loop arity mismatch"),
        _bottom_simple = assert(len(_ps_ls_loop_self_hits(bottom, eps)) == 0, "ps_loop_shell_from_loops: bottom cap loop self-intersects"),
        _top_simple = assert(len(_ps_ls_loop_self_hits(top, eps)) == 0, "ps_loop_shell_from_loops: top cap loop self-intersects"),
        points = concat(
            [for (p = bottom) [p[0], p[1], z0]],
            [for (p = top) [p[0], p[1], z1]]
        ),
        area = _ps_ls_poly_area2(bottom),
        area_sign = area >= 0 ? 1 : -1,
        faces = concat(
            _ps_ls_cap_faces(bottom, 0, 1, eps),
            _ps_ls_cap_faces(top, n, -1, eps),
            _ps_ls_side_faces(n, area_sign)
        )
    )
    _ps_loop_shell_record(
        points,
        faces,
        bottom,
        top,
        z0,
        z1,
        source_kind,
        source_idx,
        lineage,
        capped_count,
        exposure_sign
    );

// Function: ps_loop_shell_from_projected_lines()
// Usage:
//   result = ps_loop_shell_from_projected_lines(bottom_lines, top_lines, z0, z1, source_kind, source_idx, lineage, exposure_sign, eps);
// Description:
//   Build a generic projected loop shell record from projected line loops.
//   .
//   - Returns: `ps_loop_shell` record
// Arguments:
//   bottom_lines = `[[point2d, dir2d, was_capped, ...], ...]`
//   top_lines = `[[point2d, dir2d, was_capped, ...], ...]`
//   z0 =
//   z1 =
//   source_kind =
//   source_idx =
//   lineage =
//   exposure_sign =
//   eps =
function ps_loop_shell_from_projected_lines(
    bottom_lines,
    top_lines,
    z0,
    z1,
    source_kind="loop",
    source_idx=undef,
    lineage=[],
    exposure_sign=undef,
    eps=1e-8
) =
    let(
        bottom = ps_loop_shell_projected_loop(bottom_lines, eps),
        top = ps_loop_shell_projected_loop(top_lines, eps),
        capped_count = len([
            for (line = concat(bottom_lines, top_lines))
                if (len(line) > 2 && line[2]) 1
        ])
    )
    ps_loop_shell_from_loops(bottom, top, z0, z1, source_kind, source_idx, lineage, capped_count, exposure_sign, eps);

// Function: ps_loop_shell_from_projected_lines_with_holes()
// Usage:
//   result = ps_loop_shell_from_projected_lines_with_holes(bottom_lines, top_lines, bottom_hole_lines, top_hole_lines, z0, z1, source_kind, source_idx, lineage, exposure_sign, eps);
// Description:
//   Build a projected shell whose cap region contains zero or more holes.
//   The cap triangulation uses zero-width bridges internally; side walls stay
//   on the real outer and hole boundaries.
function ps_loop_shell_from_projected_lines_with_holes(
    bottom_lines,
    top_lines,
    bottom_hole_lines,
    top_hole_lines,
    z0,
    z1,
    source_kind="loop",
    source_idx=undef,
    lineage=[],
    exposure_sign=undef,
    eps=1e-8
) =
    let(
        outer_bottom = ps_loop_shell_projected_loop(bottom_lines, eps),
        outer_top = ps_loop_shell_projected_loop(top_lines, eps),
        holes_bottom = [for (lines = bottom_hole_lines) ps_loop_shell_projected_loop(lines, eps)],
        holes_top = [for (lines = top_hole_lines) ps_loop_shell_projected_loop(lines, eps)],
        cap_bottom = _ps_ls_bridge_holes(outer_bottom, holes_bottom, eps),
        cap_top = _ps_ls_bridge_holes(outer_top, holes_top, eps),
        cap_bottom_vertices = _ps_ls_unique_points(cap_bottom, eps),
        cap_top_vertices = _ps_ls_unique_points(cap_top, eps),
        cap_bottom_triangles_raw = _ps_ls_triangulate_idx_strict(cap_bottom, eps),
        cap_top_triangles_raw = _ps_ls_triangulate_idx_strict(cap_top, eps),
        cap_bottom_triangles = [
            for (triangle = cap_bottom_triangles_raw)
                [for (idx = triangle) _ps_ls_first_point_idx(cap_bottom_vertices, cap_bottom[idx], eps)]
        ],
        cap_top_triangles = [
            for (triangle = cap_top_triangles_raw)
                [for (idx = triangle) _ps_ls_first_point_idx(cap_top_vertices, cap_top[idx], eps)]
        ],
        cap_top_offset = len(cap_bottom_vertices),
        outer_bottom_idxs = [for (p = outer_bottom) _ps_ls_first_point_idx(cap_bottom_vertices, p, eps)],
        outer_top_idxs = [for (p = outer_top) cap_top_offset + _ps_ls_first_point_idx(cap_top_vertices, p, eps)],
        hole_bottom_idxs = [
            for (hole = holes_bottom)
                [for (p = hole) _ps_ls_first_point_idx(cap_bottom_vertices, p, eps)]
        ],
        hole_top_idxs = [
            for (hole = holes_top)
                [for (p = hole) cap_top_offset + _ps_ls_first_point_idx(cap_top_vertices, p, eps)]
        ],
        points = concat(
            [for (p = cap_bottom_vertices) [p[0], p[1], z0]],
            [for (p = cap_top_vertices) [p[0], p[1], z1]]
        ),
        faces = concat(
            _ps_ls_cap_faces_from_triangles(cap_bottom_vertices, cap_bottom_triangles, 0, 1, eps),
            _ps_ls_cap_faces_from_triangles(cap_top_vertices, cap_top_triangles, cap_top_offset, -1, eps),
            _ps_ls_side_faces_mapped(outer_bottom_idxs, outer_top_idxs,
                _ps_ls_poly_area2(outer_bottom) >= 0 ? 1 : -1),
            [
                for (hi = [0:1:len(holes_bottom)-1])
                    each _ps_ls_side_faces_mapped(
                        hole_bottom_idxs[hi],
                        hole_top_idxs[hi],
                        _ps_ls_poly_area2(holes_bottom[hi]) >= 0 ? -1 : 1
                    )
            ]
        )
    )
    _ps_loop_shell_record(
        points,
        faces,
        outer_bottom,
        outer_top,
        z0,
        z1,
        source_kind,
        source_idx,
        lineage,
        0,
        exposure_sign,
        holes_bottom,
        holes_top
    );

// Function: ps_loop_shell_points()
// Usage:
//   result = ps_loop_shell_points(shell);
// Description:
//   Get loop-shell polyhedron points.
//   .
//   - Returns: point list
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_points(shell) = shell["points"];

// Function: ps_loop_shell_faces()
// Usage:
//   result = ps_loop_shell_faces(shell);
// Description:
//   Get loop-shell polyhedron faces.
//   .
//   - Returns: face index list
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_faces(shell) = shell["faces"];

// Function: ps_loop_shell_bottom_loop2d()
// Usage:
//   result = ps_loop_shell_bottom_loop2d(shell);
// Description:
//   Get bottom cap loop in local XY.
//   .
//   - Returns: 2D loop at `z0`
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_bottom_loop2d(shell) = shell["bottom_loop2d"];

// Function: ps_loop_shell_top_loop2d()
// Usage:
//   result = ps_loop_shell_top_loop2d(shell);
// Description:
//   Get top cap loop in local XY.
//   .
//   - Returns: 2D loop at `z1`
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_top_loop2d(shell) = shell["top_loop2d"];

// Function: ps_loop_shell_bottom_hole_loops2d()
// Usage:
//   holes = ps_loop_shell_bottom_hole_loops2d(shell);
// Description:
//   Get bottom-cap hole loops in local XY.
//   .
//   - Returns: list of 2D loops, empty when the cap has no holes
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_bottom_hole_loops2d(shell) = shell["bottom_hole_loops2d"];

// Function: ps_loop_shell_top_hole_loops2d()
// Usage:
//   holes = ps_loop_shell_top_hole_loops2d(shell);
// Description:
//   Get top-cap hole loops in local XY.
//   .
//   - Returns: list of 2D loops, empty when the cap has no holes
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_top_hole_loops2d(shell) = shell["top_hole_loops2d"];

// Function: ps_loop_shell_z0()
// Usage:
//   result = ps_loop_shell_z0(shell);
// Description:
//   Get bottom Z.
//   .
//   - Returns: `z0`
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_z0(shell) = shell["z0"];

// Function: ps_loop_shell_z1()
// Usage:
//   result = ps_loop_shell_z1(shell);
// Description:
//   Get top Z.
//   .
//   - Returns: `z1`
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_z1(shell) = shell["z1"];

// Function: ps_loop_shell_source_kind()
// Usage:
//   result = ps_loop_shell_source_kind(shell);
// Description:
//   Get caller-owned source kind.
//   .
//   - Returns: source kind string
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_source_kind(shell) = shell["source_kind"];

// Function: ps_loop_shell_source_idx()
// Usage:
//   result = ps_loop_shell_source_idx(shell);
// Description:
//   Get caller-owned source index.
//   .
//   - Returns: source index
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_source_idx(shell) = shell["source_idx"];

// Function: ps_loop_shell_lineage()
// Usage:
//   result = ps_loop_shell_lineage(shell);
// Description:
//   Get caller-owned lineage metadata.
//   .
//   - Returns: lineage value
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_lineage(shell) = shell["lineage"];

// Function: ps_loop_shell_capped_count()
// Usage:
//   result = ps_loop_shell_capped_count(shell);
// Description:
//   Get capped projection count.
//   .
//   - Returns: capped projection count
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_capped_count(shell) = shell["capped_count"];

// Function: ps_loop_shell_exposure_sign()
// Usage:
//   result = ps_loop_shell_exposure_sign(shell);
// Description:
//   Get optional exposure sign.
//   .
//   - Returns: exposure sign, or `undef`
// Arguments:
//   shell = `ps_loop_shell` record
function ps_loop_shell_exposure_sign(shell) = shell["exposure_sign"];

// Function: ps_loop_shell_describe_str()
// Usage:
//   result = ps_loop_shell_describe_str(shell, detail, kvpair_to_str, field_sep);
// Description:
//   Build a description string for a loop shell record.
//   .
//   - Returns: description string
// Arguments:
//   shell = loop shell record
//   detail = detail level
//   kvpair_to_str = optional key/value formatter
//   field_sep = field separator
function ps_loop_shell_describe_str(shell, detail=0, kvpair_to_str=undef, field_sep=", ") =
    ps_describe_record_str(
        "LoopShell",
        [
            ps_describe_kvpair_str("source_kind", ps_loop_shell_source_kind(shell), kvpair_to_str),
            ps_describe_kvpair_str("source_idx", ps_loop_shell_source_idx(shell), kvpair_to_str),
            ps_describe_kvpair_str("point_count", len(ps_loop_shell_points(shell)), kvpair_to_str),
            ps_describe_kvpair_str("face_count", len(ps_loop_shell_faces(shell)), kvpair_to_str)
        ],
        detail,
        [
            ps_describe_kvpair_str("bottom_loop2d", ps_loop_shell_bottom_loop2d(shell), kvpair_to_str),
            ps_describe_kvpair_str("top_loop2d", ps_loop_shell_top_loop2d(shell), kvpair_to_str),
            ps_describe_kvpair_str("z0", ps_loop_shell_z0(shell), kvpair_to_str),
            ps_describe_kvpair_str("z1", ps_loop_shell_z1(shell), kvpair_to_str),
            ps_describe_kvpair_str("lineage", ps_loop_shell_lineage(shell), kvpair_to_str),
            ps_describe_kvpair_str("capped_count", ps_loop_shell_capped_count(shell), kvpair_to_str),
            ps_describe_kvpair_str("exposure_sign", ps_loop_shell_exposure_sign(shell), kvpair_to_str)
        ],
        field_sep
    );

// Module: ps_loop_shell_describe()
// Usage:
//   ps_loop_shell_describe(shell, detail, kvpair_to_str, field_sep);
// Description:
//   Echo a loop-shell description.
//   .
//   - Returns: none
// Arguments:
//   shell = loop shell record
//   detail = detail level
//   kvpair_to_str = optional key/value formatter
//   field_sep = field separator
module ps_loop_shell_describe(shell, detail=0, kvpair_to_str=undef, field_sep=", ") {
    echo(ps_loop_shell_describe_str(shell, detail, kvpair_to_str, field_sep));
}

// Module: ps_loop_shell()
// Usage:
//   ps_loop_shell(shell, convexity);
// Description:
//   Emit a generic loop-shell polyhedron.
//   .
//   - Returns: none
// Arguments:
//   shell = `ps_loop_shell` record
//   convexity = OpenSCAD hint
module ps_loop_shell(shell, convexity=6) {
    assert(shell["record_kind"] == "loop_shell", "ps_loop_shell: bad shell kind");
    polyhedron(
        points = ps_loop_shell_points(shell),
        faces = ps_loop_shell_faces(shell),
        convexity = convexity
    );
}
