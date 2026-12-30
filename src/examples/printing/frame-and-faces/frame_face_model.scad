/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../../polysymmetrica/core/face_regions.scad>
use <../../../polysymmetrica/core/funcs.scad>
use <../../../polysymmetrica/core/placement.scad>
use <../../../polysymmetrica/core/segments.scad>
use <edge_seg.scad>
use <face_plate.scad>

// Diameter for generated seam support bars (mm).
FRAME_FACE_SEAM_SUPPORT_T = 2.2;

// Function: _frame_face_seam_support_offset()
// Usage:
//   result = _frame_face_seam_support_offset(current_n_seam_local, top_z, support_t, exposure_sign, eps);
// Description:
//   Compute a seam-frame support centerline offset tangent to the current face underside.
//   .
//   - Returns: 3D offset in seam element coords
// Arguments:
//   current_n_seam_local = current face normal in seam element coords
//   top_z = current underside plane
//   support_t = bar diameter
//   exposure_sign = side of the face plane containing the material
//   eps = degeneracy tolerance
function _frame_face_seam_support_offset(current_n_seam_local, top_z, support_t, exposure_sign=1, eps=1e-8) =
    let(
        q = top_z - support_t / 2,
        n0 = is_undef(current_n_seam_local) || norm(current_n_seam_local) <= eps
            ? [0, 0, 1]
            : v_norm(current_n_seam_local),
        n = n0 * (exposure_sign < 0 ? -1 : 1)
    )
    abs(n[2]) > eps ? [0, 0, q / n[2]] : n * q;

// Module: _frame_face_seam_support_bar()
// Usage:
//   _frame_face_seam_support_bar(support_t, top_z, extend, eps);
// Description:
//   Emit one rounded support bar in the current seam element frame.
//   .
//   - Returns: none
// Arguments:
//   support_t = bar diameter
//   top_z = underside plane
//   extend = extra length at each end
//   eps = degeneracy tolerance
module _frame_face_seam_support_bar(support_t, top_z, extend, eps) {
    exposure_sign = is_undef($ps_seam_material_exposure_sign) ? 1 : $ps_seam_material_exposure_sign;
    off = _frame_face_seam_support_offset(
        $ps_seam_current_normal_seam_local,
        top_z,
        support_t,
        exposure_sign,
        eps
    );

    hull() {
        translate($ps_edge_pts_local[0] - [extend, 0, 0] + off)
            sphere(d = support_t, $fn = 20);
        translate($ps_edge_pts_local[1] + [extend, 0, 0] + off)
            sphere(d = support_t, $fn = 20);
    }
}

// Module: face_seam_supports()
// Usage:
//   face_seam_supports(support_t, top_z, extend, eps, boundary_kind, include_boundary,
//       include_foreign, filter_parent, foreign_indices, support_only, include_crossings);
// Description:
//   Emit printable support bars on classified face seam candidates.
//   .
//   - Returns: none
//   .
//   - Limitations/Gotchas: example helper for `place_on_faces(...)`; candidate semantics come from `place_on_face_seam_segments(...)`
// Arguments:
//   support_t = bar diameter
//   top_z = current face underside plane
//   extend = extra length at each seam end
//   eps = seam analysis controls
//   boundary_kind = seam candidate controls
//   include_boundary = seam candidate controls
//   include_foreign = seam candidate controls
//   filter_parent = seam candidate controls
//   foreign_indices = seam candidate controls
//   support_only = seam candidate controls
//   include_crossings = include cross-component geometric seams
module face_seam_supports(
    support_t = FRAME_FACE_SEAM_SUPPORT_T,
    top_z = undef,
    extend = 0,
    eps = 1e-4,
    boundary_kind = "generated_cut",
    include_boundary = true,
    include_foreign = true,
    filter_parent = true,
    foreign_indices = undef,
    support_only = true,
    include_crossings = true
) {
    assert(support_t > 0, "face_seam_supports: support_t must be > 0");

    top_z_eff = is_undef(top_z) ? 0 : top_z;

    place_on_face_seam_segments(
        eps = eps,
        coords = "element",
        boundary_kind = boundary_kind,
        include_boundary = include_boundary,
        include_foreign = include_foreign,
        filter_parent = filter_parent,
        foreign_indices = foreign_indices,
        support_only = support_only,
        include_crossings = include_crossings
    ) {
        if ($ps_seam_len > eps)
            _frame_face_seam_support_bar(support_t, top_z_eff, extend, eps);
    }
}

// Module: face_plate_with_proxies()
// Usage:
//   face_plate_with_proxies(face_thk, base_z, boundary_inset, edge_t, seam_support_t,
//       seam_top_z, seam_extend, seam_clearance, clear_height, max_project);
// Description:
//   Build a printable face plate or its socket cutter in a `place_on_faces` context.
//   Clears buried cut cells with seam-clearance shells, then replays foreign face,
//   seam-support and edge geometry to remove exact fitting volumes.
//   .
//   - Returns: none
// Arguments:
//   face_thk = structural plate thickness
//   base_z = structural plate base plane
//   boundary_inset = inset from the projected source boundary
//   edge_t = frame edge diameter
//   seam_support_t = seam support diameter
//   seam_top_z = seam support top plane
//   seam_extend = extension at each end of a seam support
//   seam_clearance = extra outward offset for hidden seam cells
//   clear_height = socket clearance height, or zero for a printable plate
//   max_project = cap on boundary projection distance
module face_plate_with_proxies(
    face_thk, base_z, boundary_inset, edge_t, seam_support_t,
    seam_top_z = 1, seam_extend = -2.2, seam_clearance = 0,
    clear_height = 0, max_project = 10
) {
    module plate(clear = 0) {
        difference() {
            face_plate(face_thk = face_thk, base_z = base_z, boundary_inset = boundary_inset,
                clear_space = clear > 0, clear_height = clear, max_project = max_project);
            ps_face_seam_clearance_volume(base_z - 0.5, base_z + face_thk + 0.5, clearance = seam_clearance, eps = 1e-4);
        }
    }

    difference() {
        plate(clear_height);

        place_on_face_foreign_proxy_sites() {
            union() {
                plate();
                // The target's own shared seam must not cut its plate during replay.
                support_faces = [for (i = [0:len($ps_poly_faces_idx) - 1]) if (i != $ps_proxy_target_face_idx) i];
                face_seam_supports(support_t = seam_support_t, top_z = seam_top_z, extend = seam_extend,
                    include_boundary = false, foreign_indices = support_faces);
            }
            edge_seg($ps_edge_pts_local, $ps_poly_center_local, edge_t = edge_t, fin_t = 0);
        }
    }
}

// Module: frame_face_model()
// Usage:
//   frame_face_model(poly, inter_radius, face_indices, edge_t, face_thk, boundary_inset,
//       mount_thk, mount_width, base_z, seam_support_t, seam_top_z, seam_extend,
//       seam_clearance, socket_clear_height, max_project);
// Description:
//   Assemble the frame-and-faces printing model. With `face_indices = undef`,
//   emit the edge frame, seam supports and face mounts, then cut plate sockets.
//   With a face-index list, emit just those printable plates.
//   .
//   - Returns: none
// Arguments:
//   poly = source polyhedron
//   inter_radius = placement inter-radius
//   face_indices = selected plates, or undef for the complete frame
//   edge_t = frame edge diameter
//   face_thk = plate thickness
//   boundary_inset = inset from the projected face boundary
//   mount_thk = face mount shelf thickness
//   mount_width = face mount shelf width
//   base_z = plate bottom in face-local coordinates
//   seam_support_t = seam support diameter
//   seam_top_z = seam support top plane
//   seam_extend = extension at each end of a seam support
//   seam_clearance = extra outward offset for hidden seam cells
//   socket_clear_height = clearance added when cutting frame sockets
//   max_project = cap on boundary projection distance
module frame_face_model(
    poly, inter_radius, face_indices = undef,
    edge_t = 3, face_thk = 1.4, boundary_inset = 1,
    mount_thk = 1, mount_width = 2.2, base_z = undef,
    seam_support_t = edge_t, seam_top_z = 1, seam_extend = -2.2,
    seam_clearance = 0, socket_clear_height = undef, max_project = 10
) {
    base_z_eff = is_undef(base_z) ? -face_thk / 4 : base_z;
    socket_clear_height_eff = is_undef(socket_clear_height) ? edge_t / 2 : socket_clear_height;

    if (is_undef(face_indices)) {
        difference() {
            union() {
                color("gray")
                    place_on_edges(poly, inter_radius) {
                        edge_seg($ps_edge_pts_local, $ps_poly_center_local, edge_t = edge_t, fin_t = 0);
                    }
                color("darkorange")
                    place_on_faces(poly, inter_radius) {
                        face_seam_supports(support_t = seam_support_t, top_z = seam_top_z,
                            extend = seam_extend, include_boundary = false, include_foreign = true);
                    }
                color("skyblue")
                    place_on_faces(poly, inter_radius) {
                        face_mounting_plate(face_thk = face_thk, base_z = base_z_eff,
                            mount_thk = mount_thk, mount_width = mount_width,
                            // Mounts reach the edge rails; plate sockets retain boundary_inset.
                            boundary_inset = 0,
                            max_project = max_project);
                    }
            }
            place_on_faces(poly, inter_radius) {
                face_plate_with_proxies(face_thk, base_z_eff, boundary_inset,
                    edge_t, seam_support_t, seam_top_z, seam_extend, seam_clearance,
                    socket_clear_height_eff, max_project);
            }
        }
    } else {
        place_on_faces(poly, inter_radius, indices = face_indices) {
            face_plate_with_proxies(face_thk, base_z_eff, boundary_inset,
                edge_t, seam_support_t, seam_top_z, seam_extend, seam_clearance,
                0, max_project);
        }
    }
}
