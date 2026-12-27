/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/face_regions.scad

// ---------------------------------------------------------------------------
// PolySymmetrica - Face-region volume helpers
// Builds positive face-local volumes from filled face boundary spans.

use <funcs.scad>
use <enriched_poly.scad>
use <loop_shells.scad>
use <segments.scad>
use <vertex.scad>

// Function: _ps_fr_orient2()
// Usage:
//   result = _ps_fr_orient2(a, b, c);
// Description:
//   Signed 2D triangle orientation.
//   .
//   - Returns: positive for left turn, negative for right turn, zero for colinear
// Arguments:
//   a = 2D points
//   b = 2D points
//   c = 2D points
function _ps_fr_orient2(a, b, c) =
    (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);

// Function: _ps_fr_line2_intersect()
// Usage:
//   result = _ps_fr_line2_intersect(n0, d0, n1, d1, eps);
// Description:
//   Intersect 2D lines represented as `n dot p = d`.
//   .
//   - Returns: 2D intersection point, or `undef` for near-parallel lines
// Arguments:
//   n0 =
//   d0 =
//   n1 = line equations
//   d1 = line equations
//   eps = parallel tolerance
function _ps_fr_line2_intersect(n0, d0, n1, d1, eps=1e-12) =
    let(det = n0[0]*n1[1] - n0[1]*n1[0])
    (abs(det) < eps) ? undef
  : [
        (d0*n1[1] - n0[1]*d1) / det,
        (n0[0]*d1 - d0*n1[0]) / det
    ];

// Function: _ps_fr_line_normal()
// Usage:
//   result = _ps_fr_line_normal(line);
// Description:
//   Build a left-hand normal for a 2D point+direction line.
//   .
//   - Returns: 2D normal vector
// Arguments:
//   line = `[point2d, dir2d, ...]`
function _ps_fr_line_normal(line) =
    [-line[1][1], line[1][0]];

// Function: _ps_fr_line_intersection()
// Usage:
//   result = _ps_fr_line_intersection(line0, line1, eps);
// Description:
//   Intersect two 2D point+direction lines.
//   .
//   - Returns: 2D intersection point, or `undef` for near-parallel lines
// Arguments:
//   line0 = `[point2d, dir2d, ...]`
//   line1 = `[point2d, dir2d, ...]`
//   eps = parallel tolerance
function _ps_fr_line_intersection(line0, line1, eps=1e-9) =
    let(
        n0 = _ps_fr_line_normal(line0),
        n1 = _ps_fr_line_normal(line1),
        d0 = v_dot(n0, line0[0]),
        d1 = v_dot(n1, line1[0])
    )
    _ps_fr_line2_intersect(n0, d0, n1, d1, eps);

// Function: _ps_fr_span_source_point()
// Usage:
//   result = _ps_fr_span_source_point(face_pts3d_local, site, t);
// Description:
//   Reconstruct a boundary-span point on its source edge.
//   .
//   - Returns: face-local 3D point, or `undef` when source edge metadata is missing
// Arguments:
//   face_pts3d_local = source face loop
//   site = boundary-span site
//   t = source-edge parameter
function _ps_fr_span_source_point(face_pts3d_local, site, t) =
    let(
        source_edge_idx = ps_boundary_span_site_source_edge_idx(site),
        n = len(face_pts3d_local),
        a = is_undef(source_edge_idx) ? undef : face_pts3d_local[source_edge_idx],
        b = is_undef(source_edge_idx) ? undef : face_pts3d_local[(source_edge_idx + 1) % n]
    )
    (is_undef(a) || is_undef(b)) ? undef : a + (b - a) * t;

// Function: _ps_fr_span_seg3d()
// Usage:
//   result = _ps_fr_span_seg3d(face_pts3d_local, site);
// Description:
//   Reconstruct the source-edge 3D segment for one boundary-span site.
//   .
//   - Returns: `[p0, p1]` in face-local 3D, falling back to the planar span when source data is absent
// Arguments:
//   face_pts3d_local = source face loop
//   site = boundary-span site
function _ps_fr_span_seg3d(face_pts3d_local, site) =
    let(
        p0 = _ps_fr_span_source_point(face_pts3d_local, site, ps_boundary_span_site_source_t0(site)),
        p1 = _ps_fr_span_source_point(face_pts3d_local, site, ps_boundary_span_site_source_t1(site)),
        seg2d = ps_boundary_span_site_segment2d_local(site)
    )
    (is_undef(p0) || is_undef(p1))
        ? [[seg2d[0][0], seg2d[0][1], 0], [seg2d[1][0], seg2d[1][1], 0]]
        : [p0, p1];

// Function: _ps_fr_span_exterior_ray()
// Usage:
//   result = _ps_fr_span_exterior_ray(site);
// Description:
//   Return the current-face in-plane ray out of the filled side of a span.
//   .
//   - Returns: span-local unit ray `[0,+/-1,0]` pointing outside the filled region
// Arguments:
//   site = boundary-span site
function _ps_fr_span_exterior_ray(site) =
    [0, (ps_boundary_span_site_filled_side(site) < 0) ? 1 : -1, 0];

// Function: _ps_fr_span_filled_ray()
// Usage:
//   result = _ps_fr_span_filled_ray(site);
// Description:
//   Return the current-face in-plane ray into the filled side of a span.
//   .
//   - Returns: span-local unit ray `[0,+/-1,0]` pointing inside the filled region
// Arguments:
//   site = boundary-span site
function _ps_fr_span_filled_ray(site) =
    [0, (ps_boundary_span_site_filled_side(site) < 0) ? -1 : 1, 0];

// Function: _ps_fr_cell_winding_signs()
// Usage:
//   result = _ps_fr_cell_winding_signs(face_pts3d_local, cells, eps);
// Description:
//   Build winding signs for arrangement cells under the source face loop.
//   .
//   - Returns: list of cell winding signs (`+1`, `-1`, or `0`)
// Arguments:
//   face_pts3d_local = source face loop
//   cells = face arrangement cells
//   eps = tolerance
function _ps_fr_cell_winding_signs(face_pts3d_local, cells, eps=1e-8) =
    let(face_pts2d = ps_xy(face_pts3d_local))
    [
        for (cell = cells)
            let(
                probe = _ps_seg_cycle_probe_point(cell[0], eps),
                wn = _ps_seg_signed_winding_2d(probe, face_pts2d, eps)
            )
            (wn > 0) ? 1 : (wn < 0) ? -1 : 0
    ];

// Function: _ps_fr_span_face_plane_ray()
// Usage:
//   result = _ps_fr_span_face_plane_ray(site, input_sign, cell_winding_signs);
// Description:
//   Select the face-plane ray used by anti-interference projection.
//   .
//   - Returns: exterior ray for same-winding cells, filled ray for opposite-winding cells
// Arguments:
//   site = boundary-span site
//   input_sign = source face signed-area sign
//   cell_winding_signs = per-arrangement-cell winding signs
function _ps_fr_span_face_plane_ray(site, input_sign, cell_winding_signs) =
    let(
        cell_idx = ps_boundary_span_site_filled_cell_idx(site),
        cell_sign =
            (is_undef(cell_idx) || cell_idx < 0 || cell_idx >= len(cell_winding_signs))
                ? 0
                : cell_winding_signs[cell_idx],
        same_winding = (cell_sign == 0) || (cell_sign == input_sign)
    )
    same_winding ? _ps_fr_span_exterior_ray(site) : _ps_fr_span_filled_ray(site);

// Function: _ps_fr_span_exposure_sign()
// Usage:
//   result = _ps_fr_span_exposure_sign(site, input_sign, cell_winding_signs);
// Description:
//   Classify one boundary span's filled cell relative to the source face winding.
//   .
//   - Returns: `+1` for same- or zero-winding/top-exposed cells, `-1` for opposite-winding/bottom-exposed cells
// Arguments:
//   site = boundary-span site
//   input_sign = source face signed-area sign
//   cell_winding_signs = per-arrangement-cell winding signs
function _ps_fr_span_exposure_sign(site, input_sign, cell_winding_signs) =
    let(
        cell_idx = ps_boundary_span_site_filled_cell_idx(site),
        cell_sign =
            (is_undef(cell_idx) || cell_idx < 0 || cell_idx >= len(cell_winding_signs))
                ? 0
                : cell_winding_signs[cell_idx]
    )
    (cell_sign == 0 || cell_sign == input_sign) ? 1 : -1;

// Function: _ps_fr_loop_exposure_sign()
// Usage:
//   result = _ps_fr_loop_exposure_sign(loop_sites, input_sign, cell_winding_signs);
// Description:
//   Classify a boundary loop's filled region exposure relative to the source face winding.
//   .
//   - Returns: `+1` for same- or zero-winding/top-exposed loops, `-1` for opposite-winding/bottom-exposed loops
// Arguments:
//   loop_sites = sites for one boundary loop
//   input_sign = source face signed-area sign
//   cell_winding_signs = per-arrangement-cell winding signs
function _ps_fr_loop_exposure_sign(loop_sites, input_sign, cell_winding_signs) =
    let(
        signs = [for (site = loop_sites) _ps_fr_span_exposure_sign(site, input_sign, cell_winding_signs)],
        first = len(signs) == 0 ? 0 : signs[0],
        mixed_count = len([for (sign = signs) if (sign != first) 1]),
        _has_sites = assert(len(signs) > 0, "ps_face_region_loop_shells: boundary loop has no sites"),
        _consistent = assert(mixed_count == 0, "ps_face_region_loop_shells: boundary loop mixes exposure signs")
    )
    first;

// Function: _ps_fr_span_bisector_dir_span_local()
// Usage:
//   result = _ps_fr_span_bisector_dir_span_local(site, input_sign, cell_winding_signs, eps);
// Description:
//   Build the anti-interference bisector direction in span-local coords.
//   .
//   - Returns: span-local unit direction between the selected face-plane ray and adjacent-face +Z branch
// Arguments:
//   site = boundary-span site
//   input_sign = source face signed-area sign
//   cell_winding_signs = per-arrangement-cell winding signs
//   eps = zero-length tolerance
function _ps_fr_span_bisector_dir_span_local(site, input_sign, cell_winding_signs, eps=1e-8) =
    let(
        face_ray = _ps_fr_span_face_plane_ray(site, input_sign, cell_winding_signs),
        adj0 = ps_boundary_span_site_adj_face_dir_span_local(site),
        adj_unit = (is_undef(adj0) || norm(adj0) <= eps) ? undef : v_norm(adj0),
        raw = is_undef(adj_unit) ? [0, 0, 1] : face_ray + adj_unit
    )
    (norm(raw) <= eps) ? [0, 0, 1] : v_norm(raw);

// Function: _ps_fr_span_to_face_local()
// Usage:
//   result = _ps_fr_span_to_face_local(site, v_span);
// Description:
//   Transform a span-local vector into current face-local coordinates.
//   .
//   - Returns: face-local vector
// Arguments:
//   site = boundary-span site
//   v_span = span-local vector
function _ps_fr_span_to_face_local(site, v_span) =
    ps_boundary_span_site_ex_local(site) * v_span[0]
        + ps_boundary_span_site_ey_local(site) * v_span[1]
        + ps_boundary_span_site_ez_local(site) * v_span[2];

// Function: _ps_fr_span_bisector_dir_local()
// Usage:
//   result = _ps_fr_span_bisector_dir_local(site, input_sign, cell_winding_signs, eps);
// Description:
//   Build the anti-interference bisector direction in face-local coords.
//   .
//   - Returns: face-local unit direction
// Arguments:
//   site = boundary-span site
//   input_sign = source face signed-area sign
//   cell_winding_signs = per-arrangement-cell winding signs
//   eps = zero-length tolerance
function _ps_fr_span_bisector_dir_local(site, input_sign, cell_winding_signs, eps=1e-8) =
    v_norm(_ps_fr_span_to_face_local(site, _ps_fr_span_bisector_dir_span_local(site, input_sign, cell_winding_signs, eps)));

// Function: _ps_fr_project_offset()
// Usage:
//   result = _ps_fr_project_offset(dz, dir_z, max_project, eps);
// Description:
//   Compute scalar projection distance needed to reach a target Z plane.
//   .
//   - Returns: scalar offset along the projection direction
// Arguments:
//   dz = target minus source Z
//   dir_z = projection direction Z
//   max_project = optional cap
//   eps = near-flat tolerance
function _ps_fr_project_offset(dz, dir_z, max_project=undef, eps=1e-8) =
    let(
        _ok = assert(
            abs(dz) <= eps || abs(dir_z) > eps || !is_undef(max_project),
            "ps_face_region_loop_shells: projection direction is too close to parallel to target Z plane; set max_project"
        )
    )
    (abs(dz) <= eps) ? 0 :
    (abs(dir_z) <= eps)
        ? (dz >= 0 ? 1 : -1) * abs(max_project)
        : let(
            raw = dz / dir_z,
            cap = is_undef(max_project) ? undef : abs(max_project)
        )
        is_undef(cap) ? raw : ps_clamp(raw, -cap, cap);

// Function: _ps_fr_project_was_capped()
// Usage:
//   result = _ps_fr_project_was_capped(dz, dir_z, max_project, eps);
// Description:
//   Report whether a projection offset would be capped.
//   .
//   - Returns: boolean
// Arguments:
//   dz = target minus source Z
//   dir_z = projection direction Z
//   max_project = optional cap
//   eps = near-flat tolerance
function _ps_fr_project_was_capped(dz, dir_z, max_project=undef, eps=1e-8) =
    is_undef(max_project) ? false :
    (abs(dz) <= eps) ? false :
    (abs(dir_z) <= eps) ? true :
    abs(dz / dir_z) > abs(max_project) + eps;

// Function: _ps_fr_boundary_inset_face_offset()
// Usage:
//   result = _ps_fr_boundary_inset_face_offset(site, dir, boundary_inset, boundary_inset_mode, eps);
// Description:
//   Convert requested boundary clearance to a face-plane line shift.
//   .
//   - Returns: face-plane offset to apply toward the filled side
// Arguments:
//   site = boundary-span site
//   dir = anti-interference projection direction
//   boundary_inset = requested clearance
//   boundary_inset_mode = `"side"` or `"face"`
//   eps = tolerance
function _ps_fr_boundary_inset_face_offset(site, dir, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    let(
        _mode = assert(
            boundary_inset_mode == "side" || boundary_inset_mode == "face",
            "ps_face_region_loop_shells: boundary_inset_mode must be \"side\" or \"face\""
        )
    )
    (boundary_inset <= eps) ? 0 :
    (boundary_inset_mode == "face") ? boundary_inset :
    let(
        edge_dir = ps_boundary_span_site_ex_local(site),
        filled_dir = _ps_fr_span_to_face_local(site, _ps_fr_span_filled_ray(site)),
        side_n_raw = v_cross(edge_dir, dir),
        side_n = (norm(side_n_raw) <= eps) ? undef : v_norm(side_n_raw),
        denom = is_undef(side_n) ? 0 : abs(v_dot(side_n, filled_dir))
    )
    (denom <= eps) ? boundary_inset : boundary_inset / denom;

// Function: _ps_fr_project_span_line()
// Usage:
//   result = _ps_fr_project_span_line(face_pts3d_local, site, z, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps);
// Description:
//   Project one boundary span to a target Z plane as a 2D line.
//   .
//   - Returns: `[point2d, dir2d, was_capped, span_idx, source_edge_idx]`
// Arguments:
//   face_pts3d_local = source face loop
//   site = boundary-span site
//   z = target face-local Z
//   input_sign = anti-interference direction context
//   cell_winding_signs = anti-interference direction context
//   max_project = optional cap
//   boundary_inset = positive shift toward filled side
//   boundary_inset_mode = `"side"` or `"face"`
//   eps = tolerance
function _ps_fr_project_span_line(face_pts3d_local, site, z, input_sign, cell_winding_signs, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    let(
        seg3d = _ps_fr_span_seg3d(face_pts3d_local, site),
        mid = (seg3d[0] + seg3d[1]) / 2,
        dir = _ps_fr_span_bisector_dir_local(site, input_sign, cell_winding_signs, eps),
        offset = _ps_fr_project_offset(z - mid[2], dir[2], max_project, eps),
        p = mid + dir * offset,
        inset_dir3 = _ps_fr_span_to_face_local(site, _ps_fr_span_filled_ray(site)),
        inset_dir2_raw = [inset_dir3[0], inset_dir3[1]],
        inset_dir2 = (norm(inset_dir2_raw) <= eps) ? [0, 0] : v_norm(inset_dir2_raw),
        inset_offset = _ps_fr_boundary_inset_face_offset(site, dir, boundary_inset, boundary_inset_mode, eps),
        p_inset = [p[0], p[1]] + inset_dir2 * inset_offset,
        ex = ps_boundary_span_site_ex_local(site),
        ex2d = [ex[0], ex[1]],
        line_dir = (norm(ex2d) <= eps) ? [1, 0] : v_norm(ex2d)
    )
    [
        p_inset,
        line_dir,
        _ps_fr_project_was_capped(z - mid[2], dir[2], max_project, eps),
        ps_boundary_span_site_idx(site),
        ps_boundary_span_site_source_edge_idx(site)
    ];

function _ps_fr_span_end_source_vertex_idx(site, face, eps=1e-8) =
    let(
        source_edge_idx = ps_boundary_span_site_source_edge_idx(site),
        source_t1 = ps_boundary_span_site_source_t1(site)
    )
    (is_undef(source_edge_idx) || source_edge_idx < 0 || source_edge_idx >= len(face))
        ? undef
        : (abs(source_t1 - 1) <= eps)
            ? face[(source_edge_idx + 1) % len(face)]
            : (abs(source_t1) <= eps)
                ? face[source_edge_idx]
                : undef;

function _ps_fr_vertex_raw_cap_points(poly_verts_local, vertex_idx, neighbors_idx, inset, eps=1e-8) =
    let(vertex_pt = poly_verts_local[vertex_idx])
    [
        for (ni = neighbors_idx)
            let(
                dir = poly_verts_local[ni] - vertex_pt,
                len_dir = norm(dir),
                _len = assert(len_dir > eps, str("ps_face_region_loop_shells: zero-length vertex fan edge at vertex ", vertex_idx))
            )
            vertex_pt + dir / len_dir * inset
    ];

function _ps_fr_vertex_clip_spec(vertex_idx, dir, fallback_point) =
    [vertex_idx, dir, fallback_point];

function _ps_fr_vertex_clip_spec_vertex_idx(spec) = spec[0];

function _ps_fr_vertex_clip_spec_dir(spec) = spec[1];

function _ps_fr_vertex_clip_spec_fallback_point(spec) = spec[2];

function _ps_fr_vertex_clip_spec_for_vertex(poly_faces_idx, poly_verts_local, edges, edge_faces, face_idx, vertex_idx, boundary_inset=0, eps=1e-8) =
    (is_undef(vertex_idx) || boundary_inset <= eps) ? undef :
    let(
        poly_local = _ps_poly_object(poly_verts_local, poly_faces_idx, 1),
        closed_fan = _ps_vertex_has_closed_fan(poly_faces_idx, edges, edge_faces, vertex_idx),
        fig = closed_fan ? ps_vertex_figure(poly_local, vertex_idx, edges, edge_faces) : undef,
        faces_idx = closed_fan ? ps_vertex_figure_faces_idx(fig) : [],
        neighbors_idx = closed_fan ? ps_vertex_figure_neighbors_idx(fig) : [],
        valence = len(neighbors_idx),
        face_pos = _ps_index_of(faces_idx, face_idx)
    )
    (!closed_fan || valence <= 3 || face_pos < 0) ? undef :
    let(
        vertex_pt = poly_verts_local[vertex_idx],
        raw_pts = _ps_fr_vertex_raw_cap_points(poly_verts_local, vertex_idx, neighbors_idx, boundary_inset, eps)
    )
    let(
        cap_pts = ps_vertex_figure_points_from_raw(vertex_pt, raw_pts, "edge_fraction", eps),
        prev_i = (face_pos - 1 + valence) % valence,
        next_i = face_pos,
        p0 = ps_xy([cap_pts[prev_i]])[0],
        p1 = ps_xy([cap_pts[next_i]])[0],
        dir = p1 - p0,
        len_dir = norm(dir)
    )
    (len_dir <= eps) ? undef : _ps_fr_vertex_clip_spec(vertex_idx, dir / len_dir, p0);

function _ps_fr_vertex_clip_line_from_spec(spec, prev_span_line, next_span_line, eps=1e-8) =
    is_undef(spec) ? undef :
    let(
        dir = _ps_fr_vertex_clip_spec_dir(spec),
        fallback_point = _ps_fr_vertex_clip_spec_fallback_point(spec),
        miter = _ps_fr_line_intersection(prev_span_line, next_span_line, eps),
        line_point = is_undef(miter) ? fallback_point : miter
    )
    [
        line_point,
        dir,
        false,
        str("vertex:", _ps_fr_vertex_clip_spec_vertex_idx(spec))
    ];

function _ps_fr_vertex_clip_specs(poly_faces_idx, poly_verts_local, edges, edge_faces, face_idx, loop_sites, eps=1e-8, boundary_inset=0) =
    (boundary_inset <= eps) ? undef :
    let(
        face = poly_faces_idx[face_idx],
        face_pts2d = ps_xy([for (vi = face) poly_verts_local[vi]]),
        face_self_crosses = len(_ps_fr_loop_self_hits(face_pts2d, eps)) > 0,
        n = len(loop_sites)
    )
    face_self_crosses ? undef :
    [
        for (i = [0:1:n-1])
            let(
                site = loop_sites[i],
                vertex_idx = _ps_fr_span_end_source_vertex_idx(site, face, eps)
            )
            _ps_fr_vertex_clip_spec_for_vertex(poly_faces_idx, poly_verts_local, edges, edge_faces, face_idx, vertex_idx, boundary_inset, eps)
    ];

function _ps_fr_projected_lines_with_vertex_clip_specs(face_pts3d_local, loop_sites, z, input_sign, cell_winding_signs, vertex_clip_specs, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    let(
        span_lines = [
            for (site = loop_sites)
                _ps_fr_project_span_line(face_pts3d_local, site, z, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps)
        ],
        n = len(loop_sites)
    )
    is_undef(vertex_clip_specs)
        ? span_lines
        : [
            for (i = [0:1:n-1])
                let(
                    span_line = span_lines[i],
                    next_span_line = span_lines[(i + 1) % n],
                    vertex_line = _ps_fr_vertex_clip_line_from_spec(vertex_clip_specs[i], span_line, next_span_line, eps)
                )
                each (is_undef(vertex_line) ? [span_line] : [span_line, vertex_line])
        ];

// Function: _ps_fr_projected_loop()
// Usage:
//   result = _ps_fr_projected_loop(lines, eps);
// Description:
//   Convert a circular list of projected boundary lines into loop vertices.
//   .
//   - Returns: 2D loop from intersections of adjacent lines
// Arguments:
//   lines = projected line records
//   eps = parallel tolerance
function _ps_fr_projected_loop(lines, eps=1e-8) =
    let(n = len(lines))
    (n < 3) ? [] :
    [
        for (i = [0:1:n-1])
            let(hit = _ps_fr_line_intersection(lines[(i - 1 + n) % n], lines[i], eps))
            is_undef(hit) ? lines[i][0] : hit
    ];

// Function: _ps_fr_unique_loop_ids()
// Usage:
//   result = _ps_fr_unique_loop_ids(sites, i, acc);
// Description:
//   Collect distinct loop ids from boundary-span sites preserving first-seen order.
//   .
//   - Returns: list of loop ids
// Arguments:
//   sites = boundary-span site records
//   i = recursion state
//   acc = recursion state
function _ps_fr_unique_loop_ids(sites, i=0, acc=[]) =
    (i >= len(sites)) ? acc :
    let(loop_idx = ps_boundary_span_site_loop_idx(sites[i]))
    _ps_fr_unique_loop_ids(
        sites,
        i + 1,
        _ps_list_contains(acc, loop_idx) ? acc : concat(acc, [loop_idx])
    );

// Function: _ps_fr_sites_for_loop()
// Usage:
//   result = _ps_fr_sites_for_loop(sites, loop_idx);
// Description:
//   Filter boundary-span sites to one boundary loop.
//   .
//   - Returns: site records for that loop, in source boundary order
// Arguments:
//   sites = boundary-span site records
//   loop_idx = target loop id
function _ps_fr_sites_for_loop(sites, loop_idx) =
    [for (site = sites) if (ps_boundary_span_site_loop_idx(site) == loop_idx) site];

// Function: _ps_fr_cap_faces()
// Usage:
//   result = _ps_fr_cap_faces(loop2d, offset, target_area_sign, eps);
// Description:
//   Triangulate one projected cap loop into indexed polyhedron faces.
//   .
//   - Returns: list of triangle index faces
// Arguments:
//   loop2d = cap loop
//   offset = point-index offset
//   target_area_sign = desired triangle orientation
//   eps = tolerance
function _ps_fr_cap_faces(loop2d, offset, target_area_sign, eps=1e-8) =
    [
        for (t = _ps_seg_triangulate_simple_poly_idx(loop2d, eps))
            let(
                area = _ps_fr_orient2(loop2d[t[0]], loop2d[t[1]], loop2d[t[2]]),
                oriented = (area * target_area_sign >= 0) ? t : [t[0], t[2], t[1]]
            )
            [for (idx = oriented) idx + offset]
    ];

// Function: _ps_fr_side_faces()
// Usage:
//   result = _ps_fr_side_faces(n, loop_area_sign);
// Description:
//   Build side quad faces joining bottom and top loops.
//   .
//   - Returns: list of quad index faces
// Arguments:
//   n = loop arity
//   loop_area_sign = bottom-loop signed area sign
function _ps_fr_side_faces(n, loop_area_sign) =
    [
        for (i = [0:1:n-1])
            let(j = (i + 1) % n)
            (loop_area_sign >= 0)
                ? [i, n + i, n + j, j]
                : [i, j, n + j, n + i]
    ];

function _ps_fr_cross2(a, b) =
    a[0] * b[1] - a[1] * b[0];

function _ps_fr_segment_proper_intersects(a, b, c, d, eps=1e-9) =
    let(
        r = b - a,
        s = d - c,
        den = _ps_fr_cross2(r, s),
        q = c - a,
        ta = (abs(den) <= eps) ? undef : _ps_fr_cross2(q, s) / den,
        tb = (abs(den) <= eps) ? undef : _ps_fr_cross2(q, r) / den
    )
    !is_undef(ta) && !is_undef(tb) && ta > eps && ta < 1 - eps && tb > eps && tb < 1 - eps;

function _ps_fr_nonadjacent_edges(n, i, j) =
    abs(i - j) > 1 && !(i == 0 && j == n - 1);

function _ps_fr_loop_self_hits(loop2d, eps=1e-8) =
    let(n = len(loop2d))
    [
        for (i = [0:1:n-1])
            for (j = [i+1:1:n-1])
                if (_ps_fr_nonadjacent_edges(n, i, j)
                        && _ps_fr_segment_proper_intersects(loop2d[i], loop2d[(i + 1) % n], loop2d[j], loop2d[(j + 1) % n], eps))
                    [i, j]
    ];

function _ps_fr_loop_without_adjacent_duplicates(loop2d, eps=1e-8) =
    [
        for (i = [0:1:len(loop2d)-1])
            if (norm(loop2d[(i + 1) % len(loop2d)] - loop2d[i]) > eps)
                loop2d[i]
    ];

function _ps_fr_loop_edges_match_reference(loop2d, ref_loop2d, eps=1e-8) =
    len(loop2d) == len(ref_loop2d)
        && len([
            for (i = [0:1:len(loop2d)-1])
                let(
                    edge = loop2d[(i + 1) % len(loop2d)] - loop2d[i],
                    ref_edge = ref_loop2d[(i + 1) % len(ref_loop2d)] - ref_loop2d[i]
                )
                if (norm(edge) <= eps || norm(ref_edge) <= eps || v_dot(edge, ref_edge) <= eps)
                    i
        ]) == 0;

function _ps_fr_projected_lines_for_z(face_pts3d_local, loop_sites, vertex_clip_specs, z, input_sign, cell_winding_signs, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    _ps_fr_projected_lines_with_vertex_clip_specs(face_pts3d_local, loop_sites, z, input_sign, cell_winding_signs, vertex_clip_specs, max_project, boundary_inset, boundary_inset_mode, eps);

function _ps_fr_projected_loop_for_z(face_pts3d_local, loop_sites, vertex_clip_specs, z, input_sign, cell_winding_signs, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    _ps_fr_projected_loop(
        _ps_fr_projected_lines_for_z(face_pts3d_local, loop_sites, vertex_clip_specs, z, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps),
        eps
    );

function _ps_fr_projected_loop_from_lines(lines, eps=1e-8) =
    _ps_fr_projected_loop(lines, eps);

function _ps_fr_loop_valid_against_ref(loop2d, ref_loop2d, ref_area_sign, eps=1e-8) =
    let(loop = _ps_fr_loop_without_adjacent_duplicates(loop2d, eps))
    len(loop) >= 3
        && _ps_fr_loop_edges_match_reference(loop, ref_loop2d, eps)
        && len(_ps_fr_loop_self_hits(loop, eps)) == 0
        && _ps_seg_poly_area2(loop) * ref_area_sign > eps;

function _ps_fr_bound_projection_record(z, lines) =
    [z, lines];

function _ps_fr_bound_projection_z(record) = record[0];

function _ps_fr_bound_projection_lines(record) = record[1];

function _ps_fr_clipped_z_search(face_pts3d_local, loop_sites, vertex_clip_specs, z_good, lines_good, z_bad, input_sign, cell_winding_signs, ref_loop2d, ref_area_sign, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8, iter=36) =
    (iter <= 0 || abs(z_bad - z_good) <= eps)
        ? _ps_fr_bound_projection_record(z_good, lines_good)
        : let(
            z_mid = (z_good + z_bad) / 2,
            lines_mid = _ps_fr_projected_lines_for_z(face_pts3d_local, loop_sites, vertex_clip_specs, z_mid, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps),
            ok = _ps_fr_loop_valid_against_ref(_ps_fr_projected_loop_from_lines(lines_mid, eps), ref_loop2d, ref_area_sign, eps)
        )
        ok
            ? _ps_fr_clipped_z_search(face_pts3d_local, loop_sites, vertex_clip_specs, z_mid, lines_mid, z_bad, input_sign, cell_winding_signs, ref_loop2d, ref_area_sign, max_project, boundary_inset, boundary_inset_mode, eps, iter - 1)
            : _ps_fr_clipped_z_search(face_pts3d_local, loop_sites, vertex_clip_specs, z_good, lines_good, z_mid, input_sign, cell_winding_signs, ref_loop2d, ref_area_sign, max_project, boundary_inset, boundary_inset_mode, eps, iter - 1);

function _ps_fr_clipped_z_for_bound(face_pts3d_local, loop_sites, vertex_clip_specs, z, input_sign, cell_winding_signs, ref_loop2d, ref_lines, ref_area_sign, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    let(
        lines = _ps_fr_projected_lines_for_z(face_pts3d_local, loop_sites, vertex_clip_specs, z, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps),
        valid = _ps_fr_loop_valid_against_ref(_ps_fr_projected_loop_from_lines(lines, eps), ref_loop2d, ref_area_sign, eps)
    )
    valid
        ? _ps_fr_bound_projection_record(z, lines)
        : _ps_fr_clipped_z_search(face_pts3d_local, loop_sites, vertex_clip_specs, 0, ref_lines, z, input_sign, cell_winding_signs, ref_loop2d, ref_area_sign, max_project, boundary_inset, boundary_inset_mode, eps);

// Function: _ps_fr_loop_shell()
// Usage:
//   result = _ps_fr_loop_shell(face_pts3d_local, loop_sites, loop_idx, z0, z1, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps);
// Description:
//   Build one face-region loop shell record for one boundary loop.
//   .
//   - Returns: `ps_loop_shell` record
// Arguments:
//   face_pts3d_local = source face loop
//   loop_sites = sites for one boundary loop
//   loop_idx = loop id
//   z0 = requested lower local Z plane
//   z1 = requested upper local Z plane
//   input_sign = source loop winding sign
//   cell_winding_signs = per-cell winding signs
//   max_project = optional cap
//   boundary_inset = positive shift toward filled side
//   boundary_inset_mode = `"side"` or `"face"`
//   eps = tolerance
function _ps_fr_loop_shell(face_pts3d_local, poly_faces_idx, poly_verts_local, face_idx, edges, edge_faces, loop_sites, loop_idx, z0, z1, input_sign, cell_winding_signs, max_project=undef, boundary_inset=0, boundary_inset_mode="side", eps=1e-8) =
    let(
        vertex_clip_specs = _ps_fr_vertex_clip_specs(poly_faces_idx, poly_verts_local, edges, edge_faces, face_idx, loop_sites, eps, boundary_inset),
        ref_lines = _ps_fr_projected_lines_for_z(face_pts3d_local, loop_sites, vertex_clip_specs, 0, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps),
        ref_loop = _ps_fr_loop_without_adjacent_duplicates(
            _ps_fr_projected_loop_from_lines(ref_lines, eps),
            eps
        ),
        ref_area = _ps_seg_poly_area2(ref_loop),
        _ref = assert(abs(ref_area) > eps, "ps_face_region_loop_shells: projected loop at z=0 is degenerate"),
        ref_area_sign = ref_area >= 0 ? 1 : -1,
        bound0 = _ps_fr_clipped_z_for_bound(face_pts3d_local, loop_sites, vertex_clip_specs, z0, input_sign, cell_winding_signs, ref_loop, ref_lines, ref_area_sign, max_project, boundary_inset, boundary_inset_mode, eps),
        bound1 = _ps_fr_clipped_z_for_bound(face_pts3d_local, loop_sites, vertex_clip_specs, z1, input_sign, cell_winding_signs, ref_loop, ref_lines, ref_area_sign, max_project, boundary_inset, boundary_inset_mode, eps),
        z0c = _ps_fr_bound_projection_z(bound0),
        z1c = _ps_fr_bound_projection_z(bound1),
        lines0 = _ps_fr_bound_projection_lines(bound0),
        lines1 = _ps_fr_bound_projection_lines(bound1),
        exposure_sign = _ps_fr_loop_exposure_sign(loop_sites, input_sign, cell_winding_signs),
        lineage = [for (site = loop_sites) ps_boundary_span_site_idx(site)]
    )
    abs(z1c - z0c) <= eps
        ? undef
        : ps_loop_shell_from_projected_lines(lines0, lines1, z0c, z1c, "face_region", loop_idx, lineage, exposure_sign, eps);

// Function: _ps_face_region_loop_shells_from_context()
// Usage:
//   result = _ps_face_region_loop_shells_from_context(face_ctx, z0, z1, max_project, eps, boundary_inset, boundary_inset_mode);
// Description:
//   Build positive face-region loop shells from a face-local context.
//   .
//   - Returns: list of `ps_loop_shell` records
//   .
//   - Limitations/Gotchas: emits one shell per filled boundary loop; holes/proxy punch-through volumes are intentionally outside this first primitive
//   - Gotchas: returned shell `z0`/`z1` may be clipped inward from the requested bounds; always use `ps_loop_shell_z0(shell)` and `ps_loop_shell_z1(shell)` for dependent geometry
// Arguments:
//   face_ctx = face-local context
//   z0 = requested lower local Z plane
//   z1 = requested upper local Z plane
//   max_project = optional projection-distance cap
//   eps = geometric tolerance
//   boundary_inset = positive shift toward filled side
//   boundary_inset_mode = `"side"` or `"face"`
//   projection_side_sign = `+1` for the current face-local frame; `-1` when the caller mirrors returned shells across local Z
function _ps_face_region_loop_shells_from_context(
    face_ctx,
    z0,
    z1,
    max_project=undef,
    eps=1e-8,
    boundary_inset=0,
    boundary_inset_mode="side",
    projection_side_sign=1
) =
    let(
        face_pts3d_local = ps_face_local_context_pts3d_local(face_ctx),
        face_idx = ps_face_local_context_idx(face_ctx),
        poly_faces_idx = ps_face_local_context_poly_faces_idx(face_ctx),
        poly_verts_local = ps_face_local_context_poly_verts_local(face_ctx),
        face_neighbors_idx = ps_face_local_context_neighbors_idx(face_ctx),
        face_dihedrals = ps_face_local_context_dihedrals(face_ctx),
        enriched = ps_target_local_poly_context_enriched_poly(
            ps_face_local_context_target_local_poly_context(face_ctx)
        ),
        material_faces_idx = is_undef(enriched) ? undef : _ps_enriched_poly_faces_material(enriched)
    )
    _ps_face_region_loop_shells_from_fields(
        face_pts3d_local,
        face_idx,
        poly_faces_idx,
        poly_verts_local,
        face_neighbors_idx,
        face_dihedrals,
        z0,
        z1,
        max_project,
        eps,
        boundary_inset,
        boundary_inset_mode,
        material_faces_idx,
        projection_side_sign
    );

// ---------------------------------------------------------------------------
// Connected material-side region data

function _ps_fr_cell_edges_share(cell0, cell1, eps=1e-8) =
    len([
        for (i = [0:1:len(cell0[0])-1])
            for (j = [0:1:len(cell1[0])-1])
                let(
                    a0 = cell0[0][i],
                    b0 = cell0[0][(i + 1) % len(cell0[0])],
                    a1 = cell1[0][j],
                    b1 = cell1[0][(j + 1) % len(cell1[0])]
                )
                if ((norm(a0 - b1) <= eps && norm(b0 - a1) <= eps)
                    || (norm(a0 - a1) <= eps && norm(b0 - b1) <= eps)) 1
    ]) > 0;

function _ps_fr_region_expand(cells, exposure_sign, pending, reached=[], eps=1e-8) =
    len(pending) == 0 ? reached :
    let(
        current_idx = pending[0],
        current = cells[current_idx],
        next_pending = [
            for (candidate_idx = [0:1:len(cells)-1])
                if (cells[candidate_idx].exposure_sign == exposure_sign
                    && !_ps_list_contains(reached, candidate_idx)
                    && !_ps_list_contains(pending, candidate_idx)
                    && _ps_fr_cell_edges_share(current.cell, cells[candidate_idx].cell, eps))
                    candidate_idx
        ],
        rest = len(pending) <= 1 ? [] : [for (i = [1:1:len(pending)-1]) pending[i]]
    )
    _ps_fr_region_expand(cells, exposure_sign, concat(rest, next_pending), concat(reached, [current_idx]), eps);

function _ps_fr_cell_edge_is_in_group(cells, group_idxs, p0, p1, eps=1e-8) =
    len([
        for (ci = group_idxs)
            for (ei = [0:1:len(cells[ci].cell[0])-1])
                let(
                    a = cells[ci].cell[0][ei],
                    b = cells[ci].cell[0][(ei + 1) % len(cells[ci].cell[0])]
                )
                if ((norm(a - p0) <= eps && norm(b - p1) <= eps)
                    || (norm(a - p1) <= eps && norm(b - p0) <= eps)) 1
    ]) > 1;

function _ps_fr_region_boundary_edges(cells, group_idxs, cut_entries, eps=1e-8) =
    [
        for (ci = group_idxs)
            let(cell = cells[ci].cell)
            for (ei = [0:1:len(cell[0])-1])
                let(
                    p0 = cell[0][ei],
                    p1 = cell[0][(ei + 1) % len(cell[0])],
                    edge_kind = cell[3][ei],
                    edge_id = cell[2][ei],
                    cut_idx = edge_kind == "cut" ? edge_id : undef,
                    cut = is_undef(cut_idx) ? undef : cut_entries[cut_idx]
                )
                if (!_ps_fr_cell_edge_is_in_group(cells, group_idxs, p0, p1, eps))
                    object(
                        p0=p0,
                        p1=p1,
                        edge_kind=edge_kind,
                        source_edge_idx=edge_kind == "parent" ? edge_id : undef,
                        cut_idx=cut_idx,
                        foreign_face_idx=is_undef(cut) ? undef : cut[1],
                        cut_dihedral=is_undef(cut) ? undef : cut[2]
                    )
    ];

function _ps_fr_region_boundary_loops(boundary_edges, eps=1e-8) =
    let(
        raw_nodes = [for (edge = boundary_edges) each [edge.p0, edge.p1]],
        nodes = _ps_seg_unique_nodes([for (p = raw_nodes) [p[0], p[1], 0]], eps),
        occurrences = [
            for (i = [0:1:len(boundary_edges)-1])
                let(
                    edge = boundary_edges[i],
                    u = _ps_seg_node_index(nodes, [edge.p0[0], edge.p0[1], 0], eps),
                    v = _ps_seg_node_index(nodes, [edge.p1[0], edge.p1[1], 0], eps)
                )
                [i, 0, u, v]
        ],
        loop_idxs = _ps_seg_extract_boundary_loops(occurrences, [for (node = nodes) [node]])
    )
    [
        for (loop_idx = loop_idxs)
            let(
                loop_edges = [for (occ_idx = loop_idx) boundary_edges[occurrences[occ_idx][0]]],
                pts2d = [for (edge = loop_edges) edge.p0],
                area = _ps_seg_poly_area2(pts2d)
            )
            if (len(loop_edges) >= 3 && abs(area) > eps)
                object(points2d=pts2d, edges=loop_edges, signed_area=area)
    ];

function _ps_fr_contour_is_hole(contour_idx, contours, eps=1e-8) =
    let(
        contour = contours[contour_idx],
        probe = _ps_seg_cycle_probe_point(contour.points2d, eps),
        containers = [
            for (other_idx = [0:1:len(contours)-1])
                if (other_idx != contour_idx
                    && abs(contours[other_idx].signed_area) > abs(contour.signed_area) + eps
                    && _ps_seg_point_in_poly_evenodd(probe, contours[other_idx].points2d, eps)) 1
        ]
    )
    len(containers) % 2 == 1;

function _ps_fr_cut_cell_contour(cell, cut_entries, role, eps=1e-8) =
    let(
        pts = cell[0],
        area = _ps_seg_poly_area2(pts)
    )
    object(
        points2d=pts,
        signed_area=area,
        filled_side_sign=area >= 0 ? 1 : -1,
        role=role,
        edges=[
            for (ei = [0:1:len(pts)-1])
                let(
                    edge_kind = cell[3][ei],
                    edge_id = cell[2][ei],
                    cut = edge_kind == "cut" ? cut_entries[edge_id] : undef
                )
                object(
                    p0=pts[ei],
                    p1=pts[(ei + 1) % len(pts)],
                    edge_kind=edge_kind,
                    source_edge_idx=edge_kind == "parent" ? edge_id : undef,
                    source_t0=undef,
                    source_t1=undef,
                    foreign_face_idx=is_undef(cut) ? undef : cut[1],
                    cut_dihedral=is_undef(cut) ? undef : cut[2]
                )
        ]
    );

function _ps_fr_cut_cell_candidates(cells, eps=1e-8) =
    let(raw = [for (record = cells) object(record=record)])
    [
        for (candidate = raw)
            object(
                record=candidate.record,
                parent_idx=_ps_scl_candidate_parent_idx(candidate, raw, eps)
            )
    ];

function _ps_fr_cut_cell_exposure(candidate, candidates, partition, eps=1e-8) =
    !partition.has_material_rule
        ? candidate.record.exposure_sign
        : let(exposures = _ps_scl_record_exposures(candidate, candidates, partition, eps))
            len(exposures) == 1 ? exposures[0] : undef;

function _ps_fr_cut_cell_unit(candidate, candidates, partition, eps=1e-8) =
    let(
        record = candidate.record,
        child_records = [
            for (child = candidates)
                if (child.parent_idx == record.cell_idx) child.record
        ],
        outer_cell = _ps_seg_orient_cell(record.cell, -partition.target_sign, eps),
        hole_cells = [
            for (child = child_records)
                _ps_seg_orient_cell(child.cell, partition.target_sign, eps)
        ],
        exposure_sign = _ps_fr_cut_cell_exposure(candidate, candidates, partition, eps)
    )
    object(
        cell_idx=record.cell_idx,
        exposure_sign=exposure_sign,
        source_cell_idxs=concat([record.cell_idx], [for (child = child_records) child.cell_idx]),
        cell_count=1 + len(child_records),
        contours=concat(
            [_ps_fr_cut_cell_contour(outer_cell, partition.cut_entries, "outer", eps)],
            [for (hole = hole_cells) _ps_fr_cut_cell_contour(hole, partition.cut_entries, "hole", eps)]
        )
    );

function _ps_fr_material_unit_edges(unit) =
    [for (contour = unit.contours) each contour.edges];

function _ps_fr_material_units_share_edge(unit0, unit1, eps=1e-8) =
    let(edges0 = _ps_fr_material_unit_edges(unit0), edges1 = _ps_fr_material_unit_edges(unit1))
    len([
        for (a = edges0)
            for (b = edges1)
                if ((norm(a.p0 - b.p1) <= eps && norm(a.p1 - b.p0) <= eps)
                    || (norm(a.p0 - b.p0) <= eps && norm(a.p1 - b.p1) <= eps)) 1
    ]) > 0;

function _ps_fr_material_units_expand(units, exposure_sign, pending, reached=[], eps=1e-8) =
    len(pending) == 0 ? reached :
    let(
        idx = pending[0],
        unit = units[idx],
        next = [
            for (candidate_idx = [0:1:len(units)-1])
                if (units[candidate_idx].exposure_sign == exposure_sign
                    && !_ps_list_contains(reached, candidate_idx)
                    && !_ps_list_contains(pending, candidate_idx)
                    && _ps_fr_material_units_share_edge(unit, units[candidate_idx], eps)) candidate_idx
        ],
        rest = len(pending) <= 1 ? [] : [for (i = [1:1:len(pending)-1]) pending[i]]
    )
    _ps_fr_material_units_expand(units, exposure_sign, concat(rest, next), concat(reached, [idx]), eps);

function _ps_fr_material_unit_group_edges(units, group_idxs) =
    [for (idx = group_idxs) each _ps_fr_material_unit_edges(units[idx])];

function _ps_fr_material_group_boundary_edges(units, group_idxs, eps=1e-8) =
    let(edges = _ps_fr_material_unit_group_edges(units, group_idxs))
    [
        for (ei = [0:1:len(edges)-1])
            let(edge = edges[ei])
            if (len([
                for (other_idx = [0:1:len(edges)-1])
                    if (other_idx != ei
                        && ((norm(edges[other_idx].p0 - edge.p1) <= eps
                                && norm(edges[other_idx].p1 - edge.p0) <= eps)
                            || (norm(edges[other_idx].p0 - edge.p0) <= eps
                                && norm(edges[other_idx].p1 - edge.p1) <= eps))) 1
            ]) == 0)
            edge
    ];

function _ps_fr_material_group_region(units, group_idxs, eps=1e-8) =
    let(
        boundary_edges = _ps_fr_material_group_boundary_edges(units, group_idxs, eps),
        raw_contours = _ps_fr_region_boundary_loops(boundary_edges, eps),
        contours = [
            for (ci = [0:1:len(raw_contours)-1])
                let(
                    raw = raw_contours[ci],
                    role = _ps_fr_contour_is_hole(ci, raw_contours, eps) ? "hole" : "outer"
                )
                object(
                    points2d=raw.points2d,
                    edges=raw.edges,
                    signed_area=raw.signed_area,
                    filled_side_sign=raw.signed_area >= 0 ? 1 : -1,
                    role=role
                )
        ],
        outer_idx = [for (ci = [0:1:len(contours)-1]) if (contours[ci].role == "outer") ci][0],
        exposure_sign = units[group_idxs[0]].exposure_sign
    )
    object(
        record_kind="face_material_region",
        region_idx=units[group_idxs[0]].cell_idx,
        exposure_sign=exposure_sign,
        filled_side_sign=contours[outer_idx].filled_side_sign,
        cell_count=ps_sum([for (idx = group_idxs) units[idx].cell_count]),
        source_cell_idxs=[for (idx = group_idxs) each units[idx].source_cell_idxs],
        contours=contours
    );

function _ps_fr_legacy_cut_regions(cells, cut_entries, eps=1e-8, idx=0, used=[]) =
    idx >= len(cells) ? [] :
    _ps_list_contains(used, idx)
        ? _ps_fr_legacy_cut_regions(cells, cut_entries, eps, idx + 1, used)
        : let(
            exposure_sign = cells[idx].exposure_sign,
            group_idxs = is_undef(exposure_sign)
                ? [idx]
                : _ps_fr_region_expand(cells, exposure_sign, [idx], [], eps),
            boundary_edges = _ps_fr_region_boundary_edges(cells, group_idxs, cut_entries, eps),
            contours0 = _ps_fr_region_boundary_loops(boundary_edges, eps),
            contours = [
                for (ci = [0:1:len(contours0)-1])
                    let(contour = contours0[ci])
                    object(
                        points2d=contour.points2d,
                        edges=contour.edges,
                        signed_area=contour.signed_area,
                        role=_ps_fr_contour_is_hole(ci, contours0, eps) ? "hole" : "outer"
                    )
            ],
            region = object(
                record_kind="face_material_region",
                region_idx=group_idxs[0],
                exposure_sign=exposure_sign,
                filled_side_sign=_ps_seg_poly_area2(cells[group_idxs[0]].cell[0]) >= 0 ? 1 : -1,
                cell_count=len(group_idxs),
                source_cell_idxs=group_idxs,
                contours=contours
            )
        )
        concat([region], _ps_fr_legacy_cut_regions(cells, cut_entries, eps, idx + 1, concat(used, group_idxs)));

function _ps_fr_cut_regions(partition, eps=1e-8, nested_material_policy=false, idx=0, used=[]) =
    let(
        candidates = _ps_fr_cut_cell_candidates(partition.cells, eps),
        has_nested_material_cycles = nested_material_policy && len([
            for (candidate = candidates) if (!is_undef(candidate.parent_idx)) 1
        ]) > 0,
        units = [for (candidate = candidates) _ps_fr_cut_cell_unit(candidate, candidates, partition, eps)]
    )
    !has_nested_material_cycles
        ? _ps_fr_legacy_cut_regions(partition.cells, partition.cut_entries, eps)
        : idx >= len(units) ? [] :
    _ps_list_contains(used, idx)
        ? _ps_fr_cut_regions(partition, eps, nested_material_policy, idx + 1, used)
        : let(
            exposure_sign = units[idx].exposure_sign,
            group_idxs = is_undef(exposure_sign)
                ? [idx]
                : _ps_fr_material_units_expand(units, exposure_sign, [idx], [], eps),
            region = _ps_fr_material_group_region(units, group_idxs, eps)
        )
        concat([region], _ps_fr_cut_regions(partition, eps, nested_material_policy, idx + 1, concat(used, group_idxs)));

function _ps_fr_contour_parent_idx(contour_idx, contours, eps=1e-8) =
    let(
        contour = contours[contour_idx],
        probe = _ps_seg_cycle_probe_point(contour.points2d, eps),
        containers = [
            for (other_idx = [0:1:len(contours)-1])
                if (other_idx != contour_idx
                    && abs(contours[other_idx].signed_area) > abs(contour.signed_area) + eps
                    && _ps_seg_point_in_poly_evenodd(probe, contours[other_idx].points2d, eps))
                    [abs(contours[other_idx].signed_area), other_idx]
        ]
    )
    len(containers) == 0 ? undef
        : [for (container = containers)
            if (container[0] == min([for (item = containers) item[0]])) container[1]][0];

function _ps_fr_material_ray_faces(face_ctx, enriched, material_policy, eps=1e-8) =
    let(
        faces = ps_face_local_context_poly_faces_idx(face_ctx),
        verts = ps_face_local_context_poly_verts_local(face_ctx),
        component_facts = is_undef(enriched)
            ? undef
            : _ps_enriched_poly_edge_component_facts(enriched),
        material_faces = material_policy == "signed_shell" && !is_undef(enriched)
            ? _ps_enriched_poly_faces(enriched)
            : faces
    )
    _ps_seg_material_ray_faces(verts, material_faces, eps, material_policy, component_facts);

function _ps_fr_source_boundary_regions(
    face_pts3d_local,
    face_idx,
    poly_faces_idx,
    poly_verts_local,
    face_neighbors_idx,
    face_dihedrals,
    eps,
    material_ray_faces=undef,
    material_poly_faces_idx=undef,
    projection_side_sign=1
) =
    let(
        arr = ps_face_arrangement(face_pts3d_local, eps),
        bm = _ps_face_boundary_model_from_arr(arr, eps),
        input_sign = _ps_seg_fill_target_sign(arr, eps),
        cell_winding_signs = _ps_fr_cell_winding_signs(face_pts3d_local, arr[4], eps),
        sites = _ps_face_boundary_span_sites_from_arr(
            face_pts3d_local, face_idx, poly_faces_idx, poly_verts_local,
            face_neighbors_idx, face_dihedrals, arr, bm, eps,
            material_poly_faces_idx, projection_side_sign
        ),
        loop_ids = _ps_fr_unique_loop_ids(sites)
    )
    let(raw_contours = [
        for (loop_idx = loop_ids)
            let(
                loop_sites = _ps_fr_sites_for_loop(sites, loop_idx),
                points2d=[for (site = loop_sites) ps_boundary_span_site_segment2d_local(site)[0]],
                windings = is_undef(material_ray_faces)
                    ? undef
                    : _ps_seg_material_windings_for_cell(points2d, material_ray_faces, face_idx, eps),
                exposure_sign = is_undef(material_ray_faces)
                    ? _ps_fr_loop_exposure_sign(loop_sites, input_sign, cell_winding_signs)
                    : _ps_seg_cut_cell_exposure(windings)
            )
            object(
                source_loop_idx=loop_idx,
                exposure_sign=exposure_sign,
                points2d=points2d,
                signed_area=_ps_seg_poly_area2(points2d),
                filled_side_sign=ps_boundary_span_site_filled_side(loop_sites[0]),
                edges=[
                    for (site = loop_sites)
                        object(
                            p0=ps_boundary_span_site_segment2d_local(site)[0],
                            p1=ps_boundary_span_site_segment2d_local(site)[1],
                            edge_kind="source",
                            source_edge_idx=ps_boundary_span_site_source_edge_idx(site),
                            source_t0=ps_boundary_span_site_source_t0(site),
                            source_t1=ps_boundary_span_site_source_t1(site),
                            foreign_face_idx=undef,
                            cut_dihedral=undef
                        )
                ]
            )
    ])
    let(contours = [
        for (ci = [0:1:len(raw_contours)-1])
            let(raw = raw_contours[ci])
            object(
                points2d=raw.points2d,
                edges=raw.edges,
                signed_area=raw.signed_area,
                filled_side_sign=raw.filled_side_sign,
                exposure_sign=raw.exposure_sign,
                role=_ps_fr_contour_is_hole(ci, raw_contours, eps) ? "hole" : "outer"
            )
    ])
    [
        for (outer_idx = [0:1:len(contours)-1])
            if (contours[outer_idx].role == "outer")
                let(
                    outer = contours[outer_idx],
                    holes = [
                        for (hole_idx = [0:1:len(contours)-1])
                            if (contours[hole_idx].role == "hole"
                                && contours[hole_idx].exposure_sign == outer.exposure_sign
                                && _ps_fr_contour_parent_idx(hole_idx, contours, eps) == outer_idx)
                                contours[hole_idx]
                    ],
                    region_contours = concat([outer], holes)
                )
                object(
                    record_kind="face_material_region",
                    region_idx=outer.source_loop_idx,
                    exposure_sign=outer.exposure_sign,
                    filled_side_sign=outer.filled_side_sign,
                    cell_count=1,
                    source_cell_idxs=[],
                    contours=region_contours
                )
    ];

// Function: ps_face_material_regions()
// Usage:
//   regions = ps_face_material_regions(face_ctx, eps, filter_parent, material_policy);
// Description:
//   Classify connected material-side regions in one face-local arrangement.
//   .
//   - Returns: region records with exposure sign and ordered boundary contours
//   - Gotchas: contour edges preserve source-edge or foreign-face lineage; an
//     undefined exposure is retained as an unclassified singleton region
// Arguments:
//   face_ctx = face-local context
//   eps = arrangement and material-classification tolerance
//   filter_parent = foreign cut controls
//   material_policy = material winding policy
//   projection_side_sign = `+1` for the current face-local frame; `-1` for mirrored material-side geometry
function ps_face_material_regions(
    face_ctx,
    eps=1e-8,
    filter_parent=true,
    material_policy="single_shell",
    projection_side_sign=1
) =
    let(
        _ctx = assert(!is_undef(face_ctx), "ps_face_material_regions: face_ctx must be defined"),
        face_pts3d_local = ps_face_local_context_pts3d_local(face_ctx),
        face_idx = ps_face_local_context_idx(face_ctx),
        poly_faces_idx = ps_face_local_context_poly_faces_idx(face_ctx),
        poly_verts_local = ps_face_local_context_poly_verts_local(face_ctx),
        face_neighbors_idx = ps_face_local_context_neighbors_idx(face_ctx),
        face_dihedrals = ps_face_local_context_dihedrals(face_ctx),
        enriched = ps_target_local_poly_context_enriched_poly(
            ps_face_local_context_target_local_poly_context(face_ctx)
        ),
        material_faces_idx = is_undef(enriched) ? undef : _ps_enriched_poly_faces_material(enriched),
        partition = _ps_face_cut_material_partition(face_ctx, eps, filter_parent, undef, material_policy),
        material_ray_faces = len(partition.cells) == 0 && material_policy == "signed_shell"
            ? _ps_fr_material_ray_faces(face_ctx, enriched, material_policy, eps)
            : partition.ray_faces,
        _projection_side = assert(projection_side_sign == 1 || projection_side_sign == -1,
            "ps_face_material_regions: projection_side_sign must be +1 or -1")
    )
    len(partition.cells) == 0
        ? _ps_fr_source_boundary_regions(
            face_pts3d_local,
            face_idx,
            poly_faces_idx,
            poly_verts_local,
            face_neighbors_idx,
            face_dihedrals,
            eps,
            material_ray_faces,
            material_faces_idx,
            projection_side_sign
        )
        : _ps_fr_cut_regions(partition, eps, material_policy == "signed_shell");

// Function: ps_face_material_region_exposure_sign()
// Usage: sign = ps_face_material_region_exposure_sign(region);
// Description: Return the face-local exposure sign (`+1`, `-1`, `0`, or `undef`).
function ps_face_material_region_exposure_sign(region) = region.exposure_sign;

// Function: ps_face_material_region_idx()
// Usage: idx = ps_face_material_region_idx(region);
// Description: Return the region's stable index within its source face result.
function ps_face_material_region_idx(region) = region.region_idx;

// Function: ps_face_material_region_contours()
// Usage: contours = ps_face_material_region_contours(region);
// Description: Return ordered outer and hole contour records for a material region.
function ps_face_material_region_contours(region) = region.contours;

// Function: ps_face_material_region_cell_count()
// Usage: count = ps_face_material_region_cell_count(region);
// Description: Return the number of private arrangement cells merged into a region.
function ps_face_material_region_cell_count(region) = region.cell_count;

// Function: ps_face_material_contour_points2d()
// Usage: points = ps_face_material_contour_points2d(contour);
// Description: Return the ordered face-local 2D points of one contour.
function ps_face_material_contour_points2d(contour) = contour.points2d;

// Function: ps_face_material_contour_edges()
// Usage: edges = ps_face_material_contour_edges(contour);
// Description: Return per-edge source or foreign-cut lineage records.
function ps_face_material_contour_edges(contour) = contour.edges;

// Function: ps_face_material_contour_role()
// Usage: role = ps_face_material_contour_role(contour);
// Description: Return `"outer"` or `"hole"` for a contour.
function ps_face_material_contour_role(contour) = contour.role;

// Function: ps_face_material_edge_kind()
// Usage: kind = ps_face_material_edge_kind(edge);
// Description: Return `"source"`, `"parent"`, or `"cut"` for a contour edge.
function ps_face_material_edge_kind(edge) = edge.edge_kind;

// Function: ps_face_material_edge_source_idx()
// Usage: idx = ps_face_material_edge_source_idx(edge);
// Description: Return the source face-edge index, or `undef` for a foreign cut.
function ps_face_material_edge_source_idx(edge) = edge.source_edge_idx;

// Function: ps_face_material_edge_foreign_face_idx()
// Usage: idx = ps_face_material_edge_foreign_face_idx(edge);
// Description: Return the foreign face index that produced a cut edge, or `undef`.
function ps_face_material_edge_foreign_face_idx(edge) = edge.foreign_face_idx;

// Function: ps_face_material_edge_cut_dihedral()
// Usage: angle = ps_face_material_edge_cut_dihedral(edge);
// Description: Return the cut edge's foreign-face dihedral, or `undef` for a source edge.
function ps_face_material_edge_cut_dihedral(edge) = edge.cut_dihedral;

// Function: ps_face_material_edge_source_t0()
// Usage: t = ps_face_material_edge_source_t0(edge);
// Description: Return the start parameter on the source face edge, or `undef`.
function ps_face_material_edge_source_t0(edge) = edge.source_t0;

// Function: ps_face_material_edge_source_t1()
// Usage: t = ps_face_material_edge_source_t1(edge);
// Description: Return the end parameter on the source face edge, or `undef`.
function ps_face_material_edge_source_t1(edge) = edge.source_t1;

function _ps_fr_material_edge_adj_normal(face_ctx, edge, material_faces_idx) =
    let(
        faces = ps_face_local_context_poly_faces_idx(face_ctx),
        verts = ps_face_local_context_poly_verts_local(face_ctx),
        neighbors = ps_face_local_context_neighbors_idx(face_ctx),
        adj_face_idx = edge.edge_kind == "cut"
            ? edge.foreign_face_idx
            : (is_undef(edge.source_edge_idx) ? undef : neighbors[edge.source_edge_idx]),
        normal_faces = is_undef(material_faces_idx) ? faces : material_faces_idx
    )
    is_undef(adj_face_idx) ? undef
        : _ps_seg_boundary_span_adj_face_normal_local(adj_face_idx, faces, verts, normal_faces);

function _ps_fr_material_edge_direction(edge, face_ctx, region, material_faces_idx, projection_side_sign, eps=1e-8) =
    let(
        delta = edge.p1 - edge.p0,
        len_delta = norm(delta),
        _edge_len = assert(len_delta > eps, "ps_face_material_region_shells: contour edge length must be positive"),
        ex = [delta[0] / len_delta, delta[1] / len_delta, 0],
        ey = [-ex[1], ex[0], 0],
        ez = [0, 0, 1],
        source_ex = edge.edge_kind == "source" && !is_undef(edge.source_edge_idx)
            ? let(
                face_pts = ps_face_local_context_pts3d_local(face_ctx),
                a = face_pts[edge.source_edge_idx],
                b = face_pts[(edge.source_edge_idx + 1) % len(face_pts)],
                projected = _ps_seg_project_to_plane(b - a, ez)
            )
                (norm(projected) > eps ? v_norm(projected) : ex)
            : ex,
        adj_normal = _ps_fr_material_edge_adj_normal(face_ctx, edge, material_faces_idx),
        adj_span0 = _ps_seg_boundary_span_adj_face_dir_span_local(
            source_ex, ex, ey, ez, adj_normal, projection_side_sign, eps
        ),
        adj_span = is_undef(adj_span0) || norm(adj_span0) <= eps ? undef : v_norm(adj_span0),
        filled_ray = [0, region.filled_side_sign, 0],
        face_ray = region.exposure_sign > 0 ? -filled_ray : filled_ray,
        raw = is_undef(adj_span) ? [0, 0, 1] : face_ray + adj_span,
        dir_span = norm(raw) <= eps ? [0, 0, 1] : v_norm(raw)
    )
    ex * dir_span[0] + ey * dir_span[1] + ez * dir_span[2];

function _ps_fr_material_edge_line(
    edge,
    region,
    face_ctx,
    z,
    max_project,
    boundary_inset,
    boundary_inset_mode,
    material_faces_idx,
    projection_side_sign,
    eps=1e-8
) =
    let(
        dir = _ps_fr_material_edge_direction(edge, face_ctx, region, material_faces_idx, projection_side_sign, eps),
        mid = [(edge.p0[0] + edge.p1[0]) / 2, (edge.p0[1] + edge.p1[1]) / 2, 0],
        offset = _ps_fr_project_offset(z - mid[2], dir[2], max_project, eps),
        p = mid + dir * offset,
        edge_delta = edge.p1 - edge.p0,
        line_dir = v_norm(edge_delta),
        filled_dir = [-line_dir[1], line_dir[0]] * region.filled_side_sign,
        side_normal_raw = v_cross([line_dir[0], line_dir[1], 0], dir),
        side_normal = norm(side_normal_raw) <= eps ? undef : v_norm(side_normal_raw),
        denom = is_undef(side_normal) ? 0 : abs(v_dot(side_normal, [filled_dir[0], filled_dir[1], 0])),
        _mode = assert(boundary_inset_mode == "side" || boundary_inset_mode == "face",
            "ps_face_material_region_shells: boundary_inset_mode must be \"side\" or \"face\""),
        inset = boundary_inset <= eps ? 0
            : boundary_inset_mode == "face" || denom <= eps ? boundary_inset
            : boundary_inset / denom,
        line_point = [p[0], p[1]] + filled_dir * inset
    )
    [line_point, line_dir, _ps_fr_project_was_capped(z - mid[2], dir[2], max_project, eps)];

function _ps_fr_material_contour_lines(
    contour,
    region,
    face_ctx,
    z,
    max_project,
    boundary_inset,
    boundary_inset_mode,
    material_faces_idx,
    projection_side_sign,
    eps=1e-8
) =
    let(contour_region = object(
        exposure_sign=region.exposure_sign,
        filled_side_sign=is_undef(contour.filled_side_sign)
            ? region.filled_side_sign
            : contour.filled_side_sign
    ))
    [
        for (edge = contour.edges)
            _ps_fr_material_edge_line(
                edge,
                contour_region,
                face_ctx,
                z,
                max_project,
                boundary_inset,
                boundary_inset_mode,
                material_faces_idx,
                projection_side_sign,
                eps
            )
    ];

function _ps_fr_material_contours_lines(
    contours,
    region,
    face_ctx,
    z,
    max_project,
    boundary_inset,
    boundary_inset_mode,
    material_faces_idx,
    projection_side_sign,
    eps=1e-8
) = [
    for (contour = contours)
        _ps_fr_material_contour_lines(
            contour, region, face_ctx, z, max_project, boundary_inset,
            boundary_inset_mode, material_faces_idx, projection_side_sign, eps
        )
];

function _ps_fr_material_loop_pair_hits(a, b, eps=1e-8) =
    len([
        for (i = [0:1:len(a)-1])
            for (j = [0:1:len(b)-1])
                if (_ps_fr_segment_proper_intersects(
                    a[i], a[(i + 1) % len(a)], b[j], b[(j + 1) % len(b)], eps
                )) 1
    ]) > 0;

function _ps_fr_material_projected_contours_valid(contours, line_sets, ref_loops, ref_signs, eps=1e-8) =
    let(
        loops = [for (lines = line_sets) _ps_fr_projected_loop_from_lines(lines, eps)],
        outer_idx = [for (i = [0:1:len(contours)-1]) if (contours[i].role == "outer") i][0],
        outer = loops[outer_idx],
        holes = [for (i = [0:1:len(contours)-1]) if (contours[i].role == "hole") loops[i]]
    )
    len([
        for (i = [0:1:len(loops)-1])
            if (!_ps_fr_loop_valid_against_ref(loops[i], ref_loops[i], ref_signs[i], eps)) 1
    ]) == 0
        && len([
            for (hole = holes)
                if (!_ps_seg_point_in_poly_evenodd(_ps_seg_cycle_probe_point(hole, eps), outer, eps)
                    || _ps_fr_material_loop_pair_hits(outer, hole, eps)) 1
        ]) == 0
        && len([
            for (i = [0:1:len(holes)-1])
                for (j = [i+1:1:len(holes)-1])
                    if (_ps_fr_material_loop_pair_hits(holes[i], holes[j], eps)
                        || _ps_seg_point_in_poly_evenodd(_ps_seg_cycle_probe_point(holes[i], eps), holes[j], eps)
                        || _ps_seg_point_in_poly_evenodd(_ps_seg_cycle_probe_point(holes[j], eps), holes[i], eps)) 1
        ]) == 0;

function _ps_fr_material_bound_record(z, lines) = [z, lines];
function _ps_fr_material_bound_z(record) = record[0];
function _ps_fr_material_bound_lines(record) = record[1];

function _ps_fr_material_clipped_bound_search(
    contours, region, face_ctx, z_good, lines_good, z_bad,
    ref_loops, ref_signs, max_project, boundary_inset,
    boundary_inset_mode, material_faces_idx, projection_side_sign,
    eps=1e-8, iter=36
) =
    (iter <= 0 || abs(z_bad - z_good) <= eps)
        ? _ps_fr_material_bound_record(z_good, lines_good)
        : let(
            z_mid = (z_good + z_bad) / 2,
            lines_mid = _ps_fr_material_contours_lines(
                contours, region, face_ctx, z_mid, max_project, boundary_inset,
                boundary_inset_mode, material_faces_idx, projection_side_sign, eps
            ),
            valid = _ps_fr_material_projected_contours_valid(contours, lines_mid, ref_loops, ref_signs, eps)
        )
        valid
            ? _ps_fr_material_clipped_bound_search(
                contours, region, face_ctx, z_mid, lines_mid, z_bad,
                ref_loops, ref_signs, max_project, boundary_inset,
                boundary_inset_mode, material_faces_idx, projection_side_sign,
                eps, iter - 1
            )
            : _ps_fr_material_clipped_bound_search(
                contours, region, face_ctx, z_good, lines_good, z_mid,
                ref_loops, ref_signs, max_project, boundary_inset,
                boundary_inset_mode, material_faces_idx, projection_side_sign,
                eps, iter - 1
            );

function _ps_fr_material_clipped_bound(
    contours, region, face_ctx, z, ref_lines, ref_loops, ref_signs,
    max_project, boundary_inset, boundary_inset_mode,
    material_faces_idx, projection_side_sign, eps=1e-8
) =
    let(
        lines = _ps_fr_material_contours_lines(
            contours, region, face_ctx, z, max_project, boundary_inset,
            boundary_inset_mode, material_faces_idx, projection_side_sign, eps
        ),
        valid = _ps_fr_material_projected_contours_valid(contours, lines, ref_loops, ref_signs, eps)
    )
    valid
        ? _ps_fr_material_bound_record(z, lines)
        : _ps_fr_material_clipped_bound_search(
            contours, region, face_ctx, 0, ref_lines, z,
            ref_loops, ref_signs, max_project, boundary_inset,
            boundary_inset_mode, material_faces_idx, projection_side_sign,
            eps
        );

function _ps_fr_material_region_shells(
    face_ctx,
    region,
    region_idx,
    z0,
    z1,
    max_project,
    boundary_inset,
    boundary_inset_mode,
    material_faces_idx,
    projection_side_sign,
    eps
) =
    let(
        contours = region.contours,
        outer_idxs = [
            for (ci = [0:1:len(contours)-1])
                if (contours[ci].role == "outer") ci
        ]
    )
    [
        for (outer_idx = outer_idxs)
            let(
                outer = contours[outer_idx],
                holes = [
                    for (ci = [0:1:len(contours)-1])
                        if (contours[ci].role == "hole"
                            && _ps_seg_point_in_poly_evenodd(
                                _ps_seg_cycle_probe_point(contours[ci].points2d, eps),
                                outer.points2d,
                                eps
                            )) contours[ci]
                ],
                shell_contours = concat([outer], holes),
                ref_lines = _ps_fr_material_contours_lines(
                    shell_contours, region, face_ctx, 0, max_project,
                    boundary_inset, boundary_inset_mode, material_faces_idx,
                    projection_side_sign, eps
                ),
                ref_loops = [for (lines = ref_lines) _ps_fr_projected_loop_from_lines(lines, eps)],
                ref_signs = [for (loop = ref_loops) _ps_seg_poly_area2(loop) >= 0 ? 1 : -1],
                bound0 = _ps_fr_material_clipped_bound(
                    shell_contours, region, face_ctx, z0, ref_lines, ref_loops,
                    ref_signs, max_project, boundary_inset, boundary_inset_mode,
                    material_faces_idx, projection_side_sign, eps
                ),
                bound1 = _ps_fr_material_clipped_bound(
                    shell_contours, region, face_ctx, z1, ref_lines, ref_loops,
                    ref_signs, max_project, boundary_inset, boundary_inset_mode,
                    material_faces_idx, projection_side_sign, eps
                ),
                z0c = _ps_fr_material_bound_z(bound0),
                z1c = _ps_fr_material_bound_z(bound1),
                lines0 = _ps_fr_material_bound_lines(bound0),
                lines1 = _ps_fr_material_bound_lines(bound1),
                shell = ps_loop_shell_from_projected_lines_with_holes(
                    lines0[0],
                    lines1[0],
                    [for (hi = [1:1:len(lines0)-1]) lines0[hi]],
                    [for (hi = [1:1:len(lines1)-1]) lines1[hi]],
                    z0c,
                    z1c,
                    "face_material_region",
                    region_idx,
                    concat([region_idx], [for (edge = outer.edges) edge.foreign_face_idx]),
                    region.exposure_sign,
                    eps
                )
            )
            if (abs(z1c - z0c) > eps
                && len(ps_loop_shell_points(shell)) >= 6
                && len(ps_loop_shell_faces(shell)) >= 4) shell
    ];

// Function: ps_face_material_region_shells()
// Usage:
//   shells = ps_face_material_region_shells(face_ctx, regions, z0, z1, max_project, boundary_inset, boundary_inset_mode, projection_side_sign, eps);
// Description:
//   Project connected material-side region contours into anti-interference shells.
//   .
//   - Returns: one `ps_loop_shell` record per projected outer contour
//   - Gotchas: regions with exposure `0` or `undef` have no single outward side
// Arguments:
//   face_ctx = source face-local context used to build the region records
//   regions = output of `ps_face_material_regions(...)`
//   z0 = requested lower face-local plane
//   z1 = requested upper face-local plane
//   max_project = optional projection-distance cap
//   boundary_inset = positive shift toward the filled region
//   boundary_inset_mode = `"side"` or `"face"`
//   projection_side_sign = local material-side orientation
//   eps = geometric tolerance
function ps_face_material_region_shells(
    face_ctx,
    regions,
    z0,
    z1,
    max_project=undef,
    boundary_inset=0,
    boundary_inset_mode="side",
    projection_side_sign=1,
    eps=1e-8
) =
    let(
        _ctx = assert(!is_undef(face_ctx), "ps_face_material_region_shells: face_ctx must be defined"),
        _regions = assert(!is_undef(regions), "ps_face_material_region_shells: regions must be defined"),
        _bounds = assert(!is_undef(z0) && !is_undef(z1), "ps_face_material_region_shells: z0 and z1 must be defined"),
        _inset = assert(boundary_inset >= 0, "ps_face_material_region_shells: boundary_inset must be >= 0"),
        _side = assert(projection_side_sign == 1 || projection_side_sign == -1,
            "ps_face_material_region_shells: projection_side_sign must be +1 or -1"),
        enriched = ps_target_local_poly_context_enriched_poly(
            ps_face_local_context_target_local_poly_context(face_ctx)
        ),
        material_faces_idx = is_undef(enriched) ? undef : _ps_enriched_poly_faces_material(enriched)
    )
    [
        for (region_idx = [0:1:len(regions)-1])
            if (regions[region_idx].exposure_sign == 1 || regions[region_idx].exposure_sign == -1)
                each _ps_fr_material_region_shells(
                    face_ctx, regions[region_idx], region_idx, z0, z1,
                    max_project, boundary_inset, boundary_inset_mode,
                    material_faces_idx, projection_side_sign, eps
                )
    ];

// Module: ps_face_material_region_volume()
// Usage:
//   ps_face_material_region_volume(z0, z1, max_project, eps, convexity, boundary_inset, boundary_inset_mode);
// Description:
//   Emit anti-interference volumes for the current face's connected material-side regions.
//   .
//   - Returns: none; intended for use inside `place_on_faces(...)`, usually inside `intersection()`
// Arguments:
//   z0 = requested lower face-local plane
//   z1 = requested upper face-local plane
//   max_project = optional projection-distance cap
//   eps = arrangement and projection tolerance
//   convexity = OpenSCAD polyhedron convexity hint
//   boundary_inset = positive shift toward each filled region
//   boundary_inset_mode = `"side"` or `"face"`
module ps_face_material_region_volume(
    z0,
    z1,
    max_project=undef,
    eps=1e-8,
    convexity=6,
    boundary_inset=0,
    boundary_inset_mode="side"
) {
    assert(!is_undef($ps_face_local_context),
        "ps_face_material_region_volume: requires place_on_faces context ($ps_face_local_context)");
    regions = ps_face_material_regions($ps_face_local_context, eps);
    shells = ps_face_material_region_shells(
        $ps_face_local_context,
        regions,
        z0,
        z1,
        max_project,
        boundary_inset,
        boundary_inset_mode,
        ps_face_local_context_material_side_sign($ps_face_local_context),
        eps
    );
    union()
        for (shell = shells)
            ps_loop_shell(shell, convexity);
}

// Function: _ps_face_region_loop_shells_from_fields()
// Usage:
//   result = _ps_face_region_loop_shells_from_fields(face_pts3d_local, face_idx, poly_faces_idx, poly_verts_local, face_neighbors_idx, face_dihedrals, z0, z1, max_project, eps, boundary_inset, boundary_inset_mode);
// Description:
//   Build positive face-region loop shells for one face.
//   .
//   - Returns: list of `ps_loop_shell` records
//   .
//   - Limitations/Gotchas: emits one shell per filled boundary loop; holes/proxy punch-through volumes are intentionally outside this first primitive
//   - Gotchas: returned shell `z0`/`z1` may be clipped inward from the requested bounds; always use `ps_loop_shell_z0(shell)` and `ps_loop_shell_z1(shell)` for dependent geometry
// Arguments:
//   face_pts3d_local = current face loop in face-local 3D
//   face_idx = current face index
//   poly_faces_idx = full poly in current face-local coordinates
//   poly_verts_local = full poly in current face-local coordinates
//   face_neighbors_idx = current face-edge metadata
//   face_dihedrals = current face-edge metadata
//   z0 = requested lower local Z plane
//   z1 = requested upper local Z plane
//   max_project = optional projection-distance cap
//   eps = geometric tolerance
//   boundary_inset = positive shift toward filled side
//   boundary_inset_mode = `"side"` or `"face"`
//   material_poly_faces_idx = optional face cycles used for material-side normals
//   projection_side_sign = `+1` for the current local frame; `-1` for a consumer that mirrors the returned shell across local Z
function _ps_face_region_loop_shells_from_fields(
    face_pts3d_local,
    face_idx,
    poly_faces_idx,
    poly_verts_local,
    face_neighbors_idx,
    face_dihedrals,
    z0,
    z1,
    max_project=undef,
    eps=1e-8,
    boundary_inset=0,
    boundary_inset_mode="side",
    material_poly_faces_idx=undef,
    projection_side_sign=1
) =
    let(
        _z0 = assert(!is_undef(z0), "ps_face_region_loop_shells: z0 must be defined"),
        _z1 = assert(!is_undef(z1), "ps_face_region_loop_shells: z1 must be defined"),
        _inset = assert(boundary_inset >= 0, "ps_face_region_loop_shells: boundary_inset must be >= 0"),
        _projection_side = assert(projection_side_sign == 1 || projection_side_sign == -1, "ps_face_region_loop_shells: projection_side_sign must be +1 or -1"),
        arr = ps_face_arrangement(face_pts3d_local, eps),
        bm = _ps_face_boundary_model_from_arr(arr, eps),
        input_sign = _ps_seg_fill_target_sign(arr, eps),
        cell_winding_signs = _ps_fr_cell_winding_signs(face_pts3d_local, arr[4], eps),
        sites = _ps_face_boundary_span_sites_from_arr(
            face_pts3d_local,
            face_idx,
            poly_faces_idx,
            poly_verts_local,
            face_neighbors_idx,
            face_dihedrals,
            arr,
            bm,
            eps,
            material_poly_faces_idx,
            projection_side_sign
        ),
        edges = _ps_edges_from_faces(poly_faces_idx),
        edge_faces = ps_edge_faces_table(poly_faces_idx, edges),
        loop_ids = _ps_fr_unique_loop_ids(sites)
    )
    [
        for (loop_idx = loop_ids)
            let(
                loop_sites = _ps_fr_sites_for_loop(sites, loop_idx),
                shell = _ps_fr_loop_shell(face_pts3d_local, poly_faces_idx, poly_verts_local, face_idx, edges, edge_faces, loop_sites, loop_idx, z0, z1, input_sign, cell_winding_signs, max_project, boundary_inset, boundary_inset_mode, eps)
            )
            if (!is_undef(shell) && len(ps_loop_shell_points(shell)) >= 6 && len(ps_loop_shell_faces(shell)) >= 4)
                shell
    ];

// Function: ps_face_region_loop_shells()
// Usage:
//   result = ps_face_region_loop_shells(face_ctx, z0, z1, max_project, eps, boundary_inset, boundary_inset_mode, projection_side_sign);
// Description:
//   Build positive face-region loop shells from a face-local context.
//   .
//   - Returns: list of `ps_loop_shell` records
//   .
//   - Limitations/Gotchas: returned shell `z0`/`z1` may be clipped inward from the requested bounds to avoid invalid projected loops; always use `ps_loop_shell_z0(shell)` and `ps_loop_shell_z1(shell)` for dependent geometry
// Arguments:
//   face_ctx = face-local context
//   z0 = requested lower local Z plane
//   z1 = requested upper local Z plane
//   max_project = optional projection-distance cap
//   eps = geometric tolerance
//   boundary_inset = positive shift toward filled side
//   boundary_inset_mode = `"side"` or `"face"`
//   projection_side_sign = `+1` for the current local frame; `-1` to calculate boundaries for a consumer that mirrors the returned shell across local Z
function ps_face_region_loop_shells(
    face_ctx,
    z0,
    z1,
    max_project=undef,
    eps=1e-8,
    boundary_inset=0,
    boundary_inset_mode="side",
    projection_side_sign=1
    ) =
    _ps_face_region_loop_shells_from_context(
        face_ctx,
        z0,
        z1,
        max_project,
        eps,
        boundary_inset,
        boundary_inset_mode,
        projection_side_sign
    );

// Module: ps_face_region_loop_volume()
// Usage:
//   ps_face_region_loop_volume(z0, z1, max_project, eps, convexity, boundary_inset, boundary_inset_mode);
// Description:
//   Emit the current face's positive face-region loop volume.
//   .
//   - Returns: none; intended for use inside `place_on_faces(...)`, usually inside `intersection()`
//   .
//   - Limitations/Gotchas: this is only the boundary-span volume primitive; it does not yet subtract or union proxy punch-through voids
//   - Gotchas: generated shell bounds may be clipped inward from requested `z0`/`z1`; consumers that need exact effective bounds should call `ps_face_region_loop_shells(...)` and read `ps_loop_shell_z0/z1`
// Arguments:
//   z0 = requested lower local Z plane
//   z1 = requested upper local Z plane
//   max_project = optional projection-distance cap
//   eps = geometric tolerance
//   convexity = OpenSCAD polyhedron convexity hint
//   boundary_inset = positive shift toward filled side
//   boundary_inset_mode = `"side"` or `"face"`
module ps_face_region_loop_volume(z0, z1, max_project=undef, eps=1e-8, convexity=6, boundary_inset=0, boundary_inset_mode="side") {
    assert(!is_undef($ps_face_pts3d_local), "ps_face_region_loop_volume: requires place_on_faces context ($ps_face_pts3d_local)");
    assert(!is_undef($ps_face_idx), "ps_face_region_loop_volume: requires place_on_faces context ($ps_face_idx)");
    assert(!is_undef($ps_face_local_context), "ps_face_region_loop_volume: requires place_on_faces context ($ps_face_local_context)");

    face_ctx = $ps_face_local_context;
    shells = ps_face_region_loop_shells(
        face_ctx,
        z0,
        z1,
        max_project,
        eps,
        boundary_inset,
        boundary_inset_mode
    );

    union() {
        for (shell = shells) {
            if (ps_loop_shell_capped_count(shell) > 0)
                echo(str(
                    "ps_face_region_loop_volume: capped ",
                    ps_loop_shell_capped_count(shell),
                    " projection(s) on face ",
                    $ps_face_idx,
                    " loop ",
                    ps_loop_shell_source_idx(shell)
                ));

            ps_loop_shell(shell, convexity);
        }
    }
}
