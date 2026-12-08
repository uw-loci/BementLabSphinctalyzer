function s = correlationSpectrum(y, t)
% Lomb-Scargle periodogram of one series (plomb, works with gaps) and its
% dominant period: the highest peak among periods that fit at least twice
% in the segment (longer ones are slow drift, not the oscillation).
% s: frequency (1/s), power, dominantPeriod (s).
keep = ~isnan(y);
[power, frequency] = plomb(y(keep), t(keep));
power = power(:)'; frequency = frequency(:)';
s = struct('frequency', frequency, 'power', power, 'dominantPeriod', NaN);
duration = max(t(keep)) - min(t(keep));
searched = frequency >= 2 / duration;
if any(searched)
    [~, i] = max(power .* searched);
    s.dominantPeriod = 1 / frequency(i);
end
end
