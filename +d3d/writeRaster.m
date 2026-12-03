function files = writeRaster(fmt,file,xv,yv,Z,meta)
%WRITERASTER  Write a regular grid (xv ascending, yv ascending, Z [ny nx]).
%   fmt: 'GeoTIFF' | 'ESRI ASCII Grid' | 'Surfer grid' | 'NetCDF'
%   meta fields: nodata, geo (true/false), utmZone, utmSouth, name, unit,
%                longName, time (datenum or NaN), info (char), tzLabel
files = {file};
dx = mean(diff(xv)); dy = mean(diff(yv));
if numel(xv) < 2, dx = 1; end
if numel(yv) < 2, dy = dx; end
nod = meta.nodata;
switch fmt
    case 'GeoTIFF'
        Zn = flipud(single(Z));                     % north-up
        t = Tiff(file,'w');
        tg.ImageLength = size(Zn,1); tg.ImageWidth = size(Zn,2);
        tg.Photometric = Tiff.Photometric.MinIsBlack;
        tg.BitsPerSample = 32; tg.SamplesPerPixel = 1;
        tg.SampleFormat = Tiff.SampleFormat.IEEEFP;
        tg.PlanarConfiguration = Tiff.PlanarConfiguration.Chunky;
        tg.Compression = Tiff.Compression.None;
        tg.RowsPerStrip = min(64,size(Zn,1));
        tg.Software = 'GeoD3P';
        t.setTag(tg); t.write(Zn); t.close();
        [p,n] = fileparts(file);
        wf = fullfile(p,[n '.tfw']);
        fx = fopen(wf,'w'); fprintf(fx,'%.12f\n0\n0\n%.12f\n%.12f\n%.12f\n',dx,-dy,xv(1),yv(end)); fclose(fx);
        files{end+1} = wf;
        if meta.geo || isfinite(meta.utmZone), files{end+1} = writePrj(fullfile(p,[n '.prj']),meta); end
    case 'ESRI ASCII Grid'
        fx = fopen(file,'w');
        fprintf(fx,'ncols %d\nnrows %d\nxllcorner %.12g\nyllcorner %.12g\n',numel(xv),numel(yv),xv(1)-dx/2,yv(1)-dy/2);
        if abs(dx-dy) <= 1e-9*max(abs([dx dy]))
            fprintf(fx,'cellsize %.12g\n',dx);
        else
            fprintf(fx,'dx %.12g\ndy %.12g\n',dx,dy);
        end
        fprintf(fx,'NODATA_value %g\n',nod);
        Zn = flipud(Z); Zn(~isfinite(Zn)) = nod;
        fmtRow = [repmat('%.6g ',1,size(Zn,2)-1) '%.6g\n'];
        fprintf(fx,fmtRow,Zn');
        fclose(fx);
        [p,n] = fileparts(file);
        if meta.geo || isfinite(meta.utmZone), files{end+1} = writePrj(fullfile(p,[n '.prj']),meta); end
    case 'Surfer grid'
        Zs = Z; Zs(~isfinite(Zs)) = 1.70141e38;
        fx = fopen(file,'w');
        fprintf(fx,'DSAA\n%d %d\n%.12g %.12g\n%.12g %.12g\n%.12g %.12g\n',numel(xv),numel(yv), ...
            xv(1),xv(end),yv(1),yv(end),min(Z(:),[],'omitnan'),max(Z(:),[],'omitnan'));
        fmtRow = [repmat('%.6g ',1,size(Zs,2)-1) '%.6g\n'];
        fprintf(fx,fmtRow,Zs');
        fclose(fx);
    case 'NetCDF'
        if exist(file,'file'), delete(file); end
        if meta.geo, xn = 'lon'; yn = 'lat'; else, xn = 'x'; yn = 'y'; end
        vn = matlab.lang.makeValidName(meta.name);
        nccreate(file,xn,'Dimensions',{xn,numel(xv)},'Datatype','double');
        nccreate(file,yn,'Dimensions',{yn,numel(yv)},'Datatype','double');
        nccreate(file,vn,'Dimensions',{xn,numel(xv),yn,numel(yv)},'Datatype','single', ...
            'FillValue',single(nod),'DeflateLevel',4);
        ncwrite(file,xn,xv(:)); ncwrite(file,yn,yv(:));
        Zw = single(Z'); Zw(~isfinite(Zw)) = single(nod);
        ncwrite(file,vn,Zw);
        if meta.geo
            ncwriteatt(file,xn,'units','degrees_east'); ncwriteatt(file,xn,'standard_name','longitude');
            ncwriteatt(file,yn,'units','degrees_north'); ncwriteatt(file,yn,'standard_name','latitude');
        else
            ncwriteatt(file,xn,'units','m'); ncwriteatt(file,xn,'standard_name','projection_x_coordinate');
            ncwriteatt(file,yn,'units','m'); ncwriteatt(file,yn,'standard_name','projection_y_coordinate');
        end
        ncwriteatt(file,vn,'units',meta.unit); ncwriteatt(file,vn,'long_name',meta.longName);
        ncwriteatt(file,'/','Conventions','CF-1.8');
        ncwriteatt(file,'/','title',meta.longName);
        ncwriteatt(file,'/','source',meta.info);
        ncwriteatt(file,'/','crs',crsName(meta));
        if isfield(meta,'time') && isfinite(meta.time)
            ncwriteatt(file,'/','time',[datestr(meta.time,'yyyy-mm-dd HH:MM:SS') ' ' meta.tzLabel]);
        end
        ncwriteatt(file,'/','history',['Created ' datestr(now,'yyyy-mm-dd HH:MM:SS') ' by GeoD3P']);
    otherwise
        error('d3d:raster:fmt','Unknown raster format: %s',fmt);
end
end

function f = writePrj(f,meta)
fx = fopen(f,'w'); fprintf(fx,'%s',wkt(meta)); fclose(fx);
end

function s = crsName(meta)
if meta.geo, s = 'EPSG:4326 (WGS 84, geographic)';
else
    if meta.utmSouth, e = 32700; h = 'S'; else, e = 32600; h = 'N'; end
    s = sprintf('EPSG:%d (WGS 84 / UTM zone %d%s)',e+meta.utmZone,meta.utmZone,h);
end
end

function s = wkt(meta)
g = ['GEOGCS["WGS 84",DATUM["WGS_1984",SPHEROID["WGS 84",6378137,298.257223563]],' ...
     'PRIMEM["Greenwich",0],UNIT["degree",0.0174532925199433]]'];
if meta.geo
    s = g;
else
    if meta.utmSouth, fn = 10000000; h = 'S'; else, fn = 0; h = 'N'; end
    cm = (meta.utmZone-1)*6 - 180 + 3;
    s = sprintf(['PROJCS["WGS 84 / UTM zone %d%s",%s,PROJECTION["Transverse_Mercator"],' ...
        'PARAMETER["latitude_of_origin",0],PARAMETER["central_meridian",%g],' ...
        'PARAMETER["scale_factor",0.9996],PARAMETER["false_easting",500000],' ...
        'PARAMETER["false_northing",%d],UNIT["metre",1]]'],meta.utmZone,h,g,cm,fn);
end
end
