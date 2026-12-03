# GeoD3P – Geomarine Post-Processing Toolbox for Delft3D-FLOW

[![DOI](https://zenodo.org/badge/DOI/ZENODO_DOI.svg)](https://doi.org/ZENODO_DOI)
![Version](https://img.shields.io/badge/version-1.0-blue)
![MATLAB](https://img.shields.io/badge/MATLAB-R2025a%2B-orange)
![License](https://img.shields.io/badge/license-MIT-green)

**GeoD3P** is a free desktop application for the visualisation and analysis of **Delft3D-FLOW** results.
It reads the NEFIS output files (trim = map, trih = history, trid = drogues) directly and gives maps and
animations on basemaps, time series, vertical sections, current roses, tidal analysis, statistics,
sediment and temperature / salinity products, a model health check, raster export, validation against
observations and export to MATLAB `.mat` files – all from one window, without writing code.

Developed by **Candida Aulia De Silva Nusantara, S.T., M.T.**
Geomarine Laboratory, Department of Geomatics Engineering, Institut Teknologi Sepuluh Nopember (ITS), Surabaya, Indonesia

![GeoD3P map tab](docs/img/02_map.png)

## Download

The stand-alone Windows application is on the **[Releases](../../releases)** page:

- `GeoD3P_v1.0.zip` – `GeoD3P.exe`, user manual, CSV templates and source code
- `GeoD3P_User_Manual.pdf` – user manual ([also in this repository](docs/GeoD3P_User_Manual.pdf))

## Requirements

**Stand-alone application (no MATLAB licence needed)**
- Windows 10 or 11, 64-bit
- [MATLAB Runtime **R2025a**](https://www.mathworks.com/products/compiler/matlab-runtime.html) (free). It must be R2025a: other Runtime versions do not work with this release.
- 8 GB RAM minimum, 16 GB recommended for large 3D / sediment runs
- Internet only for the online basemaps

**From source**
- MATLAB R2025a or newer (Windows, macOS or Linux). No extra toolboxes are needed.
- MATLAB Compiler only to build the `.exe`.

## Quick start

Stand-alone: install MATLAB Runtime R2025a, unzip `GeoD3P_v1.0.zip`, double-click `GeoD3P.exe`.

From source:
```matlab
cd path\to\geod3p
D3DToolbox                % starts GeoD3P
```
Then: **Project** tab → *Open run folder …* → tick the trim / trih / trid files → *Load selected files*.
Each `.dat` file needs its `.def` file in the same folder.

Build the stand-alone application:
```matlab
build_D3DToolbox          % -> build\GeoD3P.exe (needs MATLAB Compiler)
```
The `.exe` needs the MATLAB Runtime of the same release as the MATLAB that built it.

## Tabs
| Tab | Purpose |
|---|---|
| Project | Open run folder, choose trim / trih / trid, model & display time zone, spin-up, UTM zone |
| Map & Animation | Colour field / vectors / overlay, colour-bar min-max, vector spacing, 9 basemaps, overlays, synchronised water-level panel, PNG/PDF, MP4/GIF |
| Point Time Series | Time series at clicked / typed / CSV points of the trim file |
| Stations (trih) | Station time series, vertical speed profile, CSV |
| Vertical / 3D | Transect vertical sections and time-depth profiles (speed, salinity, temperature, sediment, density); sediment / T-S / stratification / bed-change products in all map tabs |
| Drogues (trid) | Tracks on a basemap, length / speed statistics, CSV |
| Current Rose | Speed-direction rose, flood / ebb filter, frequency table |
| Tide Analysis | Harmonic analysis (Rayleigh, nodal corrections), Formzahl, MSL, HHWL/LLWL, MHWS/MLWS, HAT/LAT, prediction |
| Statistics | Max, min, mean, std, percentiles, exceedance, wet duration, residual current per cell |
| Raster / XYZ Export | GeoTIFF (+tfw/prj), ESRI ASCII grid, Surfer grid, NetCDF, XYZ, CSV |
| Validation | Observation CSV vs model: bias, RMSE, MAE, R, Willmott d, NSE, SI |
| Export to .mat | A = NEFIS as-is, B = standard ready-to-plot; size estimate and file splitting |
| Settings & Help | Tile cache, custom tile URL, quick guide, activity log |

## Conventions
u = east, v = north (m/s); direction = where the current flows TO, degrees clockwise from north;
velocities averaged from staggered U/V points to cell centres (active faces only) and rotated with ALFAS;
depth positive down; NaN = inactive / missing.

## Conventions
u = east, v = north (m/s); direction = where the current flows TO, degrees clockwise from north;
velocities averaged from staggered U/V points to cell centres (active faces only) and rotated with ALFAS;
depth positive down; NaN = inactive / missing. Layer 1 = surface for sigma-layer models.

## Repository layout
| Path | Content |
|---|---|
| `D3DToolbox.m` | Start-up function |
| `D3DApp.m` | Main window |
| `+d3d/` | Computation: NEFIS reader, maps, tides, statistics, export |
| `+d3dui/` | User interface: one file per tab |
| `templates/` | CSV templates for observations, points and transects |
| `tests/` | Self-tests (need your own Delft3D-FLOW output) |
| `docs/` | User manual and screenshots |
| `build_D3DToolbox.m` | Builds `GeoD3P.exe` with MATLAB Compiler |

## How to cite
If you use GeoD3P in your work, please cite it (see also [`CITATION.cff`](CITATION.cff) or the *Cite this repository* button):

> Nusantara, C. A. D. S. (2026). *GeoD3P: Geomarine Post-Processing Toolbox for Delft3D-FLOW* (Version 1.0) [Computer software]. Geomarine Laboratory, Department of Geomatics Engineering, Institut Teknologi Sepuluh Nopember. https://doi.org/ZENODO_DOI

## Feedback
Bug reports and suggestions are welcome via [Issues](../../issues).

## License
MIT – see [LICENSE](LICENSE).

---
*Delft3D is a registered trademark of Deltares. GeoD3P is an independent tool and is not affiliated with or endorsed by Deltares. MATLAB is a registered trademark of The MathWorks, Inc.*
