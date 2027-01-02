/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <frame_face_model.scad>
use <printing_model_catalog.scad>

/* [Choose a polyhedron] */
QS_FAMILY = 0; // [0:Platonics, 1:Archimedians / Catalans, 2:Prisms, 3:Antiprisms]
QS_TYPE = 1; // [0:41]
QS_DUAL = false; // [false:Original, true:Dual]

// Type IDs follow each family list in printing_model_catalog.scad. In the
// prism families, IDs advance through {5/1}, {5/2}, {6/1}, {6/2}, and onward.

/* [Choose what to print] */
QS_OUTPUT = "frame"; // [frame:Full frame, face:One face plate]
QS_FACE_INDEX = 0; // [0:1:100]

/* [Print size] */
QS_SCALE = 1; // [0.5:0.01:2]

model_entry = ps_printing_model_family_entry(QS_FAMILY, QS_TYPE);

assert(!is_undef(model_entry), str("Unknown model family/type: ", QS_FAMILY, "/", QS_TYPE));

poly = ps_printing_model_from_entry(model_entry, QS_DUAL);
assert(QS_OUTPUT == "frame" || QS_OUTPUT == "face",
    str("Unknown QS_OUTPUT: ", QS_OUTPUT));
assert(QS_SCALE > 0, "QS_SCALE must be > 0");
assert(QS_OUTPUT != "face" || (QS_FACE_INDEX >= 0 && QS_FACE_INDEX < len(poly.faces)),
    str("QS_FACE_INDEX is outside the selected poly's face range: ", QS_FACE_INDEX));

scale([QS_SCALE * model_entry[5], QS_SCALE * model_entry[5], QS_SCALE * model_entry[5]])
    frame_face_model(
        poly,
        inter_radius = 20,
        face_indices = QS_OUTPUT == "frame" ? undef : [QS_FACE_INDEX],
        edge_t = 3.6,
        face_thk = 1.6,
        boundary_inset = 1,
        mount_thk = 1,
        mount_width = 2.2,
        base_z = -0.35,
        seam_support_t = 3,
        seam_top_z = 1,
        seam_extend = -2.2,
        seam_clearance = 0,
        socket_clear_height = 1.5
    );
