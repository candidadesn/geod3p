function make_manual_shots(runDir,outDir)
%MAKE_MANUAL_SHOTS  Capture screenshots of every tab for the user manual.
here = fileparts(fileparts(mfilename('fullpath'))); addpath(here);
if ~exist(outDir,'dir'), mkdir(outDir); end
lg = fopen(fullfile(outDir,'shots_log.txt'),'w'); cl = onCleanup(@() fclose(lg));
app = D3DApp(); app.RunDir = runDir;
app.Set.dispTZ = 7; app.Set.dispTZName = 'WIB'; app.Set.spinupH = 24;
f = @(p) fullfile(runDir,p);
app.loadFiles({f('trim-east.dat'),f('trih-east.dat'),f('trid-east.dat')});
app.HisAlias = {'ST-01','ST-02','ST-03','ST-04'}; app.HisAlias = app.HisAlias(1:numel(app.His.stations));
M = app.Map; P = struct('name',{},'x',{},'y',{},'n',{},'m',{},'dist',{});
xy = [106.80 -6.02; 106.90 -5.95; 107.00 -5.90];
for i = 1:3
    [n,m,d] = M.nearestCell(xy(i,1),xy(i,2));
    P(end+1) = struct('name',sprintf('P%02d',i),'x',M.xz(n,m),'y',M.yz(n,m),'n',n,'m',m,'dist',d); %#ok<AGROW>
end
app.Points = P; app.refresh('labels'); app.refresh('time');
shot('Project','01_project');
dd('Map & Animation','Basemap','Esri World Imagery (satellite)');
cb('Map & Animation','Show water level below the map',true);
dd('Map & Animation','Source','Station: 1. ST-01');
btn('Map & Animation',char(9654)); btn('Map & Animation',char(9654)); btn('Map & Animation',char(9654));
shot('Map & Animation','02_map');
btn('Point Time Series','Extract time series'); shot('Point Time Series','03_points');
btn('Stations (trih)','Plot'); shot('Stations (trih)','04_stations');
dd('Drogues (trid)','Basemap','Esri World Imagery (satellite)');
btn('Drogues (trid)','Plot tracks'); shot('Drogues (trid)','05_drogues');
btn('Current Rose','Compute current rose'); shot('Current Rose','06_rose');
btn('Tide Analysis','Run harmonic analysis'); shot('Tide Analysis','07_tide');
btn('Statistics','Compute statistics'); shot('Statistics','08_stats');
btn('Statistics','Send to Raster export'); btn('Raster / XYZ Export','Preview'); shot('Raster / XYZ Export','09_raster');
shot('Validation','10_validation');
cbx = findobj(tabOf('Export to .mat'),'Type','uicheckbox','Text','B. Standard, ready to plot (eta, u, v, speed, dir, ...)');
cbx.Value = true; cbx.ValueChangedFcn(cbx,[]); shot('Export to .mat','11_export');
shot('Settings & Help','12_settings');
fprintf(lg,'DONE\n'); delete(app.Fig);

    function t = tabOf(title)
        t = findobj(app.Fig,'Type','uitab','Title',title); app.Tabs.SelectedTab = t; drawnow;
    end
    function shot(title,name)
        tabOf(title); pause(2); drawnow;
        try
            exportapp(app.Fig,fullfile(outDir,[name '.png']));
            fprintf(lg,'ok %s\n',name);
        catch ME
            fprintf(lg,'FAIL %s %s\n',name,ME.message);
        end
    end
    function btn(title,txt)
        try
            b = findobj(tabOf(title),'Type','uibutton','Text',txt); b(1).ButtonPushedFcn(b(1),[]); drawnow;
        catch ME
            fprintf(lg,'FAIL btn %s %s\n',txt,ME.message);
        end
    end
    function cb(title,txt,v)
        c = findobj(tabOf(title),'Type','uicheckbox','Text',txt); c(1).Value = v; c(1).ValueChangedFcn(c(1),[]); drawnow;
    end
    function dd(title,lbl,val)
        try
            L = findobj(tabOf(title),'Type','uilabel','Text',lbl); gl = L(1).Parent; r = L(1).Layout.Row;
            h = findobj(gl.Children,'flat','Type','uidropdown'); h = h(arrayfun(@(q) isequal(q.Layout.Row,r),h));
            h(1).Value = val; h(1).ValueChangedFcn(h(1),[]); drawnow;
        catch ME
            fprintf(lg,'FAIL dd %s %s\n',lbl,ME.message);
        end
    end
end
