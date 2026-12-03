function g = section(c,title,rh,cw)
%SECTION  Titled panel appended to a settings column; returns its inner grid.
%   g = d3dui.section(col, 'Title', rowHeights (numeric vector), columnWidths (cell))
if nargin < 4, cw = {118,'1x'}; end
k = numel(c.RowHeight) + 1;
h = sum(rh) + 5*(numel(rh)-1) + 14 + 24;
c.RowHeight{k} = h;
p = uipanel(c,'Title',title,'FontWeight','bold');
p.Layout.Row = k; p.Layout.Column = 1;
g = uigridlayout(p,[numel(rh) numel(cw)],'RowHeight',num2cell(rh),'ColumnWidth',cw, ...
    'RowSpacing',5,'ColumnSpacing',6,'Padding',[8 7 8 7]);
end
