function y = tidePredict(R,tUTC)
%TIDEPREDICT  Predict water level from a d3d.tideFit result at times tUTC (datenum UTC).
%   Nodal factors are those of the analysis (valid for prediction within ~1 year).
th = (tUTC(:) - R.tref)*24;
y = R.Z0*ones(size(th));
T = (R.tref - 730486.5)/36525;
s = 218.3164477 + 481267.88123421*T; h = 280.46646 + 36000.76983*T;
p = 83.3532465 + 4069.0137287*T; N = 125.04452 - 1934.136261*T; p1 = 282.94 + 1.7192*T;
tau = 180 + 15*mod(R.tref,1)*24 + h - s;
arg = [tau s h p -N p1];
for i = 1:numel(R.names)
    V0 = sum(R.const(i).doodson.*arg) + R.const(i).phase;
    ph = (V0 + R.u(i) + R.speed(i)*th - R.phase(i))*pi/180;
    y = y + R.f(i)*R.amp(i)*cos(ph);
end
end
