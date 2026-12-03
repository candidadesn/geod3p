function out = matExport(action,M,o,plan,cb)
%MATEXPORT  Export Delft3D NEFIS data to .mat files.
%   plan = d3d.matExport('plan', M, o)        build file plan + size estimate
%   info = d3d.matExport('run',  M, o, plan, cb)
%
%   Output A ("NEFIS as-is"): selected NEFIS variables, original grid/units.
%   Output B ("standard, ready to plot"): eta, u, v, speed, dir, taub, htot at
%   cell centres (east/north components, direction going to, clockwise from N).
%   Time is always the LAST dimension.
switch action
    case 'plan', out = makePlan(M,o);
    case 'run',  out = runPlan(M,o,plan,cb);
    otherwise, error('d3d:matExport:action','Unknown action %s',action);
end
end

% =====================================================================
function P = makePlan(M,o)
nT = numel(o.tIdx);
cls = 'double'; if o.single, cls = 'single'; end
[p,bn] = fileparts(o.outFile); if isempty(p), p = pwd; end
if isempty(bn), bn = 'export'; end
P = struct('file',{},'kind',{},'vars',{},'tIdx',{},'bytes',{},'vbytes',{});
sfxA = ''; if o.useA && o.useB, sfxA = '_nefis'; end
if o.useA && ~isempty(o.aVars)
    vb = zeros(1,numel(o.aVars));
    for v = 1:numel(o.aVars)
        sz = subSize(M.vsz{strcmp(M.names,o.aVars{v})},o.sub);
        vb(v) = prod(sz)*bytesOf(clsFor(o.aVars{v},cls));
    end
    gb = 0; if o.grid && strcmp(M.kind,'map'), gb = 9*numel(o.sub{1})*numel(o.sub{2})*8; end
    P = [P split('nefis',o.aVars,vb,gb,o.tIdx,p,[bn sfxA],o.split,o.limMB*1e6)];
end
if o.useB && ~isempty(o.bProds)
    if strcmp(M.kind,'map'), n0 = numel(o.sub{1})*numel(o.sub{2}); else, n0 = numel(o.sub{1}); end
    vb = n0*bytesOf(cls)*ones(1,numel(o.bProds));
    P = [P split('std',o.bProds,vb,3*n0*8,o.tIdx,p,[bn '_std'],o.split,o.limMB*1e6)];
end
if nT == 0, P = P([]); end
end

function P = split(kind,names,vb,gb,tIdx,p,bn,mode,lim)
nV = numel(names); nT = numel(tIdx);
mk = @(f,v,t,b) struct('file',f,'kind',kind,'vars',{names(v)},'tIdx',t,'bytes',b,'vbytes',vb(v));
P = struct('file',{},'kind',{},'vars',{},'tIdx',{},'bytes',{},'vbytes',{});
switch mode
    case 1
        P(1) = mk(fullfile(p,[bn '.mat']),1:nV,tIdx,sum(vb)*nT + gb);
    case 2
        for v = 1:nV
            P(v) = mk(fullfile(p,[bn '_' strrep(names{v},':','_') '.mat']),v,tIdx,vb(v)*nT + gb);
        end
    otherwise
        spp = max(1,floor(lim/max(sum(vb),1)));
        nP = ceil(nT/spp); w = numel(num2str(nP));
        for i = 1:nP
            ii = (i-1)*spp+1 : min(i*spp,nT);
            P(i) = mk(fullfile(p,sprintf(['%s_part%0' num2str(w) 'd.mat'],bn,i)),1:nV,tIdx(ii), ...
                sum(vb)*numel(ii) + gb);
        end
end
end

% =====================================================================
function info = runPlan(M,o,P,cb)
info.files = {}; info.cancelled = false;
total = 0; for i = 1:numel(P), total = total + numel(P(i).tIdx)*numel(P(i).vars); end
done = 0;
cls0 = 'double'; if o.single, cls0 = 'single'; end
act = [];
if strcmp(M.kind,'map'), act = M.act(o.sub{1},o.sub{2}); end
for ip = 1:numel(P)
    job = P(ip); isStd = strcmp(job.kind,'std');
    names = job.vars; nV = numel(names); tIdx = job.tIdx; nT = numel(tIdx);
    vs = cell(1,nV); cls = cell(1,nV); stepB = 0;
    for v = 1:nV
        if isStd
            if strcmp(M.kind,'map'), vs{v} = [numel(o.sub{1}) numel(o.sub{2})]; else, vs{v} = numel(o.sub{1}); end
            cls{v} = cls0;
        else
            vs{v} = subSize(M.vsz{strcmp(M.names,names{v})},o.sub);
            cls{v} = clsFor(names{v},cls0);
        end
        stepB = stepB + prod(vs{v})*bytesOf(cls{v});
    end
    % ---- metadata and static data ----
    meta = struct();
    meta.source = [M.base '.dat']; meta.exported = datestr(now,'yyyy-mm-dd HH:MM:SS');
    meta.file_type = M.kind; meta.output = job.kind;
    meta.variables = strrep(names,':','_');
    meta.time_zone = o.tzLabel; meta.time_index = tIdx(:)';
    meta.layout = 'time is the last dimension; map [N M (K) time], his [station (K) time]';
    meta.precision = cls0; meta.part = [ip numel(P)];
    meta.software = 'GeoD3P - Candida Aulia De Silva Nusantara, S.T., M.T., Geomarine Laboratory, Department of Geomatics Engineering, ITS';
    Sg = struct();
    if isStd
        meta.layer = o.layerName;
        meta.convention = ['u = east, v = north (m/s); dir = direction the current is GOING TO, ' ...
            'degrees clockwise from north; values at cell centres; NaN = inactive / no data'];
        for v = 1:nV
            [lab,un] = M.prodInfo(names{v});
            meta.units.(vn(names{v})) = un; meta.description.(vn(names{v})) = lab;
        end
        Sg = stdStatic(M,o);
    else
        for v = 1:nV
            e = M.N.elm(names{v});
            meta.units.(names{v}) = e.unit; meta.description.(names{v}) = e.desc;
        end
        if o.grid, Sg = nefStatic(M,o); end
    end
    if strcmp(M.kind,'his'), meta.stations = M.stations(o.sub{1}); end
    timeVec = M.time(tIdx) + o.timeShift; timeStep = M.itime(tIdx);

    chunkN = max(1,floor(200e6/max(stepB,1)));
    if ~o.v73, chunkN = nT; end
    m = [];
    if o.v73
        if exist(job.file,'file'), delete(job.file); end
        m = matfile(job.file,'Writable',true);
        fn = fieldnames(Sg);
        for i = 1:numel(fn), m.(fn{i}) = Sg.(fn{i}); end
        m.time = timeVec(:); m.time_step = timeStep(:); m.info = meta;
    end
    Sd = struct();
    for c0 = 1:chunkN:nT
        c1 = min(c0+chunkN-1,nT); nc = c1-c0+1;
        buf = cell(1,nV);
        for v = 1:nV, buf{v} = zeros(prod(vs{v}),nc,cls{v}); end
        for j = 1:nc
            t = tIdx(c0+j-1);
            for v = 1:nV
                if isStd
                    F = M.field(names{v},t,o.layer,o.K);
                    if strcmp(M.kind,'map'), A = F(o.sub{1},o.sub{2}); else, A = F(o.sub{1}); end
                    A = cast(A,cls{v});
                else
                    A = M.read(names{v},t);
                    A = subsetVar(A,o.sub);
                    A = prepVar(A,cls{v},o.mask,act);
                end
                if numel(A) ~= size(buf{v},1)
                    error('d3d:matExport:size','Size mismatch for %s (%d vs %d).',names{v},numel(A),size(buf{v},1));
                end
                buf{v}(:,j) = A(:);
                done = done + 1;
            end
            if ~isempty(cb) && (mod(j,5) == 0 || j == nc)
                if cb(done/max(total,1),sprintf('File %d/%d: step %d of %d',ip,numel(P),c0+j-1,nT))
                    info.cancelled = true; return
                end
            end
        end
        for v = 1:nV
            Bk = reshape(buf{v},[vs{v} nc]); buf{v} = [];
            name = vn(names{v});
            if ~o.v73
                Sd.(name) = Bk;
            elseif c0 == 1
                m.(name) = Bk;
            else
                idx = cell(1,numel(vs{v})+1);
                for d = 1:numel(vs{v}), idx{d} = 1:vs{v}(d); end
                idx{end} = c0:c1;
                m = subsasgn(m,struct('type',{'.','()'},'subs',{name,idx}),Bk); %#ok<NASGU>
            end
        end
    end
    if ~o.v73
        All = Sd; All.time = timeVec(:); All.time_step = timeStep(:); All.info = meta;
        fg = fieldnames(Sg); for i = 1:numel(fg), All.(fg{i}) = Sg.(fg{i}); end
        save(job.file,'-struct','All','-v7');
    end
    if o.txt
        writeTxt(M,o,job,names,vs,cls,timeVec,Sg,isStd,ip,numel(P));
    end
    info.files{end+1} = job.file;
end
end

% =====================================================================
function Sg = stdStatic(M,o)
Sg = struct();
if strcmp(M.kind,'map')
    if M.spherical, xn = 'lon'; yn = 'lat'; else, xn = 'x'; yn = 'y'; end
    Sg.(xn) = M.xz(o.sub{1},o.sub{2}); Sg.(yn) = M.yz(o.sub{1},o.sub{2});
    Sg.depth = M.dps0(o.sub{1},o.sub{2});
else
    if M.spherical, xn = 'lon'; yn = 'lat'; else, xn = 'x'; yn = 'y'; end
    Sg.station = M.stations(o.sub{1});
    Sg.(xn) = M.stx(o.sub{1}); Sg.(yn) = M.sty(o.sub{1});
    Sg.depth = M.stdps(o.sub{1});
end
end

function Sg = nefStatic(M,o)
Sg = struct();
switch M.kind
    case 'map', nm = {'XCOR','YCOR','XZ','YZ','ALFAS','KCS','DP0','DPS0','GSQS'};
    case 'his', nm = {'NAMST','MNSTAT','XYSTAT','DPS','GRDANG','ALFAS'};
    otherwise,  nm = {'NAMDRO','MNDRO','DXYDRO','NTDRO'};
end
for i = 1:numel(nm)
    try
        A = M.readConst(nm{i});
    catch
        continue
    end
    if strcmp(M.kind,'map') && isnumeric(A) && ismatrix(A) && size(A,1) == M.nmax
        A = A(o.sub{1},o.sub{2});
    elseif strcmp(M.kind,'his')
        st = o.sub{1}; nst = numel(M.stations);
        if ischar(A), A = strtrim(cellstr(A)); A = A(st);
        elseif size(A,2) == nst && size(A,1) <= 3, A = A(:,st);
        elseif size(A,1) == nst, A = A(st,:);
        end
    end
    Sg.(nm{i}) = A;
end
end

function writeTxt(M,o,job,names,vs,cls,timeVec,Sg,isStd,ip,nP)
tf = regexprep(job.file,'\.mat$','.txt');
[~,mn,mx] = fileparts(job.file);
fx = fopen(tf,'w','n','UTF-8');
if fx < 0, return; end
cl = onCleanup(@() fclose(fx));
nT = numel(timeVec); ln = repmat('=',1,78); ls = repmat('-',1,78);
if isStd, ty = 'B - standard, ready to plot'; else, ty = 'A - NEFIS as-is'; end
fprintf(fx,'DELFT3D-FLOW EXPORT METADATA\n%s\n',ln);
fprintf(fx,'Data file     : %s%s  (part %d of %d)\n',mn,mx,ip,nP);
fprintf(fx,'Output type   : %s\n',ty);
fprintf(fx,'Created       : %s\n',datestr(now,'yyyy-mm-dd HH:MM:SS'));
fprintf(fx,'Software      : GeoD3P (Delft3D NEFIS post-processing for MATLAB)\n');
fprintf(fx,'Developer     : Candida Aulia De Silva Nusantara, S.T., M.T.\n');
fprintf(fx,'                Geomarine Laboratory, Department of Geomatics Engineering, ITS\n');
fprintf(fx,'Source        : %s.dat\n',M.base);
if ~isempty(M.runtxt), fprintf(fx,'Run text      : %s\n',M.runtxt); end
fprintf(fx,'Coordinates   : %s\n',ternary(M.spherical,'spherical (lon/lat, degrees)','cartesian (m)'));
fprintf(fx,'Layer model   : %s, KMAX = %d\n',M.layerModel,M.kmax);
fprintf(fx,'\nTIME\n%s\n',ls);
fprintf(fx,'Time zone     : %s\n',o.tzLabel);
fprintf(fx,'First         : %s\n',datestr(timeVec(1),'yyyy-mm-dd HH:MM:SS'));
fprintf(fx,'Last          : %s\n',datestr(timeVec(end),'yyyy-mm-dd HH:MM:SS'));
fprintf(fx,'Steps         : %d (source indices %d to %d)\n',nT,job.tIdx(1),job.tIdx(end));
if nT > 1, fprintf(fx,'Interval      : %g min\n',round((timeVec(2)-timeVec(1))*1440*100)/100); end
fprintf(fx,'Variables     : time (MATLAB datenum), time_step (Delft3D step number)\n');
fprintf(fx,'                datetime(d.time,''ConvertFrom'',''datenum'') converts to datetime\n');
fprintf(fx,'\nSUBSET\n%s\n',ls);
switch M.kind
    case 'map'
        fprintf(fx,'N (rows)      : %s\n',rng(o.sub{1}));
        fprintf(fx,'M (columns)   : %s\n',rng(o.sub{2}));
        if ~isStd, fprintf(fx,'K (layers)    : %s\n',mat2str(o.sub{3})); end
    case 'his'
        fprintf(fx,'Stations      : %s\n',strjoin(M.stations(o.sub{1}),', '));
        if ~isStd, fprintf(fx,'K (layers)    : %s\n',mat2str(o.sub{2})); end
end
if isStd
    fprintf(fx,'Layer         : %s\n',o.layerName);
    fprintf(fx,'\nCONVENTIONS\n%s\n',ls);
    fprintf(fx,'u, v   : current components towards EAST (u) and NORTH (v), m/s, rotated from\n');
    fprintf(fx,'         grid directions with the grid angle ALFAS\n');
    fprintf(fx,'speed  : sqrt(u^2 + v^2), m/s\n');
    fprintf(fx,'dir    : direction the current flows TO (oceanographic), degrees clockwise\n');
    fprintf(fx,'         from north: dir = mod(atan2d(u,v),360); 0 = north, 90 = east\n');
    if strcmp(M.kind,'map')
        fprintf(fx,'Position: all variables at cell CENTRES; velocities averaged from the\n');
        fprintf(fx,'         staggered U/V points using active faces only (KFU/KFV = 1)\n');
        fprintf(fx,'depth  : initial bathymetry at cell centres, positive down (m)\n');
    end
    fprintf(fx,'NaN    : inactive cell / missing value\n');
else
    if o.mask, fprintf(fx,'Masking       : -999 and inactive cells (KCS = 0) set to NaN\n');
    else, fprintf(fx,'Masking       : none (original Delft3D values)\n'); end
end
fprintf(fx,'Precision     : %s\n',cls{1});
fprintf(fx,'MAT format    : %s\n',ternary(o.v73,'v7.3 (HDF5; partial reading with matfile)','v7 (compressed)'));
fprintf(fx,'\nVARIABLES (%d)\n%s\n',numel(names),ln);
for v = 1:numel(names)
    if isStd
        [lab,un] = M.prodInfo(names{v}); dsc = lab; orig = '';
    else
        e = M.N.elm(names{v}); dsc = e.desc; un = e.unit; orig = names{v};
    end
    fprintf(fx,'%d. %s\n   Description : %s\n   Unit        : %s\n   Size        : [%s]  (last = time)\n   Class       : %s\n', ...
        v,vn(names{v}),dsc,un,num2str([vs{v} nT]),cls{v});
    if ~isempty(orig) && any(strcmp(orig,{'KFU','KFV','KFS','ZKFS'}))
        fprintf(fx,'   Note        : flag 1 = active/wet, 0 = inactive/dry\n');
    end
end
fg = fieldnames(Sg);
if ~isempty(fg)
    fprintf(fx,'\nSTATIC DATA (time independent): %s\n',strjoin(fg',', '));
end
fprintf(fx,'\nREADING IN MATLAB\n%s\n',ls);
fprintf(fx,'d = load(''%s%s'');\n',mn,mx);
fprintf(fx,'t = datetime(d.time,''ConvertFrom'',''datenum'');\n');
if isStd && strcmp(M.kind,'map') && isfield(Sg,'lon') && any(strcmp(names,'speed'))
    fprintf(fx,'pcolor(d.lon,d.lat,d.speed(:,:,1)); shading flat; colorbar\n');
end
if o.v73, fprintf(fx,'m = matfile(''%s%s'');   %% read parts without loading everything\n',mn,mx); end
end

% =====================================================================
function s = vn(n), s = strrep(n,':','_'); end
function s = ternary(c,a,b), if c, s = a; else, s = b; end, end

function s = rng(idx)
if isscalar(idx), s = sprintf('%d',idx);
else, s = sprintf('%d to %d, stride %d (%d values)',idx(1),idx(end),idx(2)-idx(1),numel(idx)); end
end

function sz2 = subSize(sz,sub)
sz2 = sz;
for d = 1:min(numel(sz),numel(sub))
    if ~isempty(sub{d}) && sz(d) >= max(sub{d}), sz2(d) = numel(sub{d}); end
end
end

function A = subsetVar(A,sub)
for d = 1:min(ndims(A),numel(sub))
    if ~isempty(sub{d}) && size(A,d) >= max(sub{d})
        idx = repmat({':'},1,ndims(A)); idx{d} = sub{d};
        A = A(idx{:});
    end
end
end

function A = prepVar(A,cl,doMask,act)
if strcmp(cl,'int8'), A = int8(A); return; end
A = cast(A,cl);
if doMask
    A(A == -999) = NaN;
    if ~isempty(act) && size(A,1) == size(act,1) && size(A,2) == size(act,2)
        sz = size(A); B = reshape(A,numel(act),[]);
        B(~act(:),:) = NaN; A = reshape(B,sz);
    end
end
end

function c = clsFor(name,outCls)
if any(strcmp(name,{'KFU','KFV','KFS','ZKFS'})), c = 'int8'; else, c = outCls; end
end

function b = bytesOf(c)
switch c
    case 'int8', b = 1;
    case 'single', b = 4;
    otherwise, b = 8;
end
end
