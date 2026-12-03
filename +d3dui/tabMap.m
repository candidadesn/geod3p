function tabMap(app,tab)
%TABMAP  Map & animation of trim results: colour field, vectors, basemap,
%   overlays, colour-bar control, synchronised water-level panel, export.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

% ---------------- data ----------------
g = d3dui.section(C,'Data',[22 22 22]);
d3dui.lbl(g,1,1,'Variable');
ddVar = d3dui.dd(g,1,2,{'(load a trim file)'},[],@varChanged);
d3dui.lbl(g,2,1,'Layer');
ddLay = d3dui.dd(g,2,2,{'Surface','Bottom','Depth average','Layer K'},[],@layChanged);
d3dui.lbl(g,3,1,'Layer K');
spK = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off','ValueChangedFcn',@(~,~)redraw());
d3dui.at(spK,3,2);

% ---------------- display ----------------
g = d3dui.section(C,'Display',[22 22 22]);
d3dui.lbl(g,1,1,'Show');
ddShow = d3dui.dd(g,1,2,{'Colour','Vectors','Colour + vectors'},'Colour + vectors',@(~,~)rebuild(true));
d3dui.lbl(g,2,1,'Colour style');
ddStyle = d3dui.dd(g,2,2,{'Shaded cells','Filled contours'},[],@(~,~)rebuild(false));
cbCL = d3dui.chk(g,3,1,'Contour lines',false,@(~,~)rebuild(false));
spCL = uispinner(g,'Limits',[2 50],'Value',10,'ValueDisplayFormat','%d lines','ValueChangedFcn',@(~,~)rebuild(false));
d3dui.at(spCL,3,2);

% ---------------- colour bar ----------------
g = d3dui.section(C,'Colour bar',[22 22 22 22 22 22 22 22 22]);
d3dui.lbl(g,1,1,'Limits');
ddClim = d3dui.dd(g,1,2,{'Auto (each frame)','Auto (fixed over period)','Manual'},[],@climModeChanged);
d3dui.lbl(g,2,1,'Minimum');
nfMin = d3dui.num(g,2,2,0,@limChanged);
d3dui.lbl(g,3,1,'Maximum');
nfMax = d3dui.num(g,3,2,1,@limChanged);
cbSym = d3dui.chk(g,4,1,'Symmetric',false,@(~,~)redraw());
d3dui.btn(g,4,2,'Compute from period',@(~,~)computeClim(true));
d3dui.lbl(g,5,1,'Colour map');
ddCmap = d3dui.dd(g,5,2,d3d.cmap(),'turbo',@(~,~)rebuild(false));
d3dui.lbl(g,6,1,'Levels (0 = smooth)');
spLev = uispinner(g,'Limits',[0 64],'Value',0,'ValueChangedFcn',@(~,~)rebuild(false));
d3dui.at(spLev,6,2);
d3dui.lbl(g,7,1,'Label');
efCbl = uieditfield(g,'text','Value','','ValueChangedFcn',@(~,~)rebuild(false),'Placeholder','automatic');
d3dui.at(efCbl,7,2);
d3dui.lbl(g,8,1,'Position');
ddCbl = d3dui.dd(g,8,2,{'eastoutside','southoutside','westoutside','northoutside','east','south'},[],@(~,~)rebuild(false));
d3dui.lbl(g,9,1,'Field opacity');
spAlpha = uispinner(g,'Limits',[0.1 1],'Step',0.1,'Value',1,'ValueChangedFcn',@(~,~)rebuild(false));
d3dui.at(spAlpha,9,2);

% ---------------- vectors ----------------
g = d3dui.section(C,'Vectors (quiver)',[22 22 22 22 22 22 22 22 22]);
d3dui.lbl(g,1,1,'Spacing mode');
ddQm = d3dui.dd(g,1,2,{'Every n cells','Number of arrows across map','Regular spacing (map units)'},[],@qChanged);
d3dui.lbl(g,2,1,'Every n cells (N, M)');
gq = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',4); d3dui.at(gq,2,2);
spQN = uispinner(gq,'Limits',[1 500],'Value',5,'ValueChangedFcn',@qChanged);
spQM = uispinner(gq,'Limits',[1 500],'Value',5,'ValueChangedFcn',@qChanged);
d3dui.lbl(g,3,1,'Arrows across map');
spQC = uispinner(g,'Limits',[3 300],'Value',35,'ValueChangedFcn',@qChanged); d3dui.at(spQC,3,2);
lblQS = d3dui.lbl(g,4,1,'Spacing (deg)');
nfQS = d3dui.num(g,4,2,0,@qChanged,'Limits',[0 Inf]);
d3dui.lbl(g,5,1,'Reference (m/s)');
nfQR = d3dui.num(g,5,2,0,@qChanged,'Limits',[0 Inf],'Tooltip','0 = automatic (rounded 95th percentile speed)');
d3dui.lbl(g,6,1,'Length factor');
nfQF = d3dui.num(g,6,2,1,@qChanged,'Limits',[0.05 50]);
d3dui.lbl(g,7,1,'Hide below (m/s)');
nfQmin = d3dui.num(g,7,2,0,@(~,~)redraw(),'Limits',[0 Inf]);
d3dui.lbl(g,8,1,'Colour / width');
gq2 = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',4,'ColumnWidth',{'1x',70}); d3dui.at(gq2,8,2);
qCols = {'Black',[0 0 0];'White',[1 1 1];'Dark grey',[0.3 0.3 0.3];'Blue',[0 0.2 0.8];'Red',[0.85 0 0];'Magenta',[0.8 0 0.8]};
ddQc = uidropdown(gq2,'Items',qCols(:,1)','ValueChangedFcn',@(~,~)rebuild(false));
spQW = uispinner(gq2,'Limits',[0.2 4],'Step',0.1,'Value',0.7,'ValueChangedFcn',@(~,~)rebuild(false));
d3dui.lbl(g,9,1,'Head size');
spQH = uispinner(g,'Limits',[0 3],'Step',0.1,'Value',0.5,'ValueChangedFcn',@(~,~)rebuild(false));
d3dui.at(spQH,9,2);

% ---------------- basemap ----------------
g = d3dui.section(C,'Basemap & land',[22 22 26 22 22]);
d3dui.lbl(g,1,1,'Basemap');
ddBase = d3dui.dd(g,1,2,app.basemapNames(),'None',@(~,~)loadBase(false));
d3dui.lbl(g,2,1,'Detail level');
spZoom = uispinner(g,'Limits',[-3 3],'Value',0,'ValueDisplayFormat','%+d','ValueChangedFcn',@(~,~)loadBase(false));
d3dui.at(spZoom,2,2);
d3dui.btn(g,3,[1 2],'Reload basemap for current view (zoomed)',@(~,~)loadBase(true));
d3dui.lbl(g,4,1,'Inactive cells');
lCols = {'Sand',[0.86 0.84 0.78];'Light grey',[0.85 0.85 0.85];'Dark grey',[0.45 0.45 0.45];'White',[1 1 1];'Transparent',[]};
ddLand = d3dui.dd(g,4,2,lCols(:,1)','Sand',@(~,~)rebuild(false));
lblBase = d3dui.lbl(g,5,[1 2],'','FontColor',[0.4 0.4 0.4],'FontSize',9);

% ---------------- overlays ----------------
g = d3dui.section(C,'Overlays & map elements',[22 22 22 22 22 22 22 22]);
cbSt = d3dui.chk(g,1,1,'History stations',true,@(~,~)rebuild(false));
cbDr = d3dui.chk(g,1,2,'Drogue release',false,@(~,~)rebuild(false));
cbPt = d3dui.chk(g,2,1,'Extraction points',true,@(~,~)rebuild(false));
cbOb = d3dui.chk(g,2,2,'Observation stations',true,@(~,~)rebuild(false));
cbLab = d3dui.chk(g,3,1,'Labels',true,@(~,~)rebuild(false));
cbLeg = d3dui.chk(g,3,2,'Legend',true,@(~,~)rebuild(false));
cbNorth = d3dui.chk(g,4,1,'North arrow',true,@(~,~)rebuild(false));
cbScale = d3dui.chk(g,4,2,'Scale bar',true,@(~,~)rebuild(false));
cbGrid = d3dui.chk(g,5,1,'Grid lines',false,@(~,~)rebuild(false));
d3dui.lbl(g,6,1,'Legend position');
ddLegL = d3dui.dd(g,6,2,{'northwest','northeast','southwest','southeast','eastoutside','southoutside'},[],@(~,~)rebuild(false));
d3dui.lbl(g,7,1,'Title');
efTitle = uieditfield(g,'text','Value','{var} | {time}','ValueChangedFcn',@(~,~)redraw(), ...
    'Tooltip','Tokens: {var} {time} {layer} {file}');
d3dui.at(efTitle,7,2);
d3dui.lbl(g,8,1,'Font size');
spFont = uispinner(g,'Limits',[6 24],'Value',10,'ValueChangedFcn',@(~,~)rebuild(false));
d3dui.at(spFont,8,2);

% ---------------- observation points: names & visibility ----------------
g = d3dui.section(C,'Observation points (rename / show)',[170 26 34]);
tblSt = uitable(g,'ColumnName',{'Type','Original','Display name','Show'},'RowName',{}, ...
    'ColumnEditable',[false false true true],'ColumnFormat',{'char','char','char','logical'}, ...
    'ColumnWidth',{62,80,'auto',42},'CellEditCallback',@labelEdited);
d3dui.at(tblSt,1,[1 2]);
d3dui.btn(g,2,1,'Show all',@(~,~)showAll(true));
d3dui.btn(g,2,2,'Hide all',@(~,~)showAll(false));
d3dui.lbl(g,3,[1 2],['Edit "Display name" to rename a station on maps, legends and lists; untick ' ...
    '"Show" to hide it. Saved in the run folder (D3DToolbox_labels.mat).'],'WordWrap','on', ...
    'FontSize',9,'FontColor',[0.4 0.4 0.4]);

% ---------------- tide panel ----------------
g = d3dui.section(C,'Water-level panel (synchronised)',[22 22]);
cbTide = d3dui.chk(g,1,[1 2],'Show water level below the map',false,@tideToggle);
d3dui.lbl(g,2,1,'Source');
ddTide = d3dui.dd(g,2,2,{'Clicked point'},[],@(~,~)tideDraw(true));

% ---------------- export ----------------
g = d3dui.section(C,'Export figure / animation',[22 22 22 28 18 22 22 22 18 22 22 28]);
d3dui.lbl(g,1,1,'Figure format');
ddFig = d3dui.dd(g,1,2,{'PNG','JPEG','TIFF','PDF (vector)'},[]);
d3dui.lbl(g,2,1,'Size (px)');
gs = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',4); d3dui.at(gs,2,2);
nfW = uieditfield(gs,'numeric','Value',1600,'Limits',[300 8000],'ValueDisplayFormat','W %d');
nfH = uieditfield(gs,'numeric','Value',1000,'Limits',[200 8000],'ValueDisplayFormat','H %d');
d3dui.lbl(g,3,1,'Resolution (dpi)');
nfDpi = d3dui.num(g,3,2,150,[],'Limits',[50 600]);
d3dui.btn(g,4,[1 2],'Export current figure ...',@exportFigure);
d3dui.lbl(g,5,[1 2],'Animation period','FontWeight','bold');
TR = d3dui.TimeRange(app,g,6,false);
d3dui.lbl(g,10,1,'Animation format');
ddAni = d3dui.dd(g,10,2,{'MP4 video','Animated GIF'},[]);
d3dui.lbl(g,11,1,'Frames per second');
nfFps = d3dui.num(g,11,2,6,[],'Limits',[1 60]);
d3dui.btn(g,12,[1 2],'Export animation ...',@exportAnim);

% ---------------- right: map + controls ----------------
R = uigridlayout(G,[4 1],'RowHeight',{'1x',0,34,24},'Padding',[0 0 0 0],'RowSpacing',4);
R.Layout.Row = 1; R.Layout.Column = 2;
ax = uiaxes(R); ax.Layout.Row = 1;
title(ax,'Load a trim file in the Project tab');
app.MapAxes = ax;
axT = uiaxes(R); axT.Layout.Row = 2; axT.Visible = 'off';
T = uigridlayout(R,[1 8],'ColumnWidth',{34,'1x',34,70,60,230,100,0},'Padding',[0 0 0 0],'ColumnSpacing',4);
T.Layout.Row = 3;
uibutton(T,'push','Text',char(9664),'ButtonPushedFcn',@(~,~)step(-1),'Tooltip','Previous step');
sld = uislider(T,'Limits',[1 2],'Value',1,'MajorTicks',[],'MinorTicks',[],'ValueChangedFcn',@sliderMoved);
uibutton(T,'push','Text',char(9654),'ButtonPushedFcn',@(~,~)step(1),'Tooltip','Next step');
btPlay = uibutton(T,'state','Text','Play','ValueChangedFcn',@play,'Tooltip','Play the animation period');
spFps = uispinner(T,'Limits',[1 30],'Value',4,'ValueDisplayFormat','%d fps');
lblTime = uilabel(T,'Text','','FontWeight','bold','HorizontalAlignment','center');
btPick = uibutton(T,'state','Text','Pick point','ValueChangedFcn',@pickMode, ...
    'Tooltip','Click on the map to read values and select a point');
I = uigridlayout(R,[1 2],'ColumnWidth',{'1x',190},'Padding',[0 0 0 0]); I.Layout.Row = 4;
lblInfo = uilabel(I,'Text','Tip: use "Pick point" and click on the map to read values.','FontColor',[0.3 0.3 0.3]);
btAddPt = uibutton(I,'push','Text','Add to extraction points','Enable','off','ButtonPushedFcn',@addPoint);

% ---------------- state ----------------
V = [];            % d3d.MapView
B = [];            % basemap
t = 1;
ids = {}; labs = {}; units = {};
click = [];        % struct n,m,x,y
hClick = [];
tideS = struct('key','','x',[],'y',[],'M',[]);
hTideCur = [];
busyDraw = false;

TR.onChange = [];
app.addHook(@hook);

% =====================================================================
    function hook(what)
        switch what
            case 'models'
                M = app.Map;
                B = []; click = []; tideS.key = '';
                if isempty(M)
                    ddVar.ItemsData = {}; ddVar.Items = {'(load a trim file)'}; V = []; cla(ax); TR.setModel([]); return
                end
                [ids,labs,units] = M.products();
                ddVar.ItemsData = {}; ddVar.Items = labs; ddVar.ItemsData = ids;
                k = find(strcmp(ids,'speed'),1); if isempty(k), k = 1; end
                ddVar.Value = ids{k};
                spK.Limits = [1 max(M.kmax,1)+(M.kmax==1)]; spK.Value = 1;
                ddLay.Enable = matlab.lang.OnOffSwitchState(M.kmax > 1);
                n = M.nt();
                if n > 1
                    sld.Limits = [1 n]; sld.Enable = 'on';
                else
                    sld.Limits = [1 2]; sld.Enable = 'off';
                end
                t = app.spinIndex(M); sld.Value = t;
                TR.setModel(M);
                if M.spherical, lblQS.Text = 'Spacing (deg)'; else, lblQS.Text = 'Spacing (m)'; end
                nfQS.Value = round(5*M.cellSize,6);
                applyVarDefaults();
                tideItems(); fillLabels();
                rebuild(true);
            case 'time'
                if ~isempty(app.Map), TR.setModel(app.Map,true); drawFrame(); end
            case {'points','labels'}
                tideItems(); fillLabels();
                if ~isempty(V), rebuild(false); end
            case {'obs','crs'}
                fillLabels();
                if ~isempty(V), rebuild(false); end
        end
    end

    function fillLabels()
        D = cell(0,4); R0 = cell(0,2);
        if ~isempty(app.His)
            for k = 1:numel(app.His.stations)
                D(end+1,:) = {'trih',app.His.stations{k},app.hisName(k),logical(app.HisShow(k))}; %#ok<AGROW>
                R0(end+1,:) = {'his',k}; %#ok<AGROW>
            end
        end
        if ~isempty(app.Obs)
            for k = 1:numel(app.Obs.stations)
                D(end+1,:) = {'observed',app.Obs.stations{k},app.ObsAlias{k},logical(app.ObsShow(k))}; %#ok<AGROW>
                R0(end+1,:) = {'obs',k}; %#ok<AGROW>
            end
        end
        for k = 1:numel(app.Points)
            D(end+1,:) = {'point',app.Points(k).name,app.Points(k).name,~ismember(app.Points(k).name,app.PtHidden)}; %#ok<AGROW>
            R0(end+1,:) = {'pt',k}; %#ok<AGROW>
        end
        tblSt.Data = D; tblSt.UserData = R0;
    end

    function labelEdited(~,e)
        r = e.Indices(1); c = e.Indices(2); R0 = tblSt.UserData;
        if r > size(R0,1), return; end
        kind = R0{r,1}; k = R0{r,2}; v = e.NewData;
        try
            if c == 3
                v = strtrim(char(v));
                if isempty(v), error('The name cannot be empty.'); end
                switch kind
                    case 'his', app.HisAlias{k} = v;
                    case 'obs', app.ObsAlias{k} = v;
                    otherwise
                        v = matlab.lang.makeValidName(v);
                        old = app.Points(k).name; app.Points(k).name = v;
                        app.PtHidden(strcmp(app.PtHidden,old)) = {v};
                end
            elseif c == 4
                v = logical(v);
                switch kind
                    case 'his', app.HisShow(k) = v;
                    case 'obs', app.ObsShow(k) = v;
                    otherwise
                        nm = app.Points(k).name;
                        if v, app.PtHidden(strcmp(app.PtHidden,nm)) = []; elseif ~ismember(nm,app.PtHidden), app.PtHidden{end+1} = nm; end
                end
            end
            app.saveLabels();
        catch ME
            app.fail(ME,'Observation points');
        end
        app.refresh('labels');
    end

    function showAll(v)
        if ~isempty(app.His), app.HisShow(:) = v; end
        if ~isempty(app.Obs), app.ObsShow(:) = v; end
        if v, app.PtHidden = {}; elseif ~isempty(app.Points), app.PtHidden = {app.Points.name}; end
        app.saveLabels(); app.refresh('labels');
    end

    function applyVarDefaults()
        id = ddVar.Value;
        switch id
            case 'dir', ddCmap.Value = 'hsv (cyclic, direction)'; ddClim.Value = 'Manual'; nfMin.Value = 0; nfMax.Value = 360;
            case 'depth', ddCmap.Value = 'Deep (bathymetry)'; ddClim.Value = 'Auto (each frame)';
            case {'u','v'}, ddCmap.Value = 'Blue-White-Red (diverging)'; ddClim.Value = 'Auto (each frame)'; cbSym.Value = true;
            case 'eta', ddCmap.Value = 'Blue-White-Red (diverging)'; ddClim.Value = 'Auto (each frame)'; cbSym.Value = false;
            case 'speed', ddCmap.Value = 'turbo'; ddClim.Value = 'Auto (each frame)'; cbSym.Value = false;
            otherwise, ddCmap.Value = 'turbo'; ddClim.Value = 'Auto (each frame)'; cbSym.Value = false;
        end
        set([nfMin nfMax],'Enable',matlab.lang.OnOffSwitchState(~strcmp(ddClim.Value,'Auto (each frame)')));
    end

    function varChanged(~,~)
        applyVarDefaults();
        if strcmp(ddClim.Value,'Auto (fixed over period)'), computeClim(false); end
        rebuild(false);
    end

    function layChanged(~,~)
        spK.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
        if ~isempty(V), V.resetVectorScale(); end
        redraw();
    end

    function climModeChanged(~,~)
        set([nfMin nfMax],'Enable',matlab.lang.OnOffSwitchState(~strcmp(ddClim.Value,'Auto (each frame)')));
        if strcmp(ddClim.Value,'Auto (fixed over period)'), computeClim(false); end
        rebuild(false);
    end

    function limChanged(~,~)
        if nfMax.Value <= nfMin.Value
            nfMax.BackgroundColor = [1 0.85 0.85]; app.log('Colour bar: maximum must be larger than minimum.');
            return
        end
        nfMax.BackgroundColor = [1 1 1];
        if strcmp(ddClim.Value,'Auto (each frame)'), ddClim.Value = 'Manual'; end
        redraw();
    end

    function qChanged(~,~)
        if ~isempty(V), V.resetVectorScale(); end
        rebuild(false);
    end

    function lay = layerNo()
        lay = find(strcmp(ddLay.Items,ddLay.Value));
    end

    % ------------------------------------------------------------------
    function o = options()
        M = app.Map;
        id = ddVar.Value; k = find(strcmp(ids,id),1);
        u = ''; lab = id; if ~isempty(k), u = units{k}; lab = labs{k}; end
        cbl = efCbl.Value; if isempty(cbl), cbl = sprintf('%s (%s)',lab,u); end
        lc = lCols{strcmp(lCols(:,1),ddLand.Value),2};
        o = struct();
        o.showColor = contains(ddShow.Value,'Colour');
        o.showVec = contains(ddShow.Value,'ectors');
        o.colorStyle = ddStyle.Value; o.showCLines = cbCL.Value; o.nCLines = spCL.Value;
        o.cmap = ddCmap.Value; o.nlev = spLev.Value; o.climMode = ddClim.Value;
        o.clim = [nfMin.Value nfMax.Value]; o.symmetric = cbSym.Value;
        o.cbLoc = ddCbl.Value; o.cbLabel = cbl; o.alpha = spAlpha.Value;
        o.qMode = ddQm.Value; o.qN = spQN.Value; o.qM = spQM.Value; o.qCount = spQC.Value;
        o.qSpacing = nfQS.Value; o.qRef = nfQR.Value; o.qScale = nfQF.Value; o.qMin = nfQmin.Value;
        o.qColor = qCols{strcmp(qCols(:,1),ddQc.Value),2}; o.qWidth = spQW.Value; o.qHead = spQH.Value;
        o.landMask = ~isempty(lc); if isempty(lc), lc = [1 1 1]; end
        o.landColor = lc; o.grid = cbGrid.Value; o.north = cbNorth.Value; o.scaleBar = cbScale.Value;
        o.legend = cbLeg.Value; o.legendLoc = ddLegL.Value; o.showLabels = cbLab.Value;
        o.fontSize = spFont.Value;
        o.overlays = overlays(M);
    end

    function ov = overlays(M)
        ov = app.stationOverlays(M);
        keep = true(1,numel(ov));
        for i = 1:numel(ov)
            switch ov(i).name
                case 'History stations', keep(i) = cbSt.Value;
                case 'Observations', keep(i) = cbOb.Value;
                case 'Extraction points', keep(i) = cbPt.Value;
            end
        end
        ov = ov(keep);
        if cbDr.Value && ~isempty(app.Dro)
            try
                A = reshape(double(app.Dro.read('XYDRO',1)),2,[]);
                ov(end+1) = struct('name','Drogue release','x',A(1,:),'y',A(2,:),'marker','o', ...
                    'color',[1 0.3 0.3],'labels',{app.Dro.drogues},'line',false);
            catch
            end
        end
    end

    function [x,y] = toModel(M,x,y,isGeo)
        if isGeo && ~M.spherical && app.Set.cartIsUTM
            [x,y] = d3d.ll2utm(x,y,app.Set.utmZone,app.Set.utmSouth);
        end
    end

    function rebuild(resetVec)
        M = app.Map;
        if isempty(M), return; end
        try
            refU = NaN; if ~isempty(V) && ~resetVec, refU = V.refU; end
            V = d3d.MapView(ax,M,options());
            V.refU = refU; V.base = B;
            V.build();
            hClick = [];
            drawFrame();
        catch ME
            app.fail(ME,'Map');
        end
    end

    function redraw()
        if isempty(V), rebuild(false); return; end
        V.opt.clim = [nfMin.Value nfMax.Value]; V.opt.symmetric = cbSym.Value;
        V.opt.climMode = ddClim.Value; V.opt.qMin = nfQmin.Value; V.opt.qRef = nfQR.Value;
        drawFrame();
    end

    function drawFrame()
        if ~isvalid(app.Fig), return; end
        M = app.Map;
        if isempty(M) || isempty(V) || busyDraw, return; end
        busyDraw = true; c = onCleanup(@() setBusy(false)); %#ok<NASGU>
        try
            [F,U,W] = frameData(t);
            V.update(F,U,W,titleText(t));
            lblTime.Text = [app.tstr1(M,t) ' ' app.tzLabel()];
            sld.Value = min(max(t,sld.Limits(1)),sld.Limits(2));
            if ~isempty(click) && ~isempty(F)
                showClick();
            end
            tideCursor();
        catch ME
            app.fail(ME,'Map');
        end
    end

    function setBusy(v), busyDraw = v; end

    function [F,U,W] = frameData(ti)
        M = app.Map; lay = layerNo(); K = spK.Value;
        F = []; U = []; W = [];
        if contains(ddShow.Value,'Colour'), F = M.field(ddVar.Value,ti,lay,K); end
        if contains(ddShow.Value,'ectors') && any(strcmp(ids,'u'))
            [U,W] = M.uv(ti,lay,K);
        end
    end

    function s = titleText(ti)
        M = app.Map;
        k = find(strcmp(ids,ddVar.Value),1); lab = ddVar.Value; if ~isempty(k), lab = labs{k}; end
        lay = ddLay.Value; if strcmp(lay,'Layer K'), lay = sprintf('layer %d',spK.Value); end
        s = efTitle.Value;
        s = strrep(s,'{var}',lab);
        s = strrep(s,'{time}',[app.tstr1(M,ti) ' ' app.tzLabel()]);
        s = strrep(s,'{layer}',lay);
        s = strrep(s,'{file}',M.name);
    end

    function sliderMoved(~,~)
        t = round(sld.Value); drawFrame();
    end

    function step(d)
        M = app.Map; if isempty(M), return; end
        t = min(max(t + d,1),M.nt()); drawFrame();
    end

    function play(~,~)
        M = app.Map;
        if isempty(M) || ~btPlay.Value, btPlay.Text = 'Play'; return; end
        btPlay.Text = 'Stop';
        try
            ii = TR.idx();
        catch
            ii = 1:M.nt();
        end
        k = find(ii >= t,1); if isempty(k), k = 1; end
        try
            while isvalid(app.Fig) && isvalid(btPlay) && btPlay.Value
                tic0 = tic;
                t = ii(k); drawFrame(); drawnow;
                k = k + 1; if k > numel(ii), k = 1; end
                pause(max(0.01,1/spFps.Value - toc(tic0)));
            end
        catch
            % window closed while playing
        end
        try, if isvalid(btPlay), btPlay.Text = 'Play'; btPlay.Value = false; end, catch, end %#ok<NOCOM>
    end

    % ------------------------------------------------------------------
    function computeClim(verbose)
        M = app.Map; if isempty(M), return; end
        try
            ii = TR.idx();
        catch
            ii = 1:M.nt();
        end
        ii = ii(unique(round(linspace(1,numel(ii),min(numel(ii),40)))));
        lo = Inf; hi = -Inf;
        d = app.busy('Colour limits','Scanning the period ...');
        c = onCleanup(@() delete(d));
        for j = 1:numel(ii)
            F = M.field(ddVar.Value,ii(j),layerNo(),spK.Value);
            lo = min(lo,min(F(:),[],'omitnan')); hi = max(hi,max(F(:),[],'omitnan'));
            d.Value = j/numel(ii);
            if d.CancelRequested, break; end
        end
        if ~isfinite(lo) || ~isfinite(hi), return; end
        if cbSym.Value, m = max(abs([lo hi])); lo = -m; hi = m; end
        nfMin.Value = round(lo,4,'significant'); nfMax.Value = round(hi,4,'significant');
        if nfMax.Value <= nfMin.Value, nfMax.Value = nfMin.Value + 1e-3; end
        if strcmp(ddClim.Value,'Auto (each frame)'), ddClim.Value = 'Auto (fixed over period)'; end
        set([nfMin nfMax],'Enable','on');
        if verbose
            app.log(sprintf('Colour limits from %d sampled steps: %g to %g.',numel(ii),nfMin.Value,nfMax.Value));
            redraw();
        end
    end

    function loadBase(currentView)
        M = app.Map; if isempty(M), return; end
        name = ddBase.Value;
        if strcmp(name,'None'), B = []; lblBase.Text = ''; rebuild(false); return; end
        if ~app.basemapAllowed(M)
            app.warn('Basemaps need geographic coordinates or a UTM projection (Project tab).');
            ddBase.Value = 'None'; return
        end
        d = app.busy('Basemap',['Downloading ' name ' tiles ...']);
        c = onCleanup(@() delete(d));
        try
            if currentView && ~isempty(V)
                xl = ax.XLim; yl = ax.YLim;
            else
                x = M.xcor(:); y = M.ycor(:);
                ext = [min(x) max(x) min(y) max(y)]; dx = diff(ext(1:2)); dy = diff(ext(3:4));
                xl = ext(1:2) + [-0.03 0.03]*dx; yl = ext(3:4) + [-0.03 0.03]*dy;
            end
            px = 1400; try, px = max(ax.InnerPosition(3),600)*1.5; catch, end %#ok<NOCOM>
            o = app.baseOpts(M,px); o.zoomOffset = spZoom.Value;
            o.progress = @(f) setfield(d,'Value',min(f,1)); %#ok<SFLD>
            Bn = d3d.basemap(name,xl,yl,o);
            if ~Bn.ok
                app.warn(Bn.msg,'Basemap'); lblBase.Text = Bn.msg; return
            end
            B = Bn;
            lblBase.Text = sprintf('Zoom level %d. %s',B.zoom,B.msg);
            app.log(sprintf('Basemap "%s" loaded (zoom %d).',name,B.zoom));
            lim = []; if currentView && ~isempty(V), lim = {ax.XLim, ax.YLim}; end
            rebuild(false);
            if ~isempty(lim), ax.XLim = lim{1}; ax.YLim = lim{2}; end
        catch ME
            app.fail(ME,'Basemap');
        end
    end

    % ------------------------------------------------------------------
    function pickMode(~,~)
        if btPick.Value
            try, disableDefaultInteractivity(ax); catch, end %#ok<NOCOM>
            ax.ButtonDownFcn = @onClick;
            app.log('Click on the map to read values. Press "Pick point" again to finish.');
        else
            ax.ButtonDownFcn = '';
            try, enableDefaultInteractivity(ax); catch, end %#ok<NOCOM>
        end
    end

    function onClick(~,evt)
        M = app.Map; if isempty(M), return; end
        try
            p = evt.IntersectionPoint;
        catch
            p = ax.CurrentPoint(1,:);
        end
        [n,m,d] = M.nearestCell(p(1),p(2));
        click = struct('n',n,'m',m,'x',M.xz(n,m),'y',M.yz(n,m),'d',d);
        showClick();
        btAddPt.Enable = 'on';
        if cbTide.Value && strcmp(ddTide.Value,'Clicked point'), tideDraw(true); end
    end

    function showClick()
        M = app.Map;
        if isempty(click), return; end
        if ~isempty(hClick) && isvalid(hClick), delete(hClick); end
        hClick = plot(ax,click.x,click.y,'p','MarkerSize',14,'MarkerFaceColor','y','MarkerEdgeColor','k','HitTest','off');
        k = find(strcmp(ids,ddVar.Value),1);
        val = NaN; u = '';
        if ~isempty(V) && ~isempty(V.lastF), val = V.lastF(click.n,click.m); end
        if ~isempty(k), u = units{k}; end
        du = 'km'; if ~M.spherical, du = 'm'; end
        s = sprintf('Cell N=%d, M=%d | x=%.5f, y=%.5f | %s = %.4g %s | depth %.2f m | distance to click %.3g %s', ...
            click.n,click.m,click.x,click.y,ddVar.Value,val,u,M.dps0(click.n,click.m),click.d,du);
        try
            [U,W] = M.uv(t,layerNo(),spK.Value);
            s = sprintf('%s | current %.3f m/s towards %.0f%s',s,hypot(U(click.n,click.m),W(click.n,click.m)), ...
                mod(atan2(U(click.n,click.m),W(click.n,click.m))*180/pi,360),char(176));
        catch
        end
        lblInfo.Text = s;
    end

    function addPoint(~,~)
        if isempty(click), return; end
        nm = sprintf('P%02d',numel(app.Points)+1);
        app.Points(end+1) = struct('name',nm,'x',click.x,'y',click.y,'n',click.n,'m',click.m,'dist',0);
        app.log(sprintf('Point %s (N=%d, M=%d) added to the extraction points.',nm,click.n,click.m));
        app.refresh('points');
    end

    % ------------------------------------------------------------------
    function tideItems()
        it = {'Clicked point'};
        if ~isempty(app.His)
            it = [it arrayfun(@(k) sprintf('Station: %d. %s',k,app.hisName(k)),1:numel(app.His.stations),'UniformOutput',false)];
        end
        if ~isempty(app.Points), it = [it strcat('Point: ',{app.Points.name})]; end
        v = ddTide.Value; ddTide.Items = it;
        if any(strcmp(it,v)), ddTide.Value = v; end
    end

    function tideToggle(~,~)
        if cbTide.Value
            R.RowHeight{2} = 170; axT.Visible = 'on'; tideDraw(true);
        else
            R.RowHeight{2} = 0; axT.Visible = 'off';
        end
    end

    function [x,y,lab,Ms] = tideData()
        x = []; y = []; lab = ''; Ms = app.Map;
        src = ddTide.Value;
        if strncmp(src,'Station: ',9)
            k = sscanf(src(10:end),'%d',1);
            key = ['S' num2str(k)];
            Ms = app.His;
            if ~strcmp(tideS.key,key)
                d = app.busy('Water level','Reading station series ...');
                c = onCleanup(@() delete(d));
                S = app.His.stationSeries(k,{'eta'},1:app.His.nt(),1,1,@(f) cbk(d,f));
                tideS = struct('key',key,'x',S.time,'y',S.eta,'M',app.His);
            end
            lab = src;
        else
            if strncmp(src,'Point: ',7)
                k = find(strcmp({app.Points.name},src(8:end)),1);
                n = app.Points(k).n; m = app.Points(k).m; lab = src;
            elseif ~isempty(click)
                n = click.n; m = click.m; lab = sprintf('Cell (%d,%d)',n,m);
            else
                tideS.key = ''; tideS.x = []; tideS.y = [];
                return
            end
            key = sprintf('C%d_%d',n,m);
            if ~strcmp(tideS.key,key)
                d = app.busy('Water level','Reading water level at the point ...');
                c = onCleanup(@() delete(d));
                S = app.Map.pointSeries(n,m,{'eta'},1:app.Map.nt(),1,1,@(f) cbk(d,f));
                tideS = struct('key',key,'x',S.time,'y',S.eta,'M',app.Map);
            end
        end
        x = tideS.x; y = tideS.y; Ms = tideS.M;
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function tideDraw(~)
        if ~cbTide.Value || isempty(app.Map), return; end
        try
            [x,y,lab,Ms] = tideData();
            cla(axT); hold(axT,'on');
            hTideCur = [];
            if isempty(x)
                title(axT,'Pick a point on the map (Pick point) or choose a station / point as source','FontWeight','normal');
                return
            end
            plot(axT,app.dt(Ms,x),y,'-','Color',[0 0.3 0.7],'LineWidth',1);
            ylabel(axT,'Water level (m)'); grid(axT,'on'); box(axT,'on');
            title(axT,[lab ' - water level'],'FontWeight','normal','Interpreter','none');
            axT.XLim = app.dt(Ms,[x(1) x(end)]);
            hTideCur = [];
            tideCursor();
        catch ME
            app.fail(ME,'Water-level panel');
        end
    end

    function tideCursor()
        if ~cbTide.Value || isempty(app.Map) || ~strcmp(axT.Visible,'on') || isempty(tideS.x), return; end
        tc = app.dt(app.Map,app.Map.time(t));
        if isempty(hTideCur) || ~isvalid(hTideCur)
            hTideCur = xline(axT,tc,'r-','LineWidth',1.5);
        else
            hTideCur.Value = tc;
        end
    end

    % ------------------------------------------------------------------
    function [f2,V2,a2] = offscreen(W,H)
        M = app.Map;
        f2 = figure('Visible','off','Color','w','Units','pixels','Position',[20 20 W H], ...
            'InvertHardcopy','off','MenuBar','none','ToolBar','none');
        withT = cbTide.Value && ~isempty(tideS.x);
        if withT
            a1 = axes(f2,'Position',[0.08 0.34 0.82 0.60]);
            a2 = axes(f2,'Position',[0.08 0.07 0.82 0.18]);
        else
            a1 = axes(f2,'Position',[0.08 0.08 0.82 0.85]); a2 = [];
        end
        V2 = d3d.MapView(a1,M,V.opt); V2.base = B; V2.refU = V.refU;
        V2.build();
        a1.XLim = ax.XLim; a1.YLim = ax.YLim;
        if withT
            plot(a2,app.dt(tideS.M,tideS.x),tideS.y,'-','Color',[0 0.3 0.7]); hold(a2,'on');
            grid(a2,'on'); ylabel(a2,'Water level (m)');
            a2.XLim = app.dt(tideS.M,[tideS.x(1) tideS.x(end)]);
            title(a2,ddTide.Value,'FontWeight','normal','Interpreter','none');
        end
    end

    function frameTo(V2,a2,ti)
        [F,U,W] = frameData(ti);
        V2.update(F,U,W,titleText(ti));
        if ~isempty(a2)
            delete(findobj(a2,'Tag','cursor'));
            xline(a2,app.dt(app.Map,app.Map.time(ti)),'r-','LineWidth',1.5,'Tag','cursor');
        end
    end

    function exportFigure(~,~)
        if isempty(V), app.warn('Nothing to export yet.'); return; end
        fm = ddFig.Value;
        ext = struct('PNG','*.png','JPEG','*.jpg','TIFF','*.tif');
        if startsWith(fm,'PDF'), e = '*.pdf'; else, e = ext.(fm); end
        [f,p] = uiputfile(e,'Save figure',fullfile(app.RunDir,['map_' ddVar.Value e(2:end)]));
        figure(app.Fig);
        if isequal(f,0), return; end
        d = app.busy('Export','Rendering figure ...',false); c = onCleanup(@() delete(d));
        try
            [f2,V2,a2] = offscreen(nfW.Value,nfH.Value);
            cf = onCleanup(@() delete(f2));
            frameTo(V2,a2,t);
            drawnow;
            if startsWith(fm,'PDF')
                exportgraphics(f2,fullfile(p,f),'ContentType','vector','BackgroundColor','white');
            else
                exportgraphics(f2,fullfile(p,f),'Resolution',nfDpi.Value,'BackgroundColor','white');
            end
            app.log(['Figure saved: ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export figure');
        end
    end

    function exportAnim(~,~)
        if isempty(V), app.warn('Nothing to export yet.'); return; end
        try
            ii = TR.idx();
        catch ME
            app.fail(ME); return
        end
        isGif = strcmp(ddAni.Value,'Animated GIF');
        if isGif, e = '*.gif'; else, e = '*.mp4'; end
        [f,p] = uiputfile(e,'Save animation',fullfile(app.RunDir,['anim_' ddVar.Value e(2:end)]));
        figure(app.Fig);
        if isequal(f,0), return; end
        file = fullfile(p,f);
        d = app.busy('Export animation',sprintf('Rendering %d frames ...',numel(ii)));
        c = onCleanup(@() delete(d));
        vw = [];
        try
            [f2,V2,a2] = offscreen(nfW.Value,nfH.Value);
            cf = onCleanup(@() delete(f2));
            if ~isGif
                vw = VideoWriter(file,'MPEG-4'); vw.FrameRate = nfFps.Value; vw.Quality = 95; open(vw);
            end
            sz0 = [];
            for j = 1:numel(ii)
                frameTo(V2,a2,ii(j)); drawnow;
                im = print(f2,'-RGBImage','-r96');
                if isempty(sz0), sz0 = 2*floor([size(im,1) size(im,2)]/2); end
                im = fitFrame(im,sz0);
                if isGif
                    [A,map] = rgb2ind(im,256,'nodither');
                    if j == 1
                        imwrite(A,map,file,'gif','LoopCount',Inf,'DelayTime',1/nfFps.Value);
                    else
                        imwrite(A,map,file,'gif','WriteMode','append','DelayTime',1/nfFps.Value);
                    end
                else
                    writeVideo(vw,im);
                end
                d.Value = j/numel(ii); d.Message = sprintf('Frame %d of %d',j,numel(ii));
                if d.CancelRequested, break; end
            end
            if ~isempty(vw), close(vw); end
            app.log(sprintf('Animation saved: %s (%d frames).',file,j));
        catch ME
            if ~isempty(vw), try, close(vw); catch, end, end %#ok<NOCOM>
            app.fail(ME,'Export animation');
        end
    end
end

function im = fitFrame(im,sz)
out = 255*ones(sz(1),sz(2),3,'uint8');
r = min(sz(1),size(im,1)); c = min(sz(2),size(im,2));
out(1:r,1:c,:) = im(1:r,1:c,:);
im = out;
end
