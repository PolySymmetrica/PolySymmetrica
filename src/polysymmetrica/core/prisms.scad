/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/prisms.scad
use <funcs.scad>

function _ps_prism_height(edge, height, height_scale) =
    ((is_undef(height) ? edge : height) * height_scale);

function _ps_antiprism_height(n, p, edge, radius, twist, eps=1e-12) =
    let(height_sq = edge * edge - 2 * radius * radius * (1 - cos(twist)))
    assert(height_sq > eps * edge * edge,
        str("poly_antiprism: no positive automatic height for n=", n, " p=", p,
            " at twist=", twist, " degrees. Supply height or adjust angle."))
    sqrt(height_sq);

function _ps_prism_cap_face(verts, cycle, z_sign) =
    let(normal = ps_face_normal(verts, cycle))
    (v_dot(normal, [0, 0, z_sign]) >= 0) ? cycle : _ps_reverse(cycle);

function _ps_prism_orient_faces(faces) =
    _ps_fix_winding_all(faces);

// Function: poly_prism()
// Usage:
//   result = poly_prism(n=3, p=1, edge=1, height=undef, height_scale=1);
// Description:
//   Build a regular, star, or compound prism with `{n,p}` caps.
// Arguments:
//   n = cap side count.
//   p = directed cap step. Retrograde steps reverse the source cycles on the aligned rings.
//   edge = target edge length for cap and side edges.
//   height = explicit distance between cap planes; when `undef`, uses `edge`.
//   height_scale = multiplier applied after choosing `height`.
function poly_prism(n=3, p=1, edge=1, height=undef, height_scale=1) =
    let(
        np = _ps_validate_np(n, p, "poly_prism", allow_compound=true),
        n_eff = np[0],
        p_eff = np[1],
        _e_ok = assert(edge > 0, "poly_prism: edge must be > 0"),
        _hs_ok = assert(height_scale > 0, "poly_prism: height_scale must be > 0"),
        h = _ps_prism_height(edge, height, height_scale),
        _h_ok = assert(h > 0, "poly_prism: height must be > 0"),
        r = _ps_polygram_radius(n_eff, p_eff, edge),
        z0 = -h / 2,
        z1 = h / 2,
        bottom = _ps_ngon_ring(n_eff, r, z0, 0),
        top = _ps_ngon_ring(n_eff, r, z1, 0),
        source = _ps_polygram_source(n_eff, p_eff),
        cycles = _ps_polygram_source_component_cycles(source),
        edge_infos = _ps_polygram_source_edge_infos(source),
        verts = concat(bottom, top),
        side_faces_raw = [
                for (edge_info = edge_infos)
                    let(
                        a = _ps_polygram_source_edge_from_idx(edge_info),
                        b = _ps_polygram_source_edge_to_idx(edge_info)
                    )
                    [a, b, n_eff + b, n_eff + a]
            ],
        faces = concat(
            [for (cyc = cycles) _ps_prism_cap_face(verts, cyc, -1)],
            [for (cyc = cycles) _ps_prism_cap_face(verts, [for (v = cyc) n_eff + v], 1)],
            side_faces_raw
        ),
        faces_oriented = _ps_prism_orient_faces(faces),
        ir = _ps_poly_ir(verts, faces),
        e_over_ir = edge / ir
    )
    poly_make(verts, faces_oriented, e_over_ir);

// Function: poly_antiprism()
// Usage:
//   result = poly_antiprism(n=3, p=1, edge=1, angle=0, height=undef,
//       height_scale=1);
// Description:
//   Build a regular, star, crossed, or compound antiprism with `{n,p}` source
//   cap cycles and `2n` side triangles.
// Arguments:
//   n = cap side count.
//   p = directed cap step. A retrograde step (`p > n/2`) selects the crossed half-step twist.
//   edge = cap edge length and the target lateral edge length for automatic height.
//   angle = additional top-cap twist in degrees, added to `180*p/n`.
//   height = explicit cap separation. When `undef`, solves for an edge of length `edge` between corresponding ring vertices.
//   height_scale = multiplier applied after choosing or computing `height`.
function poly_antiprism(n=3, p=1, edge=1, angle=0, height=undef, height_scale=1) =
    let(
        np = _ps_validate_np(n, p, "poly_antiprism", allow_compound=true),
        n_eff = np[0],
        p_eff = np[1],
        _e_ok = assert(edge > 0, "poly_antiprism: edge must be > 0"),
        _hs_ok = assert(height_scale > 0, "poly_antiprism: height_scale must be > 0"),
        r = _ps_polygram_radius(n_eff, p_eff, edge),
        // Halve the requested step before reducing modulo a turn. For a
        // retrograde cap this picks the midpoint across the axis.
        theta = 180 * p_eff / n_eff + angle,
        h_base = is_undef(height) ? _ps_antiprism_height(n_eff, p_eff, edge, r, theta) : height,
        h = h_base * height_scale,
        _h_ok = assert(h > 0, "poly_antiprism: height must be > 0"),
        z0 = -h / 2,
        z1 = h / 2,
        bottom = _ps_ngon_ring(n_eff, r, z0, 0),
        top = _ps_ngon_ring(n_eff, r, z1, theta),
        source = _ps_polygram_source(n_eff, p_eff),
        cycles = _ps_polygram_source_component_cycles(source),
        edge_infos = _ps_polygram_source_edge_infos(source),
        verts = concat(bottom, top),
        side_faces_raw = concat(
                // Side strip: two triangles per cap-cycle edge.
                [
                    for (edge_info = edge_infos)
                        let(
                            a = _ps_polygram_source_edge_from_idx(edge_info),
                            b = _ps_polygram_source_edge_to_idx(edge_info)
                        )
                            [a, b, n_eff + a]
                ],
                [
                    for (edge_info = edge_infos)
                        let(
                            a = _ps_polygram_source_edge_from_idx(edge_info),
                            b = _ps_polygram_source_edge_to_idx(edge_info)
                        )
                            [b, n_eff + b, n_eff + a]
                ]
            ),
        faces = concat(
            [for (cyc = cycles) _ps_prism_cap_face(verts, cyc, -1)],
            [for (cyc = cycles) _ps_prism_cap_face(verts, [for (v = cyc) n_eff + v], 1)],
            side_faces_raw
        ),
        faces_oriented = _ps_prism_orient_faces(faces),
        ir = _ps_poly_ir(verts, faces),
        e_over_ir = edge / ir
    )
    poly_make(verts, faces_oriented, e_over_ir);
