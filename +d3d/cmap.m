function C = cmap(name,n)
%CMAP  Colormaps used by the toolbox (built-in plus oceanographic-style palettes).
%   names = d3d.cmap()   returns the list of names.
list = {'turbo','parula','jet','Ocean speed','Deep (bathymetry)','Blue-White-Red (diverging)', ...
    'Haline','Thermal','Spectral','hot','cool','gray','bone','hsv (cyclic, direction)'};
if nargin == 0, C = list; return; end
if nargin < 2 || isempty(n) || n < 2, n = 256; end
switch name
    case 'turbo', C = turbo(n);
    case 'parula', C = parula(n);
    case 'jet', C = jet(n);
    case 'hot', C = hot(n);
    case 'cool', C = cool(n);
    case 'gray', C = gray(n);
    case 'bone', C = bone(n);
    case 'hsv (cyclic, direction)', C = hsv(n);
    case 'Ocean speed'
        C = ramp([0.996 0.988 0.800; 0.769 0.882 0.541; 0.412 0.749 0.388; 0.157 0.565 0.373; ...
                  0.090 0.369 0.341; 0.094 0.180 0.231],n);
    case 'Deep (bathymetry)'
        C = ramp([0.992 0.996 0.800; 0.627 0.882 0.725; 0.337 0.733 0.749; 0.231 0.533 0.706; ...
                  0.243 0.302 0.584; 0.157 0.102 0.200],n);
    case 'Blue-White-Red (diverging)'
        C = ramp([0.019 0.188 0.380; 0.263 0.576 0.765; 0.820 0.898 0.941; 1 1 1; ...
                  0.992 0.859 0.780; 0.839 0.376 0.302; 0.404 0 0.122],n);
    case 'Haline'
        C = ramp([0.165 0.094 0.420; 0.157 0.290 0.612; 0.071 0.494 0.553; 0.239 0.659 0.459; ...
                  0.663 0.792 0.380; 0.992 0.937 0.604],n);
    case 'Thermal'
        C = ramp([0.016 0.137 0.200; 0.165 0.188 0.533; 0.475 0.243 0.565; 0.741 0.333 0.471; ...
                  0.949 0.475 0.302; 0.984 0.733 0.302; 0.910 0.980 0.357],n);
    case 'Spectral'
        C = flipud(ramp([0.620 0.004 0.259; 0.957 0.427 0.263; 0.996 0.878 0.545; 1 1 0.749; ...
                  0.902 0.961 0.596; 0.400 0.761 0.647; 0.369 0.310 0.635],n));
    otherwise, C = parula(n);
end
end

function C = ramp(a,n)
x = linspace(0,1,size(a,1)); xi = linspace(0,1,n);
C = [interp1(x,a(:,1),xi)' interp1(x,a(:,2),xi)' interp1(x,a(:,3),xi)'];
end
