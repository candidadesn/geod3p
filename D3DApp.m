classdef D3DApp < handle
%D3DAPP  Main window of the Delft3D Toolbox (one tab per processing task).
%   app = D3DApp();   % normally started with >> D3DToolbox  (GeoD3P)

    properties
        Fig
        Tabs
        Status
        Map = []                 % d3d.Model (trim)
        His = []                 % d3d.Model (trih)
        Dro = []                 % d3d.Model (trid)
        RunDir = ''
        Set
        Hooks = {}
        Points = struct('name',{},'x',{},'y',{},'n',{},'m',{},'dist',{})
        Obs = []                 % observations loaded in the Validation tab
        Stats = []               % last result of the Statistics tab
        MapAxes = []             % axes of the Map tab (for "current view" extents)
        LogLines = {}
        Version = '1.0'
        HisAlias = {}            % display names of trih stations
        HisShow = []             % show trih station on maps
        ObsAlias = {}            % display names of observation (CSV) stations
        ObsShow = []
        PtHidden = {}            % names of extraction points hidden on maps
    end

    methods
        function app = D3DApp()
            app.Set = D3DApp.defaultSettings();
            app.loadSettings();
            bg = [0.97 0.97 0.98];
            app.Fig = uifigure('Name','GeoD3P - Geomarine Post-Processing Toolbox for Delft3D-FLOW', ...
                'Position',[40 40 1440 880],'Visible','off','Color',bg, ...
                'CloseRequestFcn',@(~,~)app.close());
            g = uigridlayout(app.Fig,[3 1],'RowHeight',{86,'1x',24},'Padding',[6 4 6 4],'RowSpacing',4);

            % ---- header ----
            h = uigridlayout(g,[1 4],'ColumnWidth',{118,140,'1x',150},'Padding',[4 2 4 2], ...
                'ColumnSpacing',12,'BackgroundColor',[1 1 1]);
            h.Layout.Row = 1;
            try
                im1 = uiimage(h,'ImageSource',d3d.logo('its',[1 1 1]),'ScaleMethod','fit');
                im1.Layout.Column = 1;
                im2 = uiimage(h,'ImageSource',d3d.logo('geo',[1 1 1]),'ScaleMethod','fit');
                im2.Layout.Column = 2;
            catch
            end
            t = uigridlayout(h,[4 1],'RowHeight',{26,18,18,14},'Padding',[0 2 0 2],'RowSpacing',1, ...
                'BackgroundColor',[1 1 1]);
            t.Layout.Column = 3;
            hb = uigridlayout(h,[2 1],'RowHeight',{'1x',32},'Padding',[0 4 6 4],'BackgroundColor',[1 1 1]);
            hb.Layout.Column = 4;
            bm = uibutton(hb,'push','Text','User Manual','FontWeight','bold','BackgroundColor',[0.05 0.22 0.45], ...
                'FontColor','w','ButtonPushedFcn',@(~,~)app.openManual(),'Tooltip','Open the user manual (PDF)');
            bm.Layout.Row = 2;
            uilabel(t,'Text','GeoD3P  -  Geomarine Post-Processing Toolbox for Delft3D-FLOW','FontSize',18, ...
                'FontWeight','bold','FontColor',[0.05 0.22 0.45]);
            uilabel(t,'Text','Visualisation, analysis and export of Delft3D-FLOW results (trim / trih / trid)','FontColor',[0.25 0.25 0.25]);
            uilabel(t,'Text',['Developed by Candida Aulia De Silva Nusantara, S.T., M.T.  |  ' ...
                'Geomarine Laboratory, Department of Geomatics Engineering, Institut Teknologi Sepuluh Nopember (ITS)'], ...
                'FontWeight','bold','FontColor',[0 0.3 0.6]);
            uilabel(t,'Text','Delft3D is a registered trademark of Deltares. GeoD3P is an independent tool and is not affiliated with or endorsed by Deltares.','FontSize',9,'FontAngle','italic','FontColor',[0.45 0.45 0.45]);

            % ---- tabs ----
            app.Tabs = uitabgroup(g); app.Tabs.Layout.Row = 2;
            app.Status = uilabel(g,'Text','Ready. Start in the Project tab: open a Delft3D run folder.', ...
                'FontColor',[0.2 0.2 0.2]);
            app.Status.Layout.Row = 3;

            specs = {
                'Project',            @d3dui.tabProject
                'Map & Animation',    @d3dui.tabMap
                'Point Time Series',  @d3dui.tabPoints
                'Stations (trih)',    @d3dui.tabStations
                'Drogues (trid)',     @d3dui.tabDrogues
                'Vertical / 3D',      @d3dui.tab3D
                'Current Rose',       @d3dui.tabRose
                'Tide Analysis',      @d3dui.tabTide
                'Statistics',         @d3dui.tabStats
                'Raster / XYZ Export',@d3dui.tabRaster
                'Validation',         @d3dui.tabValidation
                'Export to .mat',     @d3dui.tabExport
                'Settings & Help',    @d3dui.tabSettings };
            for i = 1:size(specs,1)
                tb = uitab(app.Tabs,'Title',specs{i,1},'BackgroundColor',bg);
                try
                    specs{i,2}(app,tb);
                catch ME
                    gl = uigridlayout(tb,[1 1]);
                    uilabel(gl,'Text',sprintf('This tab could not be created:\n%s',ME.message), ...
                        'FontColor',[0.8 0 0],'WordWrap','on');
                    app.log(sprintf('Tab "%s" failed: %s',specs{i,1},ME.message));
                end
            end
            app.Fig.Visible = 'on';
            try, app.Fig.WindowState = 'maximized'; catch, end %#ok<NOCOM>
            drawnow;
        end

        % ---------------- models ----------------
        function loadFiles(app,files)
            % files: cellstr of trim/trih/trid .dat paths (empty string = keep none)
            d = app.busy('Loading','Reading NEFIS files ...',false);
            c = onCleanup(@() delete(d));
            for i = 1:numel(files)
                f = files{i};
                if isempty(f), continue; end
                d.Message = sprintf('Reading %s ...',f); d.Value = (i-1)/numel(files);
                M = d3d.Model(f);
                switch M.kind
                    case 'map', app.Map = M;
                    case 'his', app.His = M;
                    otherwise,  app.Dro = M;
                end
                app.log(sprintf('Loaded %s: %d time steps, %s to %s.',M.name,M.nt(), ...
                    datestr(M.time(1),'yyyy-mm-dd HH:MM'),datestr(M.time(end),'yyyy-mm-dd HH:MM')));
            end
            % drogue coordinate type follows the map/his file when available
            if ~isempty(app.Dro)
                if ~isempty(app.Map), app.Dro.spherical = app.Map.spherical;
                elseif ~isempty(app.His), app.Dro.spherical = app.His.spherical; end
            end
            app.initLabels();
            app.refresh('models');
        end

        function openManual(app)
            f = D3DApp.manualFile();
            if isempty(f)
                app.warn('User manual not found (docs\GeoD3P_User_Manual.pdf).'); return
            end
            try
                if ispc, winopen(f); elseif ismac, system(['open "' f '"']); else, system(['xdg-open "' f '" &']); end
                app.log(['Opened ' f]);
            catch ME
                app.fail(ME,'User manual');
            end
        end

        % ---------------- station names & visibility ----------------
        function initLabels(app)
            if isempty(app.His), app.HisAlias = {}; app.HisShow = []; return; end
            app.HisAlias = app.His.stations; app.HisShow = true(1,numel(app.His.stations));
            L = app.readLabelFile();
            if isfield(L,'hisOrig')
                for i = 1:numel(L.hisOrig)
                    k = find(strcmp(app.His.stations,L.hisOrig{i}),1);
                    if ~isempty(k), app.HisAlias{k} = L.hisAlias{i}; app.HisShow(k) = L.hisShow(i); end
                end
            end
            if isfield(L,'ptHidden'), app.PtHidden = L.ptHidden; end
        end

        function initObsLabels(app)
            if isempty(app.Obs), app.ObsAlias = {}; app.ObsShow = []; return; end
            app.ObsAlias = app.Obs.stations; app.ObsShow = true(1,numel(app.Obs.stations));
            L = app.readLabelFile();
            if isfield(L,'obsOrig')
                for i = 1:numel(L.obsOrig)
                    k = find(strcmp(app.Obs.stations,L.obsOrig{i}),1);
                    if ~isempty(k), app.ObsAlias{k} = L.obsAlias{i}; app.ObsShow(k) = L.obsShow(i); end
                end
            end
        end

        function L = readLabelFile(app)
            L = struct();
            try
                f = fullfile(app.RunDir,'D3DToolbox_labels.mat');
                if ~isempty(app.RunDir) && exist(f,'file'), L = load(f); end
            catch
            end
        end

        function saveLabels(app)
            if isempty(app.RunDir), return; end
            L = app.readLabelFile();
            if ~isempty(app.His)
                L.hisOrig = app.His.stations; L.hisAlias = app.HisAlias; L.hisShow = app.HisShow;
            end
            if ~isempty(app.Obs)
                L.obsOrig = app.Obs.stations; L.obsAlias = app.ObsAlias; L.obsShow = app.ObsShow;
            end
            L.ptHidden = app.PtHidden;
            try
                save(fullfile(app.RunDir,'D3DToolbox_labels.mat'),'-struct','L');
            catch
            end
        end

        function s = hisName(app,k)
            if k <= numel(app.HisAlias) && ~isempty(app.HisAlias{k}), s = app.HisAlias{k};
            else, s = app.His.stations{k}; end
        end

        function s = obsName(app,nm)
            s = nm;
            if isempty(app.Obs), return; end
            k = find(strcmp(app.Obs.stations,nm),1);
            if ~isempty(k) && k <= numel(app.ObsAlias) && ~isempty(app.ObsAlias{k}), s = app.ObsAlias{k}; end
        end

        function ov = stationOverlays(app,M)
            % Overlay structs for maps: trih stations, observations, extraction points
            o0 = d3d.MapView.defaults(); ov = o0.overlays;
            if ~isempty(app.His) && any(app.HisShow)
                k = find(app.HisShow);
                [x,y] = app.toModelXY(M,app.His.stx(k),app.His.sty(k),app.His.spherical);
                ov(end+1) = struct('name','History stations','x',x,'y',y,'marker','^','color',[1 0.85 0], ...
                    'labels',{app.HisAlias(k)},'line',false);
            end
            if ~isempty(app.Obs) && any(app.ObsShow)
                O = app.Obs; nm = O.stations; x = NaN(1,numel(nm)); y = x;
                for i = 1:numel(nm)
                    r = find(strcmp(O.station,nm{i}) & isfinite(O.lon),1);
                    if ~isempty(r), x(i) = O.lon(r); y(i) = O.lat(r); end
                end
                k = find(app.ObsShow & isfinite(x));
                if ~isempty(k)
                    [x,y] = app.toModelXY(M,x(k),y(k),true);
                    ov(end+1) = struct('name','Observations','x',x,'y',y,'marker','d','color',[0 0.8 0.9], ...
                        'labels',{app.ObsAlias(k)},'line',false);
                end
            end
            if ~isempty(app.Points)
                k = find(~ismember({app.Points.name},app.PtHidden));
                if ~isempty(k)
                    ov(end+1) = struct('name','Extraction points','x',[app.Points(k).x],'y',[app.Points(k).y], ...
                        'marker','s','color',[0.9 0 0.9],'labels',{{app.Points(k).name}},'line',false);
                end
            end
        end

        function [x,y] = toModelXY(app,M,x,y,isGeo)
            if ~isempty(M) && isGeo && ~M.spherical && app.Set.cartIsUTM
                [x,y] = d3d.ll2utm(x,y,app.Set.utmZone,app.Set.utmSouth);
            end
        end

        function clearKind(app,kind)
            switch kind
                case 'map', app.Map = [];
                case 'his', app.His = [];
                otherwise,  app.Dro = [];
            end
        end

        function M = anyModel(app)
            M = app.Map; if isempty(M), M = app.His; end
            if isempty(M), M = app.Dro; end
        end

        % ---------------- time ----------------
        function z = modelTZ(app,M)
            if isfinite(app.Set.modelTZ), z = app.Set.modelTZ; else, z = M.tzone; end
        end

        function t = tdisp(app,M,t)
            t = t + (app.Set.dispTZ - app.modelTZ(M))/24;
        end

        function t = toUTC(app,M,t)
            t = t - app.modelTZ(M)/24;
        end

        function s = tstrs(app,M,idx)
            s = cellstr(datestr(app.tdisp(M,M.time(idx)),app.Set.timeFmt))';
        end

        function s = tstr1(app,M,i)
            s = datestr(app.tdisp(M,M.time(i)),app.Set.timeFmt);
        end

        function s = tzLabel(app)
            z = app.Set.dispTZ;
            if z == 0, s = 'UTC'; else, s = sprintf('UTC%+g',z); end
            nm = {'WIB','WITA','WIT'};
            if ismember(z,[7 8 9]) && strcmp(app.Set.dispTZName,nm{z-6}), s = [s ' ' nm{z-6}]; end
        end

        function d = dt(app,M,t) %#ok<INUSL>
            % datetime for plotting (display time zone)
            d = datetime(app.tdisp(M,t),'ConvertFrom','datenum');
        end

        function i = spinIndex(app,M)
            i = find(M.time >= M.time(1) + app.Set.spinupH/24,1);
            if isempty(i) || i > 0.9*numel(M.time), i = 1; end   % spin-up longer than the record (short test runs): ignore it
        end

        % ---------------- map helpers ----------------
        function o = baseOpts(app,M,pxW)
            o = struct('geo',M.spherical,'utmZone',app.Set.utmZone,'utmSouth',app.Set.utmSouth, ...
                'pxW',pxW,'cacheDir',app.Set.cacheDir,'zoomOffset',0,'customUrl',app.Set.customUrl, ...
                'customAttrib',app.Set.customAttrib,'lat0',M.lat0);
        end

        function names = basemapNames(app) %#ok<MANU>
            P = d3d.basemapProviders();
            names = [{'None'} {P.name} {'Custom tile URL'}];
        end

        function tf = basemapAllowed(app,M)
            tf = M.spherical || (app.Set.utmZone >= 1 && app.Set.utmZone <= 60 && app.Set.cartIsUTM);
        end

        % ---------------- messaging ----------------
        function log(app,msg)
            line = [datestr(now,'HH:MM:SS') '  ' msg];
            app.LogLines{end+1} = line;
            if numel(app.LogLines) > 500, app.LogLines = app.LogLines(end-499:end); end
            try, app.Status.Text = msg; catch, end %#ok<NOCOM>
            app.refresh('log');
        end

        function fail(app,ME,ttl)
            if nargin < 3, ttl = 'Error'; end
            msg = ME.message;
            if isempty(msg), msg = 'Unknown error.'; end
            app.log(['ERROR: ' msg]);
            try
                uialert(app.Fig,msg,ttl,'Icon','error');
            catch
            end
        end

        function warn(app,msg,ttl)
            if nargin < 3, ttl = 'Note'; end
            app.log(msg);
            try, uialert(app.Fig,msg,ttl,'Icon','warning'); catch, end %#ok<NOCOM>
        end

        function d = busy(app,ttl,msg,cancelable)
            if nargin < 4, cancelable = true; end
            d = uiprogressdlg(app.Fig,'Title',ttl,'Message',msg,'Cancelable',cancelable,'Value',0);
        end

        function addHook(app,fcn)
            app.Hooks{end+1} = fcn;
        end

        function refresh(app,what)
            for i = 1:numel(app.Hooks)
                try
                    app.Hooks{i}(what);
                catch ME
                    if ~strcmp(what,'log')
                        try, app.Status.Text = ['Refresh error: ' ME.message]; catch, end %#ok<NOCOM>
                    end
                end
            end
        end

        function selectTab(app,title)
            k = find(strcmp({app.Tabs.Children.Title},title),1);
            if ~isempty(k), app.Tabs.SelectedTab = app.Tabs.Children(k); end
        end

        % ---------------- settings ----------------
        function loadSettings(app)
            try
                f = fullfile(prefdir,'D3DToolbox_settings.mat');
                if exist(f,'file')
                    s = load(f,'Set'); fn = fieldnames(s.Set);
                    for i = 1:numel(fn)
                        if isfield(app.Set,fn{i}), app.Set.(fn{i}) = s.Set.(fn{i}); end
                    end
                end
            catch
            end
            app.Set.modelTZ = NaN;           % always taken from the file on start
        end

        function saveSettings(app)
            try
                Set = app.Set; %#ok<PROPLC,NASGU>
                save(fullfile(prefdir,'D3DToolbox_settings.mat'),'Set');
            catch
            end
        end

        function close(app)
            app.saveSettings();
            try
                app.Map = []; app.His = []; app.Dro = [];
            catch
            end
            delete(app.Fig);
        end
    end

    methods (Static)
        function f = manualFile()
            nm = 'GeoD3P_User_Manual.pdf';
            c = {fullfile(fileparts(mfilename('fullpath')),'docs',nm)};
            if isdeployed
                c{end+1} = fullfile(ctfroot,'docs',nm);
                c{end+1} = fullfile(ctfroot,'D3DToolbox','docs',nm);
            end
            f = '';
            for i = 1:numel(c)
                if exist(c{i},'file'), f = c{i}; return; end
            end
            if isdeployed
                d = dir(fullfile(ctfroot,'**',nm));
                if ~isempty(d), f = fullfile(d(1).folder,d(1).name); end
            end
        end

        function s = defaultSettings()
            s = struct('dispTZ',0,'dispTZName','UTC','modelTZ',NaN,'spinupH',0, ...
                'utmZone',48,'utmSouth',true,'cartIsUTM',true, ...
                'cacheDir',fullfile(tempdir,'D3DToolbox_tiles'),'customUrl','','customAttrib','', ...
                'timeFmt','yyyy-mm-dd HH:MM','fontSize',10,'lastDir','');
        end
    end
end
