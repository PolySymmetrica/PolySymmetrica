/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/vertex_realization.scad>

bad = object(version="ps_vertex_realization_v3", rule="edge_fraction");

// EXPECT FAIL: realization accessors require the complete named schema.
_ = ps_vertex_realization_rule(bad);
