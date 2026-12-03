function c = col(parent,row,column)
%COL  Scrollable vertical column of settings sections (left side of a tab).
c = uigridlayout(parent,[1 1],'Scrollable','on','RowSpacing',6,'Padding',[2 2 6 2], ...
    'ColumnWidth',{'1x'},'RowHeight',{});
if nargin >= 2, c.Layout.Row = row; end
if nargin >= 3, c.Layout.Column = column; end
end
