function roseDraw(ax,R,cmapName,ttl,units)
%ROSEDRAW  Draw a current rose (stacked sectors, % frequency) on axes ax.
if nargin < 5, units = 'm/s'; end
cla(ax); hold(ax,'on');
try, legend(ax,'off'); catch, end %#ok<NOCOM>
nb = numel(R.edges); nSec = numel(R.centers);
C = d3d.cmap(cmapName,max(nb,2));
tot = max(sum(R.pct,2));
if ~isfinite(tot) || tot <= 0, tot = 1; end
rmax = niceUp(tot);
% grid circles
th = linspace(0,2*pi,181);
nr = 4;
for i = 1:nr
    r = rmax*i/nr;
    plot(ax,r*sin(th),r*cos(th),'-','Color',[0.8 0.8 0.8],'HitTest','off');
    text(ax,r*sin(pi/8),r*cos(pi/8),sprintf('%g%%',r),'FontSize',8,'Color',[0.4 0.4 0.4], ...
        'HorizontalAlignment','left','VerticalAlignment','bottom');
end
for a = 0:30:330
    plot(ax,[0 rmax*sin(a*pi/180)],[0 rmax*cos(a*pi/180)],'-','Color',[0.88 0.88 0.88],'HitTest','off');
end
lab = {'N','E','S','W'};
for i = 1:4
    a = (i-1)*pi/2;
    text(ax,1.1*rmax*sin(a),1.1*rmax*cos(a),lab{i},'HorizontalAlignment','center', ...
        'VerticalAlignment','middle','FontWeight','bold','FontSize',11);
end
hb = gobjects(1,nb);
for s = 1:nSec
    c = R.centers(s)*pi/180; hw = R.width/2*0.92*pi/180;
    a = linspace(c-hw,c+hw,12);
    r0 = 0;
    for b = 1:nb
        r1 = r0 + R.pct(s,b);
        if R.pct(s,b) > 0
            x = [r0*sin(a) fliplr(r1*sin(a))]; y = [r0*cos(a) fliplr(r1*cos(a))];
            h = patch(ax,x,y,C(b,:),'EdgeColor',[0.3 0.3 0.3],'LineWidth',0.3);
            hb(b) = h;
        end
        r0 = r1;
    end
end
for b = 1:nb
    if ~isgraphics(hb(b))
        hb(b) = patch(ax,NaN,NaN,C(b,:),'EdgeColor',[0.3 0.3 0.3]);
    end
end
axis(ax,'equal'); ax.XLim = [-1.25 1.25]*rmax; ax.YLim = [-1.25 1.25]*rmax;
ax.XTick = []; ax.YTick = []; ax.Box = 'off'; ax.XColor = 'none'; ax.YColor = 'none';
lg = legend(ax,hb,strcat(R.labels,[' ' units]),'Location','eastoutside','AutoUpdate','off');
lg.Title.String = 'Speed';
if R.comingFrom, cv = 'coming from'; else, cv = 'going to'; end
title(ax,{ttl,sprintf('n = %d, direction %s',R.n,cv)},'Interpreter','none');
end

function r = niceUp(x)
e = 10^floor(log10(x)); f = x/e;
if f <= 1, r = e; elseif f <= 2, r = 2*e; elseif f <= 2.5, r = 2.5*e; elseif f <= 5, r = 5*e; else, r = 10*e; end
end
