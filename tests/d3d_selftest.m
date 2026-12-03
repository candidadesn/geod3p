function ok = d3d_selftest(runDir,outDir)
%D3D_SELFTEST  Automatic test of GeoD3P on a Delft3D run folder.
%   d3d_selftest('D:\tjakarta\tjakarta')
%   Tests the readers and analysis functions, renders maps off-screen, opens
%   the app, loads the files and presses the main buttons of every tab.
%   Results are written to <outDir>\d3d_selftest_log.txt (default: tempdir).
if nargin < 2, outDir = tempdir; end
here = fileparts(fileparts(mfilename('fullpath')));
addpath(here);
logf = fullfile(outDir,'d3d_selftest_log.txt');
fx = fopen(logf,'w'); cl = onCleanup(@() fclose(fx));
nFail = 0; nPass = 0;
say(sprintf('GeoD3P self-test  %s  MATLAB %s',datestr(now),version));
tmp = fullfile(tempdir,'d3d_selftest_out'); if ~exist(tmp,'dir'), mkdir(tmp); end
delete(fullfile(tmp,'*.*'));

f = @(p) fullfile(runDir,p);
trim = dir(f('trim-*.dat')); trih = dir(f('trih-*.dat')); trid = dir(f('trid-*.dat'));
M = []; H = []; D = [];
step('open trim', @() setM(d3d.Model(f(trim(1).name))));
step('open trih', @() setH(d3d.Model(f(trih(1).name))));
step('open trid', @() setD(d3d.Model(f(trid(1).name))));
if ~isempty(M)
    t = min(5,M.nt());
    step('map products', @() M.products());
    step('map fields', @() cellfun(@(p) M.field(p,t,1,1),{'eta','htot','speed','dir','u','v','taub','depth'},'UniformOutput',false));
    step('point series', @() M.pointSeries(50,100,{'eta','speed','dir'},1:M.nt(),1,1));
    step('statistics', @() d3d.mapStats(M,'speed',1:min(20,M.nt()),1,1,struct('stats',{{'max','min','mean','std','pct','exceed','wet','residual','tmax'}}, ...
        'pct',[50 95],'thr',0.3,'wetThr',0.05,'memLimit',1e9),[]));
    step('regrid', @() d3d.regrid(M,M.field('speed',t,1,1),M.cellSize,'linear',[]));
    step('raster GeoTIFF', @() rasterTest('GeoTIFF','r.tif'));
    step('raster ASCII', @() rasterTest('ESRI ASCII Grid','r.asc'));
    step('raster Surfer', @() rasterTest('Surfer grid','r.grd'));
    step('raster NetCDF', @() rasterTest('NetCDF','r.nc'));
    step('mat export A+B v7.3', @() matTest(true));
    step('mat export A+B v7', @() matTest(false));
    step('map render offscreen + PNG + GIF frame', @() renderTest());
    step('basemap download (internet)', @() baseTest());
end
if ~isempty(H)
    step('station series', @() H.stationSeries(1:numel(H.stations),{'eta','speed','dir','taub'},1:H.nt(),1,1));
    step('tide analysis', @() tideTest());
    step('current rose', @() roseTest());
end
if ~isempty(D)
    step('drogue tracks', @() D.droXY(1:D.nt()));
end
step('read CSV templates', @() csvTest());
if ~isempty(M) || ~isempty(H)
    step('model health check', @() hcTest());
end

% ---------------- GUI ----------------
app = [];
step('open app', @() setApp(D3DApp()));
if ~isempty(app)
    files = {};
    if ~isempty(trim), files{end+1} = f(trim(1).name); end
    if ~isempty(trih), files{end+1} = f(trih(1).name); end
    if ~isempty(trid), files{end+1} = f(trid(1).name); end
    app.RunDir = runDir;
    step('app: load files', @() app.loadFiles(files));
    step('app: spin-up 1 day', @() setSpin(24));
    step('app: display WIB', @() setTZ());
    pressBtn('Project','Run health check');
    gui('Map & Animation', {'Colour + vectors','Vectors','Colour'});
    pressDD('Map & Animation','Show','Colour + vectors');
    pressDD('Map & Animation','Colour style','Filled contours');
    pressDD('Map & Animation','Limits','Auto (fixed over period)');
    pressDD('Map & Animation','Spacing mode','Regular spacing (map units)');
    pressDD('Map & Animation','Basemap','Esri World Imagery (satellite)');
    pressBtn('Map & Animation',char(9654));
    pressCB('Map & Animation','Show water level below the map',true);
    pressBtn('Point Time Series','Add point');
    pressBtn('Point Time Series','Extract time series');
    pressBtn('Stations (trih)','Plot');
    pressBtn('Drogues (trid)','Plot tracks');
    pressBtn('Current Rose','Compute current rose');
    pressBtn('Tide Analysis','Run harmonic analysis');
    pressBtn('Statistics','Compute statistics');
    pressBtn('Statistics','Send to Raster export');
    pressBtn('Raster / XYZ Export','Preview');
    setEdit('Raster / XYZ Export','output file',fullfile(tmp,'gui_raster.tif'));
    pressBtn('Raster / XYZ Export','Export');
    setEdit('Export to .mat','output .mat file',fullfile(tmp,'gui_export.mat'));
    pressCB('Export to .mat','B. Standard, ready to plot (eta, u, v, speed, dir, ...)',true);
    pressBtn('Export to .mat','EXPORT TO .MAT');
    errs = app.LogLines(contains(app.LogLines,'ERROR'));
    for i = 1:numel(errs), say(['  GUI ' errs{i}]); end
    if isempty(errs), say('PASS  GUI log has no errors'); nPass = nPass + 1;
    else, say(sprintf('FAIL  GUI log has %d error(s)',numel(errs))); nFail = nFail + numel(errs); end
    say('--- full app log ---');
    for i = 1:numel(app.LogLines), say(['  ' app.LogLines{i}]); end
    try, delete(app.Fig); catch, end %#ok<NOCOM>
end
say(sprintf('\nRESULT: %d passed, %d failed. Log: %s',nPass,nFail,logf));
ok = nFail == 0;

% =====================================================================
    function say(s)
        fprintf('%s\n',s); fprintf(fx,'%s\n',s);
    end
    function step(name,fn)
        t0 = tic;
        try
            fn();
            say(sprintf('PASS  %-40s %.1f s',name,toc(t0))); nPass = nPass + 1;
        catch ME
            say(sprintf('FAIL  %-40s %s',name,ME.message)); nFail = nFail + 1;
            for k = 1:min(3,numel(ME.stack))
                say(sprintf('        at %s line %d',ME.stack(k).name,ME.stack(k).line));
            end
        end
    end
    function setM(x), M = x; end
    function setH(x), H = x; end
    function setD(x), D = x; end
    function setApp(x), app = x; end
    function setSpin(h), app.Set.spinupH = h; app.refresh('time'); end
    function setTZ(), app.Set.dispTZ = 7; app.Set.dispTZName = 'WIB'; app.refresh('time'); end

    function rasterTest(fmt,name)
        [xv,yv,Z] = d3d.regrid(M,M.field('eta',1,1,1),M.cellSize,'linear',[]);
        meta = struct('nodata',-9999,'geo',M.spherical,'utmZone',48,'utmSouth',true,'name','eta', ...
            'unit','m','longName','test','time',M.time(1),'tzLabel','UTC','info','selftest');
        d3d.writeRaster(fmt,fullfile(tmp,name),xv,yv,Z,meta);
        if strcmp(fmt,'GeoTIFF'), A = imread(fullfile(tmp,name)); assert(isequal(size(A),size(Z))); end
    end
    function matTest(v73)
        o = struct('useA',true,'useB',true,'aVars',{{'S1','U1'}},'bProds',{{'eta','speed','dir'}}, ...
            'tIdx',1:min(10,M.nt()),'sub',{{1:2:M.nmax,1:2:M.mmax,1:M.kmax}},'single',true,'mask',true, ...
            'grid',true,'txt',true,'v73',v73,'split',1,'limMB',1000,'outFile',fullfile(tmp,sprintf('mt%d.mat',v73)), ...
            'layer',1,'K',1,'layerName','Surface','timeShift',0,'tzLabel','UTC');
        P = d3d.matExport('plan',M,o);
        info = d3d.matExport('run',M,o,P,[]);
        S = load(info.files{2});
        assert(isfield(S,'speed') && size(S.speed,3) == numel(o.tIdx));
    end
    function renderTest()
        fg = figure('Visible','off','Position',[0 0 900 700]);
        c = onCleanup(@() delete(fg));
        ax = axes(fg);
        V = d3d.MapView(ax,M,struct('showVec',true,'qMode','Every n cells','qN',6,'qM',6));
        V.build();
        [U,W] = M.uv(1,1,1);
        V.update(M.field('speed',1,1,1),U,W,'test');
        drawnow;
        im = print(fg,'-RGBImage','-r96'); assert(size(im,3) == 3);
        exportgraphics(fg,fullfile(tmp,'map.png'),'Resolution',100);
        [A,map] = rgb2ind(im,256,'nodither'); imwrite(A,map,fullfile(tmp,'a.gif'),'gif','LoopCount',Inf);
        V2 = d3d.MapView(ax,M,struct('colorStyle','Filled contours','showVec',true,'qMode','Regular spacing (map units)'));
        V2.build(); V2.update(M.field('eta',1,1,1),U,W,'contours');
        drawnow;
    end
    function baseTest()
        x = M.xcor(:); y = M.ycor(:);
        if M.spherical
            B = d3d.basemap('Esri World Imagery (satellite)',[min(x) max(x)],[min(y) max(y)], ...
                struct('geo',true,'pxW',600,'cacheDir',fullfile(tmp,'tiles')));
            if ~B.ok, error(B.msg); end
        end
    end
    function tideTest()
        S = H.stationSeries(1,{'eta'},1:H.nt(),1,1);
        R = d3d.tideFit(S.time - H.tzone/24,S.eta,[],true);
        Dd = d3d.tideDatums(R);
        say(sprintf('        tide: %s, F = %.2f, K1 %.3f m, M2 %.3f m',Dd.type,Dd.F, ...
            R.amp(strcmp(R.names,'K1')),R.amp(strcmp(R.names,'M2'))));
    end
    function roseTest()
        S = H.stationSeries(1,{'speed','dir'},1:H.nt(),1,1);
        R = d3d.roseCalc(S.speed,S.dir,16,[0 0.1 0.2 0.3],false);
        fg = figure('Visible','off'); c = onCleanup(@() delete(fg));
        d3d.roseDraw(axes(fg),R,'Ocean speed','test','m/s');
    end
    function hcTest()
        Rh = d3d.healthCheck(M,H,runDir,struct('etaLim',5,'spdLim',3,'courLim',10,'spinupH',24),[]);
        say(sprintf('        health: %s, suggested spin-up %.0f h',Rh.overall,Rh.spinSuggestH));
        for k = 1:numel(Rh.checks), say(sprintf('          [%s] %s',Rh.checks(k).status,Rh.checks(k).name)); end
    end
    function csvTest()
        td = fullfile(here,'templates');
        O = d3d.readObs(fullfile(td,'template_obs_muka_air.csv')); assert(numel(O.time) >= 3);
        O = d3d.readObs(fullfile(td,'template_obs_arus.csv')); assert(any(isfinite(O.u)));
    end

    % ---- GUI helpers ----
    function t = tabOf(title)
        t = findobj(app.Fig,'Type','uitab','Title',title);
        if ~isempty(t), app.Tabs.SelectedTab = t; drawnow; end
    end
    function gui(title,~)
        step(['tab ' title], @() assert(~isempty(tabOf(title))));
    end
    function pressBtn(title,txt)
        step(sprintf('[%s] button "%s"',title,txt), @() doBtn(title,txt));
    end
    function doBtn(title,txt)
        t = tabOf(title);
        b = findobj(t,'Type','uibutton','Text',txt);
        if isempty(b), error('Button not found'); end
        n0 = numel(app.LogLines);
        b(1).ButtonPushedFcn(b(1),[]);
        drawnow;
        L = app.LogLines(n0+1:end);
        e = L(contains(L,'ERROR')); if ~isempty(e), error(strjoin(e,' | ')); end
    end
    function pressDD(title,lbl,val)
        step(sprintf('[%s] %s = %s',title,lbl,val), @() doDD(title,lbl,val));
    end
    function doDD(title,lbl,val)
        t = tabOf(title);
        L = findobj(t,'Type','uilabel','Text',lbl);
        if isempty(L), error('Label not found'); end
        gl = L(1).Parent; r = L(1).Layout.Row;
        dd = findobj(gl.Children,'flat','Type','uidropdown');
        dd = dd(arrayfun(@(h) isequal(h.Layout.Row,r),dd));
        if isempty(dd), error('Drop-down not found'); end
        n0 = numel(app.LogLines);
        dd(1).Value = val; dd(1).ValueChangedFcn(dd(1),struct('Value',val));
        drawnow;
        Lg = app.LogLines(n0+1:end); e = Lg(contains(Lg,'ERROR')); if ~isempty(e), error(strjoin(e,' | ')); end
    end
    function pressCB(title,txt,val)
        step(sprintf('[%s] check "%s"',title,txt), @() doCB(title,txt,val));
    end
    function doCB(title,txt,val)
        t = tabOf(title);
        c = findobj(t,'Type','uicheckbox','Text',txt);
        if isempty(c), error('Check box not found'); end
        c(1).Value = val;
        if ~isempty(c(1).ValueChangedFcn), c(1).ValueChangedFcn(c(1),struct('Value',val)); end
        drawnow;
    end
    function setEdit(title,ph,val)
        t = tabOf(title);
        e = findobj(t,'Type','uieditfield','Placeholder',ph);
        if ~isempty(e)
            e(1).Value = val;
            if ~isempty(e(1).ValueChangedFcn), e(1).ValueChangedFcn(e(1),struct('Value',val)); end
        end
    end
end
