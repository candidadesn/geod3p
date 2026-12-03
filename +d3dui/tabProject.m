function tabProject(app,tab)
%TABPROJECT  Load run files, time zones, spin-up and coordinate settings.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

% ---- files ----
g = d3dui.section(C,'1. Model output files',[26 24 24 24 20 30]);
d3dui.btn(g,1,[1 2],'Open run folder ...',@openFolder);
d3dui.lbl(g,2,1,'Map (trim)');
ddMap = d3dui.dd(g,2,2,{'(none)'},[]);
d3dui.lbl(g,3,1,'History (trih)');
ddHis = d3dui.dd(g,3,2,{'(none)'},[]);
d3dui.lbl(g,4,1,'Drogue (trid)');
ddDro = d3dui.dd(g,4,2,{'(none)'},[]);
lblDir = d3dui.lbl(g,5,[1 2],'No folder selected.','FontColor',[0.4 0.4 0.4],'FontSize',9);
d3dui.btn(g,6,[1 2],'Load selected files',@loadSel,'FontWeight','bold', ...
    'BackgroundColor',[0.86 0.92 1]);

% ---- time zone ----
g = d3dui.section(C,'2. Time zone',[22 18 22 22 22]);
d3dui.lbl(g,1,1,'Model time zone');
spModel = uispinner(g,'Limits',[-12 14],'Step',1,'Value',0,'ValueDisplayFormat','UTC %+g h', ...
    'ValueChangedFcn',@tzChanged);
d3dui.at(spModel,1,2);
lblTZ = d3dui.lbl(g,2,[1 2],'Read from the file (TZONE). Change only if the file is wrong.', ...
    'FontColor',[0.4 0.4 0.4],'FontSize',9);
d3dui.lbl(g,3,1,'Display times in');
ddDisp = d3dui.dd(g,3,2,{'UTC','WIB (UTC+7)','WITA (UTC+8)','WIT (UTC+9)','Custom offset'},[],@tzChanged);
d3dui.lbl(g,4,1,'Custom offset');
spCust = uispinner(g,'Limits',[-12 14],'Step',0.5,'Value',0,'ValueDisplayFormat','UTC %+g h', ...
    'ValueChangedFcn',@tzChanged,'Enable','off');
d3dui.at(spCust,4,2);
d3dui.lbl(g,5,1,'Date format');
ddFmt = d3dui.dd(g,5,2,{'yyyy-mm-dd HH:MM','dd-mm-yyyy HH:MM','dd mmm yyyy HH:MM','yyyy-mm-dd HH:MM:SS'}, ...
    [],@tzChanged);

% ---- spin-up ----
g = d3dui.section(C,'3. Spin-up (excluded from analyses)',[22 22 46]);
d3dui.lbl(g,1,1,'Spin-up period');
nfSpin = d3dui.num(g,1,2,0,@spinChanged,'Limits',[0 Inf]);
d3dui.lbl(g,2,1,'Unit');
ddSpinU = d3dui.dd(g,2,2,{'hours','days'},'days',@spinChanged);
lblSpin = d3dui.lbl(g,3,[1 2],'','WordWrap','on','FontColor',[0 0.35 0]);

% ---- coordinates ----
g = d3dui.section(C,'4. Coordinates',[34 22 22 22]);
lblCrd = d3dui.lbl(g,1,[1 2],'','WordWrap','on');
d3dui.lbl(g,2,1,'Cartesian system');
ddCart = d3dui.dd(g,2,2,{'UTM (WGS 84)','Other (no basemap)'},[],@crsChanged);
d3dui.lbl(g,3,1,'UTM zone');
spZone = uispinner(g,'Limits',[1 60],'Value',app.Set.utmZone,'ValueChangedFcn',@crsChanged);
d3dui.at(spZone,3,2);
d3dui.lbl(g,4,1,'Hemisphere');
ddHemi = d3dui.dd(g,4,2,{'South','North'},[],@crsChanged);

% ---- model health check ----
g = d3dui.section(C,'5. Model health check (anomaly / blow-up)',[22 22 22 30 26 40]);
d3dui.lbl(g,1,1,'Max |water level| (m)');
nfEta = d3dui.num(g,1,2,5,[],'Limits',[0.01 Inf],'Tooltip','Values above this are treated as blow-up');
d3dui.lbl(g,2,1,'Max speed (m/s)');
nfSpd = d3dui.num(g,2,2,3,[],'Limits',[0.01 Inf]);
d3dui.lbl(g,3,1,'Courant warning');
nfCour = d3dui.num(g,3,2,10,[],'Limits',[0.1 Inf]);
d3dui.btn(g,4,[1 2],'Run health check',@runCheck,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,5,[1 2]);
btSpin = uibutton(gb,'push','Text','Use suggested spin-up','Enable','off','ButtonPushedFcn',@useSpin);
uibutton(gb,'push','Text','Save report ...','ButtonPushedFcn',@saveReport);
lblHC = d3dui.lbl(g,6,[1 2],'Not run yet.','WordWrap','on','FontWeight','bold');

% ---- right: overview + summary | health check ----
TG = uitabgroup(G); TG.Layout.Row = 1; TG.Layout.Column = 2;
tOv = uitab(TG,'Title','Overview'); tHC = uitab(TG,'Title','Model health check');
R = uigridlayout(tOv,[1 2],'ColumnWidth',{'1x',430},'Padding',[0 0 0 0]);
ax = uiaxes(R); ax.Layout.Column = 1;
title(ax,'Overview: load files to see the model grid');
txt = uitextarea(R,'Editable','off','FontName','Consolas','FontSize',11);
txt.Layout.Column = 2;
txt.Value = {'RUN SUMMARY','','No files loaded yet.','', ...
    'Steps:','  1. Open run folder and choose the trim / trih / trid files.', ...
    '  2. Check the model time zone and choose the display time zone.', ...
    '  3. Set the spin-up period to exclude from analyses.', ...
    '  4. Use the other tabs to visualise, analyse and export.'};

% initial values from settings
nmD = {'UTC','WIB (UTC+7)','WITA (UTC+8)','WIT (UTC+9)'};
switch app.Set.dispTZName
    case 'UTC', ddDisp.Value = nmD{1};
    case 'WIB', ddDisp.Value = nmD{2};
    case 'WITA', ddDisp.Value = nmD{3};
    case 'WIT', ddDisp.Value = nmD{4};
    otherwise, ddDisp.Value = 'Custom offset'; spCust.Value = app.Set.dispTZ; spCust.Enable = 'on';
end
if any(strcmp(ddFmt.Items,app.Set.timeFmt)), ddFmt.Value = app.Set.timeFmt; end
if app.Set.spinupH >= 24 && mod(app.Set.spinupH,24) == 0
    ddSpinU.Value = 'days'; nfSpin.Value = app.Set.spinupH/24;
else
    ddSpinU.Value = 'hours'; nfSpin.Value = app.Set.spinupH;
end
if app.Set.utmSouth, ddHemi.Value = 'South'; else, ddHemi.Value = 'North'; end
if ~app.Set.cartIsUTM, ddCart.Value = 'Other (no basemap)'; end

H = uigridlayout(tHC,[1 2],'ColumnWidth',{460,'1x'},'Padding',[0 0 0 0]);
txtHC = uitextarea(H,'Editable','off','FontName','Consolas','FontSize',10.5, ...
    'Value',{'MODEL HEALTH CHECK','','Load the files and press "Run health check" (left panel, section 5).','', ...
    'The check reads every output step and reports:', ...
    '  - Delft3D errors / warnings and whether the run finished (tri-diag file)', ...
    '  - blow-up: NaN / Inf, unrealistic water level or speed', ...
    '  - sudden jumps and growth of the maximum speed (instability)', ...
    '  - drift of the mean water level', ...
    '  - start-up oscillation -> suggested spin-up period', ...
    '  - Courant number of every cell', ...
    '  - wet / dry flickering of cell faces', ...
    '  - NaN and spikes at the trih stations'});
PH = uipanel(H,'BorderType','none','BackgroundColor','w');
HC = [];
app.addHook(@hook);

% =====================================================================
    function openFolder(~,~)
        try
            d0 = app.Set.lastDir; if isempty(d0) || ~exist(d0,'dir'), d0 = pwd; end
            d = uigetdir(d0,'Select the Delft3D run folder');
            figure(app.Fig);
            if isequal(d,0), return; end
            scan(d);
        catch ME
            app.fail(ME);
        end
    end

    function scan(d)
        app.RunDir = d; app.Set.lastDir = d;
        lblDir.Text = d;
        fill(ddMap,dir(fullfile(d,'trim-*.dat')));
        fill(ddHis,dir(fullfile(d,'trih-*.dat')));
        fill(ddDro,dir(fullfile(d,'trid-*.dat')));
        n = numel(ddMap.Items) + numel(ddHis.Items) + numel(ddDro.Items) - 3;
        if n == 0
            app.warn('No trim-*.dat, trih-*.dat or trid-*.dat files found in this folder.');
        else
            app.log(sprintf('%d NEFIS output file(s) found in %s. Press "Load selected files".',n,d));
        end
    end

    function fill(h,L)
        nm = {L.name};
        ok = cellfun(@(x) exist(fullfile(app.RunDir,[x(1:end-4) '.def']),'file') == 2,nm);
        nm = nm(ok);
        h.Items = [{'(none)'} nm];
        if isempty(nm), h.Value = '(none)'; else, h.Value = nm{1}; end
    end

    function loadSel(~,~)
        try
            if isempty(app.RunDir), app.warn('Open a run folder first.'); return; end
            f = {};
            hs = {ddMap,'map';ddHis,'his';ddDro,'dro'};
            for i = 1:3
                v = hs{i,1}.Value;
                if strcmp(v,'(none)')
                    app.clearKind(hs{i,2});
                else
                    f{end+1} = fullfile(app.RunDir,v); %#ok<AGROW>
                end
            end
            if isempty(f), app.refresh('models'); return; end
            app.loadFiles(f);
        catch ME
            app.fail(ME,'Loading failed');
        end
    end

    function tzChanged(~,~)
        app.Set.modelTZ = spModel.Value;
        M = app.anyModel();
        if ~isempty(M) && spModel.Value == M.tzone, app.Set.modelTZ = NaN; end
        v = ddDisp.Value;
        spCust.Enable = matlab.lang.OnOffSwitchState(strcmp(v,'Custom offset'));
        switch v
            case 'UTC', app.Set.dispTZ = 0; app.Set.dispTZName = 'UTC';
            case 'WIB (UTC+7)', app.Set.dispTZ = 7; app.Set.dispTZName = 'WIB';
            case 'WITA (UTC+8)', app.Set.dispTZ = 8; app.Set.dispTZName = 'WITA';
            case 'WIT (UTC+9)', app.Set.dispTZ = 9; app.Set.dispTZName = 'WIT';
            otherwise, app.Set.dispTZ = spCust.Value; app.Set.dispTZName = 'Custom';
        end
        app.Set.timeFmt = ddFmt.Value;
        app.log(sprintf('Times are now shown in %s.',app.tzLabel()));
        app.refresh('time');
    end

    function spinChanged(~,~)
        f = 1; if strcmp(ddSpinU.Value,'days'), f = 24; end
        app.Set.spinupH = nfSpin.Value*f;
        app.refresh('time');
    end

    function crsChanged(~,~)
        app.Set.utmZone = spZone.Value;
        app.Set.utmSouth = strcmp(ddHemi.Value,'South');
        app.Set.cartIsUTM = strcmp(ddCart.Value,'UTM (WGS 84)');
        app.refresh('crs');
    end

    function hook(what)
        if any(strcmp(what,{'models','time','crs'}))
            updateSummary();
        end
        if any(strcmp(what,{'models','labels','obs'}))
            updateOverview();
        end
    end

    function runCheck(~,~)
        try
            if isempty(app.Map) && isempty(app.His), error('Load a trim and / or trih file first.'); end
            d = app.busy('Model health check','Scanning all output steps ...'); c = onCleanup(@() delete(d));
            o = struct('etaLim',nfEta.Value,'spdLim',nfSpd.Value,'courLim',nfCour.Value,'spinupH',app.Set.spinupH);
            HC = d3d.healthCheck(app.Map,app.His,app.RunDir,o,@(f) cbk(d,f));
            showCheck();
            TG.SelectedTab = tHC;
            app.log(['Model health check: ' HC.overall]);
        catch ME
            app.fail(ME,'Model health check');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function L = reportLines()
        L = {'MODEL HEALTH CHECK',repmat('=',1,58), ...
            sprintf('Run folder : %s',app.RunDir), sprintf('Checked    : %s',datestr(now,'yyyy-mm-dd HH:MM')), ...
            sprintf('Limits     : |eta| %g m, speed %g m/s, Courant %g',nfEta.Value,nfSpd.Value,nfCour.Value), '', ...
            sprintf('OVERALL    : %s',HC.overall),''};
        for i = 1:numel(HC.checks)
            L{end+1} = sprintf('[%s] %s',HC.checks(i).status,HC.checks(i).name); %#ok<AGROW>
            L = [L strcat({'      '},wrapText(HC.checks(i).detail,52))]; %#ok<AGROW>
            L{end+1} = ''; %#ok<AGROW>
        end
        L = [L {'Meaning: OK = no sign of a problem; WARNING = check the item;', ...
            'PROBLEM = results are not reliable until the cause is fixed.', ...
            'Courant > 10 does not make Delft3D (ADI) unstable but reduces accuracy.'}];
        if HC.cancelled, L = [{'*** CHECK CANCELLED - PARTIAL RESULT ***'} L]; end
    end

    function showCheck()
        txtHC.Value = reportLines();
        cols = struct('OK',[0 0.5 0],'WARNING',[0.8 0.45 0],'PROBLEM',[0.8 0 0]);
        n = @(s) nnz(strcmp({HC.checks.status},s));
        lblHC.Text = sprintf('%s: %d OK, %d warning(s), %d problem(s). See "Model health check".', ...
            HC.overall,n('OK'),n('WARNING'),n('PROBLEM'));
        lblHC.FontColor = cols.(HC.overall);
        btSpin.Enable = matlab.lang.OnOffSwitchState(isfinite(HC.spinSuggestH));
        if isfinite(HC.spinSuggestH), btSpin.Text = sprintf('Use suggested spin-up (%.0f h)',HC.spinSuggestH); end
        delete(PH.Children);
        if isempty(HC.t), return; end
        tl = tiledlayout(PH,2,2,'TileSpacing','compact','Padding','compact');
        x = app.dt(app.Map,HC.t);
        a1 = nexttile(tl); yyaxis(a1,'left'); plot(a1,x,HC.maxSpd,'-'); ylabel(a1,'Max speed (m/s)');
        yyaxis(a1,'right'); plot(a1,x,HC.maxEta,'-'); ylabel(a1,'Max |water level| (m)');
        grid(a1,'on'); title(a1,'Domain maxima (blow-up check)');
        a2 = nexttile(tl); plot(a2,x,HC.meanEta,'-','Color',[0 0.3 0.7]); grid(a2,'on');
        ylabel(a2,'Mean water level (m)'); title(a2,'Domain-mean water level (drift check)');
        a3 = nexttile(tl); plot(a3,x,100*HC.wetFrac,'-','Color',[0.2 0.5 0.2]); grid(a3,'on');
        ylabel(a3,'Wet faces (%)'); title(a3,'Wet fraction (flooding / drying)');
        xlabel(a3,['Time (' app.tzLabel() ')']);
        a4 = nexttile(tl);
        V = d3d.MapView(a4,app.Map,struct('cmap','turbo','cbLabel','Courant number (-)','legend',false, ...
            'north',false,'scaleBar',false,'title','Courant number (max over run)','fontSize',8));
        V.build(); V.update(HC.courant,[],[]);
    end

    function useSpin(~,~)
        if isempty(HC) || ~isfinite(HC.spinSuggestH), return; end
        h = ceil(HC.spinSuggestH);
        ddSpinU.Value = 'hours'; nfSpin.Value = h; spinChanged();
        app.log(sprintf('Spin-up set to %d h (suggested by the health check).',h));
    end

    function saveReport(~,~)
        if isempty(HC), app.warn('Run the health check first.'); return; end
        [f,p] = uiputfile('*.txt','Save health-check report',fullfile(app.RunDir,'model_health_check.txt'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            L = reportLines(); fx = fopen(fullfile(p,f),'w'); fprintf(fx,'%s\n',L{:}); fclose(fx);
            exportgraphics(PH,fullfile(p,[f(1:end-4) '.png']),'Resolution',150,'BackgroundColor','white');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save report');
        end
    end

    function updateSummary()
        M = app.anyModel();
        if ~isempty(M)
            spModel.Value = app.modelTZ(M);
            lblTZ.Text = sprintf('From file: UTC%+g h (TZONE). Change only if the file is wrong.',M.tzone);
            if M.spherical
                lblCrd.Text = 'Model coordinates: geographic (longitude / latitude, WGS 84). Basemaps available.';
                set([ddCart spZone ddHemi],'Enable','off');
            else
                lblCrd.Text = 'Model coordinates: cartesian (m). Choose the projection for basemaps and raster export.';
                set([ddCart spZone ddHemi],'Enable','on');
            end
        end
        % spin-up info
        L = {};
        for Mi = {app.Map,app.His,app.Dro}
            m = Mi{1};
            if isempty(m), continue; end
            i0 = app.spinIndex(m);
            L{end+1} = sprintf('%s: analyses start %s %s (step %d of %d)',m.kind,app.tstr1(m,i0),app.tzLabel(),i0,m.nt()); %#ok<AGROW>
        end
        if isempty(L), lblSpin.Text = 'Load files to see the analysis start time.';
        else, lblSpin.Text = strjoin(L,newline); end

        % summary text
        S = {'RUN SUMMARY',repmat('=',1,52)};
        if ~isempty(app.RunDir), S{end+1} = ['Folder : ' app.RunDir]; end
        S{end+1} = ['Display time zone: ' app.tzLabel()];
        S{end+1} = sprintf('Spin-up: %g h',app.Set.spinupH);
        for Mi = {app.Map,app.His,app.Dro}
            m = Mi{1};
            if isempty(m), continue; end
            S{end+1} = ''; %#ok<AGROW>
            S{end+1} = sprintf('[%s]  %s',upper(m.kind),m.name); %#ok<AGROW>
            S{end+1} = sprintf('  Period   : %s  to  %s',app.tstr1(m,1),app.tstr1(m,m.nt())); %#ok<AGROW>
            dtm = 0; if m.nt() > 1, dtm = median(diff(m.time))*1440; end
            S{end+1} = sprintf('  Steps    : %d, every %s',m.nt(),d3dui.dur(dtm)); %#ok<AGROW>
            S{end+1} = sprintf('  Time zone: UTC%+g (model)',app.modelTZ(m)); %#ok<AGROW>
            if ~isempty(m.runtxt), S{end+1} = ['  Run text : ' m.runtxt]; end %#ok<AGROW>
            switch m.kind
                case 'map'
                    S{end+1} = sprintf('  Grid     : %d x %d (N x M), %d active cells, %d layer(s)', ...
                        m.nmax,m.mmax,nnz(m.act),m.kmax); %#ok<AGROW>
                    S{end+1} = sprintf('  Layers   : %s',m.layerModel); %#ok<AGROW>
                    [~,lab] = m.products();
                    S{end+1} = sprintf('  Products : %d (e.g. %s)',numel(lab),strjoin(lab(1:min(4,end)),', ')); %#ok<AGROW>
                case 'his'
                    S{end+1} = sprintf('  Stations : %d',numel(m.stations)); %#ok<AGROW>
                    for i = 1:min(numel(m.stations),25)
                        S{end+1} = sprintf('     %2d. %s',i,app.hisName(i)); %#ok<AGROW>
                    end
                otherwise
                    S{end+1} = sprintf('  Drogues  : %d',numel(m.drogues)); %#ok<AGROW>
                    for i = 1:min(numel(m.drogues),25)
                        S{end+1} = sprintf('     %2d. %s',i,m.drogues{i}); %#ok<AGROW>
                    end
            end
            if strcmp(m.kind,'map') || strcmp(m.kind,'his')
                if m.spherical, S{end+1} = '  Coords   : spherical (lon/lat)'; %#ok<AGROW>
                else, S{end+1} = '  Coords   : cartesian (m)'; end %#ok<AGROW>
            end
        end
        if numel(S) <= 4, S{end+1} = ''; S{end+1} = 'No files loaded yet.'; end
        txt.Value = S;
    end

    function updateOverview()
        cla(ax); try, legend(ax,'off'); catch, end %#ok<NOCOM>
        M = app.Map;
        ov = overlays();
        if ~isempty(M)
            V = d3d.MapView(ax,M,struct('cmap','Deep (bathymetry)','cbLabel','Depth (m, positive down)', ...
                'overlays',ov,'title','Model grid and bathymetry','legendLoc','northwest'));
            V.build(); V.update(M.dps0,[],[]);
        elseif ~isempty(ov)
            hold(ax,'on');
            for i = 1:numel(ov), plot(ax,ov(i).x,ov(i).y,ov(i).marker,'MarkerFaceColor',ov(i).color,'DisplayName',ov(i).name); end
            legend(ax,'Location','best'); axis(ax,'equal'); title(ax,'Stations / drogues');
        end
    end

    function ov = overlays()
        ov = app.stationOverlays(app.Map);
        if ~isempty(app.Dro)
            try
                A = reshape(double(app.Dro.read('XYDRO',1)),2,[]);
                ov(end+1) = struct('name','Drogue release','x',A(1,:),'y',A(2,:),'marker','o', ...
                    'color',[1 0.3 0.3],'labels',{app.Dro.drogues},'line',false);
            catch
            end
        end
    end
end

function L = wrapText(s,n)
L = {}; w = strsplit(s,' '); cur = '';
for i = 1:numel(w)
    if numel(cur) + numel(w{i}) + 1 > n && ~isempty(cur), L{end+1} = cur; cur = w{i}; %#ok<AGROW>
    elseif isempty(cur), cur = w{i};
    else, cur = [cur ' ' w{i}]; end %#ok<AGROW>
end
if ~isempty(cur), L{end+1} = cur; end
end
