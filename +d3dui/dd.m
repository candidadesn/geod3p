function h = dd(g,r,c,items,val,cb,varargin)
%DD  Drop-down placed in a grid cell.
if isempty(items), items = {' '}; end
if nargin < 5 || isempty(val), val = items{1}; end
h = uidropdown(g,'Items',items,'Value',val,varargin{:});
if nargin >= 6 && ~isempty(cb), h.ValueChangedFcn = cb; end
h.Layout.Row = r; h.Layout.Column = c;
end
