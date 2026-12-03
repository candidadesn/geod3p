function tabValidation(app,tab)
%TABVALIDATION  Compare model results with observations (CSV): metrics and plots.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Observations (CSV)',[26 34 22 22 22 22]);
d3dui.btn(g,1,[1 2],'Load observation CSV ...',@loadObs);
lblObs = d3dui.lbl(g,2,[1 2],'Templates: template_obs_muka_air.csv / template_obs_arus.csv','WordWrap','on', ...
    'FontColor',[0.4 0.4 0.4],'FontSize',9);
d3dui.lbl(g,3,1,'Time zone of CSV');
ddTz = d3dui.dd(g,3,2,{'UTC','WIB (UTC+7)','WITA (UTC+8)','WIT (UTC+9)','Custom offset'},[],@tzChanged);
d3dui.lbl(g,4,1,'Custom offset (h)');
spTz = uispinner(g,'Limits',[-12 14],'Step',0.5,'Value',0,'Enable','off','ValueChangedFcn',@tzChanged); d3dui.at(spTz,4,2);
d3dui.lbl(g,5,1,'Obs. station');
ddObs = d3dui.dd(g,5,2,{'(load observations)'},[],@obsChanged);
d3dui.lbl(g,6,1,'Quantity');
ddQ = d3dui.dd(g,6,2,{'Water level'},[]);

g = d3dui.section(C,'2. Model',[22 22 22 22 22 22]);
d3dui.lbl(g,1,1,'Model location');
ddSrc = d3dui.dd(g,1,2,{'(load model files)'},[],@srcChanged);
d3dui.lbl(g,2,1,'Station / point');
ddItem = d3dui.dd(g,2,2,{'(none)'},[]);
d3dui.lbl(g,3,1,'Layer');
ddLay = d3dui.dd(g,3,2,{'Surface','Bottom','Depth average','Layer K'},'Depth average',@layChanged);
d3dui.lbl(g,4,1,'Layer K');
spK = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off'); d3dui.at(spK,4,2);
d3dui.lbl(g,5,1,'Datum offset (m)');
nfOff = d3dui.num(g,5,2,0,[],'Tooltip','Added to the modelled water level before comparison');
cbSpin = d3dui.chk(g,6,[1 2],'Exclude model spin-up period',true);

g = d3dui.section(C,'3. Compare & export',[30 26]);
d3dui.btn(g,1,[1 2],'Compare model with observations',@compare,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
gb = uigridlayout(g,[1 3],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,2,[1 2]);
uibutton(gb,'push','Text','Metrics CSV','ButtonPushedFcn',@exportMetrics);
uibutton(gb,'push','Text','Paired data CSV','ButtonPushedFcn',@exportPairs);
uibutton(gb,'push','Text','Save figure','ButtonPushedFcn',@saveFig);

R = uigridlayout(G,[2 1],'RowHeight',{'1x',165},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
P = uipanel(R,'BorderType','none','BackgroundColor','w');
tbl = uitable(R,'RowName',{},'ColumnName',{'Quantity','N','Bias','RMSE','MAE','R','Willmott d','NSE','SI','Mean obs','Mean model'});

res = [];
app.addHook(@hook);

% =====================================================================
    function layChanged(~,~)
        spK.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
    end

    function hook(what)
        if any(strcmp(what,{'models','points','labels'}))
            L = {};
            if ~isempty(app.His), L{end+1} = 'History station (trih)'; end
            if ~isempty(app.Map), L{end+1} = 'Nearest trim cell to the observation'; L{end+1} = 'Extraction point (trim)'; end
            if isempty(L), L = {'(load model files)'}; end
            v = ddSrc.Value; ddSrc.Items = L; if any(strcmp(L,v)), ddSrc.Value = v; end
            srcChanged();
        end
    end

    function loadObs(~,~)
        [f,p] = uigetfile({'*.csv;*.txt','CSV files'},'Load observations',app.RunDir);
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            O = d3d.readObs(fullfile(p,f));
            O.tz = tzValue();
            app.Obs = O; app.initObsLabels();
            lblObs.Text = sprintf('%s: %d rows, %d station(s), %s to %s', ...
                f,numel(O.time),numel(O.stations),datestr(min(O.time),'yyyy-mm-dd HH:MM'),datestr(max(O.time),'yyyy-mm-dd HH:MM'));
            ddObs.Items = O.stations;
            obsChanged();
            app.log(sprintf('Observations loaded: %s (%s).',f,O.kind));
            app.refresh('obs');
        catch ME
            app.fail(ME,'Observations');
        end
    end

    function z = tzValue()
        switch ddTz.Value
            case 'UTC', z = 0;
            case 'WIB (UTC+7)', z = 7;
            case 'WITA (UTC+8)', z = 8;
            case 'WIT (UTC+9)', z = 9;
            otherwise, z = spTz.Value;
        end
    end

    function tzChanged(~,~)
        spTz.Enable = matlab.lang.OnOffSwitchState(strcmp(ddTz.Value,'Custom offset'));
        if ~isempty(app.Obs), app.Obs.tz = tzValue(); app.refresh('obs'); end
    end

    function obsChanged(~,~)
        O = app.Obs; if isempty(O), return; end
        r = strcmp(O.station,ddObs.Value);
        q = {};
        if any(isfinite(O.eta(r))), q{end+1} = 'Water level'; end
        if any(isfinite(O.speed(r))), q = [q {'Current speed','Current direction','Current u (east)','Current v (north)'}]; end
        if isempty(q), q = {'(no data)'}; end
        ddQ.Items = q;
        srcChanged();
    end

    function srcChanged(~,~)
        it = {'(none)'};
        switch ddSrc.Value
            case 'History station (trih)'
                M = app.His;
                it = arrayfun(@(i) sprintf('%d. %s',i,app.hisName(i)),1:numel(M.stations),'UniformOutput',false);
                [x,y] = obsXY();
                if isfinite(x)
                    sx = 1; if M.spherical, sx = cosd(M.lat0); end
                    [~,k] = min(hypot((M.stx-x)*sx,M.sty-y));
                    ddItem.Items = it; ddItem.Value = it{k}; return
                end
            case 'Extraction point (trim)'
                if ~isempty(app.Points), it = {app.Points.name}; end
            case 'Nearest trim cell to the observation'
                [x,y] = obsXY();
                if isfinite(x) && ~isempty(app.Map)
                    [x,y] = toModel(x,y);
                    [n,m,d] = app.Map.nearestCell(x,y);
                    it = {sprintf('Cell N=%d, M=%d (%.2f km away)',n,m,d)};
                else
                    it = {'(observation has no lon/lat)'};
                end
        end
        ddItem.Items = it;
        M = []; if strcmp(ddSrc.Value,'History station (trih)'), M = app.His; elseif ~isempty(app.Map), M = app.Map; end
        km = 1; if ~isempty(M), km = M.kmax; end
        ddLay.Enable = matlab.lang.OnOffSwitchState(km > 1); spK.Limits = [1 max(km,2)];
    end

    function [x,y] = obsXY()
        x = NaN; y = NaN; O = app.Obs; if isempty(O), return; end
        r = find(strcmp(O.station,ddObs.Value) & isfinite(O.lon),1);
        if ~isempty(r), x = O.lon(r); y = O.lat(r); end
    end

    function [x,y] = toModel(x,y)
        M = app.Map;
        if ~isempty(M) && ~M.spherical && app.Set.cartIsUTM && abs(x) <= 360
            [x,y] = d3d.ll2utm(x,y,app.Set.utmZone,app.Set.utmSouth);
        end
    end

    function compare(~,~)
        O = app.Obs;
        try
            if isempty(O), error('Load observations first.'); end
            q = ddQ.Value;
            r = strcmp(O.station,ddObs.Value);
            to = O.time(r) - O.tz/24;                 % UTC
            [to,o] = sort(to); rr = find(r); rr = rr(o);
            lay = find(strcmp(ddLay.Items,ddLay.Value));
            isWL = strcmp(q,'Water level');
            if isWL, prods = {'eta'}; else, prods = {'u','v'}; end
            d = app.busy('Validation','Reading model data ...'); c = onCleanup(@() delete(d));
            switch ddSrc.Value
                case 'History station (trih)'
                    M = app.His; k = sscanf(ddItem.Value,'%d',1);
                    ii = modelIdx(M,to);
                    S = M.stationSeries(k,prods,ii,lay,spK.Value,@(f) cbk(d,f));
                    lab = app.hisName(k);
                case 'Extraction point (trim)'
                    M = app.Map; k = find(strcmp({app.Points.name},ddItem.Value),1);
                    if isempty(k), error('No extraction point selected.'); end
                    ii = modelIdx(M,to);
                    S = M.pointSeries(app.Points(k).n,app.Points(k).m,prods,ii,lay,spK.Value,@(f) cbk(d,f));
                    lab = app.Points(k).name;
                case 'Nearest trim cell to the observation'
                    M = app.Map; [x,y] = obsXY();
                    if ~isfinite(x), error('The observation CSV has no lon/lat for this station.'); end
                    [x,y] = toModel(x,y); [n,m] = M.nearestCell(x,y);
                    ii = modelIdx(M,to);
                    S = M.pointSeries(n,m,prods,ii,lay,spK.Value,@(f) cbk(d,f));
                    lab = sprintf('cell N=%d, M=%d',n,m);
                otherwise
                    error('Load model files first.');
            end
            tm = app.toUTC(M,S.time);
            in = to >= tm(1) & to <= tm(end);
            if nnz(in) < 3, error('Model and observation periods do not overlap (check time zones).'); end
            to = to(in); rr = rr(in);
            P1 = struct('t',to); rows = {};
            if isWL
                mo = interp1(tm,S.eta,to) + nfOff.Value; ob = O.eta(rr);
                P1.obs = ob; P1.mod = mo; P1.name = 'Water level'; P1.unit = 'm';
                Sk = d3d.skill(ob,mo); rows(end+1,:) = metricRow('Water level (m)',Sk);
            else
                mu = interp1(tm,S.u,to); mv = interp1(tm,S.v,to);
                ms = hypot(mu,mv); md = mod(atan2(mu,mv)*180/pi,360);
                rows(end+1,:) = metricRow('Speed (m/s)',d3d.skill(O.speed(rr),ms));
                rows(end+1,:) = metricRow('u east (m/s)',d3d.skill(O.u(rr),mu));
                rows(end+1,:) = metricRow('v north (m/s)',d3d.skill(O.v(rr),mv));
                Sd = d3d.skill(O.dir(rr),md,true);
                rows(end+1,:) = {'Direction (deg)',Sd.N,round(Sd.bias,2),round(Sd.RMSE,2),round(Sd.MAE,2),'','','','', ...
                    round(Sd.meanObs,1),round(Sd.meanMod,1)};
                switch q
                    case 'Current speed', P1.obs = O.speed(rr); P1.mod = ms; P1.unit = 'm/s';
                    case 'Current direction', P1.obs = O.dir(rr); P1.mod = md; P1.unit = 'deg';
                    case 'Current u (east)', P1.obs = O.u(rr); P1.mod = mu; P1.unit = 'm/s';
                    otherwise, P1.obs = O.v(rr); P1.mod = mv; P1.unit = 'm/s';
                end
                P1.name = q;
                P1.all = [O.speed(rr) ms O.dir(rr) md O.u(rr) mu O.v(rr) mv];
            end
            tbl.Data = rows;
            res = struct('P',P1,'rows',{rows},'lab',lab,'obs',ddObs.Value,'isWL',isWL);
            drawPlots();
            app.log(sprintf('Validation %s vs %s: %d pairs.',ddObs.Value,lab,numel(to)));
        catch ME
            app.fail(ME,'Validation');
        end
    end

    function ii = modelIdx(M,toUTC)
        tm = app.toUTC(M,M.time);
        i0 = find(tm >= min(toUTC),1); i1 = find(tm <= max(toUTC),1,'last');
        if isempty(i0) || isempty(i1) || i1 < i0
            error('Model and observation periods do not overlap (check the CSV time zone).');
        end
        i0 = max(i0-1,1); i1 = min(i1+1,M.nt());
        if cbSpin.Value, i0 = max(i0,app.spinIndex(M)); end
        ii = i0:i1;
    end

    function r = metricRow(nm,S)
        r = {nm,S.N,round(S.bias,4),round(S.RMSE,4),round(S.MAE,4),round(S.R,3),round(S.Willmott,3), ...
            round(S.NSE,3),round(S.SI,3),round(S.meanObs,4),round(S.meanMod,4)};
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function drawPlots()
        delete(P.Children);
        Q = res.P;
        tl = tiledlayout(P,2,2,'TileSpacing','compact','Padding','compact');
        a1 = nexttile(tl,[1 2]); hold(a1,'on');
        x = datetime(Q.t + app.Set.dispTZ/24,'ConvertFrom','datenum');
        plot(a1,x,Q.obs,'.','Color',[0.2 0.2 0.2],'MarkerSize',8,'DisplayName',['Observed: ' app.obsName(res.obs)]);
        sty = '-'; if strcmp(Q.unit,'deg'), sty = '.'; end
        plot(a1,x,Q.mod,sty,'Color',[0 0.35 0.85],'LineWidth',1.2,'MarkerSize',8,'DisplayName',['Model: ' res.lab]);
        grid(a1,'on'); box(a1,'on'); ylabel(a1,sprintf('%s (%s)',Q.name,Q.unit));
        xlabel(a1,['Time (' app.tzLabel() ')']); legend(a1,'Location','best','Interpreter','none');
        title(a1,sprintf('%s: observed vs model',Q.name),'Interpreter','none');
        a2 = nexttile(tl); hold(a2,'on');
        scatter(a2,Q.obs,Q.mod,10,[0 0.35 0.85],'filled','MarkerFaceAlpha',0.5);
        lim = [min([Q.obs;Q.mod]) max([Q.obs;Q.mod])];
        if all(isfinite(lim)) && diff(lim) > 0
            plot(a2,lim,lim,'k--'); a2.XLim = lim; a2.YLim = lim;
        end
        axis(a2,'square'); grid(a2,'on'); box(a2,'on');
        xlabel(a2,['Observed (' Q.unit ')']); ylabel(a2,['Model (' Q.unit ')']); title(a2,'Scatter (1:1 line)');
        a3 = nexttile(tl);
        e = Q.mod - Q.obs; if strcmp(Q.unit,'deg'), e = mod(e+180,360)-180; end
        histogram(a3,e(isfinite(e)),30,'FaceColor',[0.5 0.5 0.8]);
        grid(a3,'on'); box(a3,'on'); xlabel(a3,['Model - observed (' Q.unit ')']); ylabel(a3,'Count');
        title(a3,'Error distribution');
    end

    function exportMetrics(~,~)
        if isempty(res), app.warn('Compare first.'); return; end
        [f,p] = uiputfile('*.csv','Save metrics',fullfile(app.RunDir,'validation_metrics.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# Validation: observed %s vs model %s\n',res.obs,res.lab);
            fprintf(fx,'%s\n',strjoin(tbl.ColumnName',','));
            for i = 1:size(res.rows,1)
                r = res.rows(i,:);
                s = cellfun(@(v) num2str(v),r,'UniformOutput',false);
                fprintf(fx,'%s\n',strjoin(s,','));
            end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export');
        end
    end

    function exportPairs(~,~)
        if isempty(res), app.warn('Compare first.'); return; end
        [f,p] = uiputfile('*.csv','Save paired data',fullfile(app.RunDir,'validation_pairs.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            Q = res.P; fx = fopen(fullfile(p,f),'w');
            ts = cellstr(datestr(Q.t + app.Set.dispTZ/24,'yyyy-mm-dd HH:MM:SS'));
            if res.isWL
                fprintf(fx,'time_%s,eta_obs,eta_model\n',strrep(app.tzLabel(),' ','_'));
                for i = 1:numel(ts), fprintf(fx,'%s,%.5g,%.5g\n',ts{i},Q.obs(i),Q.mod(i)); end
            else
                fprintf(fx,'time_%s,speed_obs,speed_model,dir_obs,dir_model,u_obs,u_model,v_obs,v_model\n',strrep(app.tzLabel(),' ','_'));
                for i = 1:numel(ts), fprintf(fx,['%s' repmat(',%.5g',1,8) '\n'],ts{i},Q.all(i,:)); end
            end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export');
        end
    end

    function saveFig(~,~)
        if isempty(res), app.warn('Compare first.'); return; end
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'validation.png'));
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
