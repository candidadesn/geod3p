function O = readObs(file)
%READOBS  Read observation CSV (water level or current), see template_obs_*.csv.
%   O.time (datenum, as written), O.eta, O.speed, O.dir, O.u, O.v, O.station
%   (cellstr per row), O.lon, O.lat, O.depth, O.stations (unique), O.kind.
T = d3d.readCsvTable(file);
col = @(alts) find(ismember(T.names,alts),1);
it = col({'waktu','time','datetime','date','tanggal','timestamp'});
if isempty(it), error('d3d:obs:time','No time column (waktu/time) in %s.',file); end
O.time = d3d.parseTime(T.cols{it});
g = @(alts) getn(T,col(alts));
O.eta = g({'eta','water_level','wl','muka_air','elevasi','h'});
O.speed = g({'speed','kecepatan','spd','magnitude'});
O.dir = g({'dir','direction','arah'});
O.u = g({'u','ve','east'});
O.v = g({'v','vn','north'});
O.depth = g({'kedalaman_m','depth','kedalaman'});
O.lon = g({'lon','longitude','x','bujur'});
O.lat = g({'lat','latitude','y','lintang'});
is = col({'stasiun','station','name','nama'});
if isempty(is), O.station = repmat({'Obs'},T.n,1); else, O.station = T.cols{is}; end
O.station(cellfun(@isempty,O.station)) = {'Obs'};
% fill speed/dir from u,v where missing and vice versa
k = ~isfinite(O.speed) & isfinite(O.u) & isfinite(O.v);
O.speed(k) = hypot(O.u(k),O.v(k)); O.dir(k) = mod(atan2(O.u(k),O.v(k))*180/pi,360);
k = ~isfinite(O.u) & isfinite(O.speed) & isfinite(O.dir);
O.u(k) = O.speed(k).*sin(O.dir(k)*pi/180); O.v(k) = O.speed(k).*cos(O.dir(k)*pi/180);
O.stations = unique(O.station,'stable')';
if any(isfinite(O.eta)), O.kind = 'Water level'; else, O.kind = 'Current'; end
if ~any(isfinite(O.eta)) && ~any(isfinite(O.speed))
    error('d3d:obs:data','No eta or current columns found in %s.',file);
end
O.file = file;
end

function v = getn(T,i)
if isempty(i), v = NaN(T.n,1); else, v = T.num{i}(:); end
end
