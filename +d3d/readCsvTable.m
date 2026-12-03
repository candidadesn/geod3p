function T = readCsvTable(file)
%READCSVTABLE  Read a simple CSV (comma or semicolon). Lines starting with # are
%   ignored. Returns T.names (lower-case header names) and T.cols (cell of
%   cellstr columns) and T.num (numeric version, NaN where not numeric).
txt = fileread(file);
if numel(txt) >= 3 && all(double(txt(1:3)) == [239 187 191]), txt = txt(4:end); end
L = regexp(txt,'\r?\n','split');
L = strtrim(L);
L = L(~cellfun(@isempty,L));
L = L(~startsWith(L,'#'));
if isempty(L), error('d3d:csv:empty','No data in %s.',file); end
h = L{1};
if count(h,';') > count(h,','), dl = ';'; elseif count(h,char(9)) > count(h,','), dl = char(9); else, dl = ','; end
names = lower(strtrim(strsplit(h,dl)));
names = regexprep(names,'^"|"$','');
nC = numel(names); nR = numel(L) - 1;
cols = repmat({cell(nR,1)},1,nC);
for i = 1:nR
    p = strsplit(L{i+1},dl);
    for c = 1:min(nC,numel(p))
        cols{c}{i} = regexprep(strtrim(p{c}),'^"|"$','');
    end
end
for c = 1:nC
    e = cellfun(@isempty,cols{c}); cols{c}(e) = {''};
end
num = cell(1,nC);
for c = 1:nC
    num{c} = str2double(strrep(cols{c},',','.'));
    if strcmp(dl,',') , num{c} = str2double(cols{c}); end
end
T.names = names; T.cols = cols; T.num = num; T.n = nR;
end
