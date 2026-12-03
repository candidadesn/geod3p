function B = basemap(name,xl,yl,opt)
%BASEMAP  Fetch an XYZ web-tile basemap and resample it onto the map axes.
%
%   B = d3d.basemap(providerName, xlim, ylim, opt)
%   opt fields: geo (true: x/y are lon/lat; false: UTM metres), utmZone,
%               utmSouth, pxW (target width in pixels), cacheDir, zoomOffset,
%               customUrl, customAttrib, maxTiles, progress (fcn handle f(frac)).
%   B fields:   img (ny x nx x 3, row 1 = south), xd, yd, attrib, ok, msg, zoom.

def = struct('geo',true,'utmZone',48,'utmSouth',true,'pxW',1200,'cacheDir', ...
    fullfile(tempdir,'D3DToolbox_tiles'),'zoomOffset',0,'customUrl','','customAttrib','', ...
    'maxTiles',140,'progress',[],'lat0',0);
fn = fieldnames(def);
for i = 1:numel(fn)
    if ~isfield(opt,fn{i}) || isempty(opt.(fn{i})), opt.(fn{i}) = def.(fn{i}); end
end
B = struct('img',[],'xd',xl,'yd',yl,'attrib','','ok',false,'msg','','zoom',NaN,'name',name);

if strcmp(name,'Custom tile URL')
    url = opt.customUrl; maxZ = 19; B.attrib = opt.customAttrib;
    if isempty(url), B.msg = 'No custom tile URL defined (Settings tab).'; return; end
else
    P = d3d.basemapProviders();
    k = find(strcmp({P.name},name),1);
    if isempty(k), B.msg = ['Unknown basemap: ' name]; return; end
    url = P(k).url; maxZ = P(k).maxZoom; B.attrib = P(k).attrib;
end

% ---- geographic bounds of the view ----
if opt.geo
    lonlim = sort(xl); latlim = sort(yl);
    sx = cos(mean(latlim)*pi/180);
else
    [xs,ys] = meshgrid(linspace(xl(1),xl(2),15),linspace(yl(1),yl(2),15));
    [lo,la] = d3d.utm2ll(xs,ys,opt.utmZone,opt.utmSouth);
    lonlim = [min(lo(:)) max(lo(:))]; latlim = [min(la(:)) max(la(:))];
    sx = 1;
end
latlim = max(min(latlim,85),-85);
if diff(lonlim) <= 0 || diff(latlim) <= 0, B.msg = 'Invalid map extent.'; return; end

nx = round(min(max(opt.pxW,300),2400));
ny = round(nx*diff(yl)/(diff(xl)*sx));
ny = min(max(ny,100),2400);

% ---- zoom level and tile range ----
z = floor(log2(nx*360/(256*diff(lonlim)))) + round(opt.zoomOffset);
z = min(max(z,1),maxZ);
while true
    [tx1,ty1] = ll2tile(lonlim(1),latlim(2),z);
    [tx2,ty2] = ll2tile(lonlim(2),latlim(1),z);
    tx1 = floor(tx1); tx2 = floor(tx2); ty1 = floor(ty1); ty2 = floor(ty2);
    nTile = (tx2-tx1+1)*(ty2-ty1+1);
    if nTile <= opt.maxTiles || z <= 1, break; end
    z = z - 1;
end
B.zoom = z;

% ---- download / cache tiles ----
cdir = fullfile(opt.cacheDir,regexprep(name,'[^A-Za-z0-9]+','_'),sprintf('%d',z));
if ~exist(cdir,'dir'), try, mkdir(cdir); catch, end, end %#ok<NOCOM>
wo = weboptions('UserAgent','GeoD3P/1.0 (MATLAB; Delft3D-FLOW post-processing)','Timeout',20);
mos = ones((ty2-ty1+1)*256,(tx2-tx1+1)*256,3)*0.88;
nFail = 0; cnt = 0; lastErr = '';
for ty = ty1:ty2
    for tx = tx1:tx2
        cnt = cnt + 1;
        n2 = 2^z; txw = mod(tx,n2);
        f = fullfile(cdir,sprintf('%d_%d.tile',txw,ty));
        im = [];
        if exist(f,'file')
            im = readTile(f);
        end
        if isempty(im)
            u = strrep(strrep(strrep(url,'{z}',sprintf('%d',z)),'{x}',sprintf('%d',txw)),'{y}',sprintf('%d',ty));
            u = strrep(u,'{s}','a');
            try
                websave(f,u,wo);
                im = readTile(f);
                if isempty(im), delete(f); end
            catch ME
                lastErr = ME.message;
                try, if exist(f,'file'), delete(f); end, catch, end %#ok<NOCOM>
            end
        end
        if isempty(im)
            nFail = nFail + 1;
        else
            r0 = (ty-ty1)*256; c0 = (tx-tx1)*256;
            mos(r0+(1:256),c0+(1:256),:) = im;
        end
        if ~isempty(opt.progress)
            try, opt.progress(cnt/nTile); catch, end %#ok<NOCOM>
        end
    end
end
if nFail == nTile
    B.msg = sprintf('Basemap could not be downloaded (%s). Check the internet connection.',lastErr);
    return
end

% ---- resample to the axes grid (row 1 = south) ----
xv = linspace(xl(1),xl(2),nx); yv = linspace(yl(1),yl(2),ny);
[X,Y] = meshgrid(xv,yv);
if opt.geo
    LO = X; LA = Y;
else
    [LO,LA] = d3d.utm2ll(X,Y,opt.utmZone,opt.utmSouth);
end
[TX,TY] = ll2tile(LO,max(min(LA,85),-85),z);
PX = (TX - tx1)*256 + 0.5; PY = (TY - ty1)*256 + 0.5;
img = zeros(ny,nx,3);
for c = 1:3
    img(:,:,c) = interp2(mos(:,:,c),PX,PY,'linear',1);
end
B.img = min(max(img,0),1);
B.xd = xv([1 end]); B.yd = yv([1 end]);
B.ok = true;
if nFail > 0, B.msg = sprintf('%d of %d tiles missing.',nFail,nTile); end
end

function [tx,ty] = ll2tile(lon,lat,z)
n = 2^z;
tx = (lon + 180)/360*n;
la = lat*pi/180;
ty = (1 - log(tan(la) + sec(la))/pi)/2*n;
end

function im = readTile(f)
im = [];
try
    fx = fopen(f,'r'); b = fread(fx,8,'*uint8')'; fclose(fx);
    if numel(b) < 4, return; end
    if all(b(1:4) == uint8([137 80 78 71])), fmt = 'png';
    elseif all(b(1:2) == uint8([255 216])), fmt = 'jpg';
    else, return
    end
    [a,map,al] = imread(f,fmt);
    if ~isempty(map)
        a = ind2rgb(a,map);
    elseif isa(a,'uint16')
        a = double(a)/65535;
    else
        a = double(a)/255;
    end
    if size(a,3) == 1, a = repmat(a,1,1,3); end
    a = a(:,:,1:3);
    if ~isempty(al)
        al = double(al)/double(intmax(class(al)));
        a = a.*al + 0.88*(1-al);
    end
    if size(a,1) ~= 256 || size(a,2) ~= 256
        [xq,yq] = meshgrid(linspace(1,size(a,2),256),linspace(1,size(a,1),256));
        b2 = zeros(256,256,3);
        for c = 1:3, b2(:,:,c) = interp2(a(:,:,c),xq,yq,'linear'); end
        a = b2;
    end
    im = a;
catch
    im = [];
end
end
