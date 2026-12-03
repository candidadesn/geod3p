function [lon,lat] = utm2ll(x,y,zone,south)
%UTM2LL  WGS84 UTM easting/northing (m) to longitude/latitude (degrees).
a = 6378137; f = 1/298.257223563; e2 = f*(2-f); ep2 = e2/(1-e2); k0 = 0.9996;
x = x - 500000;
if south, y = y - 10000000; end
Mv = y/k0;
mu = Mv/(a*(1 - e2/4 - 3*e2^2/64 - 5*e2^3/256));
e1 = (1 - sqrt(1-e2))/(1 + sqrt(1-e2));
p1 = mu + (3*e1/2 - 27*e1^3/32)*sin(2*mu) + (21*e1^2/16 - 55*e1^4/32)*sin(4*mu) ...
    + (151*e1^3/96)*sin(6*mu) + (1097*e1^4/512)*sin(8*mu);
N1 = a./sqrt(1 - e2*sin(p1).^2);
T1 = tan(p1).^2; C1 = ep2*cos(p1).^2;
R1 = a*(1-e2)./(1 - e2*sin(p1).^2).^1.5;
D = x./(N1*k0);
lat = p1 - (N1.*tan(p1)./R1).*(D.^2/2 - (5 + 3*T1 + 10*C1 - 4*C1.^2 - 9*ep2).*D.^4/24 ...
    + (61 + 90*T1 + 298*C1 + 45*T1.^2 - 252*ep2 - 3*C1.^2).*D.^6/720);
lon0 = (zone-1)*6 - 180 + 3;
lon = lon0 + (D - (1 + 2*T1 + C1).*D.^3/6 + (5 - 2*C1 + 28*T1 - 3*C1.^2 + 8*ep2 + 24*T1.^2).*D.^5/120)./cos(p1)*180/pi;
lat = lat*180/pi;
end
