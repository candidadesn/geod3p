function [list,items] = sources(app,src)
%SOURCES  Data sources shared by the Rose / Tide / Validation tabs.
%   list = d3dui.sources(app)            available source types
%   [~,items] = d3dui.sources(app,src)   items (stations / points) of a source
list = {};
if ~isempty(app.His), list{end+1} = 'History station (trih)'; end
if ~isempty(app.Map), list{end+1} = 'Extraction point (trim)'; end
if ~isempty(app.Obs), list{end+1} = 'Observation CSV'; end
if isempty(list), list = {'(load files first)'}; end
items = {};
if nargin < 2, return; end
switch src
    case 'History station (trih)'
        if ~isempty(app.His)
            items = arrayfun(@(i) sprintf('%d. %s',i,app.hisName(i)),1:numel(app.His.stations),'UniformOutput',false);
        end
    case 'Extraction point (trim)'
        if ~isempty(app.Points), items = {app.Points.name}; end
    case 'Observation CSV'
        if ~isempty(app.Obs), items = app.Obs.stations; end
end
if isempty(items), items = {'(none available)'}; end
end
