function P = prctileCols(X,p)
%PRCTILECOLS  Percentiles along dimension 2 (NaN ignored), linear interpolation.
%   P = d3d.prctileCols(X, p)   X [n x T], p vector (0..100) -> P [n x numel(p)]
n = size(X,1); P = NaN(n,numel(p));
if n == 0, return; end
X = sort(X,2);                      % NaN sorted to the end
cnt = sum(isfinite(X),2);
v = cnt > 0; r = (1:n)';
for j = 1:numel(p)
    pos = 1 + (max(cnt,1)-1)*p(j)/100;
    lo = floor(pos); hi = min(lo+1,max(cnt,1)); w = pos - lo;
    a = X(sub2ind(size(X),r,lo)); b = X(sub2ind(size(X),r,hi));
    P(:,j) = double(a).*(1-w) + double(b).*w;
    P(~v,j) = NaN;
end
end
