function tabExport(app,tab)
%TABEXPORT  Export NEFIS data to .mat: A = NEFIS as-is, B = standard ready-to-plot.
G = uigridlayout(tab,[1 2],'ColumnWidth',{390,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'1. Source file & output type',[22 22 22]);
d3dui.lbl(g,1,1,'File');
ddFile = d3dui.dd(g,1,2,{'(load files first)'},[],@fileChanged);
cbA = d3dui.chk(g,2,[1 2],'A. NEFIS as-is (original variables)',true,@(~,~)update());
cbB = d3dui.chk(g,3,[1 2],'B. Standard, ready to plot (eta, u, v, speed, dir, ...)',false,@(~,~)update());

g = d3dui.section(C,'2. A: NEFIS variables',[150 26]);
lbA = uilistbox(g,'Items',{'(none)'},'Multiselect','on','ValueChangedFcn',@(~,~)update(),'FontName','Consolas');
d3dui.at(lbA,1,[1 2]);
d3dui.btn(g,2,1,'Select all',@(~,~)selA(true));
d3dui.btn(g,2,2,'Select none',@(~,~)selA(false));

g = d3dui.section(C,'3. B: products',[110 22 22]);
lbB = uilistbox(g,'Items',{'(none)'},'Multiselect','on','ValueChangedFcn',@(~,~)update());
d3dui.at(lbB,1,[1 2]);
d3dui.lbl(g,2,1,'Layer');
ddLay = d3dui.dd(g,2,2,{'Surface','Bottom','Depth average','Layer K'},[],@layChanged);
d3dui.lbl(g,3,1,'Layer K');
spKB = uispinner(g,'Limits',[1 2],'Value',1,'Enable','off'); d3dui.at(spKB,3,2);

g = d3dui.section(C,'4. Period',[22 22 22 18]);
TR = d3dui.TimeRange(app,g,1,false);
TR.onChange = @() update();

g = d3dui.section(C,'5. Spatial subset',[22 22 70 22],{90,'1x','1x','1x'});
d3dui.lbl(g,1,1,'N (rows)');
nN1 = d3dui.num(g,1,2,1,@(~,~)update(),'ValueDisplayFormat','from %d');
nN2 = d3dui.num(g,1,3,1,@(~,~)update(),'ValueDisplayFormat','to %d');
nNs = d3dui.num(g,1,4,1,@(~,~)update(),'ValueDisplayFormat','every %d','Limits',[1 Inf]);
d3dui.lbl(g,2,1,'M (columns)');
nM1 = d3dui.num(g,2,2,1,@(~,~)update(),'ValueDisplayFormat','from %d');
nM2 = d3dui.num(g,2,3,1,@(~,~)update(),'ValueDisplayFormat','to %d');
nMs = d3dui.num(g,2,4,1,@(~,~)update(),'ValueDisplayFormat','every %d','Limits',[1 Inf]);
lbSt = uilistbox(g,'Items',{'(stations: trih only)'},'Multiselect','on','ValueChangedFcn',@(~,~)update(),'Enable','off');
d3dui.at(lbSt,3,[1 4]);
d3dui.lbl(g,4,1,'Layers K (A)');
efK = uieditfield(g,'text','Value',':','ValueChangedFcn',@(~,~)update(),'Tooltip','e.g. 1 | 1:3 | 1,5 | : (all)');
d3dui.at(efK,4,[2 4]);

g = d3dui.section(C,'6. Options',[22 22 22 22]);
cbSingle = d3dui.chk(g,1,1,'Single precision',true,@(~,~)update());
cbMask = d3dui.chk(g,1,2,'-999 / inactive to NaN',true);
cbGrid = d3dui.chk(g,2,1,'Include grid (A)',true,@(~,~)update());
cbTxt = d3dui.chk(g,2,2,'Metadata .txt file',true);
d3dui.lbl(g,3,1,'MAT format');
ddFmt = d3dui.dd(g,3,2,{'v7.3 (chunked, low RAM)','v7 (compressed, in RAM)'},[],@(~,~)update());
d3dui.lbl(g,4,1,'Saved time in');
ddTime = d3dui.dd(g,4,2,{'Model time zone','UTC','Display time zone'},[]);

g = d3dui.section(C,'7. Files',[22 22 22 26]);
d3dui.lbl(g,1,1,'Split');
ddSplit = d3dui.dd(g,1,2,{'One file','One file per variable','Time blocks (max size)'},[],@(~,~)update());
d3dui.lbl(g,2,1,'Max per file (MB)');
nfLim = d3dui.num(g,2,2,1000,@(~,~)update(),'Limits',[1 Inf]);
efOut = uieditfield(g,'text','Value','','Placeholder','output .mat file','ValueChangedFcn',@(~,~)update());
d3dui.at(efOut,3,[1 2]);
d3dui.btn(g,4,[1 2],'Choose output file ...',@chooseOut);

R = uigridlayout(G,[3 1],'RowHeight',{60,'1x',44},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
lblEst = uilabel(R,'Text','Load a file and choose variables.','FontSize',13,'FontWeight','bold', ...
    'WordWrap','on','FontColor',[0 0.4 0]);
tbl = uitable(R,'RowName',{},'ColumnName',{'#','File','Type','Size','Variables','First time','Last time','Steps'});
gb = uigridlayout(R,[1 2],'ColumnWidth',{260,'1x'},'Padding',[0 0 0 0]);
uibutton(gb,'push','Text','EXPORT TO .MAT','FontWeight','bold','FontSize',14, ...
    'BackgroundColor',[0.2 0.55 0.25],'FontColor','w','ButtonPushedFcn',@doExport);
uilabel(gb,'Text',['A keeps original NEFIS variables. B gives cell-centre eta, u (east), v (north), ' ...
    'speed, direction (going to, clockwise from north) - ready to plot.'],'WordWrap','on','FontColor',[0.35 0.35 0.35]);

M = [];
app.addHook(@hook);

% =====================================================================
    function layChanged(~,~)
        spKB.Enable = matlab.lang.OnOffSwitchState(strcmp(ddLay.Value,'Layer K'));
    end

    function selA(v)
        if isempty(M), return; end
        if v, lbA.Value = lbA.ItemsData; else, lbA.Value = {}; end
        update();
    end

    function hook(what)
        switch what
            case 'models'
                L = {};
                if ~isempty(app.Map), L{end+1} = 'Map (trim)'; end
                if ~isempty(app.His), L{end+1} = 'History (trih)'; end
                if ~isempty(app.Dro), L{end+1} = 'Drogue (trid)'; end
                if isempty(L), L = {'(load files first)'}; end
                ddFile.Items = L; ddFile.Value = L{1};
                fileChanged();
            case 'time'
                if ~isempty(M), TR.setModel(M,true); update(); end
        end
    end

    function fileChanged(~,~)
        switch ddFile.Value
            case 'Map (trim)', M = app.Map;
            case 'History (trih)', M = app.His;
            case 'Drogue (trid)', M = app.Dro;
            otherwise, M = [];
        end
        if isempty(M)
            lbA.ItemsData = {}; lbA.Items = {'(none)'}; lbB.ItemsData = {}; lbB.Items = {'(none)'};
            TR.setModel([]); return
        end
        it = cell(1,numel(M.names));
        for i = 1:numel(M.names)
            e = M.N.elm(M.names{i});
            it{i} = sprintf('%-7s %-13s %-6s %s',M.names{i},['[' num2str(M.vsz{i}) ']'],e.unit,e.desc);
        end
        lbA.ItemsData = {}; lbA.Items = it; lbA.ItemsData = M.names; lbA.Value = {};
        if strcmp(M.kind,'dro')
            lbB.ItemsData = {}; lbB.Items = {'(not available for drogues)'}; cbB.Value = false; cbB.Enable = 'off';
        else
            [ids,labs] = M.products();
            k = ~startsWith(ids,'raw:');
            lbB.ItemsData = {}; lbB.Items = labs(k); lbB.ItemsData = ids(k);
            lbB.Value = intersect({'eta','u','v','speed','dir'},ids(k),'stable');
            cbB.Enable = 'on';
        end
        isMap = strcmp(M.kind,'map'); isHis = strcmp(M.kind,'his');
        set([nN1 nN2 nNs nM1 nM2 nMs],'Enable',matlab.lang.OnOffSwitchState(isMap));
        if isMap
            nN1.Limits = [1 M.nmax]; nN2.Limits = [1 M.nmax]; nN1.Value = 1; nN2.Value = M.nmax;
            nM1.Limits = [1 M.mmax]; nM2.Limits = [1 M.mmax]; nM1.Value = 1; nM2.Value = M.mmax;
        end
        lbSt.Enable = matlab.lang.OnOffSwitchState(isHis);
        if isHis, lbSt.Items = M.stations; lbSt.Value = M.stations; else, lbSt.Items = {'(stations: trih only)'}; end
        ddLay.Enable = matlab.lang.OnOffSwitchState(M.kmax > 1); spKB.Limits = [1 max(M.kmax,2)];
        efK.Value = ':';
        [p,n] = fileparts(M.base); efOut.Value = fullfile(p,[n '_export.mat']);
        TR.setModel(M);
        update();
    end

    function chooseOut(~,~)
        [f,p] = uiputfile('*.mat','Output file',efOut.Value);
        figure(app.Fig);
        if isequal(f,0), return; end
        efOut.Value = fullfile(p,f); update();
    end

    function o = opts()
        if isempty(M), error('Load a file first.'); end
        o = struct();
        o.useA = cbA.Value; o.useB = cbB.Value && ~strcmp(M.kind,'dro');
        v = lbA.Value; if ischar(v), v = {v}; end; o.aVars = v;
        v = lbB.Value; if ischar(v), v = {v}; end; o.bProds = v;
        if ~o.useA && ~o.useB, error('Choose output type A and/or B.'); end
        if o.useA && isempty(o.aVars) && (~o.useB || isempty(o.bProds)), error('Select NEFIS variables (A) or products (B).'); end
        o.tIdx = TR.idx();
        kk = parseK(efK.Value,M.kmax);
        switch M.kind
            case 'map'
                if nN2.Value < nN1.Value || nM2.Value < nM1.Value, error('Subset: "to" must be >= "from".'); end
                o.sub = {nN1.Value:nNs.Value:nN2.Value, nM1.Value:nMs.Value:nM2.Value, kk};
            case 'his'
                v = lbSt.Value; if ischar(v), v = {v}; end
                st = find(ismember(M.stations,v));
                if isempty(st), error('Select at least one station.'); end
                o.sub = {st(:)', kk};
            otherwise
                o.sub = {};
        end
        o.single = cbSingle.Value; o.mask = cbMask.Value; o.grid = cbGrid.Value; o.txt = cbTxt.Value;
        o.v73 = startsWith(ddFmt.Value,'v7.3');
        o.split = find(strcmp(ddSplit.Items,ddSplit.Value)); o.limMB = nfLim.Value;
        o.outFile = efOut.Value;
        if isempty(o.outFile), error('Choose an output file.'); end
        o.layer = find(strcmp(ddLay.Items,ddLay.Value)); o.K = spKB.Value;
        o.layerName = ddLay.Value; if o.layer == 4, o.layerName = sprintf('layer %d',o.K); end
        switch ddTime.Value
            case 'UTC', o.timeShift = -app.modelTZ(M)/24; o.tzLabel = 'UTC';
            case 'Display time zone', o.timeShift = (app.Set.dispTZ - app.modelTZ(M))/24; o.tzLabel = app.tzLabel();
            otherwise, o.timeShift = 0; o.tzLabel = sprintf('UTC%+g (model)',app.modelTZ(M));
        end
        if ~o.useA, o.aVars = {}; end
        if ~o.useB, o.bProds = {}; end
    end

    function update()
        if isempty(M), return; end
        try
            o = opts();
            P = d3d.matExport('plan',M,o);
            if isempty(P), lblEst.Text = 'Nothing selected.'; tbl.Data = {}; return; end
            tot = sum([P.bytes]); mx = max([P.bytes]); mv = max([P.vbytes].*0 + 0);
            for i = 1:numel(P), mv = max(mv,max(P(i).vbytes)*numel(P(i).tIdx)); end
            col = [0 0.45 0]; adv = '';
            if mx > o.limMB*1e6
                col = [0.85 0.4 0];
                adv = sprintf(' A file exceeds %g MB: choose "Time blocks" or reduce variables / period / area.',o.limMB);
            end
            if ~o.v73 && mv > 2^31-1
                col = [0.8 0 0]; adv = ' A variable exceeds 2 GB: v7 cannot store it - use v7.3.';
            end
            ram = mx; if o.v73, ram = min(mx,200e6); end
            lblEst.Text = sprintf('Total: %s in %d file(s) | largest file %s | peak RAM ~%s | %d steps (uncompressed size).%s', ...
                fb(tot),numel(P),fb(mx),fb(ram),numel(o.tIdx),adv);
            lblEst.FontColor = col;
            D = cell(numel(P),8);
            for i = 1:numel(P)
                [~,fn,ex] = fileparts(P(i).file);
                vt = strjoin(P(i).vars,', '); if numel(P(i).vars) > 5, vt = sprintf('%d variables',numel(P(i).vars)); end
                ty = 'A'; if strcmp(P(i).kind,'std'), ty = 'B'; end
                D(i,:) = {i,[fn ex],ty,fb(P(i).bytes),vt,app.tstr1(M,P(i).tIdx(1)),app.tstr1(M,P(i).tIdx(end)),numel(P(i).tIdx)};
            end
            tbl.Data = D;
        catch ME
            lblEst.Text = ['Check input: ' ME.message]; lblEst.FontColor = [0.75 0 0];
        end
    end

    function doExport(~,~)
        try
            o = opts();
            P = d3d.matExport('plan',M,o);
            if isempty(P), error('Nothing to export.'); end
            ex = P(cellfun(@(f) exist(f,'file') == 2,{P.file}));
            if ~isempty(ex)
                s = uiconfirm(app.Fig,sprintf('%d output file(s) already exist. Overwrite?',numel(ex)),'Overwrite', ...
                    'Options',{'Overwrite','Cancel'},'DefaultOption',2);
                if ~strcmp(s,'Overwrite'), return; end
            end
            d = app.busy('Export to .mat',sprintf('Writing %d file(s) ...',numel(P)));
            c = onCleanup(@() delete(d));
            t0 = tic;
            info = d3d.matExport('run',M,o,P,@(f,msg) prog(d,f,msg,t0));
            if info.cancelled
                app.warn('Export cancelled. The last file may be incomplete.');
            else
                app.log(sprintf('Export finished: %d file(s) in %.0f s.',numel(info.files),toc(t0)));
                uialert(app.Fig,sprintf('%d file(s) written:\n%s',numel(info.files),strjoin(info.files,newline)), ...
                    'Export finished','Icon','success');
            end
        catch ME
            app.fail(ME,'Export');
        end
    end

    function stop = prog(d,f,msg,t0)
        el = toc(t0);
        d.Value = min(f,1);
        d.Message = sprintf('%s\nElapsed %.0f s, remaining ~%.0f s',msg,el,el/max(f,eps)*(1-f));
        stop = d.CancelRequested;
    end
end

function k = parseK(s,kmax)
s = strtrim(s);
if isempty(s) || strcmp(s,':'), k = 1:kmax; return; end
k = [];
parts = strsplit(s,',');
for i = 1:numel(parts)
    q = str2double(strsplit(strtrim(parts{i}),':'));
    if any(isnan(q)), error('Invalid layer list: %s',s); end
    switch numel(q)
        case 1, k = [k q]; %#ok<AGROW>
        case 2, k = [k q(1):q(2)]; %#ok<AGROW>
        case 3, k = [k q(1):q(2):q(3)]; %#ok<AGROW>
        otherwise, error('Invalid layer list: %s',s);
    end
end
if isempty(k) || any(k < 1) || any(k > kmax), error('Layers must be between 1 and %d.',kmax); end
end

function s = fb(b)
if b >= 1e9, s = sprintf('%.2f GB',b/1e9);
elseif b >= 1e6, s = sprintf('%.1f MB',b/1e6);
else, s = sprintf('%.0f KB',b/1e3);
end
end
