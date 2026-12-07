/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/funcs.scad>
use <../../polysymmetrica/models/platonics_all.scad>

bad = object(
    vertex_records=[],
    face_records=[],
    history=[]
);
p0 = hexahedron();
p = poly_make(poly_verts(p0), poly_faces(p0), poly_e_over_ir(p0), bad);

// EXPECT FAIL: a provenance envelope must include its version member.
_ = poly_has_provenance(p);
