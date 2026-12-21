use <../../polysymmetrica/core/funcs.scad>

// The three shared edges impose two equal-winding constraints and one flip.
verts = [[0,0,0],[0,1,0],[1,0,0],[1,1,0],[2,0,0],[2,1,0]];
faces = [[0,2,3,1],[2,4,5,3],[4,1,0,5]];
echo(poly_fix_winding(_ps_poly_object(verts, faces, 1)));
cube(1);
