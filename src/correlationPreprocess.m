function [y, info] = correlationPreprocess(y, params)
% Prepare one velocity series for the correlation analysis: fill short NaN
% gaps (linear, up to params.maxGap frames), detrend, smooth, remove the
% mean and optionally divide by the standard deviation (z-score).
% info.filled: number of values filled; info.remainingNaN: NaN left (gaps
% longer than maxGap, or at the ends).
y = double(y(:)');
info = struct('filled', 0, 'remainingNaN', 0);
missing = isnan(y);
if any(missing) && params.maxGap > 0
    y = fillmissing(y, 'linear', 'MaxGap', params.maxGap + 1, 'EndValues', 'none');
    info.filled = nnz(missing & ~isnan(y));
end
info.remainingNaN = nnz(isnan(y));
if info.remainingNaN > 0
    return   % correlationAnalyze reports it; NaN must not reach detrend or xcorr
end
n = numel(y);
switch lower(params.detrendMethod)
    case 'none'
    case 'linear'
        y = detrend(y, 1);
    case 'polynomial'
        y = detrend(y, min(params.polynomialOrder, n-1));
    case 'baseline'
        y = y - movmean(y, params.baselineWindow, 'Endpoints', 'shrink');
    otherwise
        error('Unknown detrend method "%s".', params.detrendMethod)
end
if params.smoothWindow > 0
    y = smoothdata(y, 'movmean', params.smoothWindow);
end
y = y - mean(y);
if params.zscore && std(y) > 0
    y = y / std(y);
end
end
