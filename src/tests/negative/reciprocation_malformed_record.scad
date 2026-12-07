/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/reciprocation.scad>

bad = object(center=[0, 0, 0]);

// EXPECT FAIL: a reciprocation sphere requires version, centre, and radius.
_ = ps_reciprocation_sphere_center(bad);
