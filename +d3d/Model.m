classdef Model < handle
%D3D.MODEL  One Delft3D-FLOW NEFIS output file (trim = map, trih = history, trid = drogue).
%
%   M = d3d.Model('D:\run\trim-east.dat')
%
%   Reads the NEFIS .def/.dat pair directly. Times are
%   MATLAB datenums in the model time zone (M.tzone, hours relative to UTC).
%
%   Standard ("ready to plot") products:
%     eta   water level (m)                 htot  total water depth (m)
%     u, v  current east / north (m/s)      speed current speed (m/s)
%     dir   current direction, going TO, degrees clockwise from north
%     taub  bed shear stress (N/m2)         depth bathymetry, positive down (m)
%   Raw NEFIS variables are addressed as 'raw:NAME', constituents as 'con:i'.
%   Velocities on the staggered grid are averaged to cell centres using only
%   active faces (KFU/KFV) and rotated with ALFAS to east/north.

    properties
        N = []
        kind = ''            % 'map' | 'his' | 'dro'
        base = ''
        name = ''
        grp = ''
        cst = ''
        inf = ''
        time = []            % datenum (model time zone)
        itime = []
        tzone = 0            % hours relative to UTC
        names = {}
        vsz = {}
        kmax = 1
        nmax = 0
        mmax = 0
        kcs = []
        act = []
        xz = []
        yz = []
        xzf = []
        yzf = []
        xcor = []
        ycor = []
        alfas = []
        dps0 = []
        spherical = true
        layerModel = 'SIGMA-MODEL'
        zmodel = false
        thick = 1
        namcon = {}
        sedIdx = []          % constituent numbers that are sediment fractions
        hasSed = false       % map-sed-series / his-sed-series present
        stations = {}
        stx = []
        sty = []
        stdps = []
        stalfa = []
        stm = []
        stn = []
        drogues = {}
        runtxt = ''
        cellSize = NaN       % typical cell size in display units (deg-lat or m)
        lat0 = 0
        hasTaumax = false
    end

    properties (Access = private)
        ptr = []
        off = []
        cacheKey = ''
        cacheU = []
        cacheV = []
    end

    methods
        function M = Model(file)
            [p,n,~] = fileparts(file);
            tok = regexp(n,'^(trim|trih|trid)-','tokens','once');
            if isempty(tok)
                error('d3d:Model:name','File name must start with trim-, trih- or trid-: %s',n);
            end
            switch tok{1}
                case 'trim', M.kind = 'map'; ie = 'ITMAPC';
                case 'trih', M.kind = 'his'; ie = 'ITHISC';
                otherwise,   M.kind = 'dro'; ie = 'ITDROC';
            end
            M.base = fullfile(p,n); M.name = n;
            M.N = nefOpen(M.base);
            M.ptr = containers.Map(); M.off = containers.Map();
            M.grp = [M.kind '-series']; M.cst = [M.kind '-const']; M.inf = [M.kind '-info-series'];
            if ~isKey(M.N.grp,M.grp) || ~isKey(M.N.dat,M.grp)
                error('d3d:Model:group','Group %s not found in %s.',M.grp,n);
            end

            % ---- time axis ----
            itd = double(M.readConst('ITDATE'));
            tunit = double(M.readConst('TUNIT'));
            dt = double(M.readConst('DT'));
            try, M.tzone = double(M.readConst('TZONE')); catch, M.tzone = 0; end %#ok<NOCOM>
            d0 = datenum(sprintf('%08d',itd(1)),'yyyymmdd');
            if numel(itd) > 1
                hh = itd(2);
                d0 = d0 + (floor(hh/10000)*3600 + floor(mod(hh,10000)/100)*60 + mod(hh,100))/86400;
            end
            pS = M.ptrs(M.grp); pI = M.ptrs(M.inf);
            nT = min(numel(pS),numel(pI));
            if nT < 1, error('d3d:Model:empty','%s contains no time steps.',n); end
            e = M.N.elm(ie); o = M.offset(M.inf,ie); prec = precOf(e);
            it = zeros(nT,1);
            for i = 1:nT
                fseek(M.N.fid,pI(i)+o,'bof');
                it(i) = fread(M.N.fid,1,prec);
            end
            M.itime = it;
            M.time = d0 + it*dt*tunit/86400;

            % ---- variable list ----
            els = M.N.cel(M.N.grp(M.grp));
            for i = 1:numel(els)
                e = M.N.elm(els{i});
                if ~(strcmp(e.type,'REAL') || strcmp(e.type,'INTEGER')), continue; end
                sz = e.dims(:)';
                while numel(sz) > 1 && sz(end) == 1, sz(end) = []; end
                M.names{end+1} = els{i}; M.vsz{end+1} = sz;
            end
            try, M.runtxt = strjoin(cellstr(strtrim(M.readRaw([M.kind '-version'],'FLOW-RUNTXT',1))),' '); catch, end %#ok<NOCOM>
            try, M.spherical = contains(upper(M.readConst('COORDINATES')),'SPHER'); catch, end %#ok<NOCOM>
            try, M.layerModel = strtrim(M.readConst('LAYER_MODEL')); catch, end %#ok<NOCOM>
            M.zmodel = contains(upper(M.layerModel),'Z-MODEL') || strcmpi(strtrim(M.layerModel),'Z');
            try, M.kmax = double(M.readConst('KMAX')); catch, end %#ok<NOCOM>
            try
                th = double(M.readConst('THICK')); th = th(:);
                if numel(th) == M.kmax && sum(th) > 0, M.thick = th/sum(th); else, M.thick = ones(M.kmax,1)/M.kmax; end
            catch
                M.thick = ones(M.kmax,1)/M.kmax;
            end

            switch M.kind
                case 'map', M.initMap();
                case 'his', M.initHis();
                otherwise,  M.initDro();
            end
        end

        function delete(M)
            try
                if ~isempty(M.N) && M.N.fid > 0, fclose(M.N.fid); end
            catch
            end
        end

        function n = nt(M)
            n = numel(M.time);
        end

        function tf = has(M,name)
            tf = any(strcmp(M.names,name));
        end

        function A = readConst(M,name)
            A = M.readRaw(M.cst,name,1);
        end

        function A = read(M,name,t)
            A = M.readRaw(M.grp,name,t);
        end

        function A = readRaw(M,grp,name,t)
            p = M.ptrs(grp);
            if t < 1 || t > numel(p)
                error('d3d:Model:step','Time step %d not available in %s (%d steps).',t,grp,numel(p));
            end
            if ~isKey(M.N.elm,name), error('d3d:Model:elm','Element %s not found.',name); end
            e = M.N.elm(name);
            fseek(M.N.fid,p(t)+M.offset(grp,name),'bof');
            switch e.type
                case 'REAL'
                    if e.esz == 8, A = fread(M.N.fid,e.total/8,'*double');
                    else, A = fread(M.N.fid,e.total/4,'*single'); end
                case {'INTEGER','LOGICAL'}
                    if e.esz == 8, A = fread(M.N.fid,e.total/8,'*int64');
                    else, A = fread(M.N.fid,e.total/4,'*int32'); end
                otherwise
                    A = char(fread(M.N.fid,e.total,'*uint8')');
                    if e.esz > 1 && e.esz < numel(A), A = reshape(A,e.esz,[])'; end
                    A(A < 32) = ' ';
                    return
            end
            d = e.dims(:)';
            if isscalar(d), d = [d 1]; end
            A = reshape(A,d);
        end

        function v = readElems(M,name,t,lin)
            % Read single elements (linear indices into the element array) at step t.
            p = M.ptrs(M.grp);
            e = M.N.elm(name);
            [prec,esz] = precOf(e);
            o = p(t) + M.offset(M.grp,name);
            v = zeros(numel(lin),1);
            fid = M.N.fid;
            for i = 1:numel(lin)
                fseek(fid,o + (lin(i)-1)*esz,'bof');
                v(i) = fread(fid,1,prec);
            end
        end

        % ------------------------------------------------------------------
        function [ids,labs,units] = products(M)
            % Available products: ids, display labels and units.
            L = cell(0,3);
            switch M.kind
                case 'map'
                    if M.has('S1')
                        L(end+1,:) = {'eta','Water level (eta)','m'};
                        L(end+1,:) = {'htot','Total water depth','m'};
                    end
                    if M.has('U1') && M.has('V1') && M.has('KFU') && M.has('KFV')
                        L(end+1,:) = {'speed','Current speed','m/s'};
                        L(end+1,:) = {'dir','Current direction (going to)','deg'};
                        L(end+1,:) = {'u','Current u (east)','m/s'};
                        L(end+1,:) = {'v','Current v (north)','m/s'};
                    end
                    if M.hasTaumax || (M.has('TAUKSI') && M.has('TAUETA') && M.has('KFU'))
                        L(end+1,:) = {'taub','Bed shear stress','N/m2'};
                    end
                    L(end+1,:) = {'depth','Bathymetry (positive down)','m'};
                    if M.has('R1')
                        for c = 1:numel(M.namcon)
                            L(end+1,:) = {sprintf('con:%d',c),M.namcon{c},conUnit(M.namcon{c})}; %#ok<AGROW>
                        end
                        if M.kmax > 1
                            for c = 1:numel(M.namcon)
                                L(end+1,:) = {sprintf('strat:%d',c),[M.namcon{c} ' stratification (bottom - surface)'],conUnit(M.namcon{c})}; %#ok<AGROW>
                            end
                        end
                        if ~isempty(M.sedIdx)
                            L(end+1,:) = {'ssc','Total suspended sediment concentration','kg/m3'};
                        end
                    end
                    if M.hasSed
                        L(end+1,:) = {'bedchg','Bed level change (+ sedimentation, - erosion)','m'};
                        L(end+1,:) = {'bedlvl','Bed depth (positive down, updated)','m'};
                        L(end+1,:) = {'sedtr','Total sediment transport (bed + suspended)','m3/s/m'};
                    end
                    for i = 1:numel(M.names)
                        sz = M.vsz{i};
                        if numel(sz) >= 2 && numel(sz) <= 3 && sz(1) == M.nmax && sz(2) == M.mmax
                            e = M.N.elm(M.names{i});
                            L(end+1,:) = {['raw:' M.names{i}],sprintf('%s (raw) - %s',M.names{i},e.desc),e.unit}; %#ok<AGROW>
                        end
                    end
                case 'his'
                    if M.has('ZWL')
                        L(end+1,:) = {'eta','Water level (eta)','m'};
                        L(end+1,:) = {'htot','Total water depth','m'};
                    end
                    if M.has('ZCURU') && M.has('ZCURV')
                        L(end+1,:) = {'speed','Current speed','m/s'};
                        L(end+1,:) = {'dir','Current direction (going to)','deg'};
                        L(end+1,:) = {'u','Current u (east)','m/s'};
                        L(end+1,:) = {'v','Current v (north)','m/s'};
                    end
                    if M.has('ZTAUKS') && M.has('ZTAUET')
                        L(end+1,:) = {'taub','Bed shear stress','N/m2'};
                    end
                    if M.has('GRO')
                        for c = 1:numel(M.namcon)
                            L(end+1,:) = {sprintf('con:%d',c),M.namcon{c},conUnit(M.namcon{c})}; %#ok<AGROW>
                        end
                    end
                    if M.hasSed
                        L(end+1,:) = {'bedchg','Bed level change (+ sedimentation, - erosion)','m'};
                    end
                    nst = numel(M.stations);
                    for i = 1:numel(M.names)
                        sz = M.vsz{i};
                        if ~isempty(sz) && sz(1) == nst && numel(sz) <= 2
                            e = M.N.elm(M.names{i});
                            L(end+1,:) = {['raw:' M.names{i}],sprintf('%s (raw) - %s',M.names{i},e.desc),e.unit}; %#ok<AGROW>
                        end
                    end
            end
            ids = L(:,1)'; labs = L(:,2)'; units = L(:,3)';
        end

        function [lab,unit] = prodInfo(M,id)
            [ids,labs,units] = M.products();
            k = find(strcmp(ids,id),1);
            if isempty(k), lab = id; unit = ''; else, lab = labs{k}; unit = units{k}; end
        end

        % ------------------------------------------------------------------
        function F = field(M,id,t,layer,K)
            % Full field at step t. map: [NMAX MMAX]; his: [nst 1].
            if nargin < 4, layer = 1; end
            if nargin < 5, K = 1; end
            if strcmp(M.kind,'his'), F = M.hisField(id,t,layer,K); return; end
            switch id
                case 'eta'
                    F = M.eta(t);
                case 'htot'
                    F = M.dps0 + M.eta(t);
                case 'depth'
                    F = M.dps0;
                case {'u','v','speed','dir'}
                    [ue,vn] = M.uv(t,layer,K);
                    switch id
                        case 'u', F = ue;
                        case 'v', F = vn;
                        case 'speed', F = hypot(ue,vn);
                        otherwise, F = mod(atan2(ue,vn)*180/pi,360);
                    end
                case 'taub'
                    if M.hasTaumax
                        F = double(M.read('TAUMAX',t));
                    else
                        kfu = double(M.read('KFU',t)); kfv = double(M.read('KFV',t));
                        F = hypot(cavg(double(M.read('TAUKSI',t)),kfu,2),cavg(double(M.read('TAUETA',t)),kfv,1));
                    end
                    F(F == -999) = NaN;
                case 'bedlvl'
                    F = double(M.readRaw('map-sed-series','DPS',t)); F(F == -999) = NaN;
                case 'bedchg'
                    F = double(M.readRaw('map-sed-series','DPS',t)); F(F == -999) = NaN;
                    F = M.dps0 - F;                     % DPS is positive down: shallower = sedimentation
                case 'ssc'
                    A = M.con4(t); F = layerPick(sum(A(:,:,:,M.sedIdx),4),layer,K,M.thick,M.zmodel,true);
                case 'sedtr'
                    kfu = double(M.read('KFU',t)); kfv = double(M.read('KFV',t));
                    tu = 0; tv = 0;
                    for nm = {'SBUU','SSUU'}, a = double(M.readRaw('map-sed-series',nm{1},t)); a(a == -999) = 0; tu = tu + sum(reshape(a,M.nmax,M.mmax,[]),3); end
                    for nm = {'SBVV','SSVV'}, a = double(M.readRaw('map-sed-series',nm{1},t)); a(a == -999) = 0; tv = tv + sum(reshape(a,M.nmax,M.mmax,[]),3); end
                    F = hypot(cavg(tu,kfu,2),cavg(tv,kfv,1));    % magnitude is rotation invariant
                otherwise
                    if strncmp(id,'strat:',6)
                        A = M.con4(t); A = A(:,:,:,str2double(id(7:end)));
                        F = layerPick(A,2,1,M.thick,M.zmodel,true) - layerPick(A,1,1,M.thick,M.zmodel,true);
                        F = double(F); F(~M.act) = NaN; return
                    elseif strncmp(id,'con:',4)
                        A = double(M.read('R1',t)); c = str2double(id(5:end));
                        sz = size(A); if numel(sz) < 4, sz(end+1:4) = 1; end
                        A = reshape(A,sz(1),sz(2),sz(3),sz(4));
                        A = A(:,:,:,c);
                    else
                        A = double(M.read(id(5:end),t));
                    end
                    A(A == -999) = NaN;
                    if ndims(A) == 3, A = layerPick(A,layer,K,M.thick,M.zmodel,true); end
                    F = A;
            end
            F = double(F); F(~M.act) = NaN;
        end

        function [ue,vn] = uv(M,t,layer,K)
            key = sprintf('%d|%d|%d',t,layer,K);
            if strcmp(key,M.cacheKey), ue = M.cacheU; vn = M.cacheV; return; end
            kfu = double(M.read('KFU',t)); kfv = double(M.read('KFV',t));
            U = double(M.read('U1',t)); U(U == -999) = 0;
            V = double(M.read('V1',t)); V(V == -999) = 0;
            U = layerPick(U,layer,K,M.thick,M.zmodel,false);
            V = layerPick(V,layer,K,M.thick,M.zmodel,false);
            uc = cavg(U,kfu,2); vc = cavg(V,kfv,1);
            ca = cos(M.alfas); sa = sin(M.alfas);
            ue = uc.*ca - vc.*sa; vn = uc.*sa + vc.*ca;
            ue(~M.act) = NaN; vn(~M.act) = NaN;
            M.cacheKey = key; M.cacheU = ue; M.cacheV = vn;
        end

        function A = con4(M,t)
            % Constituents [NMAX MMAX KMAX LSTCI] at step t (-999 -> NaN).
            A = double(M.read('R1',t)); A(A == -999) = NaN;
            A = reshape(A,M.nmax,M.mmax,M.kmax,[]);
        end

        function A = field3(M,id,t)
            % 3D field [NMAX MMAX KMAX] (layer 1 = surface for sigma models).
            switch id
                case {'u','v','speed','dir'}
                    A = NaN(M.nmax,M.mmax,M.kmax);
                    for k = 1:M.kmax
                        [ue,vn] = M.uv(t,4,k);
                        switch id
                            case 'u', A(:,:,k) = ue;
                            case 'v', A(:,:,k) = vn;
                            case 'speed', A(:,:,k) = hypot(ue,vn);
                            otherwise, A(:,:,k) = mod(atan2(ue,vn)*180/pi,360);
                        end
                    end
                case 'ssc'
                    A = M.con4(t); A = sum(A(:,:,:,M.sedIdx),4);
                otherwise
                    if strncmp(id,'con:',4)
                        A = M.con4(t); A = A(:,:,:,str2double(id(5:end)));
                    else
                        A = double(M.read(id(5:end),t)); A(A == -999) = NaN;
                        A = reshape(A,M.nmax,M.mmax,[]); A = A(:,:,1:M.kmax);
                    end
            end
            A(repmat(~M.act,1,1,size(A,3))) = NaN;
        end

        function [Zc,Zi] = zc(M,t)
            % Layer-centre (Zc, [N M K]) and interface (Zi, [N M K+1]) elevations, m, positive up.
            if M.zmodel
                % shortcut: Z-layer interfaces need ZK from the mdf, not in the map file; sigma only for now
                error('d3d:Model:zlayer','Vertical sections are available for sigma-layer models only.');
            end
            e = M.eta(t); h = M.dps0 + e;
            f = [0; cumsum(M.thick(:))];
            Zi = e - h.*reshape(f,1,1,[]);
            Zc = (Zi(:,:,1:end-1) + Zi(:,:,2:end))/2;
        end

        function F = eta(M,t)
            F = double(M.read('S1',t)); F(F == -999) = NaN; F(~M.act) = NaN;
        end

        % ------------------------------------------------------------------
        function S = pointSeries(M,nn,mm,prods,tIdx,layer,K,cb)
            % Time series at grid cells (nn(i),mm(i)) of a trim file.
            % Returns struct: S.(prod) = [numel(tIdx) x numel(nn)], S.time.
            if nargin < 8, cb = []; end
            nP = numel(nn); nT = numel(tIdx); NM = M.nmax*M.mmax;
            S = struct('time',M.time(tIdx));
            for q = 1:numel(prods), S.(fld(prods{q})) = NaN(nT,nP); end
            lin = nn(:) + (mm(:)-1)*M.nmax;
            linW = nn(:) + (max(mm(:)-1,1)-1)*M.nmax;  okW = mm(:) > 1;   % face west (U)
            linS = max(nn(:)-1,1) + (mm(:)-1)*M.nmax;  okS = nn(:) > 1;   % face south (V)
            ks = layerList(layer,K,M.kmax,M.zmodel);
            wk = ones(numel(ks),1)/numel(ks);
            if layer == 3, wk = M.thick(:); end
            needUV = any(ismember(prods,{'u','v','speed','dir'}));
            needEta = any(ismember(prods,{'eta','htot'}));
            needTau = any(strcmp(prods,'taub'));
            al = M.alfas(lin); actP = M.act(lin); dps = M.dps0(lin);
            for j = 1:nT
                t = tIdx(j);
                if needEta
                    e = M.readElems('S1',t,lin); e(e == -999) = NaN; e(~actP) = NaN;
                    if isfield(S,'eta'), S.eta(j,:) = e'; end
                    if isfield(S,'htot'), S.htot(j,:) = (dps + e)'; end
                end
                if needUV || (needTau && ~M.hasTaumax)
                    fu = [M.readElems('KFU',t,linW).*okW, M.readElems('KFU',t,lin)] ~= 0;
                    fv = [M.readElems('KFV',t,linS).*okS, M.readElems('KFV',t,lin)] ~= 0;
                end
                if needUV
                    uc = zeros(nP,1); vc = zeros(nP,1);
                    for kk = 1:numel(ks)
                        o = (ks(kk)-1)*NM;
                        ua = M.readElems('U1',t,linW+o); ub = M.readElems('U1',t,lin+o);
                        va = M.readElems('V1',t,linS+o); vb = M.readElems('V1',t,lin+o);
                        uc = uc + wk(kk)*avg2(ua,ub,fu);
                        vc = vc + wk(kk)*avg2(va,vb,fv);
                    end
                    if layer == 3, uc = uc/sum(wk); vc = vc/sum(wk); end
                    ue = uc.*cos(al) - vc.*sin(al); vn = uc.*sin(al) + vc.*cos(al);
                    ue(~actP) = NaN; vn(~actP) = NaN;
                    if isfield(S,'u'), S.u(j,:) = ue'; end
                    if isfield(S,'v'), S.v(j,:) = vn'; end
                    if isfield(S,'speed'), S.speed(j,:) = hypot(ue,vn)'; end
                    if isfield(S,'dir'), S.dir(j,:) = mod(atan2(ue,vn)*180/pi,360)'; end
                end
                if needTau
                    if M.hasTaumax
                        tb = M.readElems('TAUMAX',t,lin);
                    else
                        tk = avg2(M.readElems('TAUKSI',t,linW),M.readElems('TAUKSI',t,lin),fu);
                        te = avg2(M.readElems('TAUETA',t,linS),M.readElems('TAUETA',t,lin),fv);
                        tb = hypot(tk,te);
                    end
                    tb(tb == -999) = NaN; tb(~actP) = NaN;
                    S.taub(j,:) = tb';
                end
                for q = 1:numel(prods)
                    id = prods{q};
                    if strncmp(id,'raw:',4)
                        nm = id(5:end); sz = M.vsz{strcmp(M.names,nm)};
                        li = lin; if numel(sz) >= 3, li = lin + (min(ks(1),sz(3))-1)*NM; end
                        x = M.readElems(nm,t,li); x(x == -999) = NaN; x(~actP) = NaN;
                        S.(fld(id))(j,:) = x';
                    elseif strcmp(id,'depth')
                        S.depth(j,:) = dps';
                    elseif ~any(strcmp(id,{'eta','htot','u','v','speed','dir','taub'}))
                        F = M.field(id,t,layer,K);      % con, sediment, stratification: whole field
                        S.(fld(id))(j,:) = F(lin)';
                    end
                end
                if ~isempty(cb) && (mod(j,20) == 0 || j == nT)
                    if cb(j/nT), break; end
                end
            end
        end

        function S = stationSeries(M,st,prods,tIdx,layer,K,cb)
            % Time series at trih stations st. S.(prod) = [numel(tIdx) x numel(st)].
            if nargin < 7, cb = []; end
            nT = numel(tIdx); nS = numel(st);
            S = struct('time',M.time(tIdx));
            for q = 1:numel(prods), S.(fld(prods{q})) = NaN(nT,nS); end
            for j = 1:nT
                for q = 1:numel(prods)
                    if q > 1 && any(strcmp(prods{q},{'u','v','speed','dir'})) && ...
                            any(ismember(prods(1:q-1),{'u','v','speed','dir'}))
                        continue
                    end
                    id = prods{q};
                    if any(strcmp(id,{'u','v','speed','dir'}))
                        [ue,vn] = M.hisUV(tIdx(j),layer,K);
                        ue = ue(st); vn = vn(st);
                        if isfield(S,'u'), S.u(j,:) = ue'; end
                        if isfield(S,'v'), S.v(j,:) = vn'; end
                        if isfield(S,'speed'), S.speed(j,:) = hypot(ue,vn)'; end
                        if isfield(S,'dir'), S.dir(j,:) = mod(atan2(ue,vn)*180/pi,360)'; end
                    else
                        x = M.hisField(id,tIdx(j),layer,K);
                        S.(fld(id))(j,:) = x(st)';
                    end
                end
                if ~isempty(cb) && (mod(j,50) == 0 || j == nT)
                    if cb(j/nT), break; end
                end
            end
        end

        function F = hisField(M,id,t,layer,K)
            nst = numel(M.stations);
            switch id
                case 'eta'
                    F = double(M.read('ZWL',t)); F = F(:);
                case 'htot'
                    F = double(M.read('ZWL',t)); F = F(:); F(F == -999) = NaN; F = M.stdps(:) + F;
                case 'depth'
                    F = M.stdps(:);
                case {'u','v','speed','dir'}
                    [ue,vn] = M.hisUV(t,layer,K);
                    switch id
                        case 'u', F = ue;
                        case 'v', F = vn;
                        case 'speed', F = hypot(ue,vn);
                        otherwise, F = mod(atan2(ue,vn)*180/pi,360);
                    end
                case 'taub'
                    a = double(M.read('ZTAUKS',t)); b = double(M.read('ZTAUET',t));
                    a(a == -999) = NaN; b(b == -999) = NaN;
                    F = hypot(a(:),b(:));
                case 'bedchg'
                    z = double(M.readRaw('his-sed-series','ZDPS',t)); z(z == -999) = NaN;
                    F = M.stdps(:) - z(:);
                otherwise
                    if strncmp(id,'con:',4)
                        A = reshape(double(M.read('GRO',t)),nst,[],numel(M.namcon));
                        A = A(:,:,str2double(id(5:end))); A(A == -999) = NaN;
                        F = layerPick(reshape(A,nst,1,[]),layer,K,M.thick,M.zmodel,true);
                        F = double(F(:)); return
                    end
                    A = double(M.read(id(5:end),t));
                    A = reshape(A,nst,[]);
                    k = min(layerList(layer,K,size(A,2),M.zmodel),size(A,2));
                    F = A(:,k(1));
            end
            F = double(F(:)); F(F == -999) = NaN;
        end

        function [ue,vn] = hisUV(M,t,layer,K)
            nst = numel(M.stations);
            U = double(M.read('ZCURU',t)); V = double(M.read('ZCURV',t));
            U(U == -999) = NaN; V(V == -999) = NaN;
            U = reshape(U,nst,1,[]); V = reshape(V,nst,1,[]);
            U = layerPick(U,layer,K,M.thick,M.zmodel,true);
            V = layerPick(V,layer,K,M.thick,M.zmodel,true);
            a = M.stalfa(:);
            ue = U(:).*cos(a) - V(:).*sin(a); vn = U(:).*sin(a) + V(:).*cos(a);
        end

        function [X,Y] = droXY(M,tIdx,cb)
            if nargin < 3, cb = []; end
            nd = numel(M.drogues); nT = numel(tIdx);
            X = NaN(nT,nd); Y = NaN(nT,nd);
            for j = 1:nT
                A = double(M.read('XYDRO',tIdx(j)));
                A = reshape(A,2,[]);
                X(j,:) = A(1,1:nd); Y(j,:) = A(2,1:nd);
                if ~isempty(cb) && (mod(j,500) == 0 || j == nT)
                    if cb(j/nT), break; end
                end
            end
            bad = abs(X) >= 999 | abs(Y) >= 999 | (X == 0 & Y == 0);
            X(bad) = NaN; Y(bad) = NaN;
        end

        function [n,m,dist] = nearestCell(M,x,y)
            % Nearest ACTIVE cell centre. dist in km (geographic) or model units.
            sx = 1; if M.spherical, sx = cos(M.lat0*pi/180); end
            d = hypot((M.xz - x)*sx, M.yz - y);
            d(~M.act) = Inf;
            [dm,i] = min(d(:));
            [n,m] = ind2sub(size(d),i);
            dist = dm; if M.spherical, dist = dm*111.32; end
        end

    end

    methods (Access = private)
        function initMap(M)
            M.nmax = double(M.readConst('NMAX')); M.mmax = double(M.readConst('MMAX'));
            try, M.kcs = double(M.readConst('KCS')); catch, M.kcs = ones(M.nmax,M.mmax); end %#ok<NOCOM>
            M.act = M.kcs ~= 0;
            xz = double(M.readConst('XZ')); yz = double(M.readConst('YZ'));
            bad = (xz == 0 & yz == 0) | xz == -999 | ~M.act;
            xz(bad) = NaN; yz(bad) = NaN; M.act(bad) = false;
            M.xz = xz; M.yz = yz;
            try
                xc = double(M.readConst('XCOR')); yc = double(M.readConst('YCOR'));
                bc = (xc == 0 & yc == 0) | xc == -999;
                xc(bc) = NaN; yc(bc) = NaN;
            catch
                xc = NaN(size(xz)); yc = xc;
            end
            M.xcor = xc; M.ycor = yc;
            try, M.alfas = double(M.readConst('ALFAS'))*pi/180; catch, M.alfas = zeros(size(xz)); end %#ok<NOCOM>
            M.alfas(~isfinite(M.alfas)) = 0;
            try
                d = double(M.readConst('DPS0'));
            catch
                try, d = double(M.readConst('DP0')); catch, d = NaN(size(xz)); end %#ok<NOCOM>
            end
            d(d == -999) = NaN; d(~M.act) = NaN; M.dps0 = d;
            M.hasTaumax = M.has('TAUMAX');
            try
                nc = M.readConst('NAMCON'); nc = strtrim(cellstr(nc));
                lst = 0; try, lst = double(M.readConst('LSTCI')); catch, end %#ok<NOCOM>
                nc = nc(1:min(lst,numel(nc)));
                M.namcon = nc(~cellfun(@isempty,nc))';
            catch
            end
            M.sedIdx = find(startsWith(lower(M.namcon),'sediment'));
            M.hasSed = isKey(M.N.dat,'map-sed-series');
            M.xzf = fillnan2(xz); M.yzf = fillnan2(yz);
            if all(isnan(xz(:))), error('d3d:Model:grid','No active grid cells found.'); end
            M.lat0 = mean(yz(M.act),'omitnan');
            if ~M.spherical && (max(abs(xz(:))) <= 360 && max(abs(yz(:))) <= 90), M.spherical = true; end
            sx = 1; if M.spherical, sx = cos(M.lat0*pi/180); end
            d1 = hypot(diff(xz,1,2)*sx,diff(yz,1,2)); d2 = hypot(diff(xz,1,1)*sx,diff(yz,1,1));
            dd = [d1(:);d2(:)]; M.cellSize = median(dd(isfinite(dd)));
            if ~isfinite(M.cellSize) || M.cellSize <= 0, M.cellSize = 1; end
        end

        function initHis(M)
            nst = double(M.readConst('NOSTAT'));
            try
                nm = strtrim(cellstr(M.readConst('NAMST')));
            catch
                nm = {};
            end
            if numel(nm) ~= nst, nm = arrayfun(@(i)sprintf('Station %d',i),1:nst,'UniformOutput',false); end
            M.stations = nm(:)';
            try
                xy = double(M.readConst('XYSTAT')); xy = reshape(xy,2,[]);
                M.stx = xy(1,:); M.sty = xy(2,:);
            catch
                M.stx = NaN(1,nst); M.sty = NaN(1,nst);
            end
            try
                mn = double(M.readConst('MNSTAT')); mn = reshape(mn,2,[]);
                M.stm = mn(1,:); M.stn = mn(2,:);
            catch
            end
            try, a = double(M.readConst('ALFAS')); M.stalfa = a(:)'*pi/180; catch, M.stalfa = zeros(1,nst); end %#ok<NOCOM>
            if numel(M.stalfa) ~= nst, M.stalfa = zeros(1,nst); end
            try, a = double(M.readConst('DPS')); M.stdps = a(:)'; catch, M.stdps = NaN(1,nst); end %#ok<NOCOM>
            if numel(M.stdps) ~= nst, M.stdps = NaN(1,nst); end
            M.stdps(M.stdps == -999) = NaN;
            try
                nc = strtrim(cellstr(M.readConst('NAMCON')));
                M.namcon = nc(1:min(double(M.readConst('LSTCI')),numel(nc)))';
            catch
            end
            M.hasSed = isKey(M.N.dat,'his-sed-series');
            M.lat0 = mean(M.sty,'omitnan'); if ~isfinite(M.lat0), M.lat0 = 0; end
        end

        function initDro(M)
            nd = double(M.readConst('NDRO'));
            try
                nm = strtrim(cellstr(M.readConst('NAMDRO')));
            catch
                nm = {};
            end
            if numel(nm) ~= nd, nm = arrayfun(@(i)sprintf('Drogue %d',i),1:nd,'UniformOutput',false); end
            M.drogues = nm(:)';
            try
                A = reshape(double(M.read('XYDRO',1)),2,[]);
                M.spherical = all(abs(A(1,:)) <= 360) && all(abs(A(2,:)) <= 90);
                M.lat0 = mean(A(2,:),'omitnan');
            catch
            end
        end

        function p = ptrs(M,grp)
            if isKey(M.ptr,grp), p = M.ptr(grp); return; end
            if ~isKey(M.N.dat,grp), error('d3d:Model:group','Group %s not found.',grp); end
            fid = M.N.fid; root = M.N.dat(grp);
            slots = zeros(0,1);
            for r = 0:255
                fseek(fid,root+8*r,'bof'); A = fread(fid,1,'int64');
                if isempty(A) || A <= 0, break; end
                for a = 0:255
                    fseek(fid,A+8*a,'bof'); L = fread(fid,1,'int64');
                    if isempty(L) || L <= 0, break; end
                    fseek(fid,L,'bof'); slots = [slots; fread(fid,256,'int64')]; %#ok<AGROW>
                end
            end
            if numel(slots) < 2, p = zeros(0,1); else, p = slots(2:end); end
            k = find(p <= 0,1); if ~isempty(k), p = p(1:k-1); end
            M.ptr(grp) = p;
        end

        function o = offset(M,grp,name)
            key = [grp '|' name];
            if isKey(M.off,key), o = M.off(key); return; end
            els = M.N.cel(M.N.grp(grp));
            o = 0; found = false;
            for i = 1:numel(els)
                if strcmp(els{i},name), found = true; break; end
                o = o + M.N.elm(els{i}).total;
            end
            if ~found, error('d3d:Model:elm','Element %s not in group %s.',name,grp); end
            M.off(key) = o;
        end
    end
end

% =====================================================================
function f = fld(id)
f = strrep(strrep(id,':','_'),'-','_');
end

function [prec,esz] = precOf(e)
esz = e.esz;
switch e.type
    case 'REAL'
        if esz == 8, prec = 'double'; else, prec = 'single'; end
    otherwise
        if esz == 8, prec = 'int64'; else, prec = 'int32'; end
end
end

function c = avg2(a,b,f)
% mean of the active faces a/b (f = [fa fb] logical); NaN if none active
a(~isfinite(a) | a == -999) = 0; b(~isfinite(b) | b == -999) = 0;
w = double(f);
den = w(:,1) + w(:,2);
c = (a.*w(:,1) + b.*w(:,2))./den;
c(den == 0) = NaN;
end

function C = cavg(A,w,dim)
% Average U (dim=2) / V (dim=1) faces to cell centres using active faces only.
A(~isfinite(A) | A == -999) = 0;
sz = size(A);
w = double(w ~= 0);
Aw = A.*w;
if dim == 2
    P = [zeros(sz(1),1) Aw]; Q = [zeros(sz(1),1) w];
    num = P(:,1:sz(2)) + P(:,2:sz(2)+1); den = Q(:,1:sz(2)) + Q(:,2:sz(2)+1);
else
    P = [zeros(1,sz(2)); Aw]; Q = [zeros(1,sz(2)); w];
    num = P(1:sz(1),:) + P(2:sz(1)+1,:); den = Q(1:sz(1),:) + Q(2:sz(1)+1,:);
end
C = num./den; C(den == 0) = NaN;
end

function ks = layerList(layer,K,kmax,zm)
switch layer
    case 1, if zm, ks = kmax; else, ks = 1; end
    case 2, if zm, ks = 1; else, ks = kmax; end
    case 3, ks = (1:kmax)';
    otherwise, ks = min(max(round(K(1)),1),kmax);
end
end

function X = layerPick(U,layer,K,thick,zm,nanAware)
% Select / average layers of [d1 d2 K] array.
kmax = size(U,3);
if kmax == 1, X = U; return; end
switch layer
    case 1, k = 1; if zm, k = kmax; end; X = U(:,:,k);
    case 2, k = kmax; if zm, k = 1; end; X = U(:,:,k);
    case 3
        w = thick(:); if numel(w) ~= kmax, w = ones(kmax,1); end
        w = reshape(w/sum(w),1,1,[]);
        valid = isfinite(U);
        if zm, valid = valid & U ~= 0; end
        W = repmat(w,size(U,1),size(U,2)).*double(valid);
        U(~valid) = 0;
        X = sum(U.*W,3)./sum(W,3);
        if ~nanAware && ~zm, X(~isfinite(X)) = 0; end
    otherwise
        X = U(:,:,min(max(round(K(1)),1),kmax));
end
end

function A = fillnan2(A)
% Fill NaN by linear interpolation along rows then columns (for plotting coordinates).
if all(isnan(A(:))), A(:) = 0; return; end
for pass = 1:2
    if pass == 2, A = A.'; end
    for r = 1:size(A,1)
        f = isfinite(A(r,:));
        nf = nnz(f);
        if nf >= 2 && nf < size(A,2)
            x = find(f);
            A(r,~f) = interp1(x,A(r,f),find(~f),'linear','extrap');
        elseif nf == 1
            A(r,~f) = A(r,f);
        end
    end
    if pass == 2, A = A.'; end
end
A(isnan(A)) = mean(A(:),'omitnan');
end

% =====================================================================
%                     NEFIS reader
% =====================================================================
function N = nefOpen(base)
fmt = 'ieee-le';
fd = fopen([base '.def'],'r',fmt);
if fd < 0, error('d3d:nefis:open','Cannot open %s.def',base); end
h = fread(fd,60,'*char')';
if numel(h) < 60 || ~contains(h,'NEFIS') || ~any(h(60) == 'LB')
    fclose(fd); error('d3d:nefis:format','Not a valid NEFIS file: %s.def',base);
end
if h(60) == 'B'
    fclose(fd); fmt = 'ieee-be'; fd = fopen([base '.def'],'r',fmt);
end
be = strcmp(fmt,'ieee-be');
elm = containers.Map();
r = nefChain(fd,0);
for i = 1:numel(r)
    c = r{i};
    e = struct();
    e.type  = strtrim(char(c(25:32)));
    e.total = double(nefCast(c(33:40),'int64',be));
    e.esz   = double(nefCast(c(41:44),'int32',be));
    e.unit  = strtrim(char(c(61:76)));
    e.desc  = strtrim(char(c(77:140)));
    nd = double(nefCast(c(141:144),'int32',be));
    dm = double(nefCast(c(145:164),'int32',be));
    e.dims = dm(1:max(nd,1));
    elm(strtrim(char(c(9:24)))) = e;
end
cel = containers.Map();
r = nefChain(fd,1);
for i = 1:numel(r)
    c = r{i};
    n = double(nefCast(c(33:36),'int32',be));
    els = cell(1,n);
    for k = 1:n
        els{k} = strtrim(char(c(37+16*(k-1):52+16*(k-1))));
    end
    cel(strtrim(char(c(9:24)))) = els;
end
grp = containers.Map();
r = nefChain(fd,2);
for i = 1:numel(r)
    c = r{i};
    grp(strtrim(char(c(9:24)))) = strtrim(char(c(25:40)));
end
fclose(fd);
fid = fopen([base '.dat'],'r',fmt);
if fid < 0, error('d3d:nefis:open','Cannot open %s.dat',base); end
dat = containers.Map();
r = nefChain(fid,0);
for i = 1:numel(r)
    c = r{i};
    dat(strtrim(char(c(9:24)))) = double(nefCast(c(409:416),'int64',be));
end
N = struct('fid',fid,'be',be,'elm',elm,'cel',cel,'grp',grp,'dat',dat);
end

function recs = nefChain(fid,t)
fseek(fid,68+8*997*t,'bof');
tab = fread(fid,997,'int64');
recs = {};
for i = 1:numel(tab)
    p = tab(i);
    while p > 0
        fseek(fid,p,'bof');
        hd = fread(fid,2,'int64');
        if numel(hd) < 2, break; end
        recs{end+1} = fread(fid,hd(2),'*uint8')'; %#ok<AGROW>
        p = hd(1);
    end
end
end

function x = nefCast(b,cl,be)
x = typecast(uint8(b(:)'),cl);
if be, x = swapbytes(x); end
end

function u = conUnit(name)
n = lower(name);
if startsWith(n,'salinity'), u = 'ppt';
elseif startsWith(n,'temperature'), u = 'deg C';
elseif startsWith(n,'sediment'), u = 'kg/m3';
else, u = '';
end
end
