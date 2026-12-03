function h = chk(g,r,c,txt,val,cb,varargin)
%CHK  Check box placed in a grid cell.
h = uicheckbox(g,'Text',txt,'Value',val,varargin{:});
if nargin >= 6 && ~isempty(cb), h.ValueChangedFcn = cb; end
h.Layout.Row = r; h.Layout.Column = c;
end
