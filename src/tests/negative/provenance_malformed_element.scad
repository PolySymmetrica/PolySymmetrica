/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/models/platonics_all.scad>

bad = object(
    version="ps_provenance_v1",
    vertex_records=[object(root_vertex_ids=[], root_face_ids=[])],
    face_records=[],
    history=[]
);
p0 = hexahedron();
p = poly_make(poly_verts(p0), poly_faces(p0), poly_e_over_ir(p0), bad);

// EXPECT FAIL: every element record must include its event list.
_ = poly_has_provenance(p);
