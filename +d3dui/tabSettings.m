function tabSettings(app,tab)
%TABSETTINGS  Basemap tile settings, help, about and activity log.
G = uigridlayout(tab,[1 2],'ColumnWidth',{390,'1x'},'Padding',[6 6 6 6],'ColumnSpacing',8);
C = d3dui.col(G,1,1);

g = d3dui.section(C,'Basemap tiles',[22 22 26 26 22 22 22 40]);
d3dui.lbl(g,1,[1 2],'Tile cache folder');
efCache = uieditfield(g,'text','Value',app.Set.cacheDir,'ValueChangedFcn',@(s,~)setv('cacheDir',s.Value));
d3dui.at(efCache,2,[1 2]);
d3dui.btn(g,3,1,'Choose folder ...',@chooseCache);
d3dui.btn(g,3,2,'Clear cache',@clearCache);
d3dui.btn(g,4,[1 2],'Test internet basemap (Esri imagery tile)',@testNet);
d3dui.lbl(g,5,[1 2],'Custom XYZ tile URL ({z} {x} {y} placeholders)');
efUrl = uieditfield(g,'text','Value',app.Set.customUrl,'Placeholder','https://server/tiles/{z}/{x}/{y}.png', ...
    'ValueChangedFcn',@(s,~)setv('customUrl',s.Value));
d3dui.at(efUrl,6,[1 2]);
efAtt = uieditfield(g,'text','Value',app.Set.customAttrib,'Placeholder','Attribution text (required by most providers)', ...
    'ValueChangedFcn',@(s,~)setv('customAttrib',s.Value));
d3dui.at(efAtt,7,[1 2]);
d3dui.lbl(g,8,[1 2],['Online basemaps need internet access. Respect each provider''s terms of use; ' ...
    'attribution is printed on every map.'],'WordWrap','on','FontSize',9,'FontColor',[0.4 0.4 0.4]);

g = d3dui.section(C,'About',[200 30]);
d3dui.lbl(g,1,[1 2],sprintf(['GeoD3P version %s\nGeomarine Post-Processing Toolbox for Delft3D-FLOW\n\nVisualisation and analysis of ' ...
    'Delft3D-FLOW results for MATLAB R2025a / MATLAB Runtime R2025a.\n\n' ...
    'Developed by Candida Aulia De Silva Nusantara, S.T., M.T.\nGeomarine Laboratory, Department of ' ...
    'Geomatics Engineering, Institut Teknologi Sepuluh Nopember (ITS), Surabaya.\n\n' ...
    'Delft3D is a registered trademark of Deltares. GeoD3P is an independent tool and is not affiliated with or endorsed by Deltares.'],app.Version), ...
    'WordWrap','on','VerticalAlignment','top');
d3dui.btn(g,2,[1 2],'Open User Manual (PDF)',@(~,~)app.openManual(),'FontWeight','bold');

R = uigridlayout(G,[2 1],'RowHeight',{'1.3x','1x'},'Padding',[0 0 0 0]);
R.Layout.Row = 1; R.Layout.Column = 2;
hp = uitextarea(R,'Editable','off','FontName','Consolas','FontSize',11);
hp.Value = helpText();
logBox = uitextarea(R,'Editable','off','FontName','Consolas','FontSize',10,'Value',{'Activity log'});

app.addHook(@hook);

% =====================================================================
    function setv(f,v)
        app.Set.(f) = v; app.saveSettings();
    end

    function hook(what)
        if strcmp(what,'log')
            L = app.LogLines; if isempty(L), L = {'Activity log'}; end
            logBox.Value = fliplr(L);
        end
    end

    function chooseCache(~,~)
        d = uigetdir(app.Set.cacheDir,'Tile cache folder');
        figure(app.Fig);
        if isequal(d,0), return; end
        efCache.Value = d; setv('cacheDir',d);
    end

    function clearCache(~,~)
        d = app.Set.cacheDir;
        if ~exist(d,'dir'), app.log('Tile cache is empty.'); return; end
        s = uiconfirm(app.Fig,sprintf('Delete all cached tiles in\n%s ?',d),'Clear cache', ...
            'Options',{'Delete','Cancel'},'DefaultOption',2);
        if ~strcmp(s,'Delete'), return; end
        try
            rmdir(d,'s'); app.log('Tile cache cleared.');
        catch ME
            app.fail(ME,'Clear cache');
        end
    end

    function testNet(~,~)
        d = app.busy('Basemap test','Downloading one tile ...',false); c = onCleanup(@() delete(d));
        B = d3d.basemap('Esri World Imagery (satellite)',[106.7 107.0],[-6.2 -5.9], ...
            struct('geo',true,'pxW',300,'cacheDir',fullfile(tempdir,'D3DToolbox_test'),'maxTiles',4));
        try, rmdir(fullfile(tempdir,'D3DToolbox_test'),'s'); catch, end %#ok<NOCOM>
        if B.ok
            uialert(app.Fig,'Basemap tiles can be downloaded.','Basemap test','Icon','success');
        else
            uialert(app.Fig,B.msg,'Basemap test','Icon','warning');
        end
    end
end

function L = helpText()
L = {
'QUICK GUIDE'
'==========='
'1. Project      Open the run folder, choose trim / trih / trid, Load. Set the model and'
'                display time zone, the spin-up period (excluded from analyses) and,'
'                for cartesian models, the UTM zone (needed for basemaps / GIS export).'
'2. Map          Colour field + vectors (quiver) + basemap. Colour bar: automatic, fixed'
'                over the period or manual min / max. Vector spacing: every n cells,'
'                number of arrows or regular spacing; reference arrow and length factor.'
'                Play / export animation (MP4, GIF) with a synchronised water-level panel.'
'                "Pick point" reads values and adds extraction points.'
'3. Point series Time series at points (click, table or CSV) of the trim file.'
'4. Stations     trih stations: time series, vertical profile, CSV export.'
'5. Drogues      trid tracks with basemap, track length, mean / max speed.'
'6. Current rose Speed / direction frequency (going to or coming from), flood / ebb filter.'
'7. Tide         Harmonic analysis (Rayleigh selection, nodal corrections), Formzahl,'
'                MSL, HHWL / LLWL, MHWS / MLWS, HAT / LAT, prediction.'
'8. Statistics   Max, min, mean, std, percentiles, exceedance, wet duration, residual'
'                current per cell; maps, area table, export.'
'9. Raster/XYZ   GeoTIFF (+.tfw/.prj), ESRI ASCII grid, Surfer grid, NetCDF, XYZ, CSV.'
'10. Validation  Observation CSV vs model: bias, RMSE, MAE, R, Willmott d, NSE, SI.'
'11. Export .mat A = NEFIS as-is, B = standard ready-to-plot; size estimate and splitting.'
''
'CONVENTIONS'
'-----------'
'u = east, v = north (m/s), rotated from grid directions with the grid angle ALFAS.'
'Direction = where the current flows TO, degrees clockwise from north (oceanographic).'
'Velocities are averaged from the staggered U/V points to cell centres (active faces only).'
'Depth / bathymetry positive down. NaN = inactive cell or missing value.'
''
'CSV TEMPLATES (comma separated, lines starting with # are ignored)'
'-----------------------------------------------------------------'
'Water level : waktu,eta,stasiun,lon,lat'
'Current     : waktu,speed,dir,u,v,kedalaman_m,stasiun,lon,lat  (speed+dir or u+v)'
'Points      : nama,lon,lat,x,y,n,m'
'Time format : yyyy-MM-dd HH:mm:ss (time zone chosen in the Validation tab)'
};
end
