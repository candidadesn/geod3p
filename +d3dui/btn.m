function h = btn(g,r,c,txt,cb,varargin)
%BTN  Push button placed in a grid cell.
h = uibutton(g,'push','Text',txt,'ButtonPushedFcn',cb,varargin{:});
h.Layout.Row = r; h.Layout.Column = c;
end
