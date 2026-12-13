/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/vertex.scad
use <funcs.scad>
use <enriched_poly.scad>
use <reciprocation.scad>

_PS_VERTEX_FIGURE_CAP_MODES = ["edge_fraction", "edge_intrinsic", "unit_edge", "centric", "radial", "polar"];

// Function: _ps_face_vertex_count()
// Usage:
//   result = _ps_face_vertex_count(face, vi);
// Description:
//   Count occurrences of a vertex in one face loop.
//   .
//   - Returns: occurrence count
// Arguments:
//   face = face index loop
//   vi = vertex index
function _ps_face_vertex_count(face, vi) =
    len(search(vi, face, 0));

// Function: _ps_vertex_incident_face_indices()
// Usage:
//   result = _ps_vertex_incident_face_indices(faces, vi);
// Description:
//   Find face indices incident to a vertex from a face list.
//   .
//   - Returns: unordered face-index list
// Arguments:
//   faces = face list
//   vi = vertex index
function _ps_vertex_incident_face_indices(faces, vi) =
    [
        for (fi = [0 : 1 : len(faces)-1])
            if (_ps_face_vertex_count(faces[fi], vi) > 0) fi
    ];

function _ps_vertex_incident_edge_idxs(edges, vertex_idx) =
    [
        for (ei = [0:1:len(edges)-1])
            if (edges[ei][0] == vertex_idx || edges[ei][1] == vertex_idx)
                ei
    ];

function _ps_vertex_face_incident_edge_count(incident_edge_idxs, edge_faces, face_idx) =
    len([
        for (ei = incident_edge_idxs)
            if (_ps_list_contains(edge_faces[ei], face_idx))
                ei
    ]);

function _ps_vertex_adjacent_faces(incident_edge_idxs, edge_faces, face_idx) =
    _ps_unique_values([
        for (ei = incident_edge_idxs)
            if (_ps_list_contains(edge_faces[ei], face_idx))
                for (fi = edge_faces[ei])
                    if (fi != face_idx)
                        fi
    ]);

function _ps_vertex_reachable_faces(incident_edge_idxs, edge_faces, frontier, seen=[]) =
    let(
        seen1 = _ps_unique_values(concat(seen, frontier)),
        next = _ps_unique_values([
            for (fi = frontier)
                for (adj = _ps_vertex_adjacent_faces(incident_edge_idxs, edge_faces, fi))
                    if (!_ps_list_contains(seen1, adj))
                        adj
        ])
    )
    (len(next) == 0)
        ? seen1
        : _ps_vertex_reachable_faces(incident_edge_idxs, edge_faces, next, seen1);

function _ps_vertex_has_closed_fan(faces, edges, edge_faces, vertex_idx) =
    let(
        incident_edge_idxs = _ps_vertex_incident_edge_idxs(edges, vertex_idx),
        incident_face_idxs = _ps_vertex_incident_face_indices(faces, vertex_idx),
        non_simple_faces = [
            for (fi = incident_face_idxs)
                if (_ps_face_vertex_count(faces[fi], vertex_idx) != 1)
                    fi
        ],
        non_manifold = [
            for (ei = incident_edge_idxs)
                if (len(edge_faces[ei]) != 2)
                    ei
        ],
        foreign_edge_faces = [
            for (ei = incident_edge_idxs)
                if (len(edge_faces[ei]) == 2)
                    for (fi = edge_faces[ei])
                        if (!_ps_list_contains(incident_face_idxs, fi))
                            fi
        ],
        bad_face_degrees = [
            for (fi = incident_face_idxs)
                if (_ps_vertex_face_incident_edge_count(incident_edge_idxs, edge_faces, fi) != 2)
                    fi
        ],
        reachable = (len(incident_face_idxs) == 0 || len(non_manifold) > 0)
            ? []
            : _ps_vertex_reachable_faces(incident_edge_idxs, edge_faces, [incident_face_idxs[0]])
    )
    len(incident_edge_idxs) > 0
        && len(incident_face_idxs) > 0
        && len(incident_edge_idxs) == len(incident_face_idxs)
        && len(non_simple_faces) == 0
        && len(non_manifold) == 0
        && len(foreign_edge_faces) == 0
        && len(bad_face_degrees) == 0
        && len(reachable) == len(incident_face_idxs);

// Function: ps_vertex_incident_faces()
// Usage:
//   result = ps_vertex_incident_faces(poly, vi);
// Description:
//   Find faces incident to a vertex.
//   .
//   - Returns: unordered face-index list
// Arguments:
//   poly = poly descriptor
//   vi = vertex index
//   enriched = optional private enriched-poly record to reuse vertex incidence facts
function ps_vertex_incident_faces(poly, vi, enriched=undef) =
    is_undef(enriched)
        ? _ps_vertex_incident_face_indices(poly_faces(poly), vi)
        : _ps_enriched_poly_vertex_geometry(enriched)[vi]["face_idxs"];

// Function: _ps_next_face_around_vertex()
// Usage:
//   result = _ps_next_face_around_vertex(v, f_cur, f_prev, faces, edges, edge_faces);
// Description:
//   Pick next incident face around a vertex.
//   .
//   - Returns: next face index in the local fan
//   .
//   - Limitations/Gotchas: assumes manifold local topology
// Arguments:
//   v = vertex index
//   f_cur = current face
//   f_prev = previous face
//   faces = topology tables
//   edges = topology tables
//   edge_faces = topology tables
function _ps_next_face_around_vertex(v, f_cur, f_prev, faces, edges, edge_faces) =
    let(
        f = faces[f_cur],
        n = len(f),
        k0 = _ps_index_of(f, v),
        _has_v = assert(k0 >= 0 && _ps_face_vertex_count(f, v) == 1, str("_ps_next_face_around_vertex: face ", f_cur, " must contain vertex ", v, " exactly once")),
        k_prev = (k0 - 1 + n) % n,
        k_next = (k0 + 1) % n,
        v_prev = f[k_prev],
        v_next = f[k_next],
        ei1 = ps_find_edge_index(edges, v, v_next),
        ei2 = ps_find_edge_index(edges, v_prev, v),
        _edge1 = assert(ei1 >= 0, str("_ps_next_face_around_vertex: missing edge [", v, ",", v_next, "]")),
        _edge2 = assert(ei2 >= 0, str("_ps_next_face_around_vertex: missing edge [", v_prev, ",", v, "]")),
        ef1 = edge_faces[ei1],
        ef2 = edge_faces[ei2],
        _manifold1 = assert(len(ef1) == 2, str("_ps_next_face_around_vertex: edge [", v, ",", v_next, "] must have exactly two incident faces")),
        _manifold2 = assert(len(ef2) == 2, str("_ps_next_face_around_vertex: edge [", v_prev, ",", v, "] must have exactly two incident faces")),
        cand1 = (ef1[0] == f_cur ? ef1[1] : ef1[0]),
        cand2 = (ef2[0] == f_cur ? ef2[1] : ef2[0]),
        candidates = [cand1, cand2],
        filtered = [for (cf = candidates) if (cf != f_prev) cf]
    )
    filtered[0];

// Function: _ps_faces_around_vertex_rec()
// Usage:
//   result = _ps_faces_around_vertex_rec(v, f_cur, f_prev, f_start, faces, edges, edge_faces, acc);
// Description:
//   Recursively traverse incident faces around a vertex.
//   .
//   - Returns: cyclically ordered face-index list
// Arguments:
//   v = vertex index
//   f_cur = face indices
//   f_prev = face indices
//   f_start = face indices
//   faces = topology tables
//   edges = topology tables
//   edge_faces = topology tables
//   acc = accumulator
function _ps_faces_around_vertex_rec(v, f_cur, f_prev, f_start, faces, edges, edge_faces, acc = []) =
    let(next = _ps_next_face_around_vertex(v, f_cur, f_prev, faces, edges, edge_faces))
    (next == f_start)
        ? concat(acc, [f_cur])
        : _ps_faces_around_vertex_rec(v, next, f_cur, f_start, faces, edges, edge_faces, concat(acc, [f_cur]));

// Function: ps_faces_around_vertex()
// Usage:
//   result = ps_faces_around_vertex(poly, v, edges, edge_faces);
// Description:
//   Return incident faces around a vertex in cyclic order.
//   .
//   - Returns: ordered face-index list
//   .
//   - Limitations/Gotchas: assumes manifold vertex neighborhood
// Arguments:
//   poly = poly descriptor
//   v = vertex index
//   edges = edge list
//   edge_faces = edge-face table
//   enriched = optional private enriched-poly record to reuse vertex incidence facts
function ps_faces_around_vertex(poly, v, edges, edge_faces, enriched=undef) =
    let(
        faces = poly_faces(poly),
        inc = ps_vertex_incident_faces(poly, v, enriched),
        _has_inc = assert(len(inc) > 0, str("ps_faces_around_vertex: vertex ", v, " has no incident faces")),
        start = inc[0]
    )
    _ps_faces_around_vertex_rec(v, start, -1, start, faces, edges, edge_faces);

// Function: _ps_vertex_fan_neighbor_for_face()
// Usage:
//   result = _ps_vertex_fan_neighbor_for_face(faces, face_idx, vertex_idx);
// Description:
//   Get the next vertex around one incident face for vertex-fan ordering.
//   .
//   - Returns: neighbour vertex index
// Arguments:
//   faces = face list
//   face_idx = incident face index
//   vertex_idx = source vertex index
function _ps_vertex_fan_neighbor_for_face(faces, face_idx, vertex_idx) =
    let(
        f = faces[face_idx],
        n = len(f),
        pos = _ps_index_of(f, vertex_idx),
        _has_v = assert(pos >= 0, str("_ps_vertex_fan_neighbor_for_face: face ", face_idx, " does not contain vertex ", vertex_idx))
    )
    f[(pos + 1) % n];

// Function: ps_vertex_fan()
// Usage:
//   result = ps_vertex_fan(poly, vertex_idx, edges, edge_faces);
// Description:
//   Build the abstract vertex fan for one source vertex.
//   .
//   The fan is the topological ordering of faces, neighbour vertices, and
//   incident edges around a vertex. Neighbours are cyclic and anchored at the
//   lowest neighbour index; cyclic direction follows the source face winding.
//   .
//   - Returns: vertex fan record `[vertex_idx, faces_idx, neighbors_idx, edges_idx]`
//   .
//   - Limitations/Gotchas: assumes a closed manifold local vertex neighbourhood
// Arguments:
//   poly = poly descriptor
//   vertex_idx = source vertex index
//   edges = optional edge list for reuse
//   edge_faces = optional edge-face table for reuse
//   enriched = optional private enriched-poly record for shared topology facts
function ps_vertex_fan(poly, vertex_idx, edges=undef, edge_faces=undef, enriched=undef) =
    let(
        faces = poly_faces(poly),
        e = is_undef(edges)
            ? (is_undef(enriched) ? _ps_edges_from_faces(faces) : _ps_enriched_poly_edges(enriched))
            : edges,
        ef = is_undef(edge_faces)
            ? (is_undef(enriched) ? ps_edge_faces_table(faces, e) : _ps_enriched_poly_edge_faces(enriched))
            : edge_faces,
        incident_faces = ps_vertex_incident_faces(poly, vertex_idx, enriched),
        faces_idx0 = ps_faces_around_vertex(poly, vertex_idx, e, ef, enriched),
        _complete = assert(
            len(faces_idx0) == len(incident_faces),
            str(
                "ps_vertex_fan: vertex ",
                vertex_idx,
                " has disconnected or pinched fan; traversed ",
                len(faces_idx0),
                " of ",
                len(incident_faces),
                " incident faces"
            )
        ),
        neighbors_idx0 = [
            for (fi = faces_idx0)
                _ps_vertex_fan_neighbor_for_face(faces, fi, vertex_idx)
        ],
        anchor_neighbor = min(neighbors_idx0),
        anchor = _ps_index_of(neighbors_idx0, anchor_neighbor),
        faces_idx = _ps_cycle_rotate(faces_idx0, anchor),
        neighbors_idx = _ps_cycle_rotate(neighbors_idx0, anchor),
        edges_idx = [
            for (nj = neighbors_idx)
                let(ei = ps_find_edge_index(e, vertex_idx, nj))
                assert(ei >= 0, str("ps_vertex_fan: missing edge [", vertex_idx, ",", nj, "]"))
                ei
        ]
    )
    [vertex_idx, faces_idx, neighbors_idx, edges_idx];

// Function: ps_vertex_fan_idx()
// Usage:
//   result = ps_vertex_fan_idx(fan);
// Description:
//   Get the source vertex index from a vertex fan.
//   .
//   - Returns: vertex index
// Arguments:
//   fan = vertex fan record
function ps_vertex_fan_idx(fan) = fan[0];

// Function: ps_vertex_fan_faces_idx()
// Usage:
//   result = ps_vertex_fan_faces_idx(fan);
// Description:
//   Get cyclic incident face indices from a vertex fan.
//   .
//   - Returns: face indices
// Arguments:
//   fan = vertex fan record
function ps_vertex_fan_faces_idx(fan) = fan[1];

// Function: ps_vertex_fan_neighbors_idx()
// Usage:
//   result = ps_vertex_fan_neighbors_idx(fan);
// Description:
//   Get cyclic adjacent vertex indices from a vertex fan.
//   .
//   - Returns: neighbour vertex indices
// Arguments:
//   fan = vertex fan record
function ps_vertex_fan_neighbors_idx(fan) = fan[2];

// Function: ps_vertex_fan_edges_idx()
// Usage:
//   result = ps_vertex_fan_edges_idx(fan);
// Description:
//   Get cyclic incident edge indices from a vertex fan.
//   .
//   - Returns: edge indices
// Arguments:
//   fan = vertex fan record
function ps_vertex_fan_edges_idx(fan) = fan[3];

function _ps_vertex_figure_from_fan(fan) =
    [
        ps_vertex_fan_idx(fan),
        ps_vertex_fan_faces_idx(fan),
        ps_vertex_fan_edges_idx(fan),
        ps_vertex_fan_neighbors_idx(fan)
    ];

// Function: ps_vertex_figure()
// Usage:
//   result = ps_vertex_figure(poly, vertex_idx, edges, edge_faces);
// Description:
//   Build the abstract vertex figure for one source vertex.
//   .
//   The vertex figure is topological, not metric: its vertices are the source
//   edges incident to `vertex_idx`, its sides are the source faces incident to
//   `vertex_idx`, and its neighbour list records the opposite endpoint of each
//   figure vertex. Ordering is the same cyclic order as `ps_vertex_fan(...)`,
//   anchored at the lowest neighbour index.
//   .
//   - Returns: vertex figure record `[vertex_idx, faces_idx, edges_idx, neighbors_idx]`
//   .
//   - Limitations/Gotchas: assumes a closed manifold local vertex neighbourhood
// Arguments:
//   poly = poly descriptor
//   vertex_idx = source vertex index
//   edges = optional edge list for reuse
//   edge_faces = optional edge-face table for reuse
//   enriched = optional private enriched-poly record for shared topology facts
function ps_vertex_figure(poly, vertex_idx, edges=undef, edge_faces=undef, enriched=undef) =
    _ps_vertex_figure_from_fan(ps_vertex_fan(poly, vertex_idx, edges, edge_faces, enriched));

// Function: ps_vertex_figure_idx()
// Usage:
//   result = ps_vertex_figure_idx(fig);
// Description:
//   Get the source vertex index from a vertex figure.
//   .
//   - Returns: vertex index
// Arguments:
//   fig = vertex figure record
function ps_vertex_figure_idx(fig) = fig[0];

// Function: ps_vertex_figure_faces_idx()
// Usage:
//   result = ps_vertex_figure_faces_idx(fig);
// Description:
//   Get cyclic incident face indices from a vertex figure.
//   .
//   - Returns: face indices
// Arguments:
//   fig = vertex figure record
function ps_vertex_figure_faces_idx(fig) = fig[1];

// Function: ps_vertex_figure_edges_idx()
// Usage:
//   result = ps_vertex_figure_edges_idx(fig);
// Description:
//   Get cyclic incident edge indices from a vertex figure.
//   .
//   - Returns: edge indices
// Arguments:
//   fig = vertex figure record
function ps_vertex_figure_edges_idx(fig) = fig[2];

// Function: ps_vertex_figure_neighbors_idx()
// Usage:
//   result = ps_vertex_figure_neighbors_idx(fig);
// Description:
//   Get cyclic adjacent vertex indices from a vertex figure.
//   .
//   - Returns: neighbour vertex indices
// Arguments:
//   fig = vertex figure record
function ps_vertex_figure_neighbors_idx(fig) = fig[3];

// Function: ps_vertex_figure_cap_modes()
// Usage:
//   result = ps_vertex_figure_cap_modes();
// Description:
//   Return the currently supported vertex-figure realization rules. The public
//   `cap_mode` spelling selects geometry only: it does not select topology or
//   add corrective faces. The rules use Inchbald's intrinsic, dependent, and
//   polar vocabulary where applicable; `edge_fraction` is the project's raw
//   edge-dependent fractional rule.
//   .
//   - Returns: list containing the supported realization rules
function ps_vertex_figure_cap_modes() = _PS_VERTEX_FIGURE_CAP_MODES;

// Function: ps_vertex_figure_cap_mode_is_valid()
// Usage:
//   result = ps_vertex_figure_cap_mode_is_valid(cap_mode);
// Description:
//   Test whether a vertex-figure realization rule is supported.
// Arguments:
//   cap_mode = realization rule name
function ps_vertex_figure_cap_mode_is_valid(cap_mode) =
    is_string(cap_mode) && (
        cap_mode == "edge_fraction" ||
        cap_mode == "edge_intrinsic" ||
        cap_mode == "unit_edge" ||
        cap_mode == "centric" ||
        cap_mode == "radial" ||
        cap_mode == "polar"
    );

function _ps_vertex_figure_cap_mode_ok(cap_mode) =
    assert(ps_vertex_figure_cap_mode_is_valid(cap_mode), str("unsupported vertex figure rule: ", cap_mode))
    0;

function _ps_vertex_figure_raw_points(vertex_pt, neighbor_pts, t) =
    [for (p = neighbor_pts) vertex_pt + t * (p - vertex_pt)];

function _ps_vertex_figure_unit_directions(vertex_pt, neighbor_pts, eps) =
    let(
        _neighbors_ok = assert(len(neighbor_pts) > 0, "vertex figure needs at least one neighbor"),
        directions = [
            for (neighbor_pt = neighbor_pts)
                let(direction = neighbor_pt - vertex_pt)
                assert(norm(direction) > eps, "vertex figure edge must have non-zero length")
                v_norm(direction)
        ]
    )
    directions;

// Function: ps_vertex_figure_centric_normal()
// Usage:
//   normal = ps_vertex_figure_centric_normal(vertex_pt, neighbor_pts, eps=1e-8);
// Description:
//   Return the unit normal for Inchbald's centric plane: the direction from
//   the source vertex to the mean of the unit-edge directions of its local
//   vertex figure.
// Arguments:
//   vertex_pt = source vertex point
//   neighbor_pts = cyclic adjacent vertex points
//   eps = positive validation tolerance
function ps_vertex_figure_centric_normal(vertex_pt, neighbor_pts, eps=1e-8) =
    let(
        _vertex_pt_ok = assert(len(vertex_pt) == 3, "vertex_pt must be a 3D point"),
        _eps_ok = assert(eps > 0, "eps must be positive"),
        directions = _ps_vertex_figure_unit_directions(vertex_pt, neighbor_pts, eps),
        center = [
            ps_sum([for (direction = directions) direction[0]]) / len(directions),
            ps_sum([for (direction = directions) direction[1]]) / len(directions),
            ps_sum([for (direction = directions) direction[2]]) / len(directions)
        ],
        _center_ok = assert(norm(center) > eps, "centric vertex figure has no defined centre")
    )
    v_norm(center);

// Function: ps_vertex_figure_radial_normal()
// Usage:
//   normal = ps_vertex_figure_radial_normal(vertex_pt, parent_center, eps=1e-8);
// Description:
//   Return the inward-oriented radial unit normal for a dependent vertex
//   figure. The radial line joins the parent-polyhedron centre to the source
//   vertex; its sign is chosen from the source vertex toward the parent centre
//   so positive reference distances cut into the source polyhedron.
// Arguments:
//   vertex_pt = source vertex point
//   parent_center = explicit centre of the parent polyhedron
//   eps = positive validation tolerance
function ps_vertex_figure_radial_normal(vertex_pt, parent_center, eps=1e-8) =
    let(
        _vertex_pt_ok = assert(len(vertex_pt) == 3, "vertex_pt must be a 3D point"),
        _parent_center_ok = is_undef(parent_center)
            ? assert(false, "parent_center is required for the radial rule")
            : assert(len(parent_center) == 3, "parent_center must be a 3D point"),
        _eps_ok = assert(eps > 0, "eps must be positive"),
        radial = parent_center - vertex_pt,
        _radial_ok = assert(norm(radial) > eps, "radial vertex figure has no defined centre-to-vertex line")
    )
    v_norm(radial);

// Function: ps_vertex_figure_polar_plane_from_face()
// Usage:
//   plane = ps_vertex_figure_polar_plane_from_face(reciprocal_verts, reciprocal_face);
// Description:
//   Return an explicit polar plane `[unit_normal, offset]` from a supplied
//   reciprocal dual face. The caller supplies the face corresponding to the
//   source vertex and consistently oriented reciprocal geometry.
// Arguments:
//   reciprocal_verts = vertices of the explicit reciprocal geometry
//   reciprocal_face = face loop defining the polar plane
//   eps = positive validation tolerance
function ps_vertex_figure_polar_plane_from_face(reciprocal_verts, reciprocal_face, eps=1e-8) =
    let(
        _verts_ok = assert(!is_undef(reciprocal_verts) && len(reciprocal_verts) > 0, "reciprocal_verts are required"),
        _face_ok = assert(!is_undef(reciprocal_face) && len(reciprocal_face) >= 3, "reciprocal_face must contain at least three vertices"),
        normal = ps_face_frame_normal(reciprocal_verts, reciprocal_face, eps),
        _normal_ok = assert(norm(normal) > eps, "reciprocal_face has no defined polar normal"),
        offset = v_dot(normal, reciprocal_verts[reciprocal_face[0]])
    )
    [v_norm(normal), offset];

// Function: ps_vertex_figure_polar_plane_from_sphere()
// Usage:
//   plane = ps_vertex_figure_polar_plane_from_sphere(vertex_pt, sphere);
// Description:
//   Derive the polar plane of a source vertex from an explicit reciprocation
//   sphere. This is the preferred high-level polar input; explicit planes are
//   retained as a low-level escape hatch.
// Arguments:
//   vertex_pt = source vertex point
//   sphere = reciprocation sphere
function ps_vertex_figure_polar_plane_from_sphere(vertex_pt, sphere, eps=1e-8) =
    ps_reciprocation_polar_plane(sphere, vertex_pt, eps);

// Function: ps_vertex_figure_polar_plane_normalized()
// Usage:
//   plane = ps_vertex_figure_polar_plane_normalized(polar_plane, eps=1e-8);
// Description:
//   Validate and normalize an explicit polar plane `[normal, offset]`.
// Arguments:
//   polar_plane = explicit polar plane `[normal, offset]`
//   eps = positive validation tolerance
function ps_vertex_figure_polar_plane_normalized(polar_plane, eps=1e-8) =
    let(
        _plane_ok = is_undef(polar_plane)
            ? assert(false, "polar_plane is required for the polar rule")
            : assert(len(polar_plane) == 2, "polar_plane must be [normal, offset]"),
        raw_normal = polar_plane[0],
        _normal_shape_ok = assert(len(raw_normal) == 3, "polar_plane normal must be a 3D vector"),
        _offset_ok = assert(is_num(polar_plane[1]), "polar_plane offset must be numeric"),
        raw_length = norm(raw_normal),
        _normal_length_ok = assert(raw_length > eps, "polar_plane normal must be non-zero")
    )
    [v_norm(raw_normal), polar_plane[1] / raw_length];

function _ps_vertex_figure_fixed_distance_points(vertex_pt, neighbor_pts, t, distance, eps) =
    let(directions = _ps_vertex_figure_unit_directions(vertex_pt, neighbor_pts, eps))
    [for (direction = directions) vertex_pt + t * distance * direction];

function _ps_vertex_figure_plane_points(vertex_pt, neighbor_pts, t, normal, distance, eps) =
    let(
        _distance_ok = assert(is_num(distance) && abs(distance) > eps, "selected plane must not pass through the source vertex"),
        directions = _ps_vertex_figure_unit_directions(vertex_pt, neighbor_pts, eps)
    )
    [
        for (direction = directions)
            let(
                denominator = v_dot(normal, direction),
                _denominator_ok = assert(
                    abs(denominator) > eps,
                    "selected vertex-figure plane is parallel to an incident edge line"
                )
            )
            vertex_pt + t * distance / denominator * direction
    ];

// Function: ps_vertex_figure_points_from_raw()
// Usage:
//   result = ps_vertex_figure_points_from_raw(vertex_pt, raw_pts,
//       cap_mode="edge_fraction", eps=1e-8);
// Description:
//   Retain already-positioned raw points on the incident edge lines. No
//   projection or planarization is performed.
//   .
//   - Returns: the supplied points in their original cyclic order
// Arguments:
//   vertex_pt = source vertex point; used for input validation
//   raw_pts = ordered, caller-supplied metric vertex-figure points
//   cap_mode = realization rule; only `"edge_fraction"` is valid for already-positioned raw points
//   eps = positive validation tolerance; no geometric projection uses it
function ps_vertex_figure_points_from_raw(vertex_pt, raw_pts, cap_mode="edge_fraction", eps=1e-8) =
    let(
        _vertex_pt_ok = assert(len(vertex_pt) == 3, "vertex_pt must be a 3D point"),
        _mode_ok = assert(cap_mode == "edge_fraction", "raw points only support the edge_fraction rule"),
        _eps_ok = assert(eps > 0, "eps must be positive")
    )
    raw_pts;

// Function: ps_vertex_figure_points_from_neighbors()
// Usage:
//   result = ps_vertex_figure_points_from_neighbors(vertex_pt, neighbor_pts, t,
//       cap_mode="edge_fraction", eps=1e-8, reference_distance=1);
// Description:
//   Return a metric realization of a vertex figure. `t=0` is the source
//   vertex and `t=1` is the rule's reference figure. Edge-dependent rules use
//   independent points on the incident edge rays and may be skew. `centric`
//   chooses a plane normal from the local vertex-figure centre, `radial`
//   chooses one from the explicit parent-centre-to-vertex line, and `polar`
//   uses an explicit reciprocal polar plane. Plane-first rules intersect that
//   plane with the incident edge lines and are planar when defined. No rule
//   projects points or changes topology to repair a skew result.
//   .
//   - Returns: ordered 3D points at realization parameter `t`
// Arguments:
//   vertex_pt = source vertex point
//   neighbor_pts = cyclic adjacent vertex points
//   t = signed realization parameter measured from `vertex_pt`; for edge-based
//       rules this is a fraction of the selected edge distance
//   cap_mode = realization rule: `"edge_fraction"`, `"edge_intrinsic"`, `"unit_edge"`, `"centric"`, `"radial"`, or `"polar"`
//   eps = positive validation tolerance
//   reference_distance = positive edge distance used by `"edge_intrinsic"`, or positive normal offset for `"centric"`/`"radial"`; `"unit_edge"` uses 1
//   parent_center = explicit parent-polyhedron centre required by `"radial"`
//   polar_plane = optional precomputed reciprocal polar plane for `"polar"`
//   reciprocation = explicit reciprocation sphere used when `polar_plane` is omitted
function ps_vertex_figure_points_from_neighbors(
    vertex_pt,
    neighbor_pts,
    t=undef,
    cap_mode="edge_fraction",
    eps=1e-8,
    reference_distance=1,
    parent_center=undef,
    polar_plane=undef,
    reciprocation=undef
) =
    let(
        _t_ok = assert(!is_undef(t), "ps_vertex_figure_points_from_neighbors: t is required"),
        _mode_ok = _ps_vertex_figure_cap_mode_ok(cap_mode),
        _eps_ok = assert(eps > 0, "eps must be positive"),
        _distance_ok = assert(
            (cap_mode != "edge_intrinsic" && cap_mode != "centric" && cap_mode != "radial")
                || (is_num(reference_distance) && reference_distance > 0),
            "reference_distance must be positive for edge_intrinsic, centric, or radial"
        ),
        _parent_center_ok = cap_mode == "radial"
            ? assert(!is_undef(parent_center), "parent_center is required for the radial rule")
            : 0,
        resolved_polar_plane = cap_mode == "polar" && is_undef(polar_plane)
            ? ps_vertex_figure_polar_plane_from_sphere(vertex_pt, reciprocation, eps)
            : polar_plane,
        normalized_polar_plane = cap_mode == "polar"
            ? ps_vertex_figure_polar_plane_normalized(resolved_polar_plane, eps)
            : undef,
        normal = cap_mode == "centric"
            ? ps_vertex_figure_centric_normal(vertex_pt, neighbor_pts, eps)
            : cap_mode == "radial"
            ? ps_vertex_figure_radial_normal(vertex_pt, parent_center, eps)
            : cap_mode == "polar"
            ? normalized_polar_plane[0]
            : undef,
        plane_distance = cap_mode == "polar"
            ? normalized_polar_plane[1] - v_dot(normal, vertex_pt)
            : reference_distance
    )
    (cap_mode == "centric" || cap_mode == "radial" || cap_mode == "polar")
        ? _ps_vertex_figure_plane_points(
            vertex_pt,
            neighbor_pts,
            t,
            normal,
            plane_distance,
            eps
        )
        : (cap_mode == "edge_fraction")
        ? _ps_vertex_figure_raw_points(vertex_pt, neighbor_pts, t)
        : _ps_vertex_figure_fixed_distance_points(
            vertex_pt,
            neighbor_pts,
            t,
            cap_mode == "unit_edge" ? 1 : reference_distance,
            eps
        );

// Function: ps_vertex_figure_points_local()
// Usage:
//   result = ps_vertex_figure_points_local(neighbor_pts_local, t,
//       cap_mode="edge_fraction", eps=1e-8);
// Description:
//   Return a raw edge-dependent fractional realization in vertex-local space.
//   The local source vertex is `[0, 0, 0]`.
//   .
//   - Returns: ordered local 3D points at fraction `t`
// Arguments:
//   neighbor_pts_local = cyclic adjacent points in vertex-local coordinates
//   t = signed realization parameter measured from the local origin
//   cap_mode = realization rule: `"edge_fraction"`, `"edge_intrinsic"`, `"unit_edge"`, `"centric"`, `"radial"`, or `"polar"`
//   eps = positive validation tolerance
//   reference_distance = positive edge distance used by `"edge_intrinsic"`, or positive normal offset for `"centric"`/`"radial"`; `"unit_edge"` uses 1
//   parent_center = explicit parent-polyhedron centre in local coordinates, required by `"radial"`
//   polar_plane = optional precomputed reciprocal polar plane for `"polar"`
//   reciprocation = explicit reciprocation sphere used when `polar_plane` is omitted
function ps_vertex_figure_points_local(
    neighbor_pts_local,
    t=undef,
    cap_mode="edge_fraction",
    eps=1e-8,
    reference_distance=1,
    parent_center=undef,
    polar_plane=undef,
    reciprocation=undef
) =
    ps_vertex_figure_points_from_neighbors(
        [0, 0, 0],
        neighbor_pts_local,
        t,
        cap_mode,
        eps,
        reference_distance,
        parent_center,
        polar_plane,
        reciprocation
    );

// Function: ps_current_vertex_figure_points()
// Usage:
//   result = ps_current_vertex_figure_points(t, cap_mode, eps, vertex_figure,
//       neighbor_pts_local);
// Description:
//   Return the current placed vertex figure as raw local 3D points.
//   The helper reads the current `$ps_*` vertex-placement metadata and asserts
//   that the selected vertex exposes a closed simple vertex figure.
//   .
//   - Returns: ordered local 3D points at realization parameter `t`
// Arguments:
//   t = signed realization parameter measured from the current vertex
//   cap_mode = realization rule: `"edge_fraction"`, `"edge_intrinsic"`, `"unit_edge"`, `"centric"`, `"radial"`, or `"polar"`
//   eps = positive validation tolerance
//   vertex_figure = current abstract vertex figure; defaults to `$ps_vertex_figure`
//   neighbor_pts_local = current neighbor points; defaults to `$ps_vertex_neighbor_pts_local`
//   parent_center = explicit parent-polyhedron centre in local coordinates, required by `"radial"`
//   polar_plane = optional precomputed reciprocal polar plane for `"polar"`
//   reciprocation = explicit reciprocation sphere used when `polar_plane` is omitted
function ps_current_vertex_figure_points(
    t=undef,
    cap_mode="edge_fraction",
    eps=1e-8,
    vertex_figure=$ps_vertex_figure,
    neighbor_pts_local=$ps_vertex_neighbor_pts_local,
    reference_distance=1,
    parent_center=undef,
    polar_plane=undef,
    reciprocation=undef
) =
    let(
        _fig_ok = assert(!is_undef(vertex_figure), "ps_current_vertex_figure_points: current vertex has no closed simple vertex figure"),
        _pts_ok = assert(!is_undef(neighbor_pts_local), "ps_current_vertex_figure_points: neighbor_pts_local is undefined")
    )
    ps_vertex_figure_points_local(neighbor_pts_local, t, cap_mode, eps, reference_distance, parent_center, polar_plane, reciprocation);

// Function: ps_vertex_figure_points()
// Usage:
//   result = ps_vertex_figure_points(poly, vertex_idx, t, cap_mode, edges,
//       edge_faces, eps);
// Description:
//   Return one source vertex's metric realization in source-poly coordinates.
//   The abstract cyclic correspondence comes from `ps_vertex_figure(...)`;
//   `cap_mode` chooses only the geometric realization rule. `t=0` places all
//   points at the source vertex and `t=1` selects the rule's reference figure.
//   .
//   - Returns: ordered 3D points corresponding to the incident source edges
// Arguments:
//   poly = source poly descriptor
//   vertex_idx = source vertex index
//   t = signed realization parameter measured from the source vertex
//   cap_mode = realization rule: `"edge_fraction"`, `"edge_intrinsic"`, `"unit_edge"`, `"centric"`, `"radial"`, or `"polar"`
//   edges = optional precomputed edge list
//   edge_faces = optional precomputed edge-face table; retained for vertex-figure lookup
//   eps = positive validation tolerance
//   parent_center = explicit parent-polyhedron centre required by `"radial"`
//   polar_plane = optional precomputed reciprocal polar plane for `"polar"`
//   reciprocation = explicit reciprocation sphere used when `polar_plane` is omitted
function ps_vertex_figure_points(
    poly,
    vertex_idx,
    t=undef,
    cap_mode="edge_fraction",
    edges=undef,
    edge_faces=undef,
    eps=1e-8,
    reference_distance=1,
    parent_center=undef,
    polar_plane=undef,
    reciprocation=undef
) =
    let(
        verts = poly_verts(poly),
        fig = ps_vertex_figure(poly, vertex_idx, edges, edge_faces),
        neighbors_idx = ps_vertex_figure_neighbors_idx(fig),
        vertex_pt = verts[vertex_idx],
        neighbor_pts = [for (ni = neighbors_idx) verts[ni]],
        resolved_polar_plane = cap_mode == "polar" && is_undef(polar_plane)
            ? ps_vertex_figure_polar_plane_from_sphere(
                vertex_pt,
                ps_reciprocation_sphere_resolve(poly, reciprocation),
                eps
            )
            : polar_plane
    )
    ps_vertex_figure_points_from_neighbors(
        vertex_pt,
        neighbor_pts,
        t,
        cap_mode,
        eps,
        reference_distance,
        parent_center,
        resolved_polar_plane,
        reciprocation
    );
