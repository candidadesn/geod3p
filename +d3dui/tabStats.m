function tabStats(app,tab)
%TABSTATS  Per-cell statistics of trim results (max, min, mean, percentiles,
%   exceedance, wet duration, residual current) with map display and export.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Variable',[22 22 22]);
d3dui.lbl(g,1,1,'Variable');
ddVar = d3dui.dd(g,1,2,{'(load a trim file)'},[]);
d3dui.lbl(g,2,1,'Layer');
ddLay = d3dui.dd(g,2,2,{'Surface','Bottom','Depth average','Layer K'},[],@layChanged);
d3dui.lbl(g,3,1,'Layer K');
spK = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off'); d3dui.at(spK,3,2);

g = d3dui.section(C,'2. Period (spin-up excluded by default)',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

g = d3dui.section(C,'3. Statistics',[22 22 22 22 22 22 22 22 22]);
cb = struct();
cb.max = d3dui.chk(g,1,1,'Maximum',true);       cb.min = d3dui.chk(g,1,2,'Minimum',true);
cb.mean = d3dui.chk(g,2,1,'Mean',true);         cb.std = d3dui.chk(g,2,2,'Std. deviation',false);
cb.range = d3dui.chk(g,3,1,'Range',false);      cb.tmax = d3dui.chk(g,3,2,'Time of maximum',false);
cb.tmin = d3dui.chk(g,4,1,'Time of minimum',false);
cb.residual = d3dui.chk(g,4,2,'Residual current',true);
cb.pct = d3dui.chk(g,5,1,'Percentiles',false);
efPct = uieditfield(g,'text','Value','50 90 95 99'); d3dui.at(efPct,5,2);
cb.exceed = d3dui.chk(g,6,1,'Exceedance above',false);
cb.below = d3dui.chk(g,7,1,'Time below',false);
nfThr = d3dui.num(g,6,2,0.5,[],'Tooltip','Threshold in the unit of the variable');
d3dui.lbl(g,7,2,'(same threshold)','FontColor',[0.4 0.4 0.4]);
cb.wet = d3dui.chk(g,8,1,'Wet / inundation time',false);
nfWet = d3dui.num(g,8,2,0.05,[],'Limits',[0 Inf],'ValueDisplayFormat','depth > %g m');
lblNote = d3dui.lbl(g,9,[1 2],'','FontColor',[0.6 0.3 0],'FontSize',9);

g = d3dui.section(C,'4. Compute & display',[30 22 22 22 22 22]);
d3dui.btn(g,1,[1 2],'Compute statistics',@compute,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
d3dui.lbl(g,2,1,'Show result');
ddRes = d3dui.dd(g,2,2,{'(compute first)'},[],@(~,~)show());
d3dui.lbl(g,3,1,'Colour map');
ddCmap = d3dui.dd(g,3,2,d3d.cmap(),'turbo',@(~,~)show());
d3dui.lbl(g,4,1,'Limits');
gl = uigridlayout(g,[1 3],'ColumnWidth',{'1x','1x',50},'Padding',[0 0 0 0],'ColumnSpacing',4); d3dui.at(gl,4,2);
nfLo = uieditfield(gl,'numeric','Value',0); nfHi = uieditfield(gl,'numeric','Value',1);
cbMan = uicheckbox(gl,'Text','Fix','Value',false,'ValueChangedFcn',@(~,~)show());
d3dui.lbl(g,5,1,'Basemap');
ddBase = d3dui.dd(g,5,2,app.basemapNames(),'None',@baseChanged);
cbVec = d3dui.chk(g,6,[1 2],'Residual current vectors on top (if computed)',true,@(~,~)show());

g = d3dui.section(C,'5. Export',[26 26]);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,1,[1 2]);
uibutton(gb,'push','Text','Save all maps (.mat) ...','ButtonPushedFcn',@saveMat);
uibutton(gb,'push','Text','Shown map as XYZ CSV ...','ButtonPushedFcn',@saveXyz);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,2,[1 2]);
uibutton(gb,'push','Text','Save figure ...','ButtonPushedFcn',@saveFig);
uibutton(gb,'push','Text','Send to Raster export','ButtonPushedFcn',@toRaster);

R = uigridlayout(G,[2 1],'RowHeight',{'1x',150},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
ax = uiaxes(R); title(ax,'Statistics map');
tbl = uitable(R,'RowName',{},'ColumnName',{'Statistic','Unit','Area mean','Area min','Area max','Valid cells'});

res = []; B = []; V = [];
app.addHook(@hook);

% =====================================================================
    function layChanged(~,~)
        spK.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
    end

    function hook(what)
        switch what
            case 'models'
                M = app.Map; res = []; B = [];
                if isempty(M)
                    ddVar.ItemsData = {}; ddVar.Items = {'(load a trim file)'}; TR.setModel([]); return
                end
                [ids,labs] = M.products();
                k = ~ismember(ids,{'dir','depth'});
                ddVar.ItemsData = {}; ddVar.Items = labs(k); ddVar.ItemsData = ids(k);
                if any(strcmp(ids(k),'speed')), ddVar.Value = 'speed'; end
                ddLay.Enable = matlab.lang.OnOffSwitchState(M.kmax > 1);
                spK.Limits = [1 max(M.kmax,2)];
                TR.setModel(M);
            case 'time'
                if ~isempty(app.Map), TR.setModel(app.Map,true); end
        end
    end

    function compute(~,~)
        M = app.Map;
        try
            if isempty(M), error('Load a trim file first.'); end
            ii = TR.idx();
            fn = fieldnames(cb); st = fn(cellfun(@(f) cb.(f).Value,fn))';
            if isempty(st), error('Select at least one statistic.'); end
            pc = str2num(efPct.Value); %#ok<ST2NM>
            if cb.pct.Value && (isempty(pc) || any(pc < 0 | pc > 100)), error('Percentiles must be between 0 and 100.'); end
            o = struct('stats',{st},'pct',pc,'thr',nfThr.Value,'wetThr',nfWet.Value,'memLimit',1.5e9);
            lay = find(strcmp(ddLay.Items,ddLay.Value));
            d = app.busy('Statistics',sprintf('Processing %d time steps ...',numel(ii)));
            c = onCleanup(@() delete(d));
            tic;
            Rr = d3d.mapStats(M,ddVar.Value,ii,lay,spK.Value,o,@(f) cbk(d,f));
            if isempty(Rr.maps), error('No statistic could be computed for this variable.'); end
            [lab,u] = M.prodInfo(ddVar.Value);
            Rr.label = lab; Rr.unitVar = u; Rr.layerName = ddLay.Value;
            Rr.period = sprintf('%s to %s %s',app.tstr1(M,ii(1)),app.tstr1(M,ii(end)),app.tzLabel());
            res = Rr; app.Stats = Rr;
            lblNote.Text = Rr.note;
            ddRes.Items = {Rr.maps.name}; ddRes.Value = Rr.maps(1).name;
            D = cell(numel(Rr.maps),6);
            for i = 1:numel(Rr.maps)
                x = Rr.maps(i).data(M.act);
                if Rr.maps(i).isTime, x = (x - Rr.time(1))*24; un = 'h since start'; else, un = Rr.maps(i).unit; end
                D(i,:) = {Rr.maps(i).name,un,round(mean(x,'omitnan'),5),round(min(x),5),round(max(x),5),nnz(isfinite(x))};
            end
            tbl.Data = D;
            show();
            msg = sprintf('Statistics of %s (%s) over %d steps in %.1f s.',lab,ddLay.Value,numel(ii),toc);
            if Rr.cancelled, msg = [msg ' CANCELLED - partial result.']; end
            app.log(msg);
            app.refresh('stats');
        catch ME
            app.fail(ME,'Statistics');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function [F,un,nm] = current()
        k = find(strcmp({res.maps.name},ddRes.Value),1);
        F = res.maps(k).data; un = res.maps(k).unit; nm = res.maps(k).name;
        if res.maps(k).isTime
            F = (F - res.time(1))*24; un = 'hours since start of period';
        end
    end

    function show()
        M = app.Map;
        if isempty(res) || isempty(M), return; end
        try
            [F,un,nm] = current();
            v = F(isfinite(F));
            if ~cbMan.Value && ~isempty(v), nfLo.Value = round(min(v),4,'significant'); nfHi.Value = round(max(v),4,'significant'); end
            if nfHi.Value <= nfLo.Value, nfHi.Value = nfLo.Value + 1e-6; end
            cm = ddCmap.Value; if contains(nm,'direction'), cm = 'hsv (cyclic, direction)'; end
            hasRes = any(strcmp({res.maps.name},'Residual u (east)'));
            o = struct('cmap',cm,'climMode','Manual','clim',[nfLo.Value nfHi.Value], ...
                'cbLabel',sprintf('%s (%s)',nm,un),'showVec',cbVec.Value && hasRes, ...
                'qMode','Number of arrows across map','qCount',35, ...
                'title',sprintf('%s of %s, %s | %s',nm,res.label,res.layerName,res.period),'legend',false);
            V = d3d.MapView(ax,M,o); V.base = B;
            V.build();
            U = []; W = [];
            if o.showVec
                U = res.maps(strcmp({res.maps.name},'Residual u (east)')).data;
                W = res.maps(strcmp({res.maps.name},'Residual v (north)')).data;
            end
            V.update(F,U,W);
        catch ME
            app.fail(ME,'Statistics map');
        end
    end

    function baseChanged(~,~)
        M = app.Map; if isempty(M), return; end
        if strcmp(ddBase.Value,'None'), B = []; show(); return; end
        if ~app.basemapAllowed(M), app.warn('Basemaps need geographic or UTM coordinates.'); ddBase.Value = 'None'; return; end
        d = app.busy('Basemap','Downloading tiles ...'); c = onCleanup(@() delete(d));
        x = M.xcor(:); y = M.ycor(:);
        ext = [min(x) max(x) min(y) max(y)]; dx = diff(ext(1:2)); dy = diff(ext(3:4));
        Bn = d3d.basemap(ddBase.Value,ext(1:2)+[-0.03 0.03]*dx,ext(3:4)+[-0.03 0.03]*dy,app.baseOpts(M,1400));
        if Bn.ok, B = Bn; show(); else, app.warn(Bn.msg,'Basemap'); end
    end

    function saveMat(~,~)
        if isempty(res), app.warn('Compute statistics first.'); return; end
        [f,p] = uiputfile('*.mat','Save statistics',fullfile(app.RunDir,['stats_' res.prod '.mat']));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.Map;
            stats = struct();
            for i = 1:numel(res.maps)
                stats.(matlab.lang.makeValidName(res.maps(i).name)) = res.maps(i).data;
            end
            if M.spherical, xn = 'lon'; yn = 'lat'; else, xn = 'x'; yn = 'y'; end
            out = struct('stats',stats,xn,M.xz,yn,M.yz,'depth',M.dps0);
            out.info = struct('source',M.name,'variable',res.label,'unit',res.unitVar,'layer',res.layerName, ...
                'period',res.period,'note','Time-of-max/min maps are MATLAB datenums in the model time zone');
            save(fullfile(p,f),'-struct','out');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save');
        end
    end

    function saveXyz(~,~)
        if isempty(res), app.warn('Compute statistics first.'); return; end
        [f,p] = uiputfile('*.csv','Save XYZ',fullfile(app.RunDir,'stats_xyz.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.Map; [F,un,nm] = current();
            k = M.act & isfinite(F);
            fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# %s of %s (%s), %s\n',nm,res.label,un,res.period);
            if M.spherical, fprintf(fx,'lon,lat,value\n'); else, fprintf(fx,'x,y,value\n'); end
            fprintf(fx,'%.7f,%.7f,%.6g\n',[M.xz(k) M.yz(k) F(k)]');
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save');
        end
    end

    function saveFig(~,~)
        if isempty(res), app.warn('Compute statistics first.'); return; end
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'stats_map.png'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            exportgraphics(ax,fullfile(p,f),'Resolution',200,'BackgroundColor','white');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save figure');
        end
    end

    function toRaster(~,~)
        if isempty(res), app.warn('Compute statistics first.'); return; end
        app.Stats = res; app.refresh('stats');
        app.selectTab('Raster / XYZ Export');
    end
end
