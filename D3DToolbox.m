function app = D3DToolbox()
%D3DTOOLBOX  GeoD3P - Geomarine Post-Processing Toolbox for Delft3D-FLOW (trim / trih / trid).
%
%   >> D3DToolbox
%
%   Opens the main window. Start in the Project tab by opening a Delft3D run
%   folder. NEFIS files are read directly.
%
%   Developed by Candida Aulia De Silva Nusantara, S.T., M.T.
%   Geomarine Laboratory, Department of Geomatics Engineering,
%   Institut Teknologi Sepuluh Nopember (ITS)
a = D3DApp();
if nargout, app = a; end
if isdeployed
    waitfor(a.Fig);
end
end
