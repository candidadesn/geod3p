function D = tideDatums(R)
%TIDEDATUMS  Tidal type and datums from harmonic constants.
a = @(n) ampOf(R,n);
D.MSL = R.Z0;
D.F = (a('K1') + a('O1'))/(a('M2') + a('S2'));
if ~isfinite(D.F), D.type = 'undetermined (need M2, S2, K1, O1)';
elseif D.F <= 0.25, D.type = 'Semi-diurnal';
elseif D.F <= 1.5, D.type = 'Mixed, mainly semi-diurnal';
elseif D.F <= 3, D.type = 'Mixed, mainly diurnal';
else, D.type = 'Diurnal';
end
z = @(x) x(~isnan(x));
s6 = sum(z([a('M2') a('S2') a('K1') a('O1') a('P1') a('K2')]));
D.HHWL = R.Z0 + s6; D.LLWL = R.Z0 - s6;
D.MHWS = R.Z0 + sum(z([a('M2') a('S2')])); D.MLWS = R.Z0 - sum(z([a('M2') a('S2')]));
D.MHWN = R.Z0 + abs(a('M2') - a('S2')); D.MLWN = R.Z0 - abs(a('M2') - a('S2'));
t = R.tref + (-182.5:1/24:182.5)';
y = d3d.tidePredict(R,t);
D.HAT1y = max(y); D.LAT1y = min(y);
end

function v = ampOf(R,n)
k = find(strcmp(R.names,n),1);
if isempty(k), v = NaN; else, v = R.amp(k); end
end
