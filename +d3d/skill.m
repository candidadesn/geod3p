function S = skill(o,m,isDir)
%SKILL  Model-observation comparison statistics.
%   S = d3d.skill(obs, model)          scalar quantities
%   S = d3d.skill(obs, model, true)    directions (degrees, circular differences)
if nargin < 3, isDir = false; end
o = o(:); m = m(:);
k = isfinite(o) & isfinite(m); o = o(k); m = m(k);
S.N = numel(o);
if S.N < 2
    S.bias = NaN; S.RMSE = NaN; S.MAE = NaN; S.R = NaN; S.Willmott = NaN; S.NSE = NaN;
    S.SI = NaN; S.meanObs = NaN; S.meanMod = NaN; S.stdObs = NaN; S.stdMod = NaN; return
end
if isDir
    d = mod(m - o + 180,360) - 180;
    S.bias = mean(d); S.RMSE = sqrt(mean(d.^2)); S.MAE = mean(abs(d));
    S.R = NaN; S.Willmott = NaN; S.NSE = NaN; S.SI = NaN;
    S.meanObs = circMean(o); S.meanMod = circMean(m); S.stdObs = NaN; S.stdMod = NaN;
    return
end
d = m - o; mo = mean(o);
S.bias = mean(d); S.RMSE = sqrt(mean(d.^2)); S.MAE = mean(abs(d));
c = corrcoef(o,m); S.R = c(1,2);
S.Willmott = 1 - sum(d.^2)/max(sum((abs(m-mo) + abs(o-mo)).^2),eps);
S.NSE = 1 - sum(d.^2)/max(sum((o-mo).^2),eps);
S.SI = S.RMSE/max(abs(mo),eps);
S.meanObs = mo; S.meanMod = mean(m); S.stdObs = std(o); S.stdMod = std(m);
end

function a = circMean(x)
a = mod(atan2(mean(sind(x)),mean(cosd(x)))*180/pi,360);
end
