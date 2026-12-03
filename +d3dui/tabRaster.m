function tabRaster(app,tab)
%TABRASTER  Export trim fields or statistics maps to GeoTIFF / ASCII grid /
%   Surfer grid / NetCDF rasters or XYZ / CSV point files.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Data',[22 22 22 22]);
d3dui.lbl(g,1,1,'Source');
ddSrc = d3dui.dd(g,1,2,{'Variable at time step(s)','Statistics result'},[],@srcChanged);
d3dui.lbl(g,2,1,'Variable');
ddVar = d3dui.dd(g,2,2,{'(load a trim file)'},[]);
d3dui.lbl(g,3,1,'Statistic');
ddStat = d3dui.dd(g,3,2,{'(compute in Statistics tab)'},[],[],'Enable','off');
d3dui.lbl(g,4,1,'Layer');
ddLay = d3dui.dd(g,4,2,{'Surface','Bottom','Depth average'},[]);

g = d3dui.section(C,'2. Time (variable source)',[22 22 22 18 22]);
TR = d3dui.TimeRange(app,g,1,false);
cbAll = d3dui.chk(g,5,[1 2],'One file per time step (otherwise first step only)',false);

g = d3dui.section(C,'3. Format & grid',[22 22 22 22 22 22 22]);
d3dui.lbl(g,1,1,'Format');
ddFmt = d3dui.dd(g,1,2,{'GeoTIFF (.tif + .tfw/.prj)','ESRI ASCII Grid (.asc)','Surfer grid (.grd)', ...
    'NetCDF (.nc)','XYZ points (.xyz)','CSV points (.csv)'},[],@fmtChanged);
d3dui.lbl(g,2,1,'Grid');
ddGrid = d3dui.dd(g,2,2,{'Regular raster (interpolated)','Model cell centres (points)'},[],@fmtChanged);
lblRes = d3dui.lbl(g,3,1,'Cell size');
nfRes = d3dui.num(g,3,2,0.003,@(~,~)estimate(),'Limits',[0 Inf]);
d3dui.lbl(g,4,1,'Interpolation');
ddInt = d3dui.dd(g,4,2,{'linear','natural','nearest'},[]);
d3dui.lbl(g,5,1,'Extent');
ddExt = d3dui.dd(g,5,2,{'Model (active cells)','Current view of the Map tab'},[],@(~,~)estimate());
d3dui.lbl(g,6,1,'No-data value');
nfNod = d3dui.num(g,6,2,-9999,[]);
lblCrs = d3dui.lbl(g,7,[1 2],'','FontColor',[0 0.35 0],'FontSize',9);

g = d3dui.section(C,'4. Output',[22 26 30 34]);
efOut = uieditfield(g,'text','Value','','Placeholder','output file'); d3dui.at(efOut,1,[1 2]);
d3dui.btn(g,2,[1 2],'Choose file ...',@chooseOut);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,3,[1 2]);
uibutton(gb,'push','Text','Preview','ButtonPushedFcn',@preview);
uibutton(gb,'push','Text','Export','ButtonPushedFcn',@doExport,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
lblEst = d3dui.lbl(g,4,[1 2],'','WordWrap','on','FontColor',[0.3 0.3 0.3]);

R = uigridlayout(G,[2 1],'RowHeight',{'1x',120},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
ax = uiaxes(R); title(ax,'Preview');
txt = uitextarea(R,'Editable','off','FontName','Consolas');
txt.Value = {'Raster export: choose data, format and grid, then Preview / Export.', ...
    'GeoTIFF is written as 32-bit float with a .tfw world file and .prj projection file (QGIS / ArcGIS / Global Mapper).', ...
    'Cells farther than about one model cell from active model cells are written as no-data.'};

app.addHook(@hook);

% =====================================================================
    function hook(what)
        switch what
            case 'models'
                M = app.Map;
                if isempty(M), ddVar.ItemsData = {}; ddVar.Items = {'(load a trim file)'}; TR.setModel([]); return; end
                [ids,labs] = M.products();
                ddVar.ItemsData = {}; ddVar.Items = labs; ddVar.ItemsData = ids;
                if any(strcmp(ids,'speed')), ddVar.Value = 'speed'; end
                TR.setModel(M);
                nfRes.Value = round(M.cellSize,3,'significant');
                ddLay.Enable = matlab.lang.OnOffSwitchState(M.kmax > 1);
                fmtChanged();
            case 'time'
                if ~isempty(app.Map), TR.setModel(app.Map,true); end
            case 'stats'
                S = app.Stats;
                if ~isempty(S)
                    ddStat.Items = {S.maps.name}; ddStat.Enable = 'on';
                    ddSrc.Value = 'Statistics result'; srcChanged();
                end
            case 'crs'
                fmtChanged();
        end
    end

    function srcChanged(~,~)
        isStat = strcmp(ddSrc.Value,'Statistics result');
        ddStat.Enable = matlab.lang.OnOffSwitchState(isStat && ~isempty(app.Stats));
        set([ddVar ddLay cbAll],'Enable',matlab.lang.OnOffSwitchState(~isStat));
        estimate();
    end

    function fmtChanged(~,~)
        M = app.Map;
        pts = startsWith(ddFmt.Value,{'XYZ','CSV'});
        if ~pts, ddGrid.Value = 'Regular raster (interpolated)'; end
        reg = strcmp(ddGrid.Value,'Regular raster (interpolated)');
        set([nfRes ddInt ddExt],'Enable',matlab.lang.OnOffSwitchState(reg));
        if ~isempty(M)
            if M.spherical
                lblRes.Text = 'Cell size (deg)';
                lblCrs.Text = 'CRS: EPSG:4326 (WGS 84 geographic).';
            elseif app.Set.cartIsUTM
                lblRes.Text = 'Cell size (m)';
                lblCrs.Text = sprintf('CRS: WGS 84 / UTM zone %d%s (EPSG:%d).',app.Set.utmZone, ...
                    ifs(app.Set.utmSouth,'S','N'),ifs(app.Set.utmSouth,32700,32600)+app.Set.utmZone);
            else
                lblRes.Text = 'Cell size (m)';
                lblCrs.Text = 'CRS unknown (Project tab): no .prj file will be written.';
            end
        end
        f = efOut.Value;
        if ~isempty(f), [p,n] = fileparts(f); efOut.Value = fullfile(p,[n extOf()]); end
        estimate();
    end

    function e = extOf()
        switch ddFmt.Value(1:3)
            case 'Geo', e = '.tif';
            case 'ESR', e = '.asc';
            case 'Sur', e = '.grd';
            case 'Net', e = '.nc';
            case 'XYZ', e = '.xyz';
            otherwise,  e = '.csv';
        end
    end

    function chooseOut(~,~)
        e = extOf();
        [f,p] = uiputfile(['*' e],'Output file',fullfile(app.RunDir,['raster' e]));
        figure(app.Fig);
        if isequal(f,0), return; end
        efOut.Value = fullfile(p,f);
    end

    function ext = extent()
        M = app.Map;
        if strcmp(ddExt.Value,'Current view of the Map tab') && ~isempty(app.MapAxes) && isvalid(app.MapAxes)
            ext = [app.MapAxes.XLim app.MapAxes.YLim];
        else
            ext = [min(M.xz(M.act)) max(M.xz(M.act)) min(M.yz(M.act)) max(M.yz(M.act))];
        end
    end

    function estimate()
        M = app.Map; if isempty(M), lblEst.Text = ''; return; end
        if strcmp(ddGrid.Value,'Regular raster (interpolated)')
            r = nfRes.Value; ext = extent();
            if r <= 0, lblEst.Text = 'Cell size must be > 0.'; return; end
            nx = floor(diff(ext(1:2))/r)+1; ny = floor(diff(ext(3:4))/r)+1;
            lblEst.Text = sprintf('Raster %d x %d cells (~%.1f MB per file as float32).',nx,ny,nx*ny*4/1e6);
        else
            lblEst.Text = sprintf('%d points (active cells).',nnz(M.act));
        end
    end

    function [F,meta,lab] = fieldFor(ti)
        M = app.Map;
        if strcmp(ddSrc.Value,'Statistics result')
            S = app.Stats; if isempty(S), error('Compute statistics in the Statistics tab first.'); end
            k = find(strcmp({S.maps.name},ddStat.Value),1);
            F = S.maps(k).data; un = S.maps(k).unit;
            if S.maps(k).isTime, F = (F - S.time(1))*24; un = 'hours since start of period'; end
            lab = sprintf('%s of %s (%s), %s',S.maps(k).name,S.label,S.layerName,S.period);
            tm = NaN;
        else
            lay = find(strcmp(ddLay.Items,ddLay.Value));
            F = M.field(ddVar.Value,ti,lay,1);
            [l0,un] = M.prodInfo(ddVar.Value);
            lab = sprintf('%s (%s), %s %s',l0,ddLay.Value,app.tstr1(M,ti),app.tzLabel());
            tm = app.tdisp(M,M.time(ti));
        end
        meta = struct('nodata',nfNod.Value,'geo',M.spherical,'utmZone',app.Set.utmZone, ...
            'utmSouth',app.Set.utmSouth,'name',ddVar.Value,'unit',un,'longName',lab, ...
            'time',tm,'tzLabel',app.tzLabel(),'info',['GeoD3P export from ' M.name]);
        if strcmp(ddSrc.Value,'Statistics result'), meta.name = matlab.lang.makeValidName(ddStat.Value); end
    end

    function preview(~,~)
        M = app.Map;
        try
            if isempty(M), error('Load a trim file first.'); end
            ii = TR.idx();
            [F,~,lab] = fieldFor(ii(1));
            cla(ax);
            if strcmp(ddGrid.Value,'Regular raster (interpolated)')
                [xv,yv,Z] = d3d.regrid(M,F,nfRes.Value,ddInt.Value,extent());
                imagesc(ax,xv,yv,Z,'AlphaData',isfinite(Z)); ax.YDir = 'normal';
                txt.Value = {lab,sprintf('Raster %d x %d, cell %g, x %.6g..%.6g, y %.6g..%.6g', ...
                    numel(xv),numel(yv),nfRes.Value,xv(1),xv(end),yv(1),yv(end)), ...
                    sprintf('Valid cells: %d (%.1f %%)',nnz(isfinite(Z)),100*nnz(isfinite(Z))/numel(Z))};
            else
                k = M.act & isfinite(F);
                scatter(ax,M.xz(k),M.yz(k),6,F(k),'filled');
                txt.Value = {lab,sprintf('%d points',nnz(k))};
            end
            if M.spherical, ax.DataAspectRatio = [1 cosd(M.lat0) 1]; else, axis(ax,'equal'); end
            colormap(ax,d3d.cmap('turbo')); colorbar(ax); axis(ax,'tight');
            title(ax,lab,'Interpreter','none'); box(ax,'on');
        catch ME
            app.fail(ME,'Preview');
        end
    end

    function doExport(~,~)
        M = app.Map;
        try
            if isempty(M), error('Load a trim file first.'); end
            if isempty(efOut.Value), chooseOut(); end
            if isempty(efOut.Value), return; end
            [p,n,e] = fileparts(efOut.Value); if isempty(e), e = extOf(); end
            ii = TR.idx();
            many = cbAll.Value && strcmp(ddSrc.Value,'Variable at time step(s)') && numel(ii) > 1;
            if ~many, ii = ii(1); end
            d = app.busy('Raster export',sprintf('Writing %d file(s) ...',numel(ii)));
            c = onCleanup(@() delete(d));
            files = {};
            fm = ddFmt.Value;
            for j = 1:numel(ii)
                [F,meta] = fieldFor(ii(j));
                if many
                    f = fullfile(p,sprintf('%s_%s%s',n,datestr(app.tdisp(M,M.time(ii(j))),'yyyymmdd_HHMM'),e));
                else
                    f = fullfile(p,[n e]);
                end
                if startsWith(fm,{'XYZ','CSV'})
                    files = [files writePoints(f,M,F,meta,fm)]; %#ok<AGROW>
                else
                    [xv,yv,Z] = d3d.regrid(M,F,nfRes.Value,ddInt.Value,extent());
                    if ~M.spherical && ~app.Set.cartIsUTM, meta.utmZone = NaN; end
                    fmt = strtok(fm,'(');
                    switch strtrim(fmt)
                        case 'GeoTIFF', k = 'GeoTIFF';
                        case 'ESRI ASCII Grid', k = 'ESRI ASCII Grid';
                        case 'Surfer grid', k = 'Surfer grid';
                        otherwise, k = 'NetCDF';
                    end
                    files = [files d3d.writeRaster(k,f,xv,yv,Z,meta)]; %#ok<AGROW>
                end
                writeMeta(f,meta,fm);
                d.Value = j/numel(ii);
                if d.CancelRequested, break; end
            end
            app.log(sprintf('Raster export: %d file(s) written to %s.',numel(files),p));
            txt.Value = [{'Written:'} files];
        catch ME
            app.fail(ME,'Raster export');
        end
    end

    function out = writePoints(f,M,F,meta,fm)
        k = M.act & isfinite(F);
        fx = fopen(f,'w');
        if fx < 0, error('Cannot write %s',f); end
        if startsWith(fm,'CSV')
            if M.spherical, fprintf(fx,'lon,lat,%s\n',meta.name); else, fprintf(fx,'x,y,%s\n',meta.name); end
            fprintf(fx,'%.7f,%.7f,%.6g\n',[M.xz(k) M.yz(k) F(k)]');
        else
            fprintf(fx,'%.7f %.7f %.6g\n',[M.xz(k) M.yz(k) F(k)]');
        end
        fclose(fx);
        out = {f};
    end

    function writeMeta(f,meta,fm)
        [p,n] = fileparts(f);
        fx = fopen(fullfile(p,[n '_metadata.txt']),'w');
        if fx < 0, return; end
        fprintf(fx,'GeoD3P raster / point export\n');
        fprintf(fx,'File        : %s\nFormat      : %s\nContent     : %s\nUnit        : %s\n',f,fm,meta.longName,meta.unit);
        fprintf(fx,'Source      : %s\n',meta.info);
        fprintf(fx,'CRS         : %s\n',lblCrs.Text);
        if strcmp(ddGrid.Value,'Regular raster (interpolated)') && ~startsWith(fm,{'XYZ','CSV'})
            fprintf(fx,'Cell size   : %g\nInterpolation: %s from model cell centres\nNo-data     : %g (NaN in GeoTIFF/NetCDF fill)\n', ...
                nfRes.Value,ddInt.Value,meta.nodata);
        else
            fprintf(fx,'Points      : model cell centres (active cells only)\n');
        end
        fprintf(fx,'Created     : %s\n',datestr(now,'yyyy-mm-dd HH:MM:SS'));
        fprintf(fx,'Software    : GeoD3P - Candida Aulia De Silva Nusantara, S.T., M.T., Geomarine Laboratory, ITS\n');
        fclose(fx);
    end
end

function v = ifs(c,a,b)
if c, v = a; else, v = b; end
end
