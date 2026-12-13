/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

// LibFile: polysymmetrica/core/prisms.scad
use <funcs.scad>

function _ps_prism_height(edge, height, height_scale) =
    ((is_undef(height) ? edge : height) * height_scale);

function _ps_antiprism_height(n, p, edge, angle, eps=1e-12) =
    let(
        r = _ps_polygram_radius(n, p, edge),
        theta = 180 * _ps_polygram_signed_step(n, p) / n + angle,
        d2 = 2 * r * r * (1 - cos(theta)),
        h2 = edge * edge - d2,
        _ok = assert(h2 >= -eps, str("poly_antiprism: invalid angle/edge (no real height), n=", n, " p=", p, " edge=", edge, " angle=", angle))
    )
    (h2 <= 0) ? 0 : sqrt(h2);

// Function: poly_prism()
// Usage:
//   result = poly_prism(n=3, p=1, edge=1, height=undef, height_scale=1);
// Description:
//   Build a regular, star, or compound prism with `{n,p}` caps.
// Arguments:
//   n = cap side count.
//   p = polygon step for the cap cycle. `p=1` gives an ordinary prism; other valid steps give star, retrograde, or compound cap cycles.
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
        faces_raw = concat(
            [for (cyc = cycles) cyc], // bottom cap cycle(s) ({n,p})
            [for (cyc = cycles) [for (v = cyc) n_eff + v]], // top cap cycle(s) ({n,p})
            [
                for (edge_info = edge_infos)
                    let(
                        a = _ps_polygram_source_edge_from_idx(edge_info),
                        b = _ps_polygram_source_edge_to_idx(edge_info)
                    )
                    [a, b, n_eff + b, n_eff + a]
            ]
        ),
        faces = ps_orient_all_faces_outward(verts, faces_raw),
        face_component_ids = concat(
            [for (component_idx = [0:1:len(cycles)-1]) component_idx],
            [for (component_idx = [0:1:len(cycles)-1]) component_idx],
            [for (edge_info = edge_infos) _ps_polygram_source_edge_cycle_idx(edge_info)]
        ),
        ir = _ps_poly_ir(verts, faces),
        e_over_ir = edge / ir
    )
    poly_make(verts, faces, e_over_ir, face_component_ids);

// Function: poly_antiprism()
// Usage:
//   result = poly_antiprism(n=3, p=1, edge=1, angle=0, height=undef,
//       height_scale=1);
// Description:
//   Build a regular, star, or compound antiprism with `{n,p}` caps and `2n`
//   side triangles.
// Arguments:
//   n = cap side count.
//   p = polygon step for the cap cycle. `p=1` gives an ordinary antiprism; other valid steps give star, retrograde, or compound cap cycles.
//   edge = target cap and side edge length when `height` is `undef`.
//   angle = additional top-cap twist in degrees, added after the default antiprism half-step twist.
//   height = explicit distance between cap planes; when `undef`, solves the height that makes side edges length `edge`.
//   height_scale = multiplier applied after choosing or computing `height`.
function poly_antiprism(n=3, p=1, edge=1, angle=0, height=undef, height_scale=1) =
    let(
        np = _ps_validate_np(n, p, "poly_antiprism", allow_compound=true),
        n_eff = np[0],
        p_eff = np[1],
        _e_ok = assert(edge > 0, "poly_antiprism: edge must be > 0"),
        _hs_ok = assert(height_scale > 0, "poly_antiprism: height_scale must be > 0"),
        h_base = is_undef(height) ? _ps_antiprism_height(n_eff, p_eff, edge, angle) : height,
        h = h_base * height_scale,
        _h_ok = assert(h > 0, "poly_antiprism: height must be > 0"),
        r = _ps_polygram_radius(n_eff, p_eff, edge),
        z0 = -h / 2,
        z1 = h / 2,
        theta = 180 * _ps_polygram_signed_step(n_eff, p_eff) / n_eff + angle,
        bottom = _ps_ngon_ring(n_eff, r, z0, 0),
        top = _ps_ngon_ring(n_eff, r, z1, theta),
        source = _ps_polygram_source(n_eff, p_eff),
        cycles = _ps_polygram_source_component_cycles(source),
        edge_infos = _ps_polygram_source_edge_infos(source),
        verts = concat(bottom, top),
        faces_raw = concat(
            [for (cyc = cycles) cyc], // bottom cap cycle(s) ({n,p})
            [for (cyc = cycles) [for (v = cyc) n_eff + v]], // top cap cycle(s) ({n,p})
            concat(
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
            )
        ),
        faces = ps_orient_all_faces_outward(verts, faces_raw),
        face_component_ids = concat(
            [for (component_idx = [0:1:len(cycles)-1]) component_idx],
            [for (component_idx = [0:1:len(cycles)-1]) component_idx],
            [for (edge_info = edge_infos) _ps_polygram_source_edge_cycle_idx(edge_info)],
            [for (edge_info = edge_infos) _ps_polygram_source_edge_cycle_idx(edge_info)]
        ),
        ir = _ps_poly_ir(verts, faces),
        e_over_ir = edge / ir
    )
    poly_make(verts, faces, e_over_ir, face_component_ids);
