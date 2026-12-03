function t = parseTime(s)
%PARSETIME  Parse date/time strings (cellstr) to datenum. Tries common formats.
fm = {'yyyy-MM-dd HH:mm:ss','yyyy-MM-dd HH:mm','yyyy-MM-dd''T''HH:mm:ss','yyyy/MM/dd HH:mm:ss', ...
      'yyyy/MM/dd HH:mm','dd/MM/yyyy HH:mm:ss','dd/MM/yyyy HH:mm','dd-MM-yyyy HH:mm:ss', ...
      'dd-MM-yyyy HH:mm','MM/dd/yyyy HH:mm:ss','MM/dd/yyyy HH:mm','yyyy-MM-dd','dd/MM/yyyy'};
s = strtrim(s(:));
best = []; bestN = -1;
for i = 1:numel(fm)
    try
        d = datetime(s,'InputFormat',fm{i});
        n = nnz(~isnat(d));
        if n > bestN, best = d; bestN = n; end
        if n == numel(s), break; end
    catch
    end
end
if bestN <= 0
    v = str2double(s);
    if all(isfinite(v)) && all(v > 600000), t = v; return; end
    error('d3d:time:parse','Could not read the time column. Use yyyy-MM-dd HH:mm:ss.');
end
t = datenum(best); %#ok<DATNM>
end
