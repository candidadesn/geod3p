function R = roseCalc(spd,dir,nSec,edges,comingFrom)
%ROSECALC  Joint frequency of current speed and direction.
%   R = d3d.roseCalc(speed, dirGoingTo, nSectors, speedEdges, comingFrom)
%   Direction convention: degrees clockwise from north. Sectors are centred
%   on north. edges = speed class edges (last class open-ended).
spd = spd(:); dir = dir(:);
ok = isfinite(spd) & isfinite(dir);
spd = spd(ok); dir = dir(ok);
if comingFrom, dir = mod(dir + 180,360); end
w = 360/nSec;
sec = floor(mod(dir + w/2,360)/w) + 1;
sec(sec > nSec) = nSec;
edges = edges(:)';
if isempty(edges) || edges(1) > 0, edges = [0 edges]; end
nb = numel(edges);
cls = zeros(size(spd));
for b = 1:nb
    cls(spd >= edges(b)) = b;
end
cls(cls == 0) = 1;
cnt = zeros(nSec,nb);
for i = 1:numel(spd)
    cnt(sec(i),cls(i)) = cnt(sec(i),cls(i)) + 1;
end
R.counts = cnt;
R.pct = 100*cnt/max(numel(spd),1);
R.edges = edges;
R.centers = (0:nSec-1)*w;
R.width = w;
R.n = numel(spd);
R.meanSpeed = mean(spd);
R.maxSpeed = max([spd; NaN]);
[~,k] = max(sum(cnt,2)); R.dominant = R.centers(k);
ue = mean(spd.*sin(dir*pi/180)); vn = mean(spd.*cos(dir*pi/180));
R.resDir = mod(atan2(ue,vn)*180/pi,360); R.resSpeed = hypot(ue,vn);
R.labels = cell(1,nb);
for b = 1:nb
    if b < nb, R.labels{b} = sprintf('%g - %g',edges(b),edges(b+1));
    else, R.labels{b} = sprintf('> %g',edges(b)); end
end
R.comingFrom = comingFrom;
end
