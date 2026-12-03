function tab3D(app,tab)
%TAB3D  Vertical structure of 3D (sigma-layer) runs: transect sections and point profiles.
G = uigridlayout(tab,[1 2],'ColumnWidth',{370,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Location',[22 210 26 22]);
d3dui.lbl(g,1,1,'Mode');
ddMode = d3dui.dd(g,1,2,{'Vertical section along a transect','Time-depth profile at a point'},[],@modeChanged);
axL = uiaxes(g); d3dui.at(axL,2,[1 2]);
btPick = uibutton(g,'state','Text','Pick on map','ValueChangedFcn',@pickMode); d3dui.at(btPick,3,1);
d3dui.btn(g,3,2,'Clear',@clearPts);
lbInfo = d3dui.lbl(g,4,[1 2],'Click vertices of the transect on the map.','FontColor',[0.35 0.35 0.35]);

g = d3dui.section(C,'2. Variable',[22 22 22]);
d3dui.lbl(g,1,1,'Variable');
ddVar = d3dui.dd(g,1,2,{'(load a 3D trim file)'},[]);
d3dui.lbl(g,2,1,'Colour limits');
gl = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',4); d3dui.at(gl,2,2);
efMin = uieditfield(gl,'numeric','AllowEmpty','on','Value',[],'Placeholder','auto');
efMax = uieditfield(gl,'numeric','AllowEmpty','on','Value',[],'Placeholder','auto');
d3dui.lbl(g,3,1,'Colormap');
ddCm = d3dui.dd(g,3,2,{'turbo','parula','Haline','Thermal','Blue-White-Red (diverging)','Ocean speed'},[]);

g = d3dui.section(C,'3. Section time',[22 18]);
TS = d3dui.TimeRange(app,g,1,true);
g = d3dui.section(C,'4. Period (time-depth profile)',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);

g = d3dui.section(C,'5. Plot & export',[30 26]);
d3dui.btn(g,1,[1 2],'Plot',@plotIt,'FontWeight','bold','BackgroundColor',[0.86 0.92 1]);
gb = uigridlayout(g,[1 2],'Padding',[0 0 0 0],'ColumnSpacing',6); d3dui.at(gb,2,[1 2]);
uibutton(gb,'push','Text','Export CSV ...','ButtonPushedFcn',@exportCsv);
uibutton(gb,'push','Text','Save figure ...','ButtonPushedFcn',@saveFig);

P = uipanel(G,'BorderType','none','BackgroundColor','w'); P.Layout.Row = 1; P.Layout.Column = 2;
pts = zeros(0,2); res = []; hPts = [];
app.addHook(@hook);
modeChanged();

% =====================================================================
    function hook(what)
        M = app.Map;
        switch what
            case 'models'
                res = []; pts = zeros(0,2); cla(axL);
                if isempty(M) || M.kmax < 2
                    ddVar.Items = {'(load a 3D trim file)'}; ddVar.ItemsData = {};
                    TS.setModel([]); TR.setModel([]); return
                end
                [ids,labs] = vars(M); ddVar.Items = labs; ddVar.ItemsData = ids;
                TS.setModel(M); TR.setModel(M);
                drawLocator();
            case 'time'
                if ~isempty(M), TS.setModel(M,true); TR.setModel(M,true); end
        end
    end

    function [ids,labs] = vars(M)
        ids = {'speed','u','v'}; labs = {'Current speed (m/s)','Current u, east (m/s)','Current v, north (m/s)'};
        for c = 1:numel(M.namcon)
            ids{end+1} = sprintf('con:%d',c); [~,u] = M.prodInfo(ids{end}); %#ok<AGROW>
            labs{end+1} = M.namcon{c}; if ~isempty(u), labs{end} = sprintf('%s (%s)',labs{end},u); end %#ok<AGROW>
        end
        if ~isempty(M.sedIdx), ids{end+1} = 'ssc'; labs{end+1} = 'Total suspended sediment (kg/m3)'; end
        if M.has('RHO'), ids{end+1} = 'raw:RHO'; labs{end+1} = 'Density (kg/m3)'; end
    end

    function modeChanged(~,~)
        sec = startsWith(ddMode.Value,'Vertical');
        if sec, lbInfo.Text = 'Click vertices of the transect on the map.';
        else, lbInfo.Text = 'Click one point on the map.'; end
        pts = zeros(0,2); drawPts();
    end

    function drawLocator()
        M = app.Map; if isempty(M), return; end
        V = d3d.MapView(axL,M,struct('cmap','Deep (bathymetry)','cbLabel','Depth (m)','title','', ...
            'north',false,'legend',false,'fontSize',8));
        V.build(); V.update(M.dps0,[],[]);
        hPts = []; drawPts(); pickMode();
    end

    function pickMode(~,~)
        if btPick.Value
            try, disableDefaultInteractivity(axL); catch, end %#ok<NOCOM>
            set(axL.Children,'HitTest','off'); axL.ButtonDownFcn = @onClick;
        else
            axL.ButtonDownFcn = '';
            try, enableDefaultInteractivity(axL); catch, end %#ok<NOCOM>
        end
    end

    function onClick(~,evt)
        try, p = evt.IntersectionPoint; catch, p = axL.CurrentPoint(1,:); end
        if startsWith(ddMode.Value,'Vertical'), pts(end+1,:) = p(1:2); else, pts = p(1:2); end
        drawPts();
    end

    function clearPts(~,~)
        pts = zeros(0,2); drawPts();
    end

    function drawPts()
        delete(hPts(isgraphics(hPts))); hPts = [];
        if isempty(pts) || isempty(axL.Children), return; end
        hold(axL,'on');
        hPts = plot(axL,pts(:,1),pts(:,2),'m-o','LineWidth',1.5,'MarkerFaceColor','m','HitTest','off');
        hold(axL,'off');
    end

    % ------------------------------------------------------------------
    function plotIt(~,~)
        M = app.Map;
        try
            if isempty(M) || M.kmax < 2, error('Load a 3D (multi-layer) trim file in the Project tab.'); end
            id = ddVar.Value; [~,lab] = labOf(id);
            delete(P.Children);
            if startsWith(ddMode.Value,'Vertical')
                if size(pts,1) < 2, error('Pick at least two transect vertices on the map.'); end
                t = TS.idx(); t = t(1);
                res = section(M,id,t,pts);
                a = axes(P); %#ok<LAXES>
                X = repmat(res.dist,M.kmax+1,1); Cp = res.val; Cp(end+1,:) = NaN; Cp(:,end+1) = NaN;
                surface(a,[X X(:,end)],[res.zi res.zi(:,end)],zeros(size(Cp)),Cp,'EdgeColor','none','FaceColor','flat');
                hold(a,'on');
                plot(a,res.dist,res.zi(end,:),'k-','LineWidth',1.2);
                plot(a,res.dist,res.zi(1,:),'b-','LineWidth',0.8);
                hold(a,'off'); grid(a,'on'); box(a,'on'); view(a,2); axis(a,'tight');
                xlabel(a,sprintf('Distance along transect (%s)',res.du)); ylabel(a,'Elevation (m, + up)');
                title(a,sprintf('%s - %s %s',lab,app.tstr1(M,t),app.tzLabel()),'Interpreter','none');
                deco(a,lab);
                app.log(sprintf('Vertical section of %s at step %d (%d samples).',lab,t,numel(res.dist)));
            else
                if size(pts,1) < 1, error('Pick a point on the map.'); end
                ii = TR.idx();
                [n,m] = M.nearestCell(pts(1,1),pts(1,2));
                d = app.busy('Time-depth profile',sprintf('Reading %d steps ...',numel(ii)),true);
                c = onCleanup(@() delete(d));
                V = NaN(M.kmax,numel(ii)); Z = NaN(M.kmax+1,numel(ii));
                for j = 1:numel(ii)
                    A = M.field3(id,ii(j)); V(:,j) = squeeze(A(n,m,:));
                    [~,Zi] = M.zc(ii(j)); Z(:,j) = squeeze(Zi(n,m,:));
                    d.Value = j/numel(ii); if d.CancelRequested, break; end
                end
                res = struct('mode','profile','id',id,'n',n,'m',m,'time',M.time(ii),'val',V,'zi',Z);
                tl = tiledlayout(P,1,3,'TileSpacing','compact','Padding','compact');
                a = nexttile(tl,[1 2]);
                hrs = (M.time(ii) - M.time(ii(1)))*24; hrs = hrs(:)';
                Cp = V; Cp(end+1,:) = NaN; Cp(:,end+1) = NaN;
                hx = [hrs hrs(end)+(hrs(end)-hrs(max(end-1,1)))];
                surface(a,repmat(hx,M.kmax+1,1),[Z Z(:,end)],zeros(size(Cp)),Cp,'EdgeColor','none','FaceColor','flat');
                view(a,2); grid(a,'on'); box(a,'on'); axis(a,'tight');
                xlabel(a,sprintf('Hours since %s %s',app.tstr1(M,ii(1)),app.tzLabel())); ylabel(a,'Elevation (m, + up)');
                title(a,sprintf('%s at M=%d, N=%d',lab,m,n),'Interpreter','none');
                deco(a,lab);
                b = nexttile(tl);
                zc = (Z(1:end-1,:) + Z(2:end,:))/2;
                plot(b,mean(V,2,'omitnan'),mean(zc,2,'omitnan'),'k-o','LineWidth',1.2,'DisplayName','Mean'); hold(b,'on');
                plot(b,min(V,[],2),mean(zc,2,'omitnan'),'b--','DisplayName','Min');
                plot(b,max(V,[],2),mean(zc,2,'omitnan'),'r--','DisplayName','Max'); hold(b,'off');
                grid(b,'on'); box(b,'on'); xlabel(b,lab); ylabel(b,'Mean elevation (m)');
                legend(b,'Location','best'); title(b,'Profile over period');
                app.log(sprintf('Time-depth profile of %s at M=%d N=%d, %d steps.',lab,m,n,numel(ii)));
            end
        catch ME
            app.fail(ME,'Vertical / 3D');
        end
    end

    function [u,lab] = labOf(id)
        k = find(strcmp(ddVar.ItemsData,id),1); lab = ddVar.Items{k}; u = '';
    end

    function deco(a,lab)
        colormap(a,d3d.cmap(ddCm.Value));
        cb = colorbar(a); cb.Label.String = lab;
        lo = efMin.Value; hi = efMax.Value;
        if ~isempty(lo) && ~isempty(hi) && isfinite(lo) && isfinite(hi) && hi > lo, clim(a,[lo hi]); end
    end

    function exportCsv(~,~)
        if isempty(res), app.warn('Plot first.'); return; end
        [f,p] = uiputfile('*.csv','Save values',fullfile(app.RunDir,['vertical_' strrep(res.id,':','_') '.csv']));
        figure(app.Fig);
        if isequal(f,0), return; end
        try
            fx = fopen(fullfile(p,f),'w'); c = onCleanup(@() fclose(fx));
            K = size(res.val,1); zc = (res.zi(1:end-1,:) + res.zi(2:end,:))/2;
            if strcmp(res.mode,'section')
                fprintf(fx,'# GeoD3P vertical section; variable %s; layer 1 = surface\n',res.id);
                fprintf(fx,'dist_%s,x,y,M,N,layer,z_m,value\n',res.du);
                for j = 1:numel(res.dist)
                    for k = 1:K
                        fprintf(fx,'%.4f,%.6f,%.6f,%d,%d,%d,%.3f,%.6g\n',res.dist(j),res.x(j),res.y(j),res.m(j),res.n(j),k,zc(k,j),res.val(k,j));
                    end
                end
            else
                fprintf(fx,'# GeoD3P time-depth profile at M=%d N=%d; variable %s; layer 1 = surface\n',res.m,res.n,res.id);
                fprintf(fx,'time_%s,layer,z_m,value\n',strrep(app.tzLabel(),' ','_'));
                ts = cellstr(datestr(app.tdisp(app.Map,res.time),'yyyy-mm-dd HH:MM:SS'));
                for j = 1:numel(ts)
                    for k = 1:K, fprintf(fx,'%s,%d,%.3f,%.6g\n',ts{j},k,zc(k,j),res.val(k,j)); end
                end
            end
            app.log(['Saved ' fullfile(p,f)]);
        catch ME
            app.fail(ME,'Export CSV');
        end
    end

    function saveFig(~,~)
        if isempty(P.Children), app.warn('Plot first.'); return; end
        [f,p] = uiputfile({'*.png';'*.pdf';'*.jpg'},'Save figure',fullfile(app.RunDir,'vertical.png'));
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

function r = section(M,id,t,pts)
% Sample a polyline every ~1/200 of its length at the nearest active cell.
sx = 1; if M.spherical, sx = cos(M.lat0*pi/180); end
seg = hypot(diff(pts(:,1))*sx,diff(pts(:,2)));
s = [0; cumsum(seg)];
q = linspace(0,s(end),200)';
x = interp1(s,pts(:,1),q); y = interp1(s,pts(:,2),q);
n = zeros(size(q)); m = n;
for j = 1:numel(q), [n(j),m(j)] = M.nearestCell(x(j),y(j)); end
A = M.field3(id,t); [~,Zi] = M.zc(t);
NM = M.nmax*M.mmax; lin = sub2ind([M.nmax M.mmax],n,m);
K = M.kmax;
val = A(lin + (0:K-1)*NM)';                 % [K Np]
zi = Zi(lin + (0:K)*NM)';                   % [K+1 Np]
dist = q'; du = 'm';
if M.spherical, dist = dist*111.32; du = 'km'; elseif s(end) > 5000, dist = dist/1000; du = 'km'; end
r = struct('mode','section','id',id,'t',t,'dist',dist,'x',x,'y',y,'n',n,'m',m,'val',val,'zi',zi,'du',du);
end
