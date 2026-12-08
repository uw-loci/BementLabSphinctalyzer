function s = correlationSpectrum(y, t)
% Lomb-Scargle periodogram of one series (plomb, works with gaps) and its
% dominant period.
% s: frequency (1/s), power, dominantPeriod (s).
keep = ~isnan(y);
[power, frequency] = plomb(y(keep), t(keep));
power = power(:)'; frequency = frequency(:)';
s = struct('frequency', frequency, 'power', power, 'dominantPeriod', NaN);
positive = frequency > 0;
if any(positive)
    [~, i] = max(power .* positive);
    s.dominantPeriod = 1 / frequency(i);
end
end
