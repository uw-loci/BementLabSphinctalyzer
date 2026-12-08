function fig = openCorrelationAnalysis(series, info)
% Window for the auto- and cross-correlation analysis of the instantaneous
% velocity, opened from the Results window (Data over time: Instantaneous
% Velocity, "Correlation Analysis").
%   series: from correlationFeatureSeries
%   info: title (image and results file), colors (one RGB per channel),
%   folder (the sphincRedo folder: correlation_parameters.xlsx is read from
%   and saved there, results are exported there), source (the Results_N.xlsx
%   path), resultsName (e.g. 'Results_1') and allFolders (the sphincRedo
%   folders of all images, for saving common settings); all optional
% Changing a setting recomputes at once without the significance test;
% Run also computes the significance (surrogates take a few seconds).
% The segment can be typed in or dragged on the time-series plot. Clicking
% a peak on that plot removes it; clicking elsewhere near a curve adds a
% peak there (snapped to the nearest local maximum). Edits are kept as
% frame numbers per channel, so they survive changes of segment and settings.

params = correlationParameters();
nChannels = numel(series.channelNames);
params.channels = 1:min(2, nChannels);
results = [];
significanceDone = false;
dragStart = [];
edits = repmat(struct('added', [], 'removed', []), 1, nChannels);   % manual peak edits, in frames
if ~isfield(info, 'colors') || numel(info.colors) < nChannels
    info.colors = num2cell(lines(nChannels), 2);
end
background = get(0,'defaultUicontrolBackgroundColor');

fig = figure('Name', sprintf('Correlation Analysis: %s', info.title), 'NumberTitle','off', ...
    'MenuBar','none', 'ToolBar','figure', 'Color', background, 'Tag','CorrelationAnalysis', ...
    'Units','normalized', 'Position',[0.08 0.06 0.84 0.86], ...
    'WindowButtonDownFcn', @(~,~) guarded(@drag_start), ...
    'WindowButtonMotionFcn', @(~,~) guarded(@drag_move), ...
    'WindowButtonUpFcn', @(~,~) guarded(@drag_end));

%% left: settings
panel = uipanel('Parent',fig, 'Units','normalized', 'Position',[0.005 0.005 0.215 0.99], ...
    'Title','Settings', 'FontSize',11);
rowHeight = 0.0275; y = 0.97;
    function h = label(text, tip)
        y = y - rowHeight;
        h = uicontrol('Parent',panel, 'Style','text', 'String',text, 'HorizontalAlignment','left', ...
            'Units','normalized', 'Position',[0.04 y 0.52 rowHeight*0.85], 'Tooltip',tip);
    end
    function h = field(value, tip)
        h = uicontrol('Parent',panel, 'Style','edit', 'String',value, 'BackgroundColor','w', 'ForegroundColor','k', ...
            'Units','normalized', 'Position',[0.58 y+0.003 0.38 rowHeight*0.85], 'Tooltip',tip, ...
            'Callback', @(~,~) guarded(@settings_changed));
    end
    function h = choice(options, value, tip)
        h = uicontrol('Parent',panel, 'Style','popupmenu', 'String',options, 'Value',value, ...
            'Units','normalized', 'Position',[0.58 y+0.003 0.38 rowHeight*0.85], 'Tooltip',tip, ...
            'Callback', @(~,~) guarded(@settings_changed));
    end
    function heading(text)
        y = y - rowHeight*1.1;
        uicontrol('Parent',panel, 'Style','text', 'String',text, 'FontWeight','bold', 'HorizontalAlignment','left', ...
            'Units','normalized', 'Position',[0.04 y 0.92 rowHeight*0.85]);
    end

heading('Channels (one or two)');
channelBoxes = gobjects(1, nChannels);
for ch = 1:nChannels
    y = y - rowHeight;
    channelBoxes(ch) = uicontrol('Parent',panel, 'Style','checkbox', 'String',series.channelNames{ch}, ...
        'Value', ismember(ch, params.channels), 'Units','normalized', 'Position',[0.08 y 0.88 rowHeight*0.85], ...
        'Tooltip','One channel: auto-correlation. Two channels: also their cross-correlation and offset.', ...
        'Callback', @(h,~) guarded(@() channel_changed(h)));
end

heading('Segment (frames)');
label('First frame', 'First velocity frame of the analysis (a step ends at this frame)');
segmentFirst = field('', 'First velocity frame; cannot be before the default range');
label('Last frame', 'Last velocity frame of the analysis');
segmentLast = field('', 'Last velocity frame; cannot be after the default range');
y = y - rowHeight;
segmentInfo = uicontrol('Parent',panel, 'Style','text', 'String','', 'HorizontalAlignment','left', ...
    'Units','normalized', 'Position',[0.04 y 0.92 rowHeight*0.85]);
y = y - rowHeight;
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Default Segment', 'Units','normalized', ...
    'Position',[0.04 y 0.92 rowHeight*0.9], 'Tooltip','Overlap of the channels'' velocity ranges', ...
    'Callback', @(~,~) guarded(@default_segment));
y = y - rowHeight;
showRawBox = uicontrol('Parent',panel, 'Style','checkbox', 'String','Show raw velocity', 'Value',0, ...
    'Units','normalized', 'Position',[0.04 y 0.92 rowHeight*0.85], ...
    'Tooltip','Also draw the raw velocity (faint, mean removed) over the whole range, to help choose a segment', ...
    'Callback', @(~,~) guarded(@draw));

heading('Preprocessing');
label('Detrend', 'Removed before peaks and correlations are computed');
detrendChoice = choice({'None','Linear','Polynomial','Baseline (moving average)'}, 2, 'How the slow trend is removed');
label('Polynomial order', 'For Detrend = Polynomial');
polynomialOrder = field(num2str(params.polynomialOrder), 'Order of the polynomial trend');
label('Baseline window (frames)', 'For Detrend = Baseline');
baselineWindow = field(num2str(params.baselineWindow), 'Moving-average window of the baseline');
label('Smoothing (frames, 0 = off)', 'Moving-average smoothing after detrending');
smoothWindow = field(num2str(params.smoothWindow), 'Moving-average window; 0 = no smoothing');
y = y - rowHeight;
zscoreBox = uicontrol('Parent',panel, 'Style','checkbox', 'String','Z-score (divide by SD)', 'Value',params.zscore, ...
    'Tooltip','Divide each series by its SD: mean 0, SD 1 (mostly within -3 to 3). Periods, correlations and offsets do not change', ...
    'Units','normalized', 'Position',[0.04 y 0.92 rowHeight*0.85], 'Callback', @(~,~) guarded(@settings_changed));

heading('Peaks and pairing');
label('Min prominence', 'Minimum peak prominence');
prominence = field(num2str(params.minPeakProminence), 'Minimum prominence of a peak');
label('Prominence as', '');
prominenceMode = choice({'% of range','velocity units'}, 1, '% of the signal range in the segment, or absolute (um/s; SD units with Z-score)');
label('Min distance (frames)', 'Minimum distance between peaks');
minDistance = field(num2str(params.minPeakDistance), 'Minimum distance between peaks, in frames');
label('Pairing window (blank = auto)', 'Maximum time between paired peaks');
pairingWindow = field('', 'Seconds; blank = half the estimated period');

heading('Correlation and significance');
label('Max lag (frames, blank = auto)', 'Largest lag of the correlations');
maxLag = field('', 'Frames; blank = half the segment');
label('Surrogates (0 = off)', 'Number of surrogates for the significance test (computed by Run)');
surrogates = field(num2str(params.surrogates), 'Number of surrogates; 0 = no significance test');
label('Surrogate method', '');
surrogateMethod = choice({'Phase randomization','Circular shift'}, 1, ...
    'Phase randomization keeps the spectrum (recommended for short oscillating series)');
label('Time unit', 'Unit of times, periods and offsets in plots and table');
timeUnit = choice({'s','min'}, 1, 'Display unit');

y = y - rowHeight*1.4;
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Run', 'FontWeight','bold', 'Units','normalized', ...
    'Position',[0.04 y 0.44 rowHeight*1.2], 'Tooltip','Compute everything, including the significance test', ...
    'Callback', @(~,~) guarded(@() analyze(true)));
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Reset', 'Units','normalized', ...
    'Position',[0.52 y 0.44 rowHeight*1.2], 'Tooltip','Default settings', ...
    'Callback', @(~,~) guarded(@reset_settings));
y = y - rowHeight*1.3;
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Restore Auto-Detection', 'Units','normalized', ...
    'Position',[0.04 y 0.92 rowHeight*1.1], ...
    'Tooltip','Undo all manual peak edits (click a peak on the velocity plot to remove it, click near a curve to add one)', ...
    'Callback', @(~,~) guarded(@restore_auto_detection));
y = y - rowHeight*1.3;
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Save Parameters', 'Units','normalized', ...
    'Position',[0.04 y 0.44 rowHeight*1.1], ...
    'Tooltip','Save the settings and peak edits to correlation_parameters.xlsx (used when the window opens)', ...
    'Callback', @(~,~) guarded(@save_parameters));
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Load Parameters', 'Units','normalized', ...
    'Position',[0.52 y 0.44 rowHeight*1.1], ...
    'Tooltip','Load settings from a correlation_parameters.xlsx or Correlation_*.xlsx file', ...
    'Callback', @(~,~) guarded(@load_parameters));
y = y - rowHeight*1.3;
uicontrol('Parent',panel, 'Style','pushbutton', 'String','Export Results', 'Units','normalized', ...
    'Position',[0.04 y 0.92 rowHeight*1.1], ...
    'Tooltip',['Save the results table, per-cycle periods and offsets, and the settings to an xlsx file. ' ...
        'Right-click a plot to export it.'], ...
    'Callback', @(~,~) guarded(@export_results));
messages = uicontrol('Parent',panel, 'Style','listbox', 'String',{}, 'Max',2, 'Value',[], ...
    'ForegroundColor',[0 0 0], 'BackgroundColor',[1 1 1], 'Units','normalized', ...
    'Position',[0.04 0.01 0.92 y-0.02], 'Tooltip','Warnings (!) and notes');

%% right: plots and results table
axTime = axes('Parent',fig, 'Position',[0.27 0.745 0.71 0.215]);
axAuto = axes('Parent',fig, 'Position',[0.27 0.47 0.33 0.2]);
axCross = axes('Parent',fig, 'Position',[0.65 0.47 0.33 0.2]);
axOffset = axes('Parent',fig, 'Position',[0.27 0.2 0.33 0.19]);
axSpectrum = axes('Parent',fig, 'Position',[0.65 0.2 0.33 0.19]);
resultsTable = uitable('Parent',fig, 'Units','normalized', 'Position',[0.23 0.005 0.765 0.135], ...
    'ColumnName',{'Measure','Value'}, 'RowName',[], 'ColumnWidth',{360, 420}, ...
    'ForegroundColor',[0 0 0], 'BackgroundColor',[1 1 1; 0.94 0.94 0.94]);   % readable in macOS dark mode

% right-click a plot to export it
for plotAxes = [axTime axAuto axCross axOffset axSpectrum]
    menu = uicontextmenu(fig);
    uimenu(menu, 'Text','Export Image...', 'MenuSelectedFcn', @(~,~) guarded(@() export_plot(plotAxes, 'image')));
    uimenu(menu, 'Text','Edit in New Window', 'MenuSelectedFcn', @(~,~) guarded(@() export_plot(plotAxes, 'window')));
    uimenu(menu, 'Text','Save .fig and Data (CSV)...', 'MenuSelectedFcn', @(~,~) guarded(@() export_plot(plotAxes, 'figdata')));
    plotAxes.ContextMenu = menu;
end
if ~isfield(info, 'folder'), info.folder = pwd; end
if ~isfield(info, 'source'), info.source = ''; end
if ~isfield(info, 'resultsName'), info.resultsName = 'Results'; end
if ~isfield(info, 'allFolders') || isempty(info.allFolders), info.allFolders = {info.folder}; end
parameterFile = fullfile(info.folder, 'correlation_parameters.xlsx');

setappdata(fig, 'selectSegmentTimes', @(t1, t2) guarded(@() select_segment(t1, t2)));   % for tests
setappdata(fig, 'clickVelocityPlot', @(t, v) guarded(@() edit_peak(t, v)));             % for tests
if isfile(parameterFile)
    guarded(@() apply_parameters(parameterFile));   % the settings saved for this image
else
    default_segment();
end

%% callbacks
    function guarded(callback)
        % show problems in a dialog: the standalone app has no command window
        try
            callback();
        catch problem
            fprintf(2, 'Correlation Analysis: %s \n', getReport(problem, 'extended', 'hyperlinks', 'off'));
            errordlg(sprintf('Correlation Analysis did not complete.\n\nError: %s', problem.message), 'Correlation Analysis')
        end
    end

    function channel_changed(box)
        selected = find(arrayfun(@(b) b.Value == 1, channelBoxes));
        if numel(selected) > 2
            box.Value = 0;
            warndlg('Select at most two channels; uncheck one first.', 'Correlation Analysis');
            return
        elseif isempty(selected)
            box.Value = 1;
            warndlg('Select at least one channel.', 'Correlation Analysis');
            return
        end
        params.channels = selected;
        default_segment();
    end

    function default_segment()
        params.segment = [];
        analyze(false);
    end

    function select_segment(t1, t2)
        % times (s) of a drag on the time-series plot -> velocity frames
        frames = round(sort([t1 t2]) / series.timePerFrame + 1.5);
        params.segment = frames;
        analyze(false);
    end

    function settings_changed()
        read_settings();
        analyze(false);
    end

    function reset_settings()
        defaults = correlationParameters();
        defaults.channels = params.channels;   % keep the selected channels
        set_controls(defaults);
        default_segment();
    end

    function set_controls(p)
        % show settings p in the controls and use them
        set(detrendChoice, 'Value', find(strcmp(p.detrendMethod, {'none','linear','polynomial','baseline'})));
        set(polynomialOrder, 'String', num2str(p.polynomialOrder));
        set(baselineWindow, 'String', num2str(p.baselineWindow));
        set(smoothWindow, 'String', num2str(p.smoothWindow));
        set(zscoreBox, 'Value', p.zscore);
        set(prominence, 'String', num2str(p.minPeakProminence));
        set(prominenceMode, 'Value', 2 - p.prominenceRelative);
        set(minDistance, 'String', num2str(p.minPeakDistance));
        set(pairingWindow, 'String', num2str(p.pairingWindow));
        set(maxLag, 'String', num2str(p.maxLag));
        set(surrogates, 'String', num2str(p.surrogates));
        set(surrogateMethod, 'Value', find(strcmp(p.surrogateMethod, {'phase','circular'})));
        set(timeUnit, 'Value', find(strcmp(p.timeUnit, {'s','min'})));
        for ch = 1:nChannels
            channelBoxes(ch).Value = ismember(ch, p.channels);
        end
        params = p;
    end

    function apply_parameters(file)
        [loaded, loadedEdits] = correlationParameterFile('read', file, series.channelNames);
        loaded.channels = loaded.channels(loaded.channels <= nChannels);
        if isempty(loaded.channels)
            loaded.channels = 1:min(2, nChannels);
        end
        set_controls(loaded);
        edits = loadedEdits;
        analyze(false);
    end

    function save_parameters()
        read_settings();
        folders = {info.folder};
        if numel(info.allFolders) > 1
            answer = questdlg(sprintf(['Save the settings for this image only, or for all %d images in the Results window?\n' ...
                '(Manual peak edits are saved for this image only.)'], numel(info.allFolders)), ...
                'Save Parameters', 'This image', 'All images', 'Cancel', 'This image');
            switch answer
                case 'All images'
                    folders = info.allFolders;
                case 'This image'
                otherwise
                    return
            end
        end
        noEdits = repmat(struct('added', [], 'removed', []), 1, nChannels);
        for f = 1:numel(folders)
            imageEdits = noEdits;
            if strcmp(folders{f}, info.folder), imageEdits = edits; end
            correlationParameterFile('write', fullfile(folders{f}, 'correlation_parameters.xlsx'), ...
                params, series.channelNames, imageEdits);
        end
        msgbox(sprintf('Settings saved to correlation_parameters.xlsx in %d folder(s):\n%s', numel(folders), ...
            strjoin(folders, newline)), 'Save Parameters');
    end

    function load_parameters()
        [name, folder] = uigetfile({'*.xlsx','Settings (*.xlsx)'}, 'Load Correlation Analysis settings', ...
            fullfile(info.folder, 'correlation_parameters.xlsx'));
        if isequal(name, 0), return; end
        apply_parameters(fullfile(folder, name));
    end

    function export_results()
        names = series.channelNames(params.channels);
        suggested = fullfile(info.folder, sprintf('Correlation_%s_%s.xlsx', info.resultsName, strjoin(names, '-')));
        [name, folder] = uiputfile({'*.xlsx','Excel workbook (*.xlsx)'}, 'Export Results', suggested);
        if isequal(name, 0), return; end
        if ~significanceDone && params.surrogates > 0
            analyze(true);   % include the significance in the exported results
        end
        correlationExportResults(fullfile(folder, name), results, params, series.channelNames, edits, info.source);
        msgbox(sprintf('Results exported to:\n%s', fullfile(folder, name)), 'Export Results');
    end

    function export_plot(plotAxes, action)
        name = matlab.lang.makeValidName(char(plotAxes.Title.String));
        name = name(1:min(end, 30));
        switch action
            case 'image'
                [file, folder] = uiputfile({'*.png','PNG image';'*.tif','TIFF image';'*.pdf','PDF (vector)';'*.eps','EPS (vector)'}, ...
                    'Export Image', fullfile(info.folder, [name '.png']));
                if isequal(file, 0), return; end
                answer = inputdlg({'Resolution (dpi, for PNG/TIFF)', 'Width (cm, blank = as shown)', ...
                    'Height (cm, blank = as shown)', 'Font size (blank = as shown)'}, 'Export Image', 1, {'300','','',''});
                if isempty(answer), return; end
                options = struct('resolution', str2double(answer{1}), 'width', str2double(answer{2}), ...
                    'height', str2double(answer{3}), 'fontSize', str2double(answer{4}));
                for optionName = fieldnames(options)'
                    if isnan(options.(optionName{1}))
                        options.(optionName{1}) = [];   % blank or not a number: as shown
                    end
                end
                correlationExportPlot(plotAxes, 'image', fullfile(folder, file), options);
            case 'window'
                correlationExportPlot(plotAxes, 'window');
            case 'figdata'
                [file, folder] = uiputfile({'*.fig','MATLAB figure'}, 'Save .fig and Data', fullfile(info.folder, [name '.fig']));
                if isequal(file, 0), return; end
                correlationExportPlot(plotAxes, 'figdata', fullfile(folder, file));
        end
    end

    function read_settings()
        methods = {'none','linear','polynomial','baseline'};
        params.detrendMethod = methods{detrendChoice.Value};
        params.polynomialOrder = number(polynomialOrder, params.polynomialOrder, 1, 10);
        params.baselineWindow = number(baselineWindow, params.baselineWindow, 2, 1000);
        params.smoothWindow = number(smoothWindow, params.smoothWindow, 0, 1000);
        params.zscore = zscoreBox.Value == 1;
        params.minPeakProminence = number(prominence, params.minPeakProminence, 0, Inf);
        params.prominenceRelative = prominenceMode.Value == 1;
        params.minPeakDistance = number(minDistance, params.minPeakDistance, 0, 1000);
        params.pairingWindow = optionalNumber(pairingWindow, 0, Inf);
        params.maxLag = optionalNumber(maxLag, 1, 10000);
        params.surrogates = round(number(surrogates, params.surrogates, 0, 100000));
        surrogateMethods = {'phase','circular'};
        params.surrogateMethod = surrogateMethods{surrogateMethod.Value};
        params.timeUnit = timeUnit.String{timeUnit.Value};
        first = optionalNumber(segmentFirst, -Inf, Inf);
        last = optionalNumber(segmentLast, -Inf, Inf);
        if ~isempty(first) && ~isempty(last)
            params.segment = sort(round([first last]));
        end
    end

    function value = number(control, previous, low, high)
        value = str2double(control.String);
        if isnan(value) || value < low || value > high
            value = previous;
            control.String = num2str(previous);
        end
    end

    function value = optionalNumber(control, low, high)
        value = str2double(control.String);
        if isempty(strtrim(control.String)) || isnan(value) || value < low || value > high
            value = [];
            control.String = '';
        end
    end

    function analyze(withSignificance)
        run = params;
        if ~withSignificance
            run.surrogates = 0;
        end
        segment = current_segment(run.segment);
        runEdits = repmat(struct('added', [], 'removed', []), 1, numel(params.channels));
        for k = 1:numel(params.channels)
            e = edits(params.channels(k));
            runEdits(k).added = e.added(e.added >= segment(1) & e.added <= segment(2)) - segment(1) + 1;
            runEdits(k).removed = e.removed(e.removed >= segment(1) & e.removed <= segment(2)) - segment(1) + 1;
        end
        results = correlationAnalyze(series, run, runEdits);
        results.edits = edits;   % frames, per channel (saved with the results)
        significanceDone = withSignificance && params.surrogates > 0;
        params.segment = results.segment;
        set(segmentFirst, 'String', num2str(results.segment(1)));
        set(segmentLast, 'String', num2str(results.segment(2)));
        set(segmentInfo, 'String', sprintf('Default %d-%d, using %d-%d', results.defaultSegment, results.segment));
        set(messages, 'String', [strcat({'! '}, results.warnings(:)); strcat({'  '}, results.notes(:))], 'Value', []);
        pair = numel(params.channels) == 2;
        set([pairingWindow surrogates surrogateMethod], 'Enable', onOff(pair));
        draw();
        setappdata(fig, 'results', results);   % for tests and export
    end

    function draw()
        unitScale = 1;
        if strcmp(params.timeUnit, 'min'), unitScale = 60; end
        unit = params.timeUnit;
        % delete everything drawn before, including the markers and guide
        % lines kept out of the legends (cla leaves those)
        for ax = [axTime axAuto axCross axOffset axSpectrum]
            delete(allchild(ax));
        end
        % the y limits follow the data again (finish_time_axes fixes them
        % for the segment shading, which would keep the old range, e.g.
        % the um/s range after switching Z-score on)
        axTime.YLimMode = 'auto';
        rows = {};
        hold(axTime,'on');
        % optional, faint: the raw velocity over the whole range (its segment
        % mean removed, to sit near the analyzed curve), for choosing a segment
        if showRawBox.Value == 1
            inSegment = series.frames >= results.segment(1) & series.frames <= results.segment(2);
            for k = 1:numel(params.channels)
                ch = params.channels(k);
                raw = series.values(ch,:) - mean(series.values(ch,inSegment), 'omitnan');
                if params.zscore   % on the same scale as the z-scored curve
                    sd = std(series.values(ch,inSegment), 'omitnan');
                    if sd > 0, raw = raw / sd; end
                end
                plot(axTime, series.time/unitScale, raw, '-', 'Color', [info.colors{ch} 0.3], 'LineWidth', 1, ...
                    'HandleVisibility','off');
            end
        end
        if isempty(results.channel)
            finish_time_axes(unit, unitScale);
            set(resultsTable, 'Data', {'Segment', 'too short for an analysis'});
            results.table = {'Segment', 'too short for an analysis'};
            no_hit_test();
            return
        end
        for k = 1:numel(results.channel)
            c = results.channel(k);
            ch = params.channels(k);
            % the analyzed (processed) series, on which the peaks are found;
            % markers at the peak frames (the measures use sub-sample times)
            plot(axTime, results.time/unitScale, c.processed, '-', 'Color', info.colors{ch}, 'LineWidth', 1.5, ...
                'DisplayName', c.name);
            if isempty(c.peaks), continue; end
            peakFrames = results.frames(c.peaks.index);
            manual = ismember(peakFrames, edits(ch).added);
            plot(axTime, results.time(c.peaks.index(~manual))/unitScale, c.processed(c.peaks.index(~manual)), 'v', ...
                'MarkerSize', 8, 'MarkerFaceColor', info.colors{ch}, 'MarkerEdgeColor', 'k', 'HandleVisibility','off');
            if any(manual)   % added by hand: a star
                plot(axTime, results.time(c.peaks.index(manual))/unitScale, c.processed(c.peaks.index(manual)), 'p', ...
                    'MarkerSize', 12, 'MarkerFaceColor', info.colors{ch}, 'MarkerEdgeColor', 'k', 'HandleVisibility','off');
            end
            removed = find(ismember(results.frames, edits(ch).removed));
            if ~isempty(removed)   % removed by hand: a grey cross
                plot(axTime, results.time(removed)/unitScale, c.processed(removed), 'x', 'MarkerSize', 10, ...
                    'LineWidth', 2, 'Color', [0.5 0.5 0.5], 'HandleVisibility','off');
            end
            nAdded = nnz(ismember(edits(ch).added, results.frames));
            nRemoved = numel(removed);
            if nAdded + nRemoved > 0
                rows = [rows; {sprintf('%s: manual peak edits', c.name), sprintf('%d added, %d removed', nAdded, nRemoved)}]; %#ok<AGROW>
            end
            hold(axAuto,'on');
            plot(axAuto, c.auto.lag/unitScale, c.auto.r, 'Color', info.colors{ch}, 'LineWidth', 1.5, 'DisplayName', c.name);
            if ~isnan(c.auto.period)
                xline(axAuto, c.auto.period/unitScale, '--', 'Color', info.colors{ch}, 'HandleVisibility','off');
            end
            hold(axSpectrum,'on');
            plot(axSpectrum, c.spectrum.frequency*unitScale, c.spectrum.power, 'Color', info.colors{ch}, 'LineWidth', 1.5, 'DisplayName', c.name);
            if k == 1   % periods that fit fewer than twice in the segment are not searched
                xline(axSpectrum, 2*unitScale/(results.time(end) - results.time(1)), ':', 'HandleVisibility','off');
            end
            if ~isnan(c.spectrum.dominantPeriod)
                xline(axSpectrum, unitScale/c.spectrum.dominantPeriod, '--', 'Color', info.colors{ch}, 'HandleVisibility','off');
            end
            rows = [rows; {sprintf('%s: peaks', c.name), sprintf('%d', numel(c.peaks.index))}; ...
                {sprintf('%s: period from peaks (mean ± SD)', c.name), sprintf('%.3g ± %.2g %s (%d cycles)', ...
                    c.peaks.periodMean/unitScale, c.peaks.periodSD/unitScale, unit, numel(c.peaks.period))}; ...
                {sprintf('%s: period from auto-correlation', c.name), valueText(c.auto.period/unitScale, unit)}; ...
                {sprintf('%s: regularity (auto-correlation at one period)', c.name), sprintf('%.2f', c.auto.periodR)}; ...
                {sprintf('%s: dominant period (periodogram)', c.name), valueText(c.spectrum.dominantPeriod/unitScale, unit)}; ...
                {sprintf('%s: correlation time (1/e)', c.name), valueText(c.auto.decayTime/unitScale, unit)}]; %#ok<AGROW>
        end
        yline(axAuto, exp(-1), ':', 'HandleVisibility','off');
        if isfield(results, 'pairs')
            a = results.channel(1); b = results.channel(2);
            for p = 1:numel(results.pairs.offset)
                ia = a.peaks.index(results.pairs.indexA(p)); ib = b.peaks.index(results.pairs.indexB(p));
                plot(axTime, results.time([ia ib])/unitScale, [a.processed(ia) b.processed(ib)], 'k:', ...
                    'LineWidth', 1, 'HandleVisibility','off');
            end
            hold(axCross,'on');
            if ~isempty(results.significance) && significanceDone
                band = results.significance.band;
                fill(axCross, [results.cross.lag fliplr(results.cross.lag)]/unitScale, [band(1,:) fliplr(band(2,:))], ...
                    [0.85 0.85 0.85], 'EdgeColor','none', 'DisplayName','95% surrogates');
            end
            plot(axCross, results.cross.lag/unitScale, results.cross.r, 'k', 'LineWidth', 1.5, 'DisplayName', ...
                sprintf('%s vs %s', a.name, b.name));
            plot(axCross, results.cross.peakLag/unitScale, results.cross.peakR, 'ro', 'MarkerFaceColor','r', ...
                'DisplayName', sprintf('lag %.3g %s', results.cross.peakLag/unitScale, unit));
            xline(axCross, 0, ':', 'HandleVisibility','off');
            hold(axOffset,'on');
            offset = results.pairs.offset/unitScale; time = results.pairs.time/unitScale;
            if numel(offset) > 1
                fill(axOffset, [time(1) time(end) time(end) time(1)], ...
                    results.pairs.offsetMean/unitScale + results.pairs.offsetSD/unitScale*[-1 -1 1 1], ...
                    [0.9 0.9 0.9], 'EdgeColor','none', 'DisplayName','± 1 SD');
                yline(axOffset, results.pairs.offsetMean/unitScale, 'k--', 'DisplayName','mean');
            end
            plot(axOffset, time, offset, 'ko-', 'MarkerFaceColor','k', 'DisplayName','paired cycles');
            yline(axOffset, 0, ':', 'HandleVisibility','off');
            pValue = '- (press Run)';
            if significanceDone
                pValue = sprintf('%.3g (%d %s surrogates)', results.significance.p, results.significance.nSurrogates, ...
                    results.significance.method);
            elseif params.surrogates == 0
                pValue = 'not computed (surrogates = 0)';
            end
            rows = [rows; {'Offset (mean ± SD)', sprintf('%.3g ± %.2g %s, positive when %s leads %s', ...
                    results.pairs.offsetMean/unitScale, results.pairs.offsetSD/unitScale, unit, a.name, b.name)}; ...
                {'Paired cycles', sprintf('%d', numel(offset))}; ...
                {'Cross-correlation peak', sprintf('r = %.2f at lag %.3g %s (ambiguous by one period)', ...
                    results.cross.peakR, results.cross.peakLag/unitScale, unit)}; ...
                {'Significance (p)', pValue}];
        end
        finish_time_axes(unit, unitScale);
        style(axAuto, sprintf('Lag (%s)', unit), 'Auto-correlation', 'Auto-correlation (dashed: period)');
        style(axCross, sprintf('Lag (%s)', unit), 'Cross-correlation', 'Cross-correlation');
        style(axOffset, sprintf('Time (%s)', unit), sprintf('Offset (%s)', unit), 'Offset per paired cycle');
        style(axSpectrum, sprintf('Frequency (1/%s)', unit), 'Power', ...
            'Periodogram (dashed: dominant period; dotted: longest period searched)');
        set(resultsTable, 'Data', rows);
        results.table = rows;   % for Export Results
        no_hit_test();
    end

    function no_hit_test()
        % clicks on the curves reach their plot: its right-click menu and
        % the peak editing and segment drag work anywhere on it
        for ax = [axTime axAuto axCross axOffset axSpectrum]
            set(allchild(ax), 'HitTest', 'off');
        end
    end

    function finish_time_axes(unit, unitScale)
        segmentTimes = ((results.segment + [-0.5 0.5]) - 1.5) * series.timePerFrame / unitScale;
        limits = ylim(axTime);
        patch(axTime, segmentTimes([1 2 2 1]), limits([1 1 2 2]), [1 0.9 0.5], 'FaceAlpha', 0.25, ...
            'EdgeColor','none', 'HandleVisibility','off', 'Tag','segment', 'PickableParts','none');
        ylim(axTime, limits);
        yText = 'Velocity, processed (\mum/s)';
        if params.zscore, yText = 'Velocity, processed (z-score, SD units)'; end
        style(axTime, sprintf('Time (%s)', unit), yText, ...
            'Analyzed velocity (drag: segment; click a peak to remove it, near a curve to add one; dotted: pairs)');
    end

    function style(ax, xText, yText, titleText)
        xlabel(ax, xText); ylabel(ax, yText); title(ax, titleText, 'FontWeight','normal');
        grid(ax, 'on'); box(ax, 'on'); hold(ax, 'off');
        if numel(ax.Children) > 0
            legend(ax, 'Location','best', 'Box','off');
        end
    end

%% drag selection of the segment on the time-series plot
    function drag_start()
        if ~isequal(hittest(fig), axTime) && ~isequal(ancestor(hittest(fig),'axes'), axTime)
            return
        end
        point = get(axTime, 'CurrentPoint');
        dragStart = point(1,1);
    end

    function drag_move()
        if isempty(dragStart), return; end
        point = get(axTime, 'CurrentPoint');
        shade = findobj(axTime, 'Tag','segment');
        if ~isempty(shade)
            shade.XData = [dragStart point(1,1) point(1,1) dragStart];
        end
    end

    function drag_end()
        if isempty(dragStart), return; end
        point = get(axTime, 'CurrentPoint');
        unitScale = 1;
        if strcmp(params.timeUnit, 'min'), unitScale = 60; end
        times = [dragStart point(1,1)] * unitScale;
        dragStart = [];
        if abs(diff(times)) < series.timePerFrame
            edit_peak(times(2), point(1,2));   % a click, not a drag
            return
        end
        select_segment(times(1), times(2));
    end

%% manual peak correction
    function segment = current_segment(requested)
        % the segment correlationAnalyze will use (default range, clamped)
        default = [max(series.validRange(params.channels,1)) min(series.validRange(params.channels,2))];
        segment = default;
        if ~isempty(requested)
            segment = [max(requested(1), default(1)) min(requested(2), default(2))];
        end
    end

    function edit_peak(t, v)
        % a click at time t (s) and velocity v on the velocity plot: remove
        % the peak there, or add one on the nearest curve
        if isempty(results.channel), return; end
        dt = series.timePerFrame;
        limits = ylim(axTime);
        best = Inf; bestChannel = 0; bestFrame = [];
        for k = 1:numel(results.channel)
            c = results.channel(k);
            if isempty(c.peaks), continue; end
            dx = abs(results.time(c.peaks.index) - t) / dt;
            dy = abs(c.processed(c.peaks.index) - v) / diff(limits);
            distance = hypot(dx/0.6, dy/0.08);   % within ~0.6 frame and 8% of the plot height
            [d, i] = min(distance);
            if d <= 1 && d < best
                best = d; bestChannel = params.channels(k); bestFrame = results.frames(c.peaks.index(i));
            end
        end
        if bestChannel > 0
            e = edits(bestChannel);
            if ismember(bestFrame, e.added)
                e.added = setdiff(e.added, bestFrame);       % undo a manual addition
            else
                e.removed = union(e.removed, bestFrame);     % remove an auto-detected peak
            end
            edits(bestChannel) = e;
            analyze(false);
            return
        end
        % add a peak on the curve closest to the click
        i = min(max(round((t - results.time(1)) / dt) + 1, 1), numel(results.time));
        gaps = arrayfun(@(c) abs(c.processed(i) - v), results.channel);
        if isempty(gaps) || min(gaps) > 0.15 * diff(limits)
            return   % not near a curve
        end
        [~, k] = min(gaps);
        c = results.channel(k);
        frame = results.frames(correlationSnapToPeak(c.processed, i));
        e = edits(params.channels(k));
        if ismember(frame, e.removed)
            e.removed = setdiff(e.removed, frame);   % bring back a removed peak
        elseif ~ismember(frame, results.frames(c.peaks.index))
            e.added = union(e.added, frame);
        end
        edits(params.channels(k)) = e;
        analyze(false);
    end

    function restore_auto_detection()
        edits = repmat(struct('added', [], 'removed', []), 1, nChannels);
        analyze(false);
    end
end

function text = valueText(value, unit)
if isnan(value)
    text = 'not found';
else
    text = sprintf('%.3g %s', value, unit);
end
end

function value = onOff(flag)
if flag
    value = 'on';
else
    value = 'off';
end
end
