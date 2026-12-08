function peaks = correlationPeaks(y, t, params, edits)
% Peaks of one preprocessed series and the periods between them.
%   y, t: values and times (s), evenly spaced
%   params: minPeakProminence (% of the range when prominenceRelative, else
%   in the units of y) and minPeakDistance (frames)
%   edits (optional): struct with added and removed sample indices (manual
%   correction); an added index snaps to the nearest local maximum
% peaks: index, time (parabolic sub-sample position), value, period
% (intervals between adjacent peaks), periodMean, periodSD.
if nargin < 4 || isempty(edits)
    edits = struct('added', [], 'removed', []);
end
y = y(:)'; t = t(:)';
dt = median(diff(t));
prominence = params.minPeakProminence;
if params.prominenceRelative
    prominence = prominence / 100 * (max(y) - min(y));
end
if numel(y) >= 3
    [~, index] = findpeaks(y, 'MinPeakProminence', prominence, ...
        'MinPeakDistance', params.minPeakDistance);
else
    index = [];
end
index = setdiff(index, edits.removed);
for a = edits.added(:)'
    index(end+1) = snapToLocalMaximum(y, a); %#ok<AGROW>
end
index = unique(index);
time = t(index);
for k = 1:numel(index)
    i = index(k);
    if i > 1 && i < numel(y)
        denominator = y(i-1) - 2*y(i) + y(i+1);
        if denominator < 0
            time(k) = t(i) + 0.5 * (y(i-1) - y(i+1)) / denominator * dt;
        end
    end
end
period = diff(time);
peaks = struct('index', index, 'time', time, 'value', y(index), 'period', period, ...
    'periodMean', mean(period), 'periodSD', std(period));
if isempty(period)
    peaks.periodMean = NaN;
    peaks.periodSD = NaN;
end
end

function i = snapToLocalMaximum(y, i)
% climb to the nearest local maximum
i = min(max(round(i), 1), numel(y));
while true
    if i > 1 && y(i-1) > y(i)
        i = i - 1;
    elseif i < numel(y) && y(i+1) > y(i)
        i = i + 1;
    else
        return
    end
end
end
