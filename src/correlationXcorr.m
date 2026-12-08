function c = correlationXcorr(x, y, maxLag, dt, period)
% Normalized auto-correlation (y empty) or cross-correlation of two
% preprocessed series of equal length, sampled every dt seconds.
% c: lag (s), r (coefficients), and
% - auto: period (s, the first positive peak after lag 0, parabolic) and
%   decayTime (s, where r first falls below 1/e), and periodR, the
%   auto-correlation at that first peak (parabolic height), corrected for
%   the shorter overlap at that lag (x n/(n - lag)): about 1 for a
%   perfectly regular rhythm, lower when cycles vary in length or shape
% - cross: peakLag (s) and peakR at the main peak nearest lag 0: the
%   highest peak within half a period (s, optional) of lag 0, parabolic.
%   Convention: offset = time in y - time in x, so a positive lag means x
%   leads y. Oscillating signals have a peak every period: the lag is
%   ambiguous by one period. Without a period, the highest peak is used.
x = x(:); auto = isempty(y);
if auto
    [r, lags] = xcorr(x, maxLag, 'coeff');
else
    % xcorr(y,x) peaks at lag +d when y is x delayed by d
    [r, lags] = xcorr(y(:), x, maxLag, 'coeff');
end
r = r(:)'; lags = lags(:)';
c = struct('lag', lags*dt, 'r', r);
if auto
    c.period = NaN; c.decayTime = NaN; c.periodR = NaN;
    positive = find(lags > 0);
    peak = firstPeak(r, positive);
    if ~isempty(peak) && r(peak) > 0
        [lag, height] = parabolicLag(r, lags, peak);
        c.period = lag * dt;
        c.periodR = height * numel(x) / (numel(x) - lag);
    end
    below = find(lags > 0 & r < exp(-1), 1);
    if ~isempty(below)
        % linear interpolation between the last value above 1/e and the first below
        r1 = r(below-1); r2 = r(below);
        c.decayTime = (lags(below-1) + (r1 - exp(-1)) / (r1 - r2)) * dt;
    end
else
    c.peakLag = NaN; c.peakR = NaN;
    candidates = find([false, r(2:end-1) > r(1:end-2) & r(2:end-1) >= r(3:end), false]);
    if isempty(candidates)
        [~, candidates] = max(r);
    end
    % the highest peak within half a period of lag 0 (small bumps from a
    % non-sinusoidal shape are not taken for the main peak)
    if nargin >= 5 && ~isempty(period) && ~isnan(period)
        near = candidates(abs(lags(candidates)*dt) <= period/2);
        if ~isempty(near)
            candidates = near;
        end
    end
    [~, highest] = max(r(candidates));
    peak = candidates(highest);
    c.peakLag = parabolicLag(r, lags, peak) * dt;
    c.peakR = r(peak);
end
end

function peak = firstPeak(r, indexes)
% first local maximum among indexes (not at the ends)
peak = [];
for i = indexes(:)'
    if i > 1 && i < numel(r) && r(i) > r(i-1) && r(i) >= r(i+1)
        peak = i;
        return
    end
end
end

function [lag, height] = parabolicLag(r, lags, i)
% sub-sample position and height of the peak at index i
lag = lags(i); height = r(i);
if i > 1 && i < numel(r)
    denominator = r(i-1) - 2*r(i) + r(i+1);
    if denominator < 0
        lag = lags(i) + 0.5 * (r(i-1) - r(i+1)) / denominator;
        height = r(i) - (r(i-1) - r(i+1))^2 / (8 * denominator);
    end
end
end
