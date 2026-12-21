use <../../polysymmetrica/core/funcs.scad>

verts = [[0,0,0],[1,0,0],[0,1,0],[0,0,1],[0,-1,0]];
faces = [[0,1,2],[1,0,3],[0,1,4]];
echo(poly_fix_winding(_ps_poly_object(verts, faces, 1)));
cube(1);
