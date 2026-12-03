function tabTide(app,tab)
%TABTIDE  Harmonic tidal analysis, tidal type, datums and prediction.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Water-level source',[22 22]);
d3dui.lbl(g,1,1,'Source');
ddSrc = d3dui.dd(g,1,2,d3dui.sources(app),[],@srcChanged);
d3dui.lbl(g,2,1,'Station / point');
ddItem = d3dui.dd(g,2,2,{'(none available)'},[]);

g = d3dui.section(C,'2. Period (model sources)',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

g = d3dui.section(C,'3. Constituents',[22 150 34]);
cbAuto = d3dui.chk(g,1,[1 2],'Automatic selection (Rayleigh criterion)',true,@autoChanged);
Call = d3d.tideConstituents();
lbC = uilistbox(g,'Items',{Call.name},'Multiselect','on','Value',{'M2','S2','N2','K2','K1','O1','P1','Q1','M4','MS4'}, ...
    'Enable','off');
d3dui.at(lbC,2,[1 2]);
d3dui.lbl(g,3,[1 2],['Automatic: from the list, constituents that the record length can separate. ' ...
    'Phases are Greenwich phase lags (UTC); nodal corrections applied.'],'WordWrap','on','FontSize',9,'FontColor',[0.4 0.4 0.4]);

g = d3dui.section(C,'4. Analyse',[30 26]);
d3dui.btn(g,1,[1 2],'Run harmonic analysis',@analyse,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,2,[1 2]);
uibutton(gb,'push','Text','Export constants ...','ButtonPushedFcn',@exportConst);
uibutton(gb,'push','Text','Save figure ...','ButtonPushedFcn',@saveFig);

g = d3dui.section(C,'5. Prediction',[22 22 22 26]);
d3dui.lbl(g,1,1,'Start');
efP0 = uieditfield(g,'text','Value',datestr(floor(now),'yyyy-mm-dd HH:MM')); d3dui.at(efP0,1,2);
d3dui.lbl(g,2,1,'End');
efP1 = uieditfield(g,'text','Value',datestr(floor(now)+30,'yyyy-mm-dd HH:MM')); d3dui.at(efP1,2,2);
d3dui.lbl(g,3,1,'Interval (min)');
nfDt = d3dui.num(g,3,2,60,[],'Limits',[1 1440]);
d3dui.btn(g,4,[1 2],'Predict, plot and export CSV ...',@predict);

R = uigridlayout(G,[2 2],'RowHeight',{'1x','1x'},'ColumnWidth',{'1x',400},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
P = uipanel(R,'BorderType','none','BackgroundColor','w'); d3dui.at(P,[1 2],1);
tbl = uitable(R,'RowName',{},'ColumnName',{'Constituent','Speed (deg/h)','Period (h)','Amplitude (m)','Phase g (deg, UTC)'});
d3dui.at(tbl,1,2);
txt = uitextarea(R,'Editable','off','FontName','Consolas'); d3dui.at(txt,2,2);
txt.Value = {'Run the analysis to see tidal type and datums.'};

res = [];
app.addHook(@hook);

% =====================================================================
    function autoChanged(~,~)
        lbC.Enable = matlab.lang.OnOffSwitchState(~cbAuto.Value);
    end

    function hook(what)
        if any(strcmp(what,{'models','points','obs','labels'}))
            v = ddSrc.Value; L = d3dui.sources(app); ddSrc.Items = L;
            if any(strcmp(L,v)), ddSrc.Value = v; end
            srcChanged();
        elseif strcmp(what,'time') && ~isempty(TR.M)
            TR.setModel(TR.M,true);
        end
    end

    function srcChanged(~,~)
        [~,it] = d3dui.sources(app,ddSrc.Value);
        v = ddItem.Value; ddItem.Items = it; if any(strcmp(it,v)), ddItem.Value = v; end
        M = [];
        switch ddSrc.Value
            case 'History station (trih)', M = app.His;
            case 'Extraction point (trim)', M = app.Map;
        end
        if isempty(M), TR.setModel([]); else, TR.setModel(M,true); end
    end

    function analyse(~,~)
        try
            d = app.busy('Tide analysis','Reading water level ...'); c = onCleanup(@() delete(d));
            [S,~,lab] = d3dui.getSeries(app,ddSrc.Value,ddItem.Value,{'eta'},TR,1,1,@(f) cbk(d,f));
            if nnz(isfinite(S.eta)) < 24, error('Not enough valid water-level values (need at least 24).'); end
            names = lbC.Value; if ischar(names), names = {names}; end
            if cbAuto.Value, names = {Call.name}; end
            d.Message = 'Least-squares fit ...'; d.Indeterminate = 'on';
            Rt = d3d.tideFit(S.tUTC,S.eta,names,cbAuto.Value);
            D = d3d.tideDatums(Rt);
            [~,o] = sort(Rt.amp,'descend');
            T = cell(numel(o),5);
            for i = 1:numel(o)
                j = o(i);
                T(i,:) = {Rt.names{j},round(Rt.speed(j),7),round(Rt.period(j),4),round(Rt.amp(j),4),round(Rt.phase(j),1)};
            end
            tbl.Data = T;
            L = {sprintf('Location : %s',lab), ...
                sprintf('Record   : %s to %s (%.1f days, %d values)', ...
                    datestr(min(S.tDisp),'yyyy-mm-dd HH:MM'),datestr(max(S.tDisp),'yyyy-mm-dd HH:MM'),Rt.T/24,Rt.n), ...
                sprintf('Time zone: %s (display); phases in UTC',app.tzLabel()), '', ...
                sprintf('MSL (Z0)            : %8.4f m',D.MSL), ...
                sprintf('Formzahl F          : %8.3f  -> %s',D.F,D.type), ...
                sprintf('HHWL  Z0+(M2+S2+K1+O1+P1+K2): %8.4f m',D.HHWL), ...
                sprintf('LLWL  Z0-(M2+S2+K1+O1+P1+K2): %8.4f m',D.LLWL), ...
                sprintf('MHWS  %8.4f m   MLWS  %8.4f m',D.MHWS,D.MLWS), ...
                sprintf('MHWN  %8.4f m   MLWN  %8.4f m',D.MHWN,D.MLWN), ...
                sprintf('HAT / LAT (1-yr prediction): %.4f / %.4f m',D.HAT1y,D.LAT1y), ...
                sprintf('Observed max / min  : %.4f / %.4f m',max(S.eta),min(S.eta)), '', ...
                sprintf('Residual RMS        : %.4f m',Rt.rms), ...
                sprintf('Variance explained  : %.1f %%',Rt.varExpl), ...
                sprintf('Constituents        : %d',numel(Rt.names))};
            if any(strcmp(Rt.names,'K1')) && ~any(strcmp(Rt.names,'P1'))
                L{end+1} = 'Note: P1 / K2 need ~6 months of data; included only if resolvable.';
            end
            txt.Value = L;
            res = struct('R',Rt,'D',D,'S',S,'lab',lab);
            drawPlots();
            app.log(sprintf('Tide analysis: %s, F = %.2f (%s).',lab,D.F,D.type));
        catch ME
            app.fail(ME,'Tide analysis');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function drawPlots(pred)
        if nargin < 1, pred = []; end
        delete(P.Children);
        tl = tiledlayout(P,2,1,'TileSpacing','compact','Padding','compact');
        a1 = nexttile(tl); hold(a1,'on');
        S = res.S; x = datetime(S.tDisp,'ConvertFrom','datenum');
        ok = isfinite(S.eta(:)) & isfinite(S.tUTC(:));
        xf = datetime(res.R.tUTC + app.Set.dispTZ/24,'ConvertFrom','datenum');
        plot(a1,x,S.eta,'-','Color',[0.6 0.6 0.6],'DisplayName','Data');
        plot(a1,xf,res.R.fit,'-','Color',[0 0.3 0.8],'DisplayName','Harmonic fit');
        if ~isempty(pred)
            plot(a1,datetime(pred.t,'ConvertFrom','datenum'),pred.y,'-','Color',[0.85 0.3 0], ...
                'DisplayName','Prediction');
        end
        grid(a1,'on'); box(a1,'on'); ylabel(a1,'Water level (m)');
        legend(a1,'Location','best'); title(a1,res.lab,'Interpreter','none');
        a2 = nexttile(tl);
        plot(a2,xf,res.R.obs - res.R.fit,'-','Color',[0.5 0 0.5]);
        grid(a2,'on'); box(a2,'on'); ylabel(a2,'Residual (m)');
        xlabel(a2,['Time (' app.tzLabel() ')']);
        title(a2,sprintf('Residual (non-tidal), RMS %.3f m',res.R.rms),'FontWeight','normal');
        if nnz(ok) == 0, return; end
    end

    function exportConst(~,~)
        if isempty(res), app.warn('Run the analysis first.'); return; end
        [f,p] = uiputfile('*.csv','Save tidal constants',fullfile(app.RunDir,'tidal_constants.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            Rt = res.R; D = res.D; fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# Harmonic analysis: %s; Greenwich phase (UTC); nodal corrections applied\n',res.lab);
            fprintf(fx,'# MSL=%.4f; Formzahl=%.3f (%s); HHWL=%.4f; LLWL=%.4f; MHWS=%.4f; MLWS=%.4f; RMS=%.4f\n', ...
                D.MSL,D.F,D.type,D.HHWL,D.LLWL,D.MHWS,D.MLWS,Rt.rms);
            fprintf(fx,'constituent,speed_deg_per_h,period_h,amplitude_m,phase_deg_utc\n');
            for i = 1:numel(Rt.names)
                fprintf(fx,'%s,%.7f,%.5f,%.5f,%.2f\n',Rt.names{i},Rt.speed(i),Rt.period(i),Rt.amp(i),Rt.phase(i));
            end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export');
        end
    end

    function predict(~,~)
        if isempty(res), app.warn('Run the analysis first.'); return; end
        try
            t0 = datenum(efP0.Value,'yyyy-mm-dd HH:MM'); t1 = datenum(efP1.Value,'yyyy-mm-dd HH:MM');
        catch
            app.warn('Dates must be written as yyyy-mm-dd HH:MM.'); return
        end
        if t1 <= t0, app.warn('End must be after start.'); return; end
        if (t1 - t0) > 3700, app.warn('Prediction period limited to ~10 years.'); return; end
        td = (t0:nfDt.Value/1440:t1)';
        y = d3d.tidePredict(res.R,td - app.Set.dispTZ/24);
        drawPlots(struct('t',td,'y',y));
        [f,p] = uiputfile('*.csv','Save prediction',fullfile(app.RunDir,'tide_prediction.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# Tide prediction from harmonic constants of %s\n',res.lab);
            fprintf(fx,'time_%s,eta_m\n',strrep(app.tzLabel(),' ','_'));
            ts = cellstr(datestr(td,'yyyy-mm-dd HH:MM:SS'));
            for i = 1:numel(td), fprintf(fx,'%s,%.4f\n',ts{i},y(i)); end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Prediction');
        end
    end

    function saveFig(~,~)
        if isempty(res), app.warn('Run the analysis first.'); return; end
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'tide_analysis.png'));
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
