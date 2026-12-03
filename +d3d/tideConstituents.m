function C = tideConstituents()
%TIDECONSTITUENTS  Tidal constituents: Doodson numbers (tau,s,h,p,N',p1), phase
%   offset (deg), speed (deg/h) and nodal-correction type.
%   Speeds follow from the Doodson rates; equilibrium arguments use mean lunar
%   time tau = 180 + 15*UT + h - s (degrees).
L = {
 'M2'  [2  0  0  0 0 0]   0  'M2'
 'S2'  [2  2 -2  0 0 0]   0  '1'
 'N2'  [2 -1  0  1 0 0]   0  'M2'
 'K2'  [2  2  0  0 0 0]   0  'K2'
 'K1'  [1  1  0  0 0 0]  90  'K1'
 'O1'  [1 -1  0  0 0 0] -90  'O1'
 'P1'  [1  1 -2  0 0 0] -90  '1'
 'Q1'  [1 -2  0  1 0 0] -90  'O1'
 'M4'  [4  0  0  0 0 0]   0  'M2^2'
 'MS4' [4  2 -2  0 0 0]   0  'M2'
 'MN4' [4 -1  0  1 0 0]   0  'M2^2'
 'M6'  [6  0  0  0 0 0]   0  'M2^3'
 '2N2' [2 -2  0  2 0 0]   0  'M2'
 'MU2' [2 -2  2  0 0 0]   0  'M2'
 'NU2' [2 -1  2 -1 0 0]   0  'M2'
 'L2'  [2  1  0 -1 0 0] 180  'M2'
 'T2'  [2  2 -3  0 0 1]   0  '1'
 'J1'  [1  2  0 -1 0 0]  90  'J1'
 'OO1' [1  3  0  0 0 0]  90  '1'
 'MK3' [3  1  0  0 0 0]  90  'MK3'
 '2MS6' [6 2 -2  0 0 0]   0  'M2^2'
 'MF'  [0  2  0  0 0 0]   0  'MF'
 'MSF' [0  2 -2  0 0 0]   0  'M2'
 'MM'  [0  1  0 -1 0 0]   0  'MM'
 'SSA' [0  0  2  0 0 0]   0  '1'
 'SA'  [0  0  1  0 0 0]   0  '1'
};
rate = [15-0.5490165+0.0410686, 0.5490165, 0.0410686, 0.0046418, 0.0022064, 0.0000020];
C = struct('name',L(:,1),'doodson',L(:,2),'phase',L(:,3),'nodal',L(:,4));
for i = 1:numel(C)
    C(i).speed = sum(C(i).doodson.*rate);       % deg/hour
    C(i).freq = C(i).speed/360;                 % cycles/hour
end
end
