function R = tideFit(tUTC,eta,names,auto)
%TIDEFIT  Least-squares harmonic analysis with nodal corrections.
%   R = d3d.tideFit(tUTC, eta, names, auto)
%   tUTC  datenum (UTC), eta values. names = constituent names to consider;
%   auto = true selects from names using the Rayleigh criterion (R = 1).
%   Phases g are Greenwich phase lags (degrees, UTC reference).
tUTC = tUTC(:); eta = eta(:);
ok = isfinite(tUTC) & isfinite(eta);
tUTC = tUTC(ok); eta = eta(ok);
if numel(eta) < 10, error('d3d:tide:short','Not enough valid data for harmonic analysis.'); end
C = d3d.tideConstituents();
allN = {C.name};
if nargin < 3 || isempty(names), names = allN; end
names = upper(names);
cand = C(ismember(allN,names));
Thr = (max(tUTC) - min(tUTC))*24;
if nargin < 4 || auto
    order = {'M2','S2','K1','O1','N2','K2','P1','Q1','M4','MS4','MN4','M6','2N2','MU2','NU2', ...
        'L2','T2','J1','OO1','MK3','2MS6','MF','MSF','MM','SSA','SA'};
    sel = C([]);
    for i = 1:numel(order)
        k = find(strcmp({cand.name},order{i}),1);
        if isempty(k), continue; end
        f = cand(k).freq;
        if f*Thr < 1 && f > 0 && f < 0.01, continue; end
        if isempty(sel) || all(abs(f - [sel.freq])*Thr >= 1)
            sel(end+1) = cand(k); %#ok<AGROW>
        end
    end
else
    sel = cand;
end
if isempty(sel), error('d3d:tide:none','Record too short: no constituent can be resolved.'); end
tref = (min(tUTC) + max(tUTC))/2;
[V0,u,f] = astroArgs(sel,tref);
th = (tUTC - tref)*24;
nC = numel(sel);
A = ones(numel(th),1+2*nC);
for i = 1:nC
    ph = (V0(i) + u(i) + sel(i).speed*th)*pi/180;
    A(:,2*i) = f(i)*cos(ph); A(:,2*i+1) = f(i)*sin(ph);
end
x = A\eta;
res = eta - A*x;
R.names = {sel.name};
R.speed = [sel.speed];
R.period = 360./[sel.speed];
R.amp = hypot(x(2:2:end),x(3:2:end))';
R.phase = mod(atan2(x(3:2:end),x(2:2:end))*180/pi,360)';
R.Z0 = x(1);
R.f = f; R.u = u;
R.tref = tref;
R.rms = sqrt(mean(res.^2));
R.varExpl = 100*(1 - var(res)/var(eta));
sig2 = var(res);
R.ampErr = sqrt(2*sig2/numel(eta))*ones(1,nC);
R.const = sel;
R.n = numel(eta); R.T = Thr;
R.tUTC = tUTC; R.obs = eta; R.fit = A*x;
end

function [V0,u,f] = astroArgs(sel,tUTC)
T = (tUTC - 730486.5)/36525;           % centuries since J2000.0 (datenum(2000,1,1,12,0,0) = 730486.5)
s  = 218.3164477 + 481267.88123421*T;
h  = 280.46646   + 36000.76983*T;
p  = 83.3532465  + 4069.0137287*T;
N  = 125.04452   - 1934.136261*T;
p1 = 282.94      + 1.7192*T;
UT = mod(tUTC,1)*24;
tau = 180 + 15*UT + h - s;
arg = [tau s h p -N p1];
nC = numel(sel);
V0 = zeros(1,nC); u = zeros(1,nC); f = ones(1,nC);
Nr = N*pi/180;
fM2 = 1.0004 - 0.0373*cos(Nr) + 0.0002*cos(2*Nr);           uM2 = -2.14*sin(Nr);
fK1 = 1.0060 + 0.1150*cos(Nr) - 0.0088*cos(2*Nr) + 0.0006*cos(3*Nr);
uK1 = -8.86*sin(Nr) + 0.68*sin(2*Nr) - 0.07*sin(3*Nr);
fO1 = 1.0089 + 0.1871*cos(Nr) - 0.0147*cos(2*Nr) + 0.0014*cos(3*Nr);
uO1 = 10.80*sin(Nr) - 1.34*sin(2*Nr) + 0.19*sin(3*Nr);
fK2 = 1.0241 + 0.2863*cos(Nr) + 0.0083*cos(2*Nr) - 0.0015*cos(3*Nr);
uK2 = -17.74*sin(Nr) + 0.68*sin(2*Nr) - 0.04*sin(3*Nr);
fJ1 = 1.1029 + 0.2887*cos(Nr) - 0.0083*cos(2*Nr);
uJ1 = -12.94*sin(Nr) + 1.34*sin(2*Nr) - 0.19*sin(3*Nr);
fMF = 1.043 + 0.414*cos(Nr);                                uMF = -23.7*sin(Nr) + 2.7*sin(2*Nr) - 0.4*sin(3*Nr);
fMM = 1.000 - 0.130*cos(Nr);
for i = 1:nC
    V0(i) = mod(sum(sel(i).doodson.*arg) + sel(i).phase,360);
    switch sel(i).nodal
        case 'M2',   f(i) = fM2;    u(i) = uM2;
        case 'M2^2', f(i) = fM2^2;  u(i) = 2*uM2;
        case 'M2^3', f(i) = fM2^3;  u(i) = 3*uM2;
        case 'K1',   f(i) = fK1;    u(i) = uK1;
        case 'O1',   f(i) = fO1;    u(i) = uO1;
        case 'K2',   f(i) = fK2;    u(i) = uK2;
        case 'J1',   f(i) = fJ1;    u(i) = uJ1;
        case 'MK3',  f(i) = fM2*fK1; u(i) = uM2 + uK1;
        case 'MF',   f(i) = fMF;    u(i) = uMF;
        case 'MM',   f(i) = fMM;    u(i) = 0;
        otherwise,   f(i) = 1;      u(i) = 0;
    end
end
end
