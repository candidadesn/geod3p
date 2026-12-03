function build_D3DToolbox(makeInstaller)
%BUILD_D3DTOOLBOX  Compile GeoD3P into a standalone desktop application.
%
%   build_D3DToolbox          % build GeoD3P.exe (Windows) in .\build
%   build_D3DToolbox(true)    % also create an installer that downloads
%                             % MATLAB Runtime R2025a when it is missing
%
%   Requirements on the BUILD computer: MATLAB R2025a + MATLAB Compiler.
%   Requirements on the USER computer: only the free MATLAB Runtime R2025a
%   (https://www.mathworks.com/products/compiler/matlab-runtime.html).
if nargin < 1, makeInstaller = false; end
root = fileparts(mfilename('fullpath'));
out = fullfile(root,'build');
if ~exist(out,'dir'), mkdir(out); end
add = {fullfile(root,'D3DApp.m'),fullfile(root,'+d3d'),fullfile(root,'+d3dui'),fullfile(root,'templates'),fullfile(root,'docs')};
args = {'ExecutableName','GeoD3P','OutputDir',out,'AdditionalFiles',add, ...
    'ExecutableVersion','1.0.0','Verbose','on'};
if ispc
    res = compiler.build.standaloneWindowsApplication(fullfile(root,'D3DToolbox.m'),args{:});
else
    res = compiler.build.standaloneApplication(fullfile(root,'D3DToolbox.m'),args{:});
end
fprintf('\nBuilt: %s\n',strjoin(res.Files,newline));
if makeInstaller
    compiler.package.installer(res,'ApplicationName','GeoD3P','OutputDir',fullfile(out,'installer'), ...
        'RuntimeDelivery','web','Version','1.0', ...
        'AuthorName','Candida Aulia De Silva Nusantara, S.T., M.T.', ...
        'AuthorCompany','Geomarine Laboratory, Department of Geomatics Engineering, ITS', ...
        'Summary','GeoD3P - Geomarine Post-Processing Toolbox for Delft3D-FLOW', ...
        'Description',['Read, visualise, analyse and export Delft3D-FLOW NEFIS results: maps and animations ' ...
        'with basemaps, time series, current rose, tidal analysis, statistics, raster export, validation.']);
    fprintf('Installer written to %s\n',fullfile(out,'installer'));
end
end
