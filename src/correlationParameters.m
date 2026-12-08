function params = correlationParameters()
% Default settings of the auto- and cross-correlation analysis of the
% instantaneous velocity (see correlationAnalyze). Times are in seconds,
% frame-based settings in frames.
params = struct( ...
    'channels', [1 2], ...            % one channel (auto-correlation) or two (pair)
    'segment', [], ...                % [first last] velocity frame; [] = default range
    'maxGap', 2, ...                  % fill NaN gaps up to this many frames (linear)
    'detrendMethod', 'linear', ...    % 'none', 'linear', 'polynomial', 'baseline'
    'polynomialOrder', 2, ...
    'baselineWindow', 7, ...          % frames, moving-average baseline
    'smoothWindow', 0, ...            % frames, smoothdata; 0 = off
    'zscore', false, ...
    'minPeakProminence', 10, ...
    'prominenceRelative', true, ...   % true: % of the signal range; false: velocity units
    'minPeakDistance', 2, ...         % frames
    'pairingWindow', [], ...          % s; [] = half the estimated period
    'maxLag', [], ...                 % frames; [] = half the segment length
    'surrogates', 1000, ...           % 0 = no significance test
    'surrogateMethod', 'phase', ...   % 'phase' (keeps the spectrum; default) or 'circular'
    'seed', 1, ...
    'timeUnit', 's');
end
