function correlationExportResults(file, results, params, channelNames, edits, source)
% Write the results of the Correlation Analysis to an xlsx file:
%   "results": the results table (measure, value), as shown in the window
%   "periods": per channel, each peak-to-peak interval (s)
%   "offsets": each paired cycle (times of the two peaks and offset, s)
%   "parameters": the settings and manual peak edits (as in
%   correlation_parameters.xlsx), then software version, date and source
% source: the Results_N.xlsx (path) the velocity came from.
% Times are written in seconds, whatever the display unit.
if isfile(file)
    delete(file);   % writecell keeps old cells and sheets otherwise
end
writecell([{'Measure','Value'}; results.table], file, 'Sheet', 'results');

periods = {'Channel','Cycle','Start of cycle (s)','Period (s)'};
for k = 1:numel(results.channel)
    c = results.channel(k);
    if isempty(c.peaks), continue; end
    for n = 1:numel(c.peaks.period)
        periods(end+1,:) = {c.name, n, c.peaks.time(n), c.peaks.period(n)}; %#ok<AGROW>
    end
end
writecell(periods, file, 'Sheet', 'periods');

if isfield(results, 'pairs') && ~isempty(results.pairs)
    a = results.channel(1); b = results.channel(2);
    offsets = {'Cycle', sprintf('%s peak (s)', a.name), sprintf('%s peak (s)', b.name), ...
        sprintf('Offset (s), positive when %s leads', a.name)};
    for n = 1:numel(results.pairs.offset)
        offsets(end+1,:) = {n, a.peaks.time(results.pairs.indexA(n)), b.peaks.time(results.pairs.indexB(n)), ...
            results.pairs.offset(n)}; %#ok<AGROW>
    end
    writecell(offsets, file, 'Sheet', 'offsets');
end

params.segment = results.segment;
rows = correlationParameterFile('rows', params, channelNames, edits);
rows(end+1:end+3, 1:2) = {'software version', ['Sphinctalyzer v' sphinctalyzerVersion()]; ...
    'date', char(datetime('now','Format','yyyy-MM-dd HH:mm')); ...
    'source results', source};
writecell(rows, file, 'Sheet', 'parameters');
end
