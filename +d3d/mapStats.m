function R = mapStats(M,prod,tIdx,layer,K,opt,cb)
%MAPSTATS  Per-cell statistics of a trim product over time steps tIdx.
%   opt fields: stats (cellstr of 'max','min','mean','std','range','tmax','tmin',
%   'pct','exceed','below','wet','residual'), pct (vector), thr (exceedance
%   threshold), wetThr (m), memLimit (bytes).
%   R.maps(i).name / .data / .unit ; R.series (area mean per step).
if nargin < 7, cb = []; end
st = opt.stats;
want = @(s) any(strcmp(st,s));
[~,unit] = M.prodInfo(prod);
NM = size(M.act); a = M.act(:); nA = nnz(a);
nT = numel(tIdx);
if nT < 1, error('d3d:stats:time','No time steps selected.'); end
mx = -Inf(nA,1); mn = Inf(nA,1); s1 = zeros(nA,1); s2 = zeros(nA,1); n = zeros(nA,1);
tmx = NaN(nA,1); tmn = NaN(nA,1); nex = zeros(nA,1); nbe = zeros(nA,1);
nwet = zeros(nA,1); nwv = zeros(nA,1);
su = zeros(nA,1); sv = zeros(nA,1); nuv = zeros(nA,1);
keep = want('pct') && ~isempty(opt.pct);
if keep
    if nA*nT*4 > opt.memLimit
        keep = false;
        warnPct = sprintf('Percentiles skipped: %.1f GB needed (limit %.1f GB). Use a shorter period or a larger time step.', ...
            nA*nT*4/1e9,opt.memLimit/1e9);
    else
        X = NaN(nA,nT,'single');
    end
end
ser = NaN(nT,1);
isCur = any(strcmp(prod,{'speed','u','v','dir'}));
tt = M.time(tIdx);
cancelled = false;
for j = 1:nT
    t = tIdx(j);
    F = M.field(prod,t,layer,K); f = F(a);
    v = isfinite(f);
    if strcmp(prod,'dir')
        % direction statistics are circular: only residual/mean via u,v are meaningful
        f(~v) = NaN;
    end
    upd = v & f > mx; mx(upd) = f(upd); tmx(upd) = tt(j);
    upd = v & f < mn; mn(upd) = f(upd); tmn(upd) = tt(j);
    f0 = f; f0(~v) = 0;
    s1 = s1 + f0; s2 = s2 + f0.^2; n = n + v;
    if want('exceed'), nex = nex + (v & f > opt.thr); end
    if want('below'), nbe = nbe + (v & f < opt.thr); end
    if want('wet')
        h = M.field('htot',t,1,1); h = h(a);
        nwet = nwet + (isfinite(h) & h > opt.wetThr); nwv = nwv + isfinite(M.dps0(a));
    end
    if want('residual') && isCur
        [ue,vn] = M.uv(t,layer,K); ue = ue(a); vn = vn(a);
        q = isfinite(ue) & isfinite(vn);
        ue(~q) = 0; vn(~q) = 0;
        su = su + ue; sv = sv + vn; nuv = nuv + q;
    end
    if keep, X(:,j) = single(f); end
    ser(j) = mean(f,'omitnan');
    if ~isempty(cb) && (mod(j,5) == 0 || j == nT)
        if cb(j/nT), cancelled = true; break; end
    end
end
dtH = 1; if nT > 1, dtH = median(diff(tt))*24; end
mx(n == 0) = NaN; mn(n == 0) = NaN;
mu = s1./n; mu(n == 0) = NaN;
sd = sqrt(max(s2./n - mu.^2,0)); sd(n < 2) = NaN;
maps = struct('name',{},'data',{},'unit',{},'isTime',{});
put = @(nm,x,u,it) struct('name',nm,'data',unpack(x,a,NM),'unit',u,'isTime',it);
if want('max'), maps(end+1) = put('Maximum',mx,unit,false); end
if want('min'), maps(end+1) = put('Minimum',mn,unit,false); end
if want('mean'), maps(end+1) = put('Mean',mu,unit,false); end
if want('std'), maps(end+1) = put('Standard deviation',sd,unit,false); end
if want('range'), maps(end+1) = put('Range (max - min)',mx-mn,unit,false); end
if want('tmax'), maps(end+1) = put('Time of maximum',tmx,'datenum',true); end
if want('tmin'), maps(end+1) = put('Time of minimum',tmn,'datenum',true); end
if want('exceed')
    maps(end+1) = put(sprintf('Exceedance > %g (%% of time)',opt.thr),100*nex./max(n,1),'%',false);
    maps(end+1) = put(sprintf('Duration > %g (hours)',opt.thr),nex*dtH,'h',false);
end
if want('below')
    maps(end+1) = put(sprintf('Below %g (%% of time)',opt.thr),100*nbe./max(n,1),'%',false);
end
if want('wet')
    maps(end+1) = put(sprintf('Wet time, depth > %g m (%%)',opt.wetThr),100*nwet/nT,'%',false);
    maps(end+1) = put(sprintf('Wet duration, depth > %g m (hours)',opt.wetThr),nwet*dtH,'h',false);
end
if want('residual') && isCur
    ru = su./max(nuv,1); rv = sv./max(nuv,1); ru(nuv == 0) = NaN; rv(nuv == 0) = NaN;
    maps(end+1) = put('Residual current speed',hypot(ru,rv),'m/s',false);
    maps(end+1) = put('Residual current direction (going to)',mod(atan2(ru,rv)*180/pi,360),'deg',false);
    maps(end+1) = put('Residual u (east)',ru,'m/s',false);
    maps(end+1) = put('Residual v (north)',rv,'m/s',false);
end
if keep
    ncol = min(j,nT);
    P = d3d.prctileCols(X(:,1:ncol),opt.pct);
    for i = 1:numel(opt.pct)
        maps(end+1) = put(sprintf('Percentile P%g',opt.pct(i)),P(:,i),unit,false); %#ok<AGROW>
    end
end
R.maps = maps; R.prod = prod; R.unit = unit;
R.tIdx = tIdx; R.time = tt; R.series = ser; R.dtH = dtH;
R.cancelled = cancelled; R.layer = layer; R.K = K;
R.note = '';
if exist('warnPct','var'), R.note = warnPct; end
end

function A = unpack(x,a,NM)
A = NaN(NM); A(a) = x;
end
