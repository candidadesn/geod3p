function tabDrogues(app,tab)
%TABDROGUES  Drogue (trid) tracks on a map with basemap, statistics and export.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Drogues',[150 26]);
lbD = uilistbox(g,'Items',{'(load a trid file)'},'Multiselect','on'); d3dui.at(lbD,1,[1 2]);
d3dui.btn(g,2,1,'Select all',@(~,~)selAll(true));
d3dui.btn(g,2,2,'Select none',@(~,~)selAll(false));

g = d3dui.section(C,'2. Period',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

g = d3dui.section(C,'3. Display',[22 22 22 22 22 22]);
d3dui.lbl(g,1,1,'Colour tracks by');
ddCol = d3dui.dd(g,1,2,{'Drogue','Time (elapsed hours)'},[]);
d3dui.lbl(g,2,1,'Basemap');
ddBase = d3dui.dd(g,2,2,app.basemapNames(),'None');
d3dui.lbl(g,3,1,'Line width');
spLW = uispinner(g,'Limits',[0.5 5],'Step',0.5,'Value',1.5); d3dui.at(spLW,3,2);
cbSE = d3dui.chk(g,4,1,'Start / end markers',true);
cbLab = d3dui.chk(g,4,2,'Labels',true);
cbLand = d3dui.chk(g,5,[1 2],'Show model land mask (needs trim file)',true);
cbFit = d3dui.chk(g,6,[1 2],'Zoom to tracks (otherwise model extent)',true);

g = d3dui.section(C,'4. Plot & export',[30 26]);
d3dui.btn(g,1,[1 2],'Plot tracks',@plotIt,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,2,[1 2]);
uibutton(gb,'push','Text','Export CSV ...','ButtonPushedFcn',@exportCsv);
uibutton(gb,'push','Text','Save figure ...','ButtonPushedFcn',@saveFig);

R = uigridlayout(G,[2 1],'RowHeight',{'1x',190},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
ax = uiaxes(R); title(ax,'Drogue tracks');
tbl = uitable(R,'RowName',{},'ColumnName',{'Drogue','Start','End','Track length (km)', ...
    'Net displacement (km)','Mean speed (m/s)','Max speed (m/s)','Net direction (deg, to)'});

res = [];
app.addHook(@hook);

% =====================================================================
    function selAll(v)
        if v, lbD.Value = lbD.Items; else, lbD.Value = {}; end
    end

    function hook(what)
        switch what
            case 'models'
                M = app.Dro; res = [];
                if isempty(M), lbD.Items = {'(load a trid file)'}; TR.setModel([]); return; end
                it = arrayfun(@(i) sprintf('%d. %s',i,M.drogues{i}),1:numel(M.drogues),'UniformOutput',false);
                lbD.Items = it; lbD.Value = it;
                TR.setModel(M);
            case 'time'
                if ~isempty(app.Dro), TR.setModel(app.Dro,true); end
        end
    end

    function plotIt(~,~)
        M = app.Dro;
        try
            if isempty(M), error('Load a trid file in the Project tab.'); end
            v = lbD.Value; if ischar(v), v = {v}; end
            k = find(ismember(lbD.Items,v));
            if isempty(k), error('Select at least one drogue.'); end
            ii = TR.idx();
            d = app.busy('Drogues',sprintf('Reading %d positions ...',numel(ii))); c = onCleanup(@() delete(d));
            [X,Y] = M.droXY(ii,@(f) cbk(d,f));
            X = X(:,k); Y = Y(:,k); tt = M.time(ii);
            res = struct('X',X,'Y',Y,'t',tt,'k',k);
            % ---- map ----
            Mm = []; if cbLand.Value, Mm = app.Map; end
            ext = [min(X(:)) max(X(:)) min(Y(:)) max(Y(:))];
            if ~cbFit.Value && ~isempty(app.Map)
                ext = [min(app.Map.xcor(:)) max(app.Map.xcor(:)) min(app.Map.ycor(:)) max(app.Map.ycor(:))];
            end
            if any(~isfinite(ext)), error('No valid drogue positions in the selected period.'); end
            dx = max(diff(ext(1:2)),1e-3); dy = max(diff(ext(3:4)),1e-3);
            ext = ext + [-0.08 0.08 -0.08 0.08].*[dx dx dy dy];
            o = struct('showColor',false,'showVec',false,'landMask',~isempty(Mm),'extent',ext, ...
                'geo',M.spherical,'lat0',mean(Y(:),'omitnan'),'legend',false,'title', ...
                sprintf('Drogue tracks %s to %s %s',app.tstr1(M,ii(1)),app.tstr1(M,ii(end)),app.tzLabel()));
            V = d3d.MapView(ax,Mm,o);
            if ~isempty(Mm), V.opt.geo = M.spherical; V.opt.extent = ext; end
            if ~strcmp(ddBase.Value,'None') && (M.spherical || app.Set.cartIsUTM)
                d.Message = 'Downloading basemap ...';
                bo = app.baseOpts(M,1400); bo.geo = M.spherical;
                B = d3d.basemap(ddBase.Value,ext(1:2),ext(3:4),bo);
                if B.ok, V.base = B; else, app.log(B.msg); end
            end
            V.build();
            hold(ax,'on');
            cols = lines(numel(k)); hrs = (tt - tt(1))*24;
            byTime = startsWith(ddCol.Value,'Time');
            hl = gobjects(0);
            for i = 1:numel(k)
                if byTime
                    patch(ax,'XData',[X(:,i);NaN],'YData',[Y(:,i);NaN],'CData',[hrs(:);NaN], ...
                        'EdgeColor','interp','FaceColor','none','LineWidth',spLW.Value,'HitTest','off');
                else
                    hl(end+1) = plot(ax,X(:,i),Y(:,i),'-','Color',cols(i,:),'LineWidth',spLW.Value, ...
                        'DisplayName',M.drogues{k(i)}); %#ok<AGROW>
                end
                if cbSE.Value
                    j0 = find(isfinite(X(:,i)),1); j1 = find(isfinite(X(:,i)),1,'last');
                    if ~isempty(j0)
                        plot(ax,X(j0,i),Y(j0,i),'o','MarkerFaceColor',[0.1 0.7 0.1],'MarkerEdgeColor','k','MarkerSize',7,'HandleVisibility','off');
                        plot(ax,X(j1,i),Y(j1,i),'s','MarkerFaceColor',[0.85 0.1 0.1],'MarkerEdgeColor','k','MarkerSize',7,'HandleVisibility','off');
                        if cbLab.Value
                            text(ax,X(j0,i),Y(j0,i),['  ' M.drogues{k(i)}],'FontSize',8,'Interpreter','none','Clipping','on');
                        end
                    end
                end
            end
            if byTime
                colormap(ax,d3d.cmap('turbo')); cb = colorbar(ax);
                cb.Label.String = sprintf('Hours since %s %s',app.tstr1(M,ii(1)),app.tzLabel());
                ax.CLim = [0 max(hrs(end),1e-6)];
            elseif ~isempty(hl)
                legend(ax,hl,'Location','eastoutside','Interpreter','none');
            end
            % ---- statistics ----
            D = cell(numel(k),8);
            for i = 1:numel(k)
                [L,net,ms,mx,nd] = trackStats(X(:,i),Y(:,i),tt,M.spherical);
                ok = find(isfinite(X(:,i)));
                if isempty(ok), t0s = '-'; t1s = '-';
                else, t0s = app.tstr1(M,ii(ok(1))); t1s = app.tstr1(M,ii(ok(end))); end
                D(i,:) = {M.drogues{k(i)},t0s,t1s,round(L,3),round(net,3),round(ms,4),round(mx,4),round(nd,1)};
            end
            tbl.Data = D;
            app.log(sprintf('Plotted %d drogue track(s), %d steps.',numel(k),numel(ii)));
        catch ME
            app.fail(ME,'Drogues');
        end
    end

    function stop = cbk(d,f)
        d.Value = min(f,1); stop = d.CancelRequested;
    end

    function exportCsv(~,~)
        if isempty(res), app.warn('Plot tracks first.'); return; end
        [f,p] = uiputfile('*.csv','Save drogue tracks',fullfile(app.RunDir,'drogue_tracks.csv'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            M = app.Dro;
            fx = fopen(fullfile(p,f),'w');
            fprintf(fx,'# GeoD3P drogue tracks from %s\n',M.name);
            if M.spherical, xn = 'lon'; yn = 'lat'; else, xn = 'x'; yn = 'y'; end
            fprintf(fx,'time_%s,drogue,%s,%s\n',strrep(app.tzLabel(),' ','_'),xn,yn);
            ts = cellstr(datestr(app.tdisp(M,res.t),'yyyy-mm-dd HH:MM:SS'));
            for i = 1:numel(res.k)
                for j = 1:numel(ts)
                    if isfinite(res.X(j,i))
                        fprintf(fx,'%s,%s,%.7f,%.7f\n',ts{j},M.drogues{res.k(i)},res.X(j,i),res.Y(j,i));
                    end
                end
            end
            fclose(fx);
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export CSV');
        end
    end

    function saveFig(~,~)
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'drogue_tracks.png'));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            exportgraphics(ax,fullfile(p,f),'Resolution',200,'BackgroundColor','white');
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Save figure');
        end
    end
end

function [L,net,ms,mx,nd] = trackStats(x,y,t,geo)
ok = isfinite(x) & isfinite(y);
x = x(ok); y = y(ok); t = t(ok);
L = 0; net = 0; ms = NaN; mx = NaN; nd = NaN;
if numel(x) < 2, return; end
if geo
    seg = hav(x(1:end-1),y(1:end-1),x(2:end),y(2:end));
    net = hav(x(1),y(1),x(end),y(end));
    dxe = (x(end)-x(1))*cosd(mean(y)); dyn = y(end)-y(1);
else
    seg = hypot(diff(x),diff(y))/1000;
    net = hypot(x(end)-x(1),y(end)-y(1))/1000;
    dxe = x(end)-x(1); dyn = y(end)-y(1);
end
L = sum(seg);
dts = diff(t)*86400;
ms = L*1000/max((t(end)-t(1))*86400,eps);
v = seg*1000./dts; v = v(isfinite(v));
if ~isempty(v), mx = max(v); end
nd = mod(atan2(dxe,dyn)*180/pi,360);
end

function d = hav(lo1,la1,lo2,la2)
R = 6371.0088;
p1 = la1*pi/180; p2 = la2*pi/180; dp = p2-p1; dl = (lo2-lo1)*pi/180;
a = sin(dp/2).^2 + cos(p1).*cos(p2).*sin(dl/2).^2;
d = 2*R*asin(min(1,sqrt(a)));
end
