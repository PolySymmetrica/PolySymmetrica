/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/reciprocation.scad
//
// Geometric polar reciprocation primitives.  A reciprocation sphere is the
// metric authority for both reciprocal faces and polar vertex figures.

use <funcs.scad>

_PS_RECIPROCATION_SPHERE_TAG = "ps_reciprocation_sphere_v1";

function _ps_reciprocation_sphere_shape_ok(sphere) =
    is_object(sphere)
        && has_key(sphere, "version")
        && has_key(sphere, "center")
        && has_key(sphere, "radius")
        && sphere["version"] == _PS_RECIPROCATION_SPHERE_TAG;

function _ps_reciprocation_sphere_valid(sphere, eps=1e-8) =
    let(
        _shape_ok = assert(_ps_reciprocation_sphere_shape_ok(sphere), "invalid reciprocation sphere record"),
        _center_ok = assert(len(sphere["center"]) == 3, "reciprocation sphere centre must be a 3D point"),
        _radius_ok = assert(is_num(sphere["radius"]) && sphere["radius"] > eps, "reciprocation sphere radius must be positive")
    )
    sphere;

// Function: ps_reciprocation_sphere()
// Usage:
//   sphere = ps_reciprocation_sphere(center, radius);
// Description:
//   Build an explicit spherical reciprocation specification.  The sphere is
//   the shared metric source for reciprocal dual faces and polar vertex figures.
// Arguments:
//   center = sphere centre in the source polyhedron's coordinate system
//   radius = positive sphere radius
function ps_reciprocation_sphere(center, radius, eps=1e-8) =
    let(
        _center_ok = assert(len(center) == 3, "reciprocation sphere centre must be a 3D point"),
        _radius_ok = assert(is_num(radius) && radius > eps, "reciprocation sphere radius must be positive")
    )
    object(version=_PS_RECIPROCATION_SPHERE_TAG, center=center, radius=radius);

// Function: ps_reciprocation_sphere_center()
// Usage:
//   center = ps_reciprocation_sphere_center(sphere);
// Description:
//   Return the centre of a reciprocation sphere.
function ps_reciprocation_sphere_center(sphere, eps=1e-8) =
    _ps_reciprocation_sphere_valid(sphere, eps)["center"];

// Function: ps_reciprocation_sphere_radius()
// Usage:
//   radius = ps_reciprocation_sphere_radius(sphere);
// Description:
//   Return the radius of a reciprocation sphere.
function ps_reciprocation_sphere_radius(sphere, eps=1e-8) =
    _ps_reciprocation_sphere_valid(sphere, eps)["radius"];

function _ps_reciprocation_edge_line_distance(center, edge_a, edge_b, eps) =
    let(
        direction = edge_b - edge_a,
        length = norm(direction),
        _length_ok = assert(length > eps, "reciprocation sphere cannot use a zero-length edge")
    )
    norm(v_cross(edge_a - center, direction)) / length;

// Function: ps_reciprocation_sphere_auto()
// Usage:
//   sphere = ps_reciprocation_sphere_auto(poly);
// Description:
//   Find the exact common edge-tangent sphere about the polyhedron's
//   edge-midpoint centre.  This is deliberately strict: irregular models
//   must provide an explicit sphere rather than silently receiving an
//   approximate midradius.
// Arguments:
//   poly = source poly descriptor
//   eps = relative equality tolerance for edge distances
function ps_reciprocation_sphere_auto(poly, eps=1e-8) =
    let(
        verts = poly_verts(poly),
        faces = poly_faces(poly),
        edges = _ps_edges_from_faces(faces),
        _edges_ok = assert(len(edges) > 0, "reciprocation sphere requires at least one edge"),
        center = _ps_poly_mid_center(verts, faces),
        distances = [
            for (edge = edges)
                _ps_reciprocation_edge_line_distance(center, verts[edge[0]], verts[edge[1]], eps)
        ],
        radius = min(distances),
        tolerance = eps * max(1, radius),
        _common_ok = assert(
            max(distances) - min(distances) <= tolerance,
            "no exact common edge-tangent reciprocation sphere; provide an explicit sphere"
        )
    )
    ps_reciprocation_sphere(center, radius, eps);

// Function: ps_reciprocation_sphere_resolve()
// Usage:
//   sphere = ps_reciprocation_sphere_resolve(poly, reciprocation);
// Description:
//   Resolve `undef` or `"auto"` to a strict automatic sphere, or validate an
//   explicit reciprocation sphere.
// Arguments:
//   poly = source poly descriptor used by automatic resolution
//   reciprocation = `undef`, `"auto"`, or a sphere record
function ps_reciprocation_sphere_resolve(poly, reciprocation=undef, eps=1e-8) =
    is_undef(reciprocation)
        ? ps_reciprocation_sphere_auto(poly, eps)
        : is_string(reciprocation)
            ? assert(reciprocation == "auto", "reciprocation must be \"auto\" or a sphere record")
                ps_reciprocation_sphere_auto(poly, eps)
            : _ps_reciprocation_sphere_valid(reciprocation, eps);

// Function: ps_reciprocation_polar_plane()
// Usage:
//   plane = ps_reciprocation_polar_plane(sphere, point);
// Description:
//   Return the polar plane of a point under spherical reciprocation as
//   `[unit_normal, offset]`, representing `dot(normal, x) = offset`.
// Arguments:
//   sphere = reciprocation sphere
//   point = pole point in the same coordinate system as the sphere
function ps_reciprocation_polar_plane(sphere, point, eps=1e-8) =
    let(
        s = _ps_reciprocation_sphere_valid(sphere, eps),
        center = s["center"],
        radius = s["radius"],
        from_center = point - center,
        distance = norm(from_center),
        _point_ok = assert(distance > eps, "reciprocation pole cannot be at the sphere centre"),
        normal = from_center / distance,
        offset = v_dot(normal, center) + radius * radius / distance
    )
    [normal, offset];

// Function: ps_reciprocation_face_pole()
// Usage:
//   point = ps_reciprocation_face_pole(verts, face, sphere);
// Description:
//   Return the pole of a consistently oriented face plane under spherical
//   reciprocation.  Signed plane distance is retained, so non-convex and
//   asymmetric reciprocal geometry is not forced into a convex convention.
// Arguments:
//   verts = source vertices
//   face = source face loop
//   sphere = reciprocation sphere
function ps_reciprocation_face_pole(verts, face, sphere, eps=1e-8) =
    let(
        s = _ps_reciprocation_sphere_valid(sphere, eps),
        center = s["center"],
        radius = s["radius"],
        normal = ps_face_frame_normal(verts, face, eps),
        distance = v_dot(normal, verts[face[0]] - center),
        _face_ok = assert(abs(distance) > eps, "reciprocating face plane passes through the sphere centre")
    )
    center + normal * (radius * radius / distance);

// Function: ps_reciprocation_vertex_polar_planes()
// Usage:
//   planes = ps_reciprocation_vertex_polar_planes(verts, sphere);
// Description:
//   Return one polar plane for each source vertex.
// Arguments:
//   verts = source vertices
//   sphere = reciprocation sphere
function ps_reciprocation_vertex_polar_planes(verts, sphere, eps=1e-8) =
    [for (point = verts) ps_reciprocation_polar_plane(sphere, point, eps)];
