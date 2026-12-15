/*
 * This file is part of PolySymmetrica, a Polyhedral Geometry Modelling System.
 * Copyright 2025-2026 Susan Witts
 * SPDX-License-Identifier: MIT
 */

use <../../polysymmetrica/core/prisms.scad>

// EXPECT FAIL: the crossed {5/4} needs a longer lateral edge or an explicit height.
_ = poly_antiprism(5, p = 4);
