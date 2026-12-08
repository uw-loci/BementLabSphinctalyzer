function results = correlationAnalyze(series, params, edits)
% Auto- and cross-correlation analysis of the instantaneous velocity of one
% or two channels (series from correlationFeatureSeries, params from
% correlationParameters). Peak events are the main result; correlation and
% periodogram cross-check them.
%   edits (optional): manual peak corrections, one struct per selected
%   channel with added and removed indices into the segment
% results: channels, names, segment (frames), time, raw and processed
% values, per channel (peaks, auto, spectrum, filled), for a pair (pairs,
% cross, significance), and warnings and notes (cell arrays of text).
channels = params.channels;
if isempty(channels) || numel(channels) > 2
    error('Select one or two channels.');
end
nSelected = numel(channels);
if nargin < 3 || isempty(edits)
    edits = repmat(struct('added', [], 'removed', []), 1, nSelected);
end
dt = series.timePerFrame;
defaultSegment = [max(series.validRange(channels,1)) min(series.validRange(channels,2))];
segment = params.segment;
if isempty(segment)
    segment = defaultSegment;
end
segment = [max(segment(1), defaultSegment(1)) min(segment(2), defaultSegment(2))];
results = struct('channels', channels, 'names', {series.channelNames(channels)}, ...
    'defaultSegment', defaultSegment, 'segment', segment, 'warnings', {{}}, 'notes', {{}});
if segment(2) - segment(1) + 1 < 5
    results.warnings{end+1} = sprintf(['The segment (frames %d-%d) is too short for an analysis: ' ...
        'the channels'' velocity ranges do not overlap enough.'], segment(1), segment(2));
    results.channel = [];
    return
end
inSegment = series.frames >= segment(1) & series.frames <= segment(2);
results.frames = series.frames(inSegment);
results.time = series.time(inSegment);
n = numel(results.time);
maxLag = params.maxLag;
if isempty(maxLag)
    maxLag = floor(n/2);   % half the segment: a quarter would be shorter than one period in short series
end
maxLag = min(maxLag, n-1);
results.maxLag = maxLag;

for k = 1:nSelected
    raw = series.values(channels(k), inSegment);
    [processed, info] = correlationPreprocess(raw, params);
    c = struct('name', series.channelNames{channels(k)}, 'raw', raw, 'processed', processed, ...
        'filled', info.filled, 'peaks', [], 'auto', [], 'spectrum', []);
    if info.filled > 0
        results.warnings{end+1} = sprintf('%s: %d missing value(s) filled by linear interpolation.', c.name, info.filled);
    end
    if info.remainingNaN > 0
        results.warnings{end+1} = sprintf('%s: %d missing value(s) in gaps longer than %d frames; narrow the segment.', ...
            c.name, info.remainingNaN, params.maxGap);
        results.channel(k) = c;
        continue
    end
    c.peaks = correlationPeaks(processed, results.time, params, edits(k));
    c.auto = correlationXcorr(processed, [], maxLag, dt);
    c.spectrum = correlationSpectrum(processed, results.time);
    results.channel(k) = c;
    nPeaks = numel(c.peaks.index);
    if nPeaks < 3
        results.warnings{end+1} = sprintf('%s: only %d peak(s) found; the period is unreliable.', c.name, nPeaks);
    elseif (results.time(end) - results.time(1)) / c.peaks.periodMean < 3
        results.warnings{end+1} = sprintf('%s: the segment covers fewer than 3 cycles; results are unreliable.', c.name);
    end
    if ~isnan(c.peaks.periodMean) && c.peaks.periodMean / dt < 8
        results.notes{end+1} = sprintf(['%s: about %.1f samples per cycle; periods and offsets are limited to ' ...
            'roughly the frame interval (%.3g s), helped by sub-sample interpolation.'], ...
            c.name, c.peaks.periodMean / dt, dt);
    end
end

if nSelected == 2 && isfield(results, 'channel') && numel(results.channel) == 2 ...
        && ~isempty(results.channel(1).peaks) && ~isempty(results.channel(2).peaks)
    a = results.channel(1); b = results.channel(2);
    period = mean([a.peaks.periodMean b.peaks.periodMean], 'omitnan');
    window = params.pairingWindow;
    if isempty(window)
        window = period / 2;
    end
    results.pairingWindow = window;
    results.pairs = correlationPairPeaks(a.peaks.time, b.peaks.time, window);
    autoPeriod = mean([a.auto.period b.auto.period], 'omitnan');
    if isnan(autoPeriod), autoPeriod = period; end
    results.cross = correlationXcorr(a.processed, b.processed, maxLag, dt, autoPeriod);
    results.significance = [];
    if params.surrogates > 0
        results.significance = correlationSurrogates(a.processed, b.processed, maxLag, ...
            results.cross.peakR, params.surrogates, params.surrogateMethod, params.seed);
    end
    if numel(results.pairs.offset) < 3
        results.warnings{end+1} = sprintf('Only %d paired cycle(s); the offset is unreliable.', numel(results.pairs.offset));
    end
    periodDifference = abs(a.peaks.periodMean - b.peaks.periodMean);
    if periodDifference > 0 && (results.time(end) - results.time(1)) < period^2 / periodDifference
        results.notes{end+1} = sprintf(['The periods differ by %.3g s; telling them apart needs about %.0f cycles, ' ...
            'more than the segment covers.'], periodDifference, period / periodDifference);
    end
    results.notes{end+1} = sprintf(['Offset = time of the %s peak - time of the %s peak: positive when %s leads. ' ...
        'The cross-correlation lag is ambiguous by one period.'], b.name, a.name, a.name);
end
end
