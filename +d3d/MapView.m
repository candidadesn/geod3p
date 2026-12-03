classdef MapView < handle
%D3D.MAPVIEW  Draws a Delft3D map (colour field, contours, vectors, basemap,
%   overlays, colour bar, scale bar, north arrow) on any axes (uiaxes or axes)
%   and updates it quickly frame by frame for animations.
%
%   V = d3d.MapView(ax, M, opt);  V.build();  V.update(F, U, W, titleText)
%   F = colour field [NMAX MMAX]; U, W = east / north velocity [NMAX MMAX].

    properties
        ax
        M = []
        opt
        base = []          % basemap struct from d3d.basemap
        refU = NaN         % reference speed of the vector legend (m/s)
        cbar = []
        hBase = []
        hSurf = []
        hCont = []
        hCLines = []
        hLand = []
        hQ = []
        hDec = []
        hOv = []
        lastF = []
    end

    properties (Access = private)
        qIdx = []
        qX = []
        qY = []
        qInterp = []
        qMask = []
        k = 1
        sx = 1
        spacing = 1
        ext = [0 1 0 1]
    end

    methods (Static)
        function o = defaults()
            o = struct( ...
                'showColor',true, 'colorStyle','Shaded cells', 'showVec',false, ...
                'showCLines',false, 'nCLines',10, 'cLineColor',[0.2 0.2 0.2], ...
                'cmap','turbo', 'nlev',0, 'climMode','Auto (each frame)', 'clim',[0 1], ...
                'symmetric',false, 'cbLoc','eastoutside', 'cbLabel','', 'alpha',1, ...
                'qMode','Every n cells', 'qN',5, 'qM',5, 'qCount',35, 'qSpacing',NaN, ...
                'qRef',0, 'qScale',1, 'qColor',[0 0 0], 'qWidth',0.7, 'qHead',0.5, 'qMin',0, ...
                'landMask',true, 'landColor',[0.86 0.84 0.78], 'grid',false, ...
                'north',true, 'scaleBar',true, 'refArrow',true, ...
                'overlays',struct('name',{},'x',{},'y',{},'marker',{},'color',{},'labels',{},'line',{}), ...
                'showLabels',true, 'legend',true, 'legendLoc','northwest', ...
                'fontSize',10, 'geo',true, 'lat0',0, 'extent',[], 'title','');
        end
    end

    methods
        function V = MapView(ax,M,opt)
            V.ax = ax; V.M = M;
            V.opt = d3d.MapView.defaults();
            if nargin >= 3 && ~isempty(opt)
                fn = fieldnames(opt);
                for i = 1:numel(fn), V.opt.(fn{i}) = opt.(fn{i}); end
            end
            if ~isempty(M)
                V.opt.geo = M.spherical; V.opt.lat0 = M.lat0;
            end
        end

        function build(V)
            ax = V.ax; o = V.opt;
            try, ax.XAxis.LimitsChangedFcn = []; ax.YAxis.LimitsChangedFcn = []; catch, end %#ok<NOCOM>
            try, legend(ax,'off'); catch, end %#ok<NOCOM>
            if ~isempty(V.cbar) && isvalid(V.cbar), delete(V.cbar); end
            cla(ax); V.hCont = []; V.hCLines = []; V.hDec = []; V.hOv = [];
            hold(ax,'on'); ax.Box = 'on'; ax.Layer = 'top';
            try, ax.SortMethod = 'childorder'; catch, end %#ok<NOCOM>
            ax.FontSize = o.fontSize;
            V.sx = 1; if o.geo, V.sx = cos(o.lat0*pi/180); end

            % ---- extent ----
            if ~isempty(o.extent)
                V.ext = o.extent;
            elseif ~isempty(V.M) && strcmp(V.M.kind,'map')
                x = V.M.xcor(:); y = V.M.ycor(:);
                if all(isnan(x)), x = V.M.xz(:); y = V.M.yz(:); end
                V.ext = [min(x) max(x) min(y) max(y)];
            end
            dx = diff(V.ext(1:2)); dy = diff(V.ext(3:4));
            if dx <= 0, dx = 1; end
            if dy <= 0, dy = 1; end
            V.ext = V.ext + [-0.02*dx 0.02*dx -0.02*dy 0.02*dy];

            % ---- basemap ----
            V.hBase = [];
            if ~isempty(V.base) && isfield(V.base,'ok') && V.base.ok
                V.hBase = image('Parent',ax,'XData',V.base.xd,'YData',V.base.yd,'CData',V.base.img, ...
                    'HitTest','off','PickableParts','none');
            end

            isMap = ~isempty(V.M) && strcmp(V.M.kind,'map');
            % ---- colour field ----
            V.hSurf = [];
            if isMap && o.showColor && strcmp(o.colorStyle,'Shaded cells')
                V.hSurf = surface('Parent',ax,'XData',V.M.xcor,'YData',V.M.ycor, ...
                    'ZData',zeros(size(V.M.xcor)),'CData',NaN(size(V.M.xcor)), ...
                    'FaceColor','flat','EdgeColor','none','FaceAlpha',o.alpha, ...
                    'HitTest','off','PickableParts','none');
            end
            % ---- land mask ----
            V.hLand = [];
            if isMap && o.landMask
                L = zeros(size(V.M.act));
                L(1:end-1,1:end-1) = ~V.M.act(2:end,2:end);
                V.hLand = surface('Parent',ax,'XData',V.M.xcor,'YData',V.M.ycor, ...
                    'ZData',zeros(size(V.M.xcor)),'FaceColor',o.landColor,'EdgeColor','none', ...
                    'FaceAlpha','flat','AlphaData',L,'AlphaDataMapping','none', ...
                    'HitTest','off','PickableParts','none');
            end
            % ---- vectors ----
            V.hQ = [];
            if isMap && o.showVec
                V.setupVectors();
                if isfinite(V.refU), V.k = 0.9*V.spacing/V.refU*o.qScale; end
                z = zeros(size(V.qX));
                V.hQ = quiver(ax,V.qX,V.qY,z,z,0,'Color',o.qColor,'LineWidth',o.qWidth, ...
                    'MaxHeadSize',o.qHead,'HitTest','off','PickableParts','none');
            end
            % ---- overlays ----
            hl = gobjects(0); nl = {};
            for i = 1:numel(o.overlays)
                ov = o.overlays(i);
                if isempty(ov.x), continue; end
                if ov.line
                    h = plot(ax,ov.x,ov.y,'-','Color',ov.color,'LineWidth',1.2,'HitTest','off');
                    h = h(1);
                else
                    h = plot(ax,ov.x,ov.y,ov.marker,'MarkerSize',7,'MarkerFaceColor',ov.color, ...
                        'MarkerEdgeColor','k','LineStyle','none','HitTest','off');
                    if o.showLabels && ~isempty(ov.labels)
                        for j = 1:numel(ov.x)
                            if j <= numel(ov.labels) && isfinite(ov.x(j))
                                text(ax,ov.x(j),ov.y(j),['  ' ov.labels{j}],'FontSize',o.fontSize-1, ...
                                    'Interpreter','none','Color','k','FontWeight','bold','HitTest','off', ...
                                    'Clipping','on','BackgroundColor','none');
                            end
                        end
                    end
                end
                hl(end+1) = h; nl{end+1} = ov.name; %#ok<AGROW>
            end
            V.hOv = hl;

            % ---- axes ----
            ax.XLim = V.ext(1:2); ax.YLim = V.ext(3:4);
            if o.geo
                ax.DataAspectRatio = [1 V.sx 1];
                xlabel(ax,'Longitude (\circ)'); ylabel(ax,'Latitude (\circ)');
                try, ax.XAxis.TickLabelFormat = '%.2f'; ax.YAxis.TickLabelFormat = '%.2f'; catch, end %#ok<NOCOM>
            else
                ax.DataAspectRatio = [1 1 1];
                xlabel(ax,'X (m)'); ylabel(ax,'Y (m)');
                try, ax.XAxis.Exponent = 0; ax.YAxis.Exponent = 0; ax.XAxis.TickLabelFormat = '%.0f'; ax.YAxis.TickLabelFormat = '%.0f'; catch, end %#ok<NOCOM>
            end
            if o.grid, grid(ax,'on'); else, grid(ax,'off'); end
            if isMap && o.showColor
                colormap(ax,d3d.cmap(o.cmap,max(o.nlev,0)));
                V.cbar = colorbar(ax,o.cbLoc);
                V.cbar.Label.String = o.cbLabel;
                V.cbar.FontSize = o.fontSize;
            end
            if o.legend && ~isempty(hl)
                legend(ax,hl,nl,'Location',o.legendLoc,'Interpreter','none','AutoUpdate','off', ...
                    'FontSize',o.fontSize-1);
            end
            title(ax,o.title,'Interpreter','none','FontSize',o.fontSize+1);
            V.decorate();
            try
                ax.XAxis.LimitsChangedFcn = @(~,~) V.decorate();
                ax.YAxis.LimitsChangedFcn = @(~,~) V.decorate();
            catch
            end
        end

        function setupVectors(V)
            o = V.opt; M = V.M;
            [NN,MM] = size(M.act);
            switch o.qMode
                case 'Regular spacing (map units)'
                    s = o.qSpacing; if ~isfinite(s) || s <= 0, s = 5*M.cellSize; end
                    sxs = s; if o.geo, sxs = s/V.sx; end
                    xv = V.ext(1)+sxs/2:sxs:V.ext(2); yv = V.ext(3)+s/2:s:V.ext(4);
                    if numel(xv)*numel(yv) > 40000
                        f = sqrt(numel(xv)*numel(yv)/40000);
                        xv = xv(1:ceil(f):end); yv = yv(1:ceil(f):end); s = s*ceil(f);
                    end
                    [X,Y] = meshgrid(xv,yv);
                    a = M.act;
                    Fi = scatteredInterpolant(M.xz(a),M.yz(a),zeros(nnz(a),1),'linear','none');
                    Fn = scatteredInterpolant(M.xz(a),M.yz(a),(1:nnz(a))','nearest','nearest');
                    id = Fn(X,Y); xa = M.xz(a); ya = M.yz(a);
                    dd = hypot((X - xa(id))*V.sx, Y - ya(id));
                    V.qMask = dd <= 0.75*s | dd <= 1.5*M.cellSize;
                    V.qInterp = Fi; V.qX = X(:); V.qY = Y(:); V.qMask = V.qMask(:);
                    V.qIdx = []; V.spacing = s;
                otherwise
                    if strcmp(o.qMode,'Number of arrows across map')
                        st = max(1,round(max(NN,MM)/max(o.qCount,2)));
                        sn = st; sm = st;
                    else
                        sn = max(1,round(o.qN)); sm = max(1,round(o.qM));
                    end
                    [ii,jj] = ndgrid(1:sn:NN,1:sm:MM);
                    idx = sub2ind([NN MM],ii(:),jj(:));
                    idx = idx(M.act(idx));
                    V.qIdx = idx; V.qX = M.xz(idx); V.qY = M.yz(idx); V.qInterp = [];
                    V.spacing = M.cellSize*mean([sn sm]);
            end
        end

        function update(V,F,U,W,ttl)
            if nargin < 5, ttl = []; end
            o = V.opt; ax = V.ax;
            if ~isvalid(ax), return; end
            isMap = ~isempty(V.M) && strcmp(V.M.kind,'map');
            if isMap && o.showColor && ~isempty(F)
                V.lastF = F;
                cl = V.climFor(F);
                if strcmp(o.colorStyle,'Shaded cells')
                    C = NaN(size(F)); C(1:end-1,1:end-1) = F(2:end,2:end);
                    if ~isempty(V.hSurf) && isvalid(V.hSurf), V.hSurf.CData = C; end
                else
                    nl = o.nlev; if nl < 2, nl = 20; end
                    lev = linspace(cl(1),cl(2),nl+1);
                    Fz = F; Fz(Fz < cl(1)) = cl(1); Fz(Fz > cl(2)) = cl(2);
                    if all(isnan(Fz(:))), Fz(1) = cl(1); end
                    if isempty(V.hCont) || ~isvalid(V.hCont)
                        [~,V.hCont] = contourf(ax,V.M.xzf,V.M.yzf,Fz,lev,'LineStyle','none');
                        V.hCont.HitTest = 'off'; V.hCont.PickableParts = 'none';
                        V.toBottom(V.hCont);
                    else
                        V.hCont.ZData = Fz; V.hCont.LevelList = lev;
                    end
                end
                if o.showCLines
                    lev2 = linspace(cl(1),cl(2),max(o.nCLines,2)+2); lev2 = lev2(2:end-1);
                    Fz = F; if all(isnan(Fz(:))), Fz(1) = cl(1); end
                    if isempty(V.hCLines) || ~isvalid(V.hCLines)
                        [~,V.hCLines] = contour(ax,V.M.xzf,V.M.yzf,Fz,lev2,'LineColor',o.cLineColor,'LineWidth',0.5);
                        V.hCLines.HitTest = 'off';
                    else
                        V.hCLines.ZData = Fz; V.hCLines.LevelList = lev2;
                    end
                end
                ax.CLim = cl;
            end
            if isMap && o.showVec && ~isempty(U) && ~isempty(V.hQ) && isvalid(V.hQ)
                if isempty(V.qInterp)
                    uq = U(V.qIdx); wq = W(V.qIdx);
                else
                    a = V.M.act;
                    V.qInterp.Values = U(a); uq = V.qInterp(V.qX,V.qY);
                    V.qInterp.Values = W(a); wq = V.qInterp(V.qX,V.qY);
                    uq(~V.qMask) = NaN; wq(~V.qMask) = NaN;
                end
                sp = hypot(uq,wq);
                if ~isfinite(V.refU)
                    if o.qRef > 0
                        V.refU = o.qRef;
                    else
                        V.refU = niceNum(prctile95(sp));
                    end
                    V.k = 0.9*V.spacing/V.refU*o.qScale;
                    V.decorate();
                end
                bad = ~isfinite(sp) | sp < o.qMin;
                uq(bad) = NaN; wq(bad) = NaN;
                V.hQ.UData = uq*V.k/V.sx; V.hQ.VData = wq*V.k;
            end
            if ~isempty(ttl), title(ax,ttl,'Interpreter','none','FontSize',o.fontSize+1); end
        end

        function resetVectorScale(V)
            V.refU = NaN;
        end

        function cl = climFor(V,F)
            o = V.opt;
            switch o.climMode
                case 'Auto (each frame)'
                    v = F(isfinite(F));
                    if isempty(v), cl = [0 1]; else, cl = [min(v) max(v)]; end
                    if o.symmetric, m = max(abs(cl)); cl = [-m m]; end
                otherwise
                    cl = o.clim;
            end
            if ~all(isfinite(cl)) || cl(2) <= cl(1), cl = [cl(1) cl(1)+max(abs(cl(1))*0.01,1e-6)]; end
            if ~all(isfinite(cl)), cl = [0 1]; end
        end

        function decorate(V)
            ax = V.ax; o = V.opt;
            if ~isvalid(ax), return; end
            if ~isempty(V.hDec), delete(V.hDec(isgraphics(V.hDec))); end
            V.hDec = gobjects(0);
            xl = ax.XLim; yl = ax.YLim; dx = diff(xl); dy = diff(yl);
            fs = max(o.fontSize-1,7);
            % reference vector (bottom right)
            if o.showVec && ~isempty(V.hQ) && isfinite(V.refU) && o.refArrow
                L = V.refU*V.k/V.sx;
                x0 = xl(2) - 0.04*dx - L; y0 = yl(1) + 0.10*dy;
                V.hDec(end+1) = patch(ax,[x0-0.02*dx x0+L+0.02*dx x0+L+0.02*dx x0-0.02*dx], ...
                    [y0-0.035*dy y0-0.035*dy y0+0.075*dy y0+0.075*dy],'w','EdgeColor',[0.5 0.5 0.5], ...
                    'FaceAlpha',0.85,'HitTest','off');
                V.hDec(end+1) = quiver(ax,x0,y0,L,0,0,'Color',o.qColor,'LineWidth',max(o.qWidth,1), ...
                    'MaxHeadSize',0.8,'HitTest','off');
                V.hDec(end+1) = text(ax,x0+L/2,y0+0.04*dy,sprintf('%g m/s',V.refU), ...
                    'HorizontalAlignment','center','FontSize',fs,'HitTest','off');
            end
            % scale bar (bottom left)
            if o.scaleBar
                if o.geo, wkm = dx*V.sx*111.32; else, wkm = dx/1000; end
                Lkm = niceNum(0.2*wkm);
                if o.geo, Ld = Lkm/(111.32*V.sx); else, Ld = Lkm*1000; end
                x0 = xl(1) + 0.04*dx; y0 = yl(1) + 0.06*dy;
                V.hDec(end+1) = patch(ax,[x0-0.015*dx x0+Ld+0.015*dx x0+Ld+0.015*dx x0-0.015*dx], ...
                    [y0-0.03*dy y0-0.03*dy y0+0.065*dy y0+0.065*dy],'w','EdgeColor',[0.5 0.5 0.5], ...
                    'FaceAlpha',0.85,'HitTest','off');
                V.hDec(end+1) = patch(ax,[x0 x0+Ld/2 x0+Ld/2 x0],[y0 y0 y0+0.012*dy y0+0.012*dy],'k','HitTest','off');
                V.hDec(end+1) = patch(ax,[x0+Ld/2 x0+Ld x0+Ld x0+Ld/2],[y0 y0 y0+0.012*dy y0+0.012*dy],'w', ...
                    'EdgeColor','k','HitTest','off');
                if Lkm >= 1, lab = sprintf('%g km',Lkm); else, lab = sprintf('%g m',Lkm*1000); end
                V.hDec(end+1) = text(ax,x0+Ld/2,y0+0.035*dy,lab,'HorizontalAlignment','center', ...
                    'FontSize',fs,'HitTest','off');
            end
            % north arrow (top right)
            if o.north
                x0 = xl(2) - 0.05*dx; y0 = yl(2) - 0.14*dy; h = 0.07*dy;
                ww = 0.025*dx;
                V.hDec(end+1) = patch(ax,[x0-ww x0 x0+ww x0],[y0 y0+h y0 y0+0.25*h],'k','EdgeColor','k','HitTest','off');
                V.hDec(end+1) = text(ax,x0,y0+h+0.025*dy,'N','HorizontalAlignment','center', ...
                    'FontWeight','bold','FontSize',fs+1,'HitTest','off');
            end
            % basemap attribution
            if ~isempty(V.hBase) && isfield(V.base,'attrib') && ~isempty(V.base.attrib)
                V.hDec(end+1) = text(ax,0.995,0.005,V.base.attrib,'Units','normalized', ...
                    'HorizontalAlignment','right','VerticalAlignment','bottom','FontSize',7, ...
                    'BackgroundColor',[1 1 1],'Margin',1,'Interpreter','none','HitTest','off');
            end
        end

        function toBottom(V,h)
            try
                uistack(h,'bottom');
                if ~isempty(V.hBase) && isvalid(V.hBase), uistack(V.hBase,'bottom'); end
            catch
            end
        end
    end
end

function v = prctile95(x)
x = sort(x(isfinite(x)));
if isempty(x), v = 1; return; end
v = x(max(1,ceil(0.95*numel(x))));
if v <= 0, v = max(x); end
if v <= 0, v = 1; end
end

function n = niceNum(x)
if ~isfinite(x) || x <= 0, n = 1; return; end
e = 10^floor(log10(x)); f = x/e;
if f < 1.5, n = 1*e; elseif f < 3.5, n = 2*e; elseif f < 7.5, n = 5*e; else, n = 10*e; end
end
