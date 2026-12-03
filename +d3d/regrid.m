function [xv,yv,Z] = regrid(M,F,res,method,ext)
%REGRID  Interpolate a trim field (cell centres) to a regular grid.
%   [xv,yv,Z] = d3d.regrid(M, F, res, method, extent)
%   res in map units (degrees for spherical models, metres otherwise);
%   method 'linear' | 'natural' | 'nearest'; extent [xmin xmax ymin ymax].
%   Cells farther than ~1 cell from an active model cell are NaN (no data).
a = M.act & isfinite(F);
if nnz(a) < 3, error('d3d:regrid:empty','Field has no valid values.'); end
if nargin < 5 || isempty(ext)
    ext = [min(M.xz(a)) max(M.xz(a)) min(M.yz(a)) max(M.yz(a))];
end
if ~isfinite(res) || res <= 0, error('d3d:regrid:res','Invalid resolution.'); end
nx = floor((ext(2)-ext(1))/res) + 1; ny = floor((ext(4)-ext(3))/res) + 1;
if nx*ny > 25e6, error('d3d:regrid:size','Raster too large (%d x %d). Increase the cell size.',nx,ny); end
xv = ext(1) + (0:nx-1)*res; yv = ext(3) + (0:ny-1)*res;
[X,Y] = meshgrid(xv,yv);
x = M.xz(a); y = M.yz(a);
Fi = scatteredInterpolant(x,y,F(a),method,'none');
Z = Fi(X,Y);
Fn = scatteredInterpolant(x,y,(1:numel(x))','nearest','nearest');
id = Fn(X,Y);
sx = 1; if M.spherical, sx = cos(M.lat0*pi/180); end
d = hypot((X - x(id))*sx, Y - y(id));
Z(d > max(1.0*M.cellSize, 0.75*res*max(sx,0.5))) = NaN;
end
