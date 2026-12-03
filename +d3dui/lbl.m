function h = lbl(g,r,c,txt,varargin)
%LBL  Label placed in a grid cell.
h = uilabel(g,'Text',txt,varargin{:});
h.Layout.Row = r; h.Layout.Column = c;
end
