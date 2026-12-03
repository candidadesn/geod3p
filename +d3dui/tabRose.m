function tabRose(app,tab)
%TABROSE  Current rose (joint speed / direction frequency).
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Data source',[22 22 22 22]);
d3dui.lbl(g,1,1,'Source');
ddSrc = d3dui.dd(g,1,2,d3dui.sources(app),[],@srcChanged);
d3dui.lbl(g,2,1,'Station / point');
ddItem = d3dui.dd(g,2,2,{'(none available)'},[]);
d3dui.lbl(g,3,1,'Layer');
ddLay = d3dui.dd(g,3,2,{'Surface','Bottom','Depth average','Layer K'},'Depth average',@layChanged);
d3dui.lbl(g,4,1,'Layer K');
spK = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off'); d3dui.at(spK,4,2);

g = d3dui.section(C,'2. Period (model sources)',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

g = d3dui.section(C,'3. Rose settings',[22 22 22 22 22 22]);
d3dui.lbl(g,1,1,'Tide phase');
ddPhase = d3dui.dd(g,1,2,{'All data','Flood (rising water level)','Ebb (falling water level)'},[]);
d3dui.lbl(g,2,1,'Direction sectors');
ddSec = d3dui.dd(g,2,2,{'8','16','32','36'},'16');
d3dui.lbl(g,3,1,'Convention');
ddConv = d3dui.dd(g,3,2,{'Going to (oceanographic)','Coming from'},[]);
d3dui.lbl(g,4,1,'Speed classes');
ddBins = d3dui.dd(g,4,2,{'Automatic','Manual'},[],@binsChanged);
d3dui.lbl(g,5,1,'Class edges (m/s)');
efBins = uieditfield(g,'text','Value','0 0.1 0.2 0.3 0.5 0.75','Enable','off'); d3dui.at(efBins,5,2);
d3dui.lbl(g,6,1,'Colour map');
ddCmap = d3dui.dd(g,6,2,d3d.cmap(),'Ocean speed');

g = d3dui.section(C,'4. Compute & export',[30 26 54]);
d3dui.btn(g,1,[1 2],'Compute current rose',@compute,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,2,[1 2]);
uibutton(gb,'push','Text','Save figure ...','ButtonPushedFcn',@saveFig);
uibutton(gb,'push','Text','Export table (CSV) ...','ButtonPushedFcn',@exportCsv);
lblSum = d3dui.lbl(g,3,[1 2],'','WordWrap','on','FontColor',[0 0.3 0.5]);

R = uigridlayout(G,[1 2],'ColumnWidth',{'1x',430},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
ax = uiaxes(R); ax.Layout.Column = 1; axis(ax,'off'); title(ax,'Current rose');
tbl = uitable(R,'RowName',{}); tbl.Layout.Column = 2;

res = [];
app.addHook(@hook);

% =====================================================================
    function binsChanged(~,~)
        efBins.Enable = matlab.lang.OnOffSwitchState(strcmp(ddBins.Value,'Manual'));
    end

    function layChanged(~,~)
        spK.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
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
        km = 1; if ~isempty(M), km = M.kmax; end
        ddLay.Enable = matlab.lang.OnOffSwitchState(km > 1); spK.Limits = [1 max(km,2)];
    end

    function compute(~,~)
        try
            lay = find(strcmp(ddLay.Items,ddLay.Value));
            d = app.busy('Current rose','Reading data ...'); c = onCleanup(@() delete(d));
            [S,~,lab] = d3dui.getSeries(app,ddSrc.Value,ddItem.Value,{'speed','dir','eta'},TR,lay,spK.Value, ...
                @(f) cbk(d,f));
            sp = S.speed(:); di = S.dir(:);
            if ~strcmp(ddPhase.Value,'All data')
                e = S.eta(:);
                if all(isnan(e)), error('Tide-phase filtering needs water level at the same location.'); end
                de = gradient(e);
                if startsWith(ddPhase.Value,'Flood'), k = de > 0; else, k = de < 0; end
                sp = sp(k); di = di(k);
            end
            if nnz(isfinite(sp)) < 3, error('Not enough valid current data.'); end
            if strcmp(ddBins.Value,'Manual')
                ed = str2num(efBins.Value); %#ok<ST2NM>
                if isempty(ed) || any(diff(ed) <= 0), error('Class edges must be increasing numbers.'); end
            else
                ed = autoEdges(sp);
            end
            nS = str2double(ddSec.Value);
            Ro = d3d.roseCalc(sp,di,nS,ed,startsWith(ddConv.Value,'Coming'));
            ttl = sprintf('%s | %s | %s',lab,ddLay.Value,ddPhase.Value);
            d3d.roseDraw(ax,Ro,ddCmap.Value,ttl,'m/s');
            % table
            sl = sectorNames(nS);
            D = [sl(:) num2cell(round(Ro.pct,2)) num2cell(round(sum(Ro.pct,2),2))];
            D(end+1,:) = [{'Total'} num2cell(round(sum(Ro.pct,1),2)) {round(sum(Ro.pct(:)),2)}];
            tbl.ColumnName = [{'Sector'} strcat(Ro.labels,' m/s') {'Total %'}];
            tbl.Data = D;
            lblSum.Text = sprintf(['n = %d | mean speed %.3f m/s | max %.3f m/s | most frequent sector %g%s | ' ...
                'resultant %.3f m/s towards %.0f%s'],Ro.n,Ro.meanSpeed,Ro.maxSpeed,Ro.dominant,char(176), ...
                Ro.resSpeed,Ro.resDir,char(176));
            res = struct('R',Ro,'lab',lab,'sl',{sl});
            app.log(['Current rose computed: ' lab]);
        catch ME
            app.fail(ME,'Current rose');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function saveFig(~,~)
        if isempty(res), app.warn('Compute a rose first.'); return; end
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'current_rose.png'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            exportgraphics(ax,fullfile(p,f),'Resolution',200,'BackgroundColor','white');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save figure');
        end
    end

    function exportCsv(~,~)
        if isempty(res), app.warn('Compute a rose first.'); return; end
        [f,p] = uiputfile('*.csv','Save frequency table',fullfile(app.RunDir,'current_rose.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            Ro = res.R; fx = fopen(fullfile(p,f),'w');
            if Ro.comingFrom, cv = 'coming from'; else, cv = 'going to'; end
            fprintf(fx,'# Current rose: %s; n = %d; direction %s; values in %% of time\n',res.lab,Ro.n,cv);
            fprintf(fx,'sector,centre_deg,%s,total\n',strjoin(strcat('speed_',strrep(Ro.labels,' ','')),','));
            for s = 1:size(Ro.pct,1)
                fprintf(fx,'%s,%g%s,%.3f\n',res.sl{s},Ro.centers(s),sprintf(',%.3f',Ro.pct(s,:)),sum(Ro.pct(s,:)));
            end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export table');
        end
    end
end

function ed = autoEdges(sp)
v = sort(sp(isfinite(sp))); p = v(max(1,ceil(0.98*numel(v))));
if p <= 0, p = max(v); end
if p <= 0, p = 0.1; end
st = niceStep(p/5);
ed = 0:st:st*5;
end

function s = niceStep(x)
e = 10^floor(log10(x)); f = x/e;
if f < 1.5, s = e; elseif f < 3.5, s = 2*e; elseif f < 7.5, s = 5*e; else, s = 10*e; end
end

function L = sectorNames(n)
if n == 16
    L = {'N','NNE','NE','ENE','E','ESE','SE','SSE','S','SSW','SW','WSW','W','WNW','NW','NNW'};
elseif n == 8
    L = {'N','NE','E','SE','S','SW','W','NW'};
else
    L = arrayfun(@(a) sprintf('%g',a),(0:n-1)*360/n,'UniformOutput',false);
end
end
