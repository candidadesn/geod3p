function R = healthCheck(Mm,Mh,runDir,o,cb)
%HEALTHCHECK  Check a Delft3D-FLOW run for anomalies and blow-up.
%   R = d3d.healthCheck(mapModel, hisModel, runDir, opt, progressFcn)
%   opt: etaLim (m), spdLim (m/s), courLim (-), spinupH (h, as set by the user)
%   R.checks(i) = struct(name, status 'OK'|'WARNING'|'PROBLEM', detail)
%   R.t, R.maxEta, R.maxSpd, R.meanEta, R.meanSpd, R.wetFrac (per map step),
%   R.courant (map field), R.spinSuggestH, R.overall
if nargin < 5, cb = []; end
S = []; R = struct('checks',struct('name',{},'status',{},'detail',{}),'t',[],'maxEta',[],'maxSpd',[], ...
    'meanEta',[],'meanSpd',[],'wetFrac',[],'courant',[],'spinSuggestH',NaN,'overall','OK','cancelled',false);

% ---------------- 1. Delft3D run diagnostics (tri-diag) ----------------
M0 = Mm; if isempty(M0), M0 = Mh; end
runid = '';
if ~isempty(M0), tk = regexp(M0.name,'^tri[mhd]-(.+)$','tokens','once'); if ~isempty(tk), runid = tk{1}; end, end
f = fullfile(runDir,['tri-diag.' runid]);
if ~isempty(runid) && exist(f,'file')
    L = strtrim(regexp(fileread(f),'\r?\n','split'));
    nE = nnz(startsWith(L,'*** ERROR')); W = L(startsWith(L,'*** WARNING'));
    fin = any(contains(L,'FINISHED')) && any(contains(L,'Delft3D-FLOW'));
    uw = unique(W,'stable');
    d = sprintf('%d error(s), %d warning(s); simulation finished: %s.',nE,numel(W),yn(fin));
    if ~isempty(uw), d = [d ' Warnings: ' strjoin(strrep(uw(1:min(6,end)),'*** WARNING ',''),' | ')]; end
    st = 'OK';
    if nE > 0 || ~fin, st = 'PROBLEM'; elseif numel(W) > 20, st = 'WARNING'; end
    add('Delft3D diagnostic file (tri-diag)',st,d);
else
    add('Delft3D diagnostic file (tri-diag)','WARNING','tri-diag file not found in the run folder; run messages could not be checked.');
end

% ---------------- 2. map file scan ----------------
if ~isempty(Mm)
    nT = Mm.nt(); a = Mm.act;
    R.t = Mm.time; [R.maxEta,R.maxSpd,R.meanEta,R.meanSpd,R.wetFrac] = deal(NaN(nT,1));
    nBad = 0; hMax = NaN(size(a)); spdMax = zeros(size(a));
    flip = zeros(size(a)); kfuPrev = [];
    for j = 1:nT
        e = Mm.eta(j); s = Mm.field('speed',j,3,1);
        nBad = nBad + nnz(a & (~isfinite(e) | isinf(s)));   % NaN speed is normal next to closed faces
        R.maxEta(j) = max(abs(e(a))); R.maxSpd(j) = max(s(a));
        R.meanEta(j) = mean(e(a),'omitnan'); R.meanSpd(j) = mean(s(a),'omitnan');
        kfu = double(Mm.read('KFU',j)) ~= 0;
        R.wetFrac(j) = nnz(kfu & a)/max(nnz(a),1);
        if ~isempty(kfuPrev), flip = flip + (kfu ~= kfuPrev); end
        kfuPrev = kfu;
        hMax = max(hMax,Mm.dps0 + e); spdMax = max(spdMax,s);
        if ~isempty(cb) && (mod(j,5) == 0 || j == nT) && cb(j/nT), R.cancelled = true; break; end
    end
    % blow-up / NaN
    [mx,jm] = max(R.maxEta); [ms,js] = max(R.maxSpd);
    [n1,m1] = ind2sub(size(a),find(spdMax == max(spdMax(a)) & a,1));
    d = sprintf('max |water level| %.2f m (%s), max speed %.2f m/s (%s) at cell N=%d, M=%d.', ...
        mx,datestr(R.t(jm),'yyyy-mm-dd HH:MM'),ms,datestr(R.t(js),'yyyy-mm-dd HH:MM'),n1,m1);
    if nBad > 0
        add('Blow-up / invalid values','PROBLEM',sprintf('%d NaN/Inf values in active cells. %s',nBad,d));
    elseif mx > o.etaLim || ms > o.spdLim
        add('Blow-up / invalid values','PROBLEM',sprintf('Limits exceeded (|eta| > %g m or speed > %g m/s). %s',o.etaLim,o.spdLim,d));
    elseif mx > 0.7*o.etaLim || ms > 0.7*o.spdLim
        add('Blow-up / invalid values','WARNING',['Values close to the limits. ' d]);
    else
        add('Blow-up / invalid values','OK',['No NaN/Inf; values within limits. ' d]);
    end
    % sudden jumps
    ds = abs(diff(R.maxSpd)); de = abs(diff(R.maxEta));
    js = find(ds > max(8*med(ds),0.5)); je = find(de > max(8*med(de),0.5));
    jj = unique([js; je]);
    i0 = find(R.t >= R.t(1) + o.spinupH/24,1); if isempty(i0), i0 = 1; end
    jj = jj(jj >= i0);
    if isempty(jj)
        add('Sudden jumps between output steps','OK','No abrupt change of domain maximum water level or speed after spin-up.');
    else
        add('Sudden jumps between output steps','WARNING',sprintf('%d abrupt change(s), first at %s. Check boundary conditions / drying.', ...
            numel(jj),datestr(R.t(jj(1)+1),'yyyy-mm-dd HH:MM')));
    end
    % growth (instability) and drift after spin-up
    q = i0:nT; nq = numel(q);
    if nq >= 8
        s1 = max(R.maxSpd(q(1:floor(nq/4)))); s4 = max(R.maxSpd(q(end-floor(nq/4)+1:end)));
        if s4 > 2*s1 && s4 > 0.5
            add('Growth of maximum speed','WARNING',sprintf('Maximum speed grows from %.2f to %.2f m/s between the first and last quarter (possible instability).',s1,s4));
        else
            add('Growth of maximum speed','OK',sprintf('First / last quarter maximum speed %.2f / %.2f m/s.',s1,s4));
        end
    end
    % Courant number
    try
        g2 = double(Mm.readConst('GSQS')); g2(g2 <= 1) = NaN;
        dx = sqrt(g2);
    catch
        dx = Mm.cellSize*ones(size(a)); if Mm.spherical, dx = dx*111320; end
    end
    dtS = double(Mm.readConst('DT'))*double(Mm.readConst('TUNIT'));
    C = (sqrt(9.81*max(hMax,0)) + spdMax)*dtS./dx; C(~a) = NaN;
    R.courant = C;
    cv = C(isfinite(C)); cv = sort(cv); p99 = cv(max(1,ceil(0.99*numel(cv))));
    [n2,m2] = ind2sub(size(a),find(C == max(cv),1));
    st = 'OK'; if mean(cv > o.courLim) > 0.01, st = 'WARNING'; end   % ADI is stable; >10 only degrades accuracy
    add('Courant number',st,sprintf('Time step %g s: max %.1f (cell N=%d, M=%d), 99th percentile %.1f; %.1f %% of cells above %g.', ...
        dtS,max(cv),n2,m2,p99,100*mean(cv > o.courLim),o.courLim));
    % wet/dry flickering
    fr = flip/max(nT-1,1); nf = nnz(fr > 0.3 & a);
    st = 'OK'; if nf > 0.01*nnz(a), st = 'WARNING'; end
    add('Wet/dry flickering',st,sprintf('%d cell faces change wet/dry state in more than 30 %% of steps (%.1f %% of active cells). Wet fraction %.1f-%.1f %%.', ...
        nf,100*nf/nnz(a),100*min(R.wetFrac),100*max(R.wetFrac)));
end

% ---------------- 3. history stations ----------------
if ~isempty(Mh)
    S = Mh.stationSeries(1:numel(Mh.stations),{'eta','speed'},1:Mh.nt(),3,1);
    bad = {}; nNaN = nnz(~isfinite(S.eta)) + nnz(~isfinite(S.speed));
    h0 = find(Mh.time >= Mh.time(1) + o.spinupH/24,1); if isempty(h0), h0 = 1; end
    for k = 1:numel(Mh.stations)
        d = abs(diff(S.eta(h0:end,k)));
        n = nnz(d > max(8*med(d),0.2));
        if n > 0, bad{end+1} = sprintf('%s (%d)',Mh.stations{k},n); end %#ok<AGROW>
    end
    st = 'OK'; if ~isempty(bad), st = 'WARNING'; end
    if nNaN > 0, st = 'PROBLEM'; end
    d = sprintf('%d NaN values; max |eta| %.2f m, max speed %.2f m/s over %d stations.', ...
        nNaN,max(abs(S.eta(:))),max(S.speed(:)),numel(Mh.stations));
    if ~isempty(bad), d = [d ' Spikes after spin-up: ' strjoin(bad,', ')]; end
    add('History stations (trih)',st,d);
end

% ---------------- 4. spin-up and drift (trih preferred: it starts at the model start) ----------------
if ~isempty(Mh)
    tt = Mh.time; sp = mean(S.speed,2,'omitnan'); el = mean(S.eta,2,'omitnan'); src = 'trih stations';
elseif ~isempty(Mm)
    tt = R.t; sp = R.meanSpd; el = R.meanEta; src = 'map file (starts at its first output time)';
else
    tt = [];
end
if numel(tt) > 2
    dtH = median(diff(tt))*24; w = max(1,round(24.84/dtH)); nc = floor(numel(tt)/w);
    cyc = @(x) arrayfun(@(k) mean(x((k-1)*w+1:k*w),'omitnan'),1:nc);
    if nc >= 4
        % start-up transients show as non-tidal residual: fit the tide on the whole record, then
        % spin-up = first tidal day whose residual RMS is below 1.5x the typical late residual
        try
            Tf = d3d.tideFit(tt,el,[],true);
            rr = el(:) - d3d.tidePredict(Tf,tt(:));
            cr = sqrt(cyc(rr.^2));
            ref = median(cr(ceil(nc/2):end));
            k = find(cr <= 1.5*ref,1);
            if ~isempty(k), R.spinSuggestH = (k-1)*w*dtH; end
        catch
        end
    end
    if isfinite(R.spinSuggestH)
        st = 'OK'; if o.spinupH < R.spinSuggestH, st = 'WARNING'; end
        add('Spin-up period',st,sprintf('Start-up oscillation (non-tidal residual of water level, %s) has died out after about %.0f h; spin-up set: %g h.',src,R.spinSuggestH,o.spinupH));
    else
        add('Spin-up period','WARNING',sprintf('Record (%s) too short or residual not settled: spin-up could not be estimated.',src));
    end
    i0 = find(tt >= tt(1) + max(o.spinupH,R.spinSuggestH*isfinite(R.spinSuggestH))/24,1);
    if ~isempty(i0) && floor((numel(tt)-i0+1)/w) >= 3
        nc = floor((numel(tt)-i0+1)/w); cyc = @(x) arrayfun(@(k) mean(x((k-1)*w+1:k*w),'omitnan'),1:nc); ce = cyc(el(i0:end));
        p = polyfit((0:nc-1)*24.84/24,ce,1);
        st = 'OK'; if abs(p(1)) > 0.02, st = 'WARNING'; end
        add('Mean water-level drift',st,sprintf(['Trend of daily-mean water level (%s, %d tidal days after spin-up): ' ...
            '%+.4f m/day (warning above 0.02 m/day).'],src,nc,p(1)));
    else
        add('Mean water-level drift','OK','Record after spin-up shorter than 3 tidal days: drift not evaluated.');
    end
end

s = {R.checks.status};
if any(strcmp(s,'PROBLEM')), R.overall = 'PROBLEM'; elseif any(strcmp(s,'WARNING')), R.overall = 'WARNING'; end

    function add(n,st,d)
        R.checks(end+1) = struct('name',n,'status',st,'detail',d);
    end
end

function s = yn(b)
if b, s = 'yes'; else, s = 'NO'; end
end

function m = med(x)
m = median(x(isfinite(x)));
if isempty(m) || ~isfinite(m), m = 0; end
end
