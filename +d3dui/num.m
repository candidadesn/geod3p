function h = num(g,r,c,val,cb,varargin)
%NUM  Numeric edit field placed in a grid cell.
h = uieditfield(g,'numeric','Value',val,varargin{:});
if nargin >= 5 && ~isempty(cb), h.ValueChangedFcn = cb; end
h.Layout.Row = r; h.Layout.Column = c;
end
