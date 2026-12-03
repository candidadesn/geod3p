function s = dur(m)
%DUR  Format a duration given in minutes.
if ~isfinite(m) || m <= 0, s = '-'; return; end
if m >= 1440 && abs(m/1440 - round(m/1440)) < 1e-6, s = sprintf('%g day',m/1440);
elseif m >= 60, s = sprintf('%g h',round(m/60*100)/100);
else, s = sprintf('%g min',round(m*100)/100);
end
end
