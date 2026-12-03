function tabPoints(app,tab)
%TABPOINTS  Extract time series at one or more points of the trim (map) file.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

% ---- points ----
g = d3dui.section(C,'1. Points',[170 26 26 30]);
tbl = uitable(g,'ColumnName',{'Name','X / Lon','Y / Lat','N','M','Snap'}, ...
    'ColumnEditable',[true true true false false false],'RowName',{}, ...
    'ColumnWidth',{58,72,72,36,36,50},'CellEditCallback',@cellEdited);
d3dui.at(tbl,1,[1 2]);
d3dui.btn(g,2,1,'Add point',@addRow);
d3dui.btn(g,2,2,'Remove selected',@removeRow);
d3dui.btn(g,3,1,'Import CSV ...',@importCsv);
btPick = uibutton(g,'state','Text','Pick on map','ValueChangedFcn',@pickMode);
d3dui.at(btPick,3,2);
d3dui.lbl(g,4,[1 2],['Points snap to the nearest active cell. CSV: nama, lon, lat (or x, y, ' ...
    'or n, m) - see template_titik_ekstraksi.csv.'],'WordWrap','on','FontColor',[0.4 0.4 0.4],'FontSize',9);

% ---- variables ----
g = d3dui.section(C,'2. Variables & layer',[118 22 22]);
lbVar = uilistbox(g,'Items',{'(load a trim file)'},'Multiselect','on');
d3dui.at(lbVar,1,[1 2]);
d3dui.lbl(g,2,1,'Layer');
ddLay = d3dui.dd(g,2,2,{'Surface','Bottom','Depth average','Layer K'},[],@layChanged);
d3dui.lbl(g,3,1,'Layer K');
spK = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off'); d3dui.at(spK,3,2);

% ---- time ----
g = d3dui.section(C,'3. Period',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

% ---- run ----
g = d3dui.section(C,'4. Extract, plot & export',[30 22 22 22 26]);
d3dui.btn(g,1,[1 2],'Extract time series',@extract,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
d3dui.lbl(g,2,1,'Plot variable');
ddPlot = d3dui.dd(g,2,2,{'(extract first)'},[],@(~,~)plotTS());
cbHL = d3dui.chk(g,3,[1 2],'Mark high / low water (water level)',false,@(~,~)plotTS());
cbPts = d3dui.chk(g,4,[1 2],'Show markers instead of lines',false,@(~,~)plotTS());
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,5,[1 2]);
uibutton(gb,'push','Text','Export CSV ...','ButtonPushedFcn',@exportCsv);
uibutton(gb,'push','Text','Export MAT ...','ButtonPushedFcn',@exportMat);

% ---- right ----
R = uigridlayout(G,[2 1],'RowHeight',{'0.9x','1.1x'},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
axL = uiaxes(R); title(axL,'Locator');
axS = uiaxes(R); title(axS,'Time series'); grid(axS,'on');

res = [];
V = [];
app.addHook(@hook);

% =====================================================================
    function layChanged(~,~)
        spK.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
    end

    function hook(what)
        switch what
            case 'models'
                M = app.Map;
                res = [];
                if isempty(M)
                    lbVar.Items = {'(load a trim file)'}; lbVar.ItemsData = {}; TR.setModel([]); return
                end
                [ids,labs] = M.products();
                keep = ~strcmp(ids,'depth');
                lbVar.Items = labs(keep); lbVar.ItemsData = ids(keep);
                sel = intersect({'eta','speed','dir'},ids(keep),'stable');
                if isempty(sel), sel = ids(find(keep,1)); end
                lbVar.Value = sel;
                ddLay.Enable = matlab.lang.OnOffSwitchState(M.kmax > 1);
                spK.Limits = [1 max(M.kmax,2)];
                TR.setModel(M);
                snapAll();
                drawLocator();
            case 'time'
                if ~isempty(app.Map), TR.setModel(app.Map,true); plotTS(); end
            case {'points','labels'}
                fillTable(); drawLocator();
        end
    end

    function fillTable()
        P = app.Points;
        D = cell(numel(P),6);
        for i = 1:numel(P)
            D(i,:) = {P(i).name,P(i).x,P(i).y,P(i).n,P(i).m,sprintf('%.2g',P(i).dist)};
        end
        tbl.Data = D;
    end

    function snapAll()
        M = app.Map; if isempty(M), return; end
        for i = 1:numel(app.Points)
            [n,m,d] = M.nearestCell(app.Points(i).x,app.Points(i).y);
            app.Points(i).n = n; app.Points(i).m = m; app.Points(i).dist = d;
        end
        fillTable();
    end

    function addRow(~,~)
        M = app.Map;
        if isempty(M), app.warn('Load a trim file first.'); return; end
        a = find(M.act,1); [n,m] = ind2sub(size(M.act),a);
        if ~isempty(app.Points), n = app.Points(end).n; m = app.Points(end).m; end
        nm = sprintf('P%02d',numel(app.Points)+1);
        app.Points(end+1) = struct('name',nm,'x',M.xz(n,m),'y',M.yz(n,m),'n',n,'m',m,'dist',0);
        app.refresh('points');
    end

    function removeRow(~,~)
        s = tbl.Selection;
        if isempty(s), app.warn('Select a row (click a cell) first.'); return; end
        r = unique(s(:,1));
        app.Points(r) = [];
        app.refresh('points');
    end

    function cellEdited(~,e)
        r = e.Indices(1); c = e.Indices(2);
        try
            switch c
                case 1
                    v = matlab.lang.makeValidName(char(e.NewData)); app.Points(r).name = v;
                case {2,3}
                    v = e.NewData; if ischar(v), v = str2double(v); end
                    if ~isfinite(v), error('Enter a number.'); end
                    if c == 2, app.Points(r).x = v; else, app.Points(r).y = v; end
                    M = app.Map;
                    if ~isempty(M)
                        [n,m,d] = M.nearestCell(app.Points(r).x,app.Points(r).y);
                        app.Points(r).n = n; app.Points(r).m = m; app.Points(r).dist = d;
                    end
            end
        catch ME
            app.fail(ME,'Points');
        end
        app.refresh('points');
    end

    function importCsv(~,~)
        [f,p] = uigetfile({'*.csv;*.txt','CSV files'},'Import points',app.RunDir);
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.Map;
            if isempty(M), error('Load a trim file first.'); end
            Tb = d3d.readCsvTable(fullfile(p,f));
            col = @(a) find(ismember(Tb.names,a),1);
            in = col({'nama','name','id','titik'});
            ix = col({'lon','longitude','x','bujur'}); iy = col({'lat','latitude','y','lintang'});
            iN = col({'n'}); iM = col({'m'});
            ixx = col({'x'}); iyy = col({'y'});
            cnt = 0;
            for r = 1:Tb.n
                nm = sprintf('P%02d',numel(app.Points)+1);
                if ~isempty(in) && ~isempty(Tb.cols{in}{r}), nm = matlab.lang.makeValidName(Tb.cols{in}{r}); end
                n = NaN; m = NaN; x = NaN; y = NaN;
                if ~isempty(iN) && ~isempty(iM), n = Tb.num{iN}(r); m = Tb.num{iM}(r); end
                if ~isempty(ix), x = Tb.num{ix}(r); y = Tb.num{iy}(r); end
                if ~isfinite(x) && ~isempty(ixx), x = Tb.num{ixx}(r); y = Tb.num{iyy}(r); end
                if isfinite(n) && isfinite(m) && n >= 1 && m >= 1 && n <= M.nmax && m <= M.mmax
                    x = M.xz(n,m); y = M.yz(n,m); d = 0;
                    if ~isfinite(x), app.log(sprintf('Point %s: cell (%d,%d) is inactive.',nm,n,m)); continue; end
                elseif isfinite(x) && isfinite(y)
                    if ~M.spherical && abs(x) <= 360 && abs(y) <= 90 && app.Set.cartIsUTM
                        [x,y] = d3d.ll2utm(x,y,app.Set.utmZone,app.Set.utmSouth);
                    end
                    [n,m,d] = M.nearestCell(x,y);
                else
                    continue
                end
                app.Points(end+1) = struct('name',nm,'x',x,'y',y,'n',n,'m',m,'dist',d);
                cnt = cnt + 1;
            end
            app.log(sprintf('%d point(s) imported from %s.',cnt,f));
            app.refresh('points');
        catch ME
            app.fail(ME,'Import points');
        end
    end

    function pickMode(~,~)
        if btPick.Value
            try, disableDefaultInteractivity(axL); catch, end %#ok<NOCOM>
            axL.ButtonDownFcn = @onClick;
        else
            axL.ButtonDownFcn = '';
            try, enableDefaultInteractivity(axL); catch, end %#ok<NOCOM>
        end
    end

    function onClick(~,evt)
        M = app.Map; if isempty(M), return; end
        try, p = evt.IntersectionPoint; catch, p = axL.CurrentPoint(1,:); end
        [n,m,d] = M.nearestCell(p(1),p(2));
        nm = sprintf('P%02d',numel(app.Points)+1);
        app.Points(end+1) = struct('name',nm,'x',M.xz(n,m),'y',M.yz(n,m),'n',n,'m',m,'dist',d);
        app.refresh('points');
    end

    function drawLocator()
        M = app.Map; if isempty(M), return; end
        o0 = d3d.MapView.defaults(); ov = o0.overlays;
        if ~isempty(app.Points)
            ov(end+1) = struct('name','Points','x',[app.Points.x],'y',[app.Points.y],'marker','s', ...
                'color',[0.9 0 0.9],'labels',{{app.Points.name}},'line',false);
        end
        V = d3d.MapView(axL,M,struct('cmap','Deep (bathymetry)','cbLabel','Depth (m)','overlays',ov, ...
            'title','Locator (bathymetry)','north',false,'legend',false,'fontSize',9));
        V.build(); V.update(M.dps0,[],[]);
        if btPick.Value, axL.ButtonDownFcn = @onClick; end
    end

    % ------------------------------------------------------------------
    function extract(~,~)
        M = app.Map;
        try
            if isempty(M), error('Load a trim file first.'); end
            if isempty(app.Points), error('Add at least one point.'); end
            prods = lbVar.Value; if ischar(prods), prods = {prods}; end
            if isempty(prods), error('Select at least one variable.'); end
            ii = TR.idx();
            lay = find(strcmp(ddLay.Items,ddLay.Value));
            d = app.busy('Extracting',sprintf('%d point(s), %d variable(s), %d steps ...', ...
                numel(app.Points),numel(prods),numel(ii)));
            c = onCleanup(@() delete(d));
            S = M.pointSeries([app.Points.n],[app.Points.m],prods,ii,lay,spK.Value, ...
                @(f) cbk(d,f));
            res = struct('S',S,'prods',{prods},'names',{{app.Points.name}},'tIdx',ii, ...
                'P',app.Points,'layer',ddLay.Value);
            [~,lab] = M.products(); [idsAll] = M.products();
            it = cell(1,numel(prods));
            for i = 1:numel(prods), it{i} = lab{strcmp(idsAll,prods{i})}; end
            ddPlot.Items = it; ddPlot.ItemsData = prods;
            plotTS();
            app.log(sprintf('Extracted %d steps at %d point(s).',numel(ii),numel(app.Points)));
        catch ME
            app.fail(ME,'Extract');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function plotTS()
        if isempty(res), return; end
        M = app.Map;
        id = ddPlot.Value; f = strrep(id,':','_');
        if ~isfield(res.S,f), return; end
        Y = res.S.(f); x = app.dt(M,res.S.time);
        cla(axS); hold(axS,'on'); try, legend(axS,'off'); catch, end %#ok<NOCOM>
        sty = '-'; if cbPts.Value || strcmp(id,'dir'), sty = '.'; end
        for i = 1:size(Y,2)
            plot(axS,x,Y(:,i),sty,'LineWidth',1,'MarkerSize',8,'DisplayName',res.names{i});
        end
        [lab,u] = M.prodInfo(id);
        if strcmp(id,'eta') && cbHL.Value && numel(x) > 5
            dtH = median(diff(res.S.time))*24; sep = max(1,round(4/dtH));
            for i = 1:size(Y,2)
                y = Y(:,i); ok = isfinite(y);
                if nnz(ok) < 5, continue; end
                hi = islocalmax(y,'MinSeparation',sep) & ok; lo = islocalmin(y,'MinSeparation',sep) & ok;
                plot(axS,x(hi),y(hi),'v','MarkerFaceColor','r','MarkerEdgeColor','none','HandleVisibility','off');
                plot(axS,x(lo),y(lo),'^','MarkerFaceColor','b','MarkerEdgeColor','none','HandleVisibility','off');
            end
        end
        ylabel(axS,sprintf('%s (%s)',lab,u)); xlabel(axS,['Time (' app.tzLabel() ')']);
        grid(axS,'on'); box(axS,'on');
        title(axS,sprintf('%s - %s',lab,res.layer),'Interpreter','none');
        legend(axS,'Location','best','Interpreter','none');
        if strcmp(id,'dir'), axS.YLim = [0 360]; axS.YTick = 0:45:360; end
    end

    function exportCsv(~,~)
        if isempty(res), app.warn('Extract time series first.'); return; end
        [f,p] = uiputfile('*.csv','Save time series',fullfile(app.RunDir,'point_timeseries.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.Map; tt = app.tdisp(M,res.S.time);
            hdr = {sprintf('time_%s',strrep(app.tzLabel(),' ','_'))};
            cols = [];
            for q = 1:numel(res.prods)
                fq = strrep(res.prods{q},':','_');
                for i = 1:numel(res.names)
                    hdr{end+1} = sprintf('%s_%s',res.names{i},fq); %#ok<AGROW>
                    cols = [cols res.S.(fq)(:,i)]; %#ok<AGROW>
                end
            end
            fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# GeoD3P point time series from %s, layer: %s\n',M.name,res.layer);
            for i = 1:numel(res.names)
                fprintf(fx,'# %s: N=%d M=%d x=%.6f y=%.6f\n',res.names{i},res.P(i).n,res.P(i).m,res.P(i).x,res.P(i).y);
            end
            fprintf(fx,'%s\n',strjoin(hdr,','));
            ts = cellstr(datestr(tt,'yyyy-mm-dd HH:MM:SS'));
            fmt = ['%s' repmat(',%.6g',1,size(cols,2)) '\n'];
            for r = 1:numel(ts)
                fprintf(fx,fmt,ts{r},cols(r,:));
            end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export CSV');
        end
    end

    function exportMat(~,~)
        if isempty(res), app.warn('Extract time series first.'); return; end
        [f,p] = uiputfile('*.mat','Save time series',fullfile(app.RunDir,'point_timeseries.mat'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.Map;
            ts = res.S; ts.time = app.tdisp(M,ts.time); %#ok<STRNU>
            info = struct('source',M.name,'time_zone',app.tzLabel(),'layer',res.layer, ...
                'points',res.P,'convention','u east, v north, dir = going to (deg clockwise from north)'); %#ok<NASGU>
            save(fullfile(p,f),'ts','info');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export MAT');
        end
    end
end
