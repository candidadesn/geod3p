function tabStations(app,tab)
%TABSTATIONS  Time series at history (trih) observation stations.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Stations',[160 26]);
lbSt = uilistbox(g,'Items',{'(load a trih file)'},'Multiselect','on'); d3dui.at(lbSt,1,[1 2]);
d3dui.btn(g,2,1,'Select all',@(~,~)selAll(true));
d3dui.btn(g,2,2,'Select none',@(~,~)selAll(false));

g = d3dui.section(C,'2. Variable',[22 22 22 22]);
d3dui.lbl(g,1,1,'Variable');
ddVar = d3dui.dd(g,1,2,{'(load a trih file)'},[]);
d3dui.lbl(g,2,1,'Layer');
ddLay = d3dui.dd(g,2,2,{'Surface','Bottom','Depth average','Layer K'},[],@layChanged);
d3dui.lbl(g,3,1,'Layer K');
spK = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off'); d3dui.at(spK,3,2);
d3dui.lbl(g,4,1,'Layout');
ddLayout = d3dui.dd(g,4,2,{'All stations in one panel','One panel per station'},[]);

g = d3dui.section(C,'3. Period',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

g = d3dui.section(C,'4. Plot & export',[30 22 26]);
d3dui.btn(g,1,[1 2],'Plot',@plotIt,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
cbProf = d3dui.chk(g,2,[1 2],'Vertical profile of current speed (first station, 3D models)',false);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,3,[1 2]);
uibutton(gb,'push','Text','Export CSV ...','ButtonPushedFcn',@exportCsv);
uibutton(gb,'push','Text','Save figure ...','ButtonPushedFcn',@saveFig);

R = uigridlayout(G,[1 2],'ColumnWidth',{'1x',360},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
P = uipanel(R,'BorderType','none','BackgroundColor','w'); P.Layout.Column = 1;
tblSt = uitable(R,'ColumnName',{'#','Station','M','N','X / Lon','Y / Lat','Depth (m)'},'RowName',{});
tblSt.Layout.Column = 2;

res = [];
app.addHook(@hook);

% =====================================================================
    function layChanged(~,~)
        spK.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
    end

    function selAll(v)
        if isempty(app.His), return; end
        if v, lbSt.Value = lbSt.Items; else, lbSt.Value = {}; end
    end

    function hook(what)
        switch what
            case 'models'
                M = app.His; res = [];
                if isempty(M)
                    lbSt.Items = {'(load a trih file)'};
                    ddVar.ItemsData = {}; ddVar.Items = {'(load a trih file)'};
                    tblSt.Data = {}; TR.setModel([]); return
                end
                n = numel(M.stations);
                it = arrayfun(@(i) sprintf('%d. %s',i,app.hisName(i)),1:n,'UniformOutput',false);
                lbSt.Items = it; lbSt.Value = it(1:min(n,6));
                [ids,labs] = M.products();
                ddVar.Items = labs; ddVar.ItemsData = ids;
                if any(strcmp(ids,'eta')), ddVar.Value = 'eta'; end
                ddLay.Enable = matlab.lang.OnOffSwitchState(M.kmax > 1);
                spK.Limits = [1 max(M.kmax,2)];
                D = cell(n,7);
                for i = 1:n
                    mm = NaN; nn = NaN;
                    if numel(M.stm) >= i, mm = M.stm(i); nn = M.stn(i); end
                    D(i,:) = {i,app.hisName(i),mm,nn,M.stx(i),M.sty(i),M.stdps(i)};
                end
                tblSt.Data = D;
                TR.setModel(M);
            case 'time'
                if ~isempty(app.His), TR.setModel(app.His,true); end
            case 'labels'
                M = app.His;
                if ~isempty(M)
                    sel = find(ismember(lbSt.Items,lbSt.Value));
                    it = arrayfun(@(i) sprintf('%d. %s',i,app.hisName(i)),1:numel(M.stations),'UniformOutput',false);
                    lbSt.Items = it; lbSt.Value = it(sel);
                    D = tblSt.Data; for i = 1:size(D,1), D{i,2} = app.hisName(i); end; tblSt.Data = D;
                end
        end
    end

    function plotIt(~,~)
        M = app.His;
        try
            if isempty(M), error('Load a trih file in the Project tab.'); end
            v = lbSt.Value; if ischar(v), v = {v}; end
            st = find(ismember(lbSt.Items,v));
            if isempty(st), error('Select at least one station.'); end
            ii = TR.idx(); id = ddVar.Value;
            lay = find(strcmp(ddLay.Items,ddLay.Value));
            d = app.busy('Stations','Reading station data ...'); c = onCleanup(@() delete(d));
            S = M.stationSeries(st,{id},ii,lay,spK.Value,@(f) cbk(d,f));
            res = struct('S',S,'id',id,'st',st);
            delete(P.Children);
            [lab,u] = M.prodInfo(id); f = strrep(id,':','_');
            x = app.dt(M,S.time); Y = S.(f);
            doProf = cbProf.Value && M.kmax > 1 && any(strcmp(id,{'u','v','speed','dir'}));
            nPanel = 1; if strcmp(ddLayout.Value,'One panel per station'), nPanel = numel(st); end
            tl = tiledlayout(P,nPanel + doProf,1,'TileSpacing','compact','Padding','compact');
            sty = '-'; if strcmp(id,'dir'), sty = '.'; end
            for p = 1:nPanel
                a = nexttile(tl); hold(a,'on');
                if nPanel == 1, cols = 1:numel(st); else, cols = p; end
                for i = cols
                    plot(a,x,Y(:,i),sty,'LineWidth',1,'DisplayName',app.hisName(st(i)));
                end
                grid(a,'on'); box(a,'on'); ylabel(a,sprintf('%s (%s)',lab,u));
                if strcmp(id,'dir'), a.YLim = [0 360]; a.YTick = 0:90:360; end
                legend(a,'Location','best','Interpreter','none');
                if p == 1, title(a,sprintf('%s - %s',lab,M.name),'Interpreter','none'); end
            end
            xlabel(a,['Time (' app.tzLabel() ')']);
            if doProf
                a = nexttile(tl);
                Z = NaN(M.kmax,numel(ii));
                for j = 1:numel(ii)
                    U = reshape(double(M.read('ZCURU',ii(j))),numel(M.stations),[]);
                    W = reshape(double(M.read('ZCURV',ii(j))),numel(M.stations),[]);
                    U(U == -999) = NaN; W(W == -999) = NaN;
                    Z(:,j) = hypot(U(st(1),:),W(st(1),:))';
                end
                hrs = (S.time - S.time(1))*24;
                imagesc(a,hrs,1:M.kmax,Z); a.YDir = 'reverse';
                colormap(a,d3d.cmap('turbo')); cb = colorbar(a); cb.Label.String = 'Speed (m/s)';
                xlabel(a,sprintf('Hours since %s %s',app.tstr1(M,ii(1)),app.tzLabel())); ylabel(a,'Layer (1 = surface)');
                title(a,['Speed profile - ' app.hisName(st(1))],'Interpreter','none');
            end
            app.log(sprintf('Plotted %s for %d station(s).',lab,numel(st)));
        catch ME
            app.fail(ME,'Stations');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function exportCsv(~,~)
        if isempty(res), app.warn('Plot first.'); return; end
        [f,p] = uiputfile('*.csv','Save station series',fullfile(app.RunDir,['stations_' res.id '.csv']));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.His; fn = strrep(res.id,':','_'); Y = res.S.(fn);
            fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# GeoD3P station series from %s; variable %s; layer %s\n',M.name,res.id,ddLay.Value);
            hdr = [{['time_' strrep(app.tzLabel(),' ','_')]} strcat(matlab.lang.makeValidName(arrayfun(@(k) app.hisName(k),res.st,'UniformOutput',false)),['_' fn])];
            fprintf(fx,'%s\n',strjoin(hdr,','));
            ts = cellstr(datestr(app.tdisp(M,res.S.time),'yyyy-mm-dd HH:MM:SS'));
            fmt = ['%s' repmat(',%.6g',1,size(Y,2)) '\n'];
            for r = 1:numel(ts), fprintf(fx,fmt,ts{r},Y(r,:)); end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export CSV');
        end
    end

    function saveFig(~,~)
        if isempty(P.Children), app.warn('Plot first.'); return; end
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'stations.png'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            exportgraphics(P,fullfile(p,f),'Resolution',200,'BackgroundColor','white');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save figure');
        end
    end
end
