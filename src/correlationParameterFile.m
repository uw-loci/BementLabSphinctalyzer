function varargout = correlationParameterFile(action, varargin)
% Settings of the Correlation Analysis as a "parameters" sheet: one setting
% per row, the name in column A and the value(s) from column B, like
% parameters_post.xlsx. Settings are read by name, so a file with fewer or
% reordered rows still loads (missing settings keep their defaults).
%   rows = correlationParameterFile('rows', params, channelNames, edits)
%   correlationParameterFile('write', file, params, channelNames, edits, extraRows)
%   [params, edits] = correlationParameterFile('read', file, channelNames)
% edits: per channel, added and removed peak frames (manual correction);
% they are written per channel name ("added peaks: <name>").
switch action
    case 'rows'
        varargout{1} = parameterRows(varargin{:});
    case 'write'
        [file, params, channelNames, edits] = varargin{1:4};
        rows = parameterRows(params, channelNames, edits);
        if numel(varargin) >= 5
            rows = [rows; varargin{5}];
        end
        if isfile(file)
            delete(file);   % writecell keeps old cells and sheets otherwise
        end
        writecell(rows, file, 'Sheet', 'parameters');
    case 'read'
        [varargout{1}, varargout{2}] = readParameters(varargin{:});
    otherwise
        error('Unknown action "%s".', action)
end
end

function rows = parameterRows(params, channelNames, edits)
channelNames = cellstr(channelNames);
rows = {
    'channels', channelNames(params.channels);
    'segment (first, last frame)', num2cell(params.segment(:)');
    'detrend method', {params.detrendMethod};
    'polynomial order', {params.polynomialOrder};
    'baseline window (frames)', {params.baselineWindow};
    'smoothing window (frames)', {params.smoothWindow};
    'z-score', {double(params.zscore)};
    'min peak prominence', {params.minPeakProminence};
    'prominence as % of range', {double(params.prominenceRelative)};
    'min peak distance (frames)', {params.minPeakDistance};
    'pairing window (s, blank = auto)', num2cell(params.pairingWindow);
    'max lag (frames, blank = auto)', num2cell(params.maxLag);
    'surrogates', {params.surrogates};
    'surrogate method', {params.surrogateMethod};
    'random seed', {params.seed};
    'time unit', {params.timeUnit}};
for ch = 1:numel(channelNames)
    if ch <= numel(edits) && (~isempty(edits(ch).added) || ~isempty(edits(ch).removed))
        rows(end+1,:) = {sprintf('added peaks: %s', channelNames{ch}), num2cell(edits(ch).added(:)')}; %#ok<AGROW>
        rows(end+1,:) = {sprintf('removed peaks: %s', channelNames{ch}), num2cell(edits(ch).removed(:)')}; %#ok<AGROW>
    end
end
% one row per setting: name, then the values in the following columns
width = 1 + max(cellfun(@numel, rows(:,2)));
cells = cell(size(rows,1), width);
for r = 1:size(rows,1)
    cells{r,1} = rows{r,1};
    cells(r, 1 + (1:numel(rows{r,2}))) = rows{r,2};
end
rows = cells;
end

function [params, edits] = readParameters(file, channelNames)
channelNames = cellstr(channelNames);
params = correlationParameters();
edits = repmat(struct('added', [], 'removed', []), 1, numel(channelNames));
cells = readcell(file, 'Sheet', 'parameters');
cells(cellfun(@(x) any(ismissing(x)), cells)) = {[]};
names = cellfun(@(x) char(string(x)), cells(:,1), 'UniformOutput', false);
    function values = row(name)
        r = find(strcmp(names, name), 1);
        values = {};
        if ~isempty(r)
            values = cells(r, 2:end);
            values = values(~cellfun(@isempty, values));
        end
    end
    function value = number(name, default)
        values = row(name);
        value = default;
        if ~isempty(values) && isnumeric(values{1}) && isfinite(values{1})
            value = double(values{1});
        end
    end
    function value = text(name, default, allowed)
        values = row(name);
        value = default;
        if ~isempty(values) && any(strcmpi(string(values{1}), allowed))
            value = lower(char(string(values{1})));
        end
    end
channels = row('channels');
selected = find(ismember(channelNames, cellfun(@(x) char(string(x)), channels, 'UniformOutput', false)));
if ~isempty(selected) && numel(selected) <= 2
    params.channels = selected(:)';
end
segment = row('segment (first, last frame)');
if numel(segment) == 2 && all(cellfun(@isnumeric, segment))
    params.segment = sort([segment{:}]);
end
params.detrendMethod = text('detrend method', params.detrendMethod, {'none','linear','polynomial','baseline'});
params.polynomialOrder = number('polynomial order', params.polynomialOrder);
params.baselineWindow = number('baseline window (frames)', params.baselineWindow);
params.smoothWindow = number('smoothing window (frames)', params.smoothWindow);
params.zscore = number('z-score', double(params.zscore)) == 1;
params.minPeakProminence = number('min peak prominence', params.minPeakProminence);
params.prominenceRelative = number('prominence as % of range', double(params.prominenceRelative)) == 1;
params.minPeakDistance = number('min peak distance (frames)', params.minPeakDistance);
params.pairingWindow = optional(row('pairing window (s, blank = auto)'));
params.maxLag = optional(row('max lag (frames, blank = auto)'));
params.surrogates = round(number('surrogates', params.surrogates));
params.surrogateMethod = text('surrogate method', params.surrogateMethod, {'phase','circular'});
params.seed = number('random seed', params.seed);
params.timeUnit = text('time unit', params.timeUnit, {'s','min'});
for ch = 1:numel(channelNames)
    edits(ch).added = frames(row(sprintf('added peaks: %s', channelNames{ch})));
    edits(ch).removed = frames(row(sprintf('removed peaks: %s', channelNames{ch})));
end
end

function value = optional(values)
value = [];
if ~isempty(values) && isnumeric(values{1}) && isfinite(values{1})
    value = double(values{1});
end
end

function f = frames(values)
f = [];
if ~isempty(values)
    f = cell2mat(values(cellfun(@isnumeric, values)));
end
end
