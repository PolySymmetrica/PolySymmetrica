/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/vertex_realization.scad
//
// Metric realization of an abstract vertex figure.  This is intentionally a
// separate layer from vertex.scad: the latter describes incidence, while this
// file describes where the corresponding points are in 3D.

use <funcs.scad>
use <vertex.scad>
use <reciprocation.scad>

_PS_VERTEX_REALIZATION_TAG = "ps_vertex_realization_v3";

function _ps_vertex_realization_rule_ok(rule) =
    assert(ps_vertex_figure_cap_mode_is_valid(rule), str("unsupported vertex realization rule: ", rule))
    0;

function _ps_vertex_realization_point_ok(point, label) =
    assert(len(point) == 3, str(label, " must be a 3D point"))
    0;

function _ps_vertex_realization_points_ok(points, label) =
    assert(
        len([for (point = points) if (len(point) != 3) point]) == 0,
        str(label, " must contain only 3D points")
    )
    0;

function _ps_vertex_realization_t1_plane(points, eps) =
    (len(points) < 3)
        ? undef
        : let(
            face = [for (i = [0:1:len(points)-1]) i],
            normal = ps_face_frame_normal(points, face, eps),
            planarity_err = _ps_face_planarity_err(points, face, eps)
        )
        (norm(normal) > eps && planarity_err <= eps)
            ? [normal, v_dot(normal, points[0])]
            : undef;

// Function: ps_vertex_figure_realize()
// Usage:
//   result = ps_vertex_figure_realize(vertex_figure, vertex_pt,
//       neighbor_pts, t, rule, eps, reference_distance);
// Description:
//   Realize an abstract vertex figure as ordered 3D points.  The abstract
//   figure supplies the cyclic edge/neighbor correspondence; this function
//   supplies the metric realization record.  The raw `edge_fraction` rule
//   places each point at `vertex_pt + t * (neighbor - vertex_pt)`. The record
//   describes geometry for that existing abstract figure; it never selects
//   topology or adds corrective faces.
//
//   `t=0` is the source vertex.  The record's reference points are always the
//   points at `t=1`; edge-based rules derive their reference plane from those
//   points when they are planar, while plane-first rules retain their selected
//   plane explicitly.  A skew reference loop is reported as skew; it is never
//   projected or repaired by adding topology.
//   The polar rule stores the normalized explicit reciprocal plane alongside
//   the realization; radial and polar inputs are never inferred from one
//   another.
//   .
//   - Returns: realization object; use the accessors below
// Arguments:
//   vertex_figure = abstract figure from `ps_vertex_figure(...)`
//   vertex_pt = source vertex point
//   neighbor_pts = ordered points corresponding to the figure's neighbours
//   t = signed realization parameter from the source vertex; `t=1` is the
//       rule-specific reference realization
//   rule = realization rule: `"edge_fraction"`, `"edge_intrinsic"`, `"unit_edge"`, `"centric"`, `"radial"`, or `"polar"`
//   eps = positive tolerance used to classify the `t=1` loop
//   reference_distance = positive edge distance used by `"edge_intrinsic"`, or positive normal offset for `"centric"`/`"radial"`; `"unit_edge"` uses 1
//   parent_center = explicit parent-polyhedron centre required by `"radial"`
//   polar_plane = optional precomputed reciprocal polar plane for `"polar"`
//   reciprocation = explicit reciprocation sphere used when `polar_plane` is omitted
function ps_vertex_figure_realize(
    vertex_figure,
    vertex_pt,
    neighbor_pts,
    t=0,
    rule="edge_fraction",
    eps=1e-8,
    reference_distance=1,
    parent_center=undef,
    polar_plane=undef,
    reciprocation=undef
) =
    let(
        _tag_ok = assert(!is_undef(vertex_figure), "vertex_figure is required"),
        _rule_ok = _ps_vertex_realization_rule_ok(rule),
        _vertex_ok = _ps_vertex_realization_point_ok(vertex_pt, "vertex_pt"),
        _neighbors_ok = _ps_vertex_realization_points_ok(neighbor_pts, "neighbor_pts"),
        _t_ok = assert(is_num(t), "t must be numeric"),
        _eps_ok = assert(eps > 0, "eps must be positive"),
        neighbors_idx = ps_vertex_figure_neighbors_idx(vertex_figure),
        _correspondence_ok = assert(
            len(neighbors_idx) == len(neighbor_pts),
            str("neighbor_pts length must match vertex figure valence: ", len(neighbors_idx), " != ", len(neighbor_pts))
        ),
        resolved_polar_plane = rule == "polar" && is_undef(polar_plane)
            ? ps_vertex_figure_polar_plane_from_sphere(vertex_pt, reciprocation, eps)
            : polar_plane,
        normalized_polar_plane = rule == "polar"
            ? ps_vertex_figure_polar_plane_normalized(resolved_polar_plane, eps)
            : undef,
        plane_normal = rule == "centric"
            ? ps_vertex_figure_centric_normal(vertex_pt, neighbor_pts, eps)
            : rule == "radial"
            ? ps_vertex_figure_radial_normal(vertex_pt, parent_center, eps)
            : rule == "polar"
            ? normalized_polar_plane[0]
            : undef,
        reference_points = ps_vertex_figure_points_from_neighbors(
            vertex_pt,
            neighbor_pts,
            t=1,
            cap_mode=rule,
            eps=eps,
            reference_distance=reference_distance,
            parent_center=parent_center,
            polar_plane=resolved_polar_plane,
            reciprocation=reciprocation
        ),
        points = [for (reference_point = reference_points) vertex_pt + t * (reference_point - vertex_pt)],
        t1_plane = rule == "polar"
            ? normalized_polar_plane
            : rule == "centric" || rule == "radial"
            ? [plane_normal, v_dot(plane_normal, vertex_pt) + reference_distance]
            : _ps_vertex_realization_t1_plane(reference_points, eps),
        status = is_undef(t1_plane) ? "skew" : "planar",
        normal = is_undef(t1_plane) ? undef : t1_plane[0]
    )
    object(
        version=_PS_VERTEX_REALIZATION_TAG,
        rule=rule,
        figure=vertex_figure,
        vertex_pt=vertex_pt,
        neighbor_pts=neighbor_pts,
        t=t,
        t1_points=reference_points,
        points=points,
        status=status,
        normal=normal,
        t1_plane=t1_plane,
        parent_center=parent_center,
        polar_plane=normalized_polar_plane
    );

// Function: ps_vertex_realization_is_valid()
// Usage:
//   result = ps_vertex_realization_is_valid(realization);
// Description:
//   Test whether a value has the realization-record tag produced by
//   `ps_vertex_figure_realize(...)`.
// Arguments:
//   realization = candidate realization record
function _ps_vertex_realization_shape_ok(realization) =
    is_object(realization)
    && has_key(realization, "version")
    && has_key(realization, "rule")
    && has_key(realization, "figure")
    && has_key(realization, "vertex_pt")
    && has_key(realization, "neighbor_pts")
    && has_key(realization, "t")
    && has_key(realization, "t1_points")
    && has_key(realization, "points")
    && has_key(realization, "status")
    && has_key(realization, "normal")
    && has_key(realization, "t1_plane")
    && has_key(realization, "parent_center")
    && has_key(realization, "polar_plane")
    && realization["version"] == _PS_VERTEX_REALIZATION_TAG;

function _ps_vertex_realization_valid(realization) =
    assert(_ps_vertex_realization_shape_ok(realization), "invalid vertex realization record")
    realization;

function ps_vertex_realization_is_valid(realization) =
    _ps_vertex_realization_shape_ok(realization);

// Function: ps_vertex_realization_rule()
// Usage:
//   result = ps_vertex_realization_rule(realization);
// Description:
//   Return the realization rule identity.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_rule(realization) = _ps_vertex_realization_valid(realization)["rule"];

// Function: ps_vertex_realization_figure()
// Usage:
//   result = ps_vertex_realization_figure(realization);
// Description:
//   Return the abstract vertex figure used for correspondence.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_figure(realization) = _ps_vertex_realization_valid(realization)["figure"];

// Function: ps_vertex_realization_vertex_idx()
// Usage:
//   result = ps_vertex_realization_vertex_idx(realization);
// Description:
//   Return the source vertex index from the abstract figure.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_vertex_idx(realization) =
    ps_vertex_figure_idx(ps_vertex_realization_figure(realization));

// Function: ps_vertex_realization_edges_idx()
// Usage:
//   result = ps_vertex_realization_edges_idx(realization);
// Description:
//   Return ordered source-edge indices corresponding to realization points.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_edges_idx(realization) =
    ps_vertex_figure_edges_idx(ps_vertex_realization_figure(realization));

// Function: ps_vertex_realization_neighbors_idx()
// Usage:
//   result = ps_vertex_realization_neighbors_idx(realization);
// Description:
//   Return ordered source-neighbor indices corresponding to realization points.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_neighbors_idx(realization) =
    ps_vertex_figure_neighbors_idx(ps_vertex_realization_figure(realization));

// Function: ps_vertex_realization_vertex_pt()
// Usage:
//   result = ps_vertex_realization_vertex_pt(realization);
// Description:
//   Return the source vertex point.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_vertex_pt(realization) = _ps_vertex_realization_valid(realization)["vertex_pt"];

// Function: ps_vertex_realization_neighbor_pts()
// Usage:
//   result = ps_vertex_realization_neighbor_pts(realization);
// Description:
//   Return ordered neighbor points used by the rule.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_neighbor_pts(realization) = _ps_vertex_realization_valid(realization)["neighbor_pts"];

// Function: ps_vertex_realization_t()
// Usage:
//   result = ps_vertex_realization_t(realization);
// Description:
//   Return the signed fraction used for the actual points.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_t(realization) = _ps_vertex_realization_valid(realization)["t"];

// Function: ps_vertex_realization_t1_points()
// Usage:
//   result = ps_vertex_realization_t1_points(realization);
// Description:
//   Return the rule's exact reference points at `t=1`.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_t1_points(realization) = _ps_vertex_realization_valid(realization)["t1_points"];

// Function: ps_vertex_realization_points()
// Usage:
//   result = ps_vertex_realization_points(realization);
// Description:
//   Return the actual ordered 3D points at the requested signed `t`.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_points(realization) = _ps_vertex_realization_valid(realization)["points"];

// Function: ps_vertex_realization_status()
// Usage:
//   result = ps_vertex_realization_status(realization);
// Description:
//   Return `"planar"` or `"skew"` for the `t=1` reference loop.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_status(realization) = _ps_vertex_realization_valid(realization)["status"];

// Function: ps_vertex_realization_normal()
// Usage:
//   result = ps_vertex_realization_normal(realization);
// Description:
//   Return the reference-plane normal, or `undef` when the `t=1` loop is skew.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_normal(realization) = _ps_vertex_realization_valid(realization)["normal"];

// Function: ps_vertex_realization_t1_plane()
// Usage:
//   result = ps_vertex_realization_t1_plane(realization);
// Description:
//   Return the signed plane equation `[normal, d]` for `normal . p = d` at
//   `t=1`, or `undef` when the reference loop is skew.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_t1_plane(realization) = _ps_vertex_realization_valid(realization)["t1_plane"];

// Function: ps_vertex_realization_parent_center()
// Usage:
//   result = ps_vertex_realization_parent_center(realization);
// Description:
//   Return the explicit parent-polyhedron centre supplied to the realization,
//   or `undef` for rules that do not depend on one.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_parent_center(realization) = _ps_vertex_realization_valid(realization)["parent_center"];

// Function: ps_vertex_realization_polar_plane()
// Usage:
//   result = ps_vertex_realization_polar_plane(realization);
// Description:
//   Return the normalized explicit polar plane supplied to the realization,
//   or `undef` for rules that do not depend on reciprocal geometry.
// Arguments:
//   realization = vertex realization record
function ps_vertex_realization_polar_plane(realization) = _ps_vertex_realization_valid(realization)["polar_plane"];

