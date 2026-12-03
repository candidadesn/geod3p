classdef TimeRange < handle
%TIMERANGE  Start / end / step selector shared by all tabs.
%   T = d3dui.TimeRange(app, grid, firstRow, single)
%   Uses rows firstRow..firstRow+3 (range) or firstRow..firstRow+1 (single)
%   of a two-column section grid. Default start = first step after spin-up.
    properties
        app
        M = []
        single = false
        ddS
        ddE
        spStep
        lblS
        lblE
        spS
        spE
        info
        onChange = []
        spinUsed = NaN
    end

    methods
        function T = TimeRange(app,g,r0,single)
            if nargin < 4, single = false; end
            T.app = app; T.single = single;
            [T.ddS,T.spS] = T.pair(g,r0,@(~,~)T.ddMoved(1),@(~,~)T.spMoved(1));
            if single
                T.lblS = d3dui.lbl(g,r0,1,'Time');
                T.info = d3dui.lbl(g,r0+1,[1 2],'','FontColor',[0.35 0.35 0.35]);
            else
                T.lblS = d3dui.lbl(g,r0,1,'Start');
                T.lblE = d3dui.lbl(g,r0+1,1,'End');
                [T.ddE,T.spE] = T.pair(g,r0+1,@(~,~)T.ddMoved(2),@(~,~)T.spMoved(2));
                d3dui.lbl(g,r0+2,1,'Every n-th step');
                T.spStep = uispinner(g,'Value',1,'Limits',[1 Inf],'RoundFractionalValues','on', ...
                    'ValueChangedFcn',@(~,~)T.changed());
                d3dui.at(T.spStep,r0+2,2);
                T.info = d3dui.lbl(g,r0+3,[1 2],'','FontColor',[0.35 0.35 0.35]);
            end
        end

        function [d,sp] = pair(T,g,r,cbd,cbs) %#ok<INUSL>
            q = uigridlayout(g,[1 2],'ColumnWidth',{'1x',62},'Padding',[0 0 0 0],'ColumnSpacing',3);
            d3dui.at(q,r,2);
            d = uidropdown(q,'Items',{'(no data)'},'ValueChangedFcn',cbd);
            sp = uispinner(q,'Limits',[1 2],'Value',1,'RoundFractionalValues','on','ValueDisplayFormat','#%d', ...
                'ValueChangedFcn',cbs,'Tooltip','Exact time-step number');
        end

        function ddMoved(T,k)
            if k == 1, T.spS.Value = T.ddS.Value; else, T.spE.Value = T.ddE.Value; end
            T.changed();
        end

        function spMoved(T,k)
            if k == 1, d = T.ddS; v = T.spS.Value; else, d = T.ddE; v = T.spE.Value; end
            L = d.ItemsData;
            if isnumeric(L) && ~isempty(L), [~,j] = min(abs(L - v)); d.Value = L(j); end
            T.changed();
        end

        function setModel(T,M,keepSel)
            if nargin < 3, keepSel = false; end
            old = []; if keepSel && ~isempty(T.M), try, old = T.idx(); catch, end, end %#ok<NOCOM>
            T.M = M;
            dds = T.ddS; sps = T.spS;
            if ~T.single, dds = [dds T.ddE]; sps = [sps T.spE]; end
            if isempty(M)
                for d = dds, d.ItemsData = {}; d.Items = {'(no data)'}; end
                for sp = sps, setSp(sp,[1 2],1); end
                T.info.Text = ''; return
            end
            n = M.nt();
            k = max(1,ceil(n/250));
            list = unique([1:k:n n]);
            s = T.app.tstrs(M,list);
            tz = T.app.tzLabel();
            for d = dds, d.ItemsData = {}; d.Items = s; d.ItemsData = list; end
            i0 = T.app.spinIndex(M); i1 = n;
            if ~isempty(old)
                i1 = min(old(end),n);
                if isequal(T.spinUsed,T.app.Set.spinupH), i0 = min(old(1),n); end
            end
            T.spinUsed = T.app.Set.spinupH;
            setSp(T.spS,[1 max(n,2)],i0); [~,j] = min(abs(list - i0)); T.ddS.Value = list(j);
            if T.single
                T.lblS.Text = ['Time (' tz ')'];
            else
                T.lblS.Text = ['Start (' tz ')'];
                T.lblE.Text = ['End (' tz ')'];
                setSp(T.spE,[1 max(n,2)],i1); [~,j] = min(abs(list - i1)); T.ddE.Value = list(j);
            end
            T.updateInfo();
        end

        function i = idx(T)
            if isempty(T.M), error('d3dui:time','No file loaded.'); end
            a = T.spS.Value;
            if T.single, i = a; return; end
            b = T.spE.Value;
            if a > T.M.nt() || b > T.M.nt(), error('d3dui:time','Step number larger than %d.',T.M.nt()); end
            if b < a, error('d3dui:time','End time is before start time.'); end
            i = a:round(T.spStep.Value):b;
        end

        function changed(T)
            T.updateInfo();
            if ~isempty(T.onChange)
                try, T.onChange(); catch ME, T.app.fail(ME); end
            end
        end

        function updateInfo(T)
            if isempty(T.M), T.info.Text = ''; return; end
            try
                i = T.idx();
                if T.single
                    T.info.Text = sprintf('Step %d of %d: %s %s',i,T.M.nt(),T.app.tstr1(T.M,i),T.app.tzLabel());
                else
                    dtm = 0; if T.M.nt() > 1, dtm = median(diff(T.M.time))*1440; end
                    T.info.Text = sprintf('%d steps | data every %s | output every %s | %s to %s', ...
                        numel(i),d3dui.dur(dtm),d3dui.dur(dtm*round(T.spStep.Value)), ...
                        T.app.tstr1(T.M,i(1)),T.app.tstr1(T.M,i(end)));
                end
                T.info.FontColor = [0.35 0.35 0.35];
            catch ME
                T.info.Text = ME.message; T.info.FontColor = [0.8 0 0];
            end
        end
    end
end

function setSp(sp,lim,v)
sp.Limits = [-Inf Inf];
sp.Value = v;
sp.Limits = lim;
end
