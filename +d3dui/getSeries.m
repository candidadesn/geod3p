function [S,M,lab] = getSeries(app,src,item,prods,TR,layer,K,cb)
%GETSERIES  Time series from a history station, an extraction point or observations.
%   S.time (source time zone), S.tUTC, S.tDisp (display zone) and one field per product.
if nargin < 8, cb = []; end
M = [];
switch src
    case 'History station (trih)'
        M = app.His; if isempty(M), error('No trih file loaded.'); end
        k = sscanf(item,'%d',1);
        if isempty(k), error('Choose a station.'); end
        if isempty(TR.M) || TR.M ~= M, TR.setModel(M,true); end
        S = M.stationSeries(k,prods,TR.idx(),layer,K,cb);
        lab = app.hisName(k);
    case 'Extraction point (trim)'
        M = app.Map; if isempty(M), error('No trim file loaded.'); end
        k = find(strcmp({app.Points.name},item),1);
        if isempty(k), error('Define extraction points in the Point Time Series tab (or pick on the map).'); end
        if isempty(TR.M) || TR.M ~= M, TR.setModel(M,true); end
        S = M.pointSeries(app.Points(k).n,app.Points(k).m,prods,TR.idx(),layer,K,cb);
        lab = sprintf('%s (N=%d, M=%d)',item,app.Points(k).n,app.Points(k).m);
    case 'Observation CSV'
        O = app.Obs; if isempty(O), error('Load observations in the Validation tab.'); end
        r = strcmp(O.station,item);
        S = struct('time',O.time(r));
        for i = 1:numel(prods)
            if isfield(O,prods{i}), S.(prods{i}) = O.(prods{i})(r); else, S.(prods{i}) = NaN(nnz(r),1); end
        end
        S.tUTC = S.time - O.tz/24;
        S.tDisp = S.tUTC + app.Set.dispTZ/24;
        lab = [app.obsName(item) ' (observed)'];
        [S.time,o] = sort(S.time); S.tUTC = S.tUTC(o); S.tDisp = S.tDisp(o);
        for i = 1:numel(prods), S.(prods{i}) = S.(prods{i})(o); end
        return
    otherwise
        error('Load files first (Project tab).');
end
S.tUTC = app.toUTC(M,S.time);
S.tDisp = app.tdisp(M,S.time);
end
