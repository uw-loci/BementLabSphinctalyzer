classdef testCorrelationWindow < matlab.unittest.TestCase
    % The Correlation Analysis window (openCorrelationAnalysis), driven
    % through its control callbacks with synthetic velocity series, and the
    % "Correlation Analysis" button of the Results window on the legacy
    % fixture. Windows are hidden before they are deleted.

    properties
        Repo
    end

    methods (TestMethodSetup)
        function setUp(testCase)
            import matlab.unittest.fixtures.PathFixture
            testCase.Repo = fullfile(fileparts(mfilename('fullpath')),'..');
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'src')));
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'bfmatlab')));
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'tests','stubs')));
            testCase.addTeardown(@() hideAndDelete(findall(0,'Type','figure')));
        end
    end

    methods (Test)
        function windowShowsPeriodsOffsetAndSignificance(testCase)
            fig = openCorrelationAnalysis(synthetic(2), struct('title','synthetic'));
            results = getappdata(fig,'results');
            testCase.verifyEqual(results.segment, [3 51], 'Default segment: [later start + 1, earlier end]');
            testCase.verifyEqual(results.pairs.offsetMean, 9, 'AbsTol', 2);
            table = findall(fig,'Type','uitable');
            rows = string(table.Data(:,1));
            testCase.verifyTrue(any(contains(rows,'Offset')));
            testCase.verifyTrue(any(contains(rows,'regularity (auto-correlation at one period)')));
            testCase.verifySubstring(table.Data{strcmp(rows,'Significance (p)'),2}, 'press Run');
            press(fig, 'Run');
            table = findall(fig,'Type','uitable');
            p = table.Data{strcmp(string(table.Data(:,1)),'Significance (p)'),2};
            testCase.verifySubstring(p, 'phase surrogates');
            testCase.verifyLessThan(getappdata(fig,'results').significance.p, 0.05);
            testCase.verifyNumElements(findall(fig,'Type','axes'), 5, 'Five plots');
        end

        function atMostTwoChannels(testCase)
            series = synthetic(2);
            series.channelNames{3} = 'C';
            series.values(3,:) = series.values(2,:);
            series.validRange(3,:) = series.validRange(2,:);
            fig = openCorrelationAnalysis(series, struct('title','three channels'));
            boxes = findall(fig,'Type','uicontrol','Style','checkbox','-not','String','Z-score (divide by SD)');
            third = boxes(strcmp({boxes.String},'C'));
            testCase.verifyEqual(third.Value, 0, 'The first two channels are selected');
            third.Value = 1;
            third.Callback(third, []);
            testCase.verifyEqual(third.Value, 0, 'A third channel is not selected');
            testCase.verifySubstring(dialogText(testCase, 'Correlation Analysis'), 'at most two channels');
            % one channel: auto-correlation only, pair settings off
            second = boxes(strcmp({boxes.String},'B'));
            second.Value = 0;
            second.Callback(second, []);
            results = getappdata(fig,'results');
            testCase.verifyEqual(results.channels, 1);
            testCase.verifyFalse(isfield(results,'pairs'));
            surrogates = findall(fig,'Type','uicontrol','Style','edit','Tooltip','Number of surrogates; 0 = no significance test');
            testCase.verifyEqual(surrogates.Enable, 'off');
            % then A and C
            third.Value = 1;
            third.Callback(third, []);
            testCase.verifyEqual(getappdata(fig,'results').channels, [1 3]);
        end

        function segmentFieldsAndDragStayInSync(testCase)
            fig = openCorrelationAnalysis(synthetic(2), struct('title','segment'));
            first = findall(fig,'Type','uicontrol','Tooltip','First velocity frame; cannot be before the default range');
            last = findall(fig,'Type','uicontrol','Tooltip','Last velocity frame; cannot be after the default range');
            last.String = '40';
            last.Callback(last, []);
            testCase.verifyEqual(getappdata(fig,'results').segment, [3 40]);
            % a drag on the time-series plot from 60 s to 200 s: frames 11.5 and 34.8 -> 12 and 35
            select = getappdata(fig,'selectSegmentTimes');
            select(60, 200);
            testCase.verifyEqual(getappdata(fig,'results').segment, [12 35]);
            testCase.verifyEqual([str2double(first.String) str2double(last.String)], [12 35]);
            % beyond the default range: clamped
            first.String = '-10';
            first.Callback(first, []);
            testCase.verifyEqual(getappdata(fig,'results').segment, [3 35]);
            press(fig, 'Default Segment');
            testCase.verifyEqual(getappdata(fig,'results').segment, [3 51]);
        end

        function plotFollowsSettingsAndRawIsOptional(testCase)
            fig = openCorrelationAnalysis(synthetic(2), struct('title','plot'));
            detrend = findall(fig,'Type','uicontrol','Style','popupmenu','Tooltip','How the slow trend is removed');
            for value = [1 4 2]
                detrend.Value = value;
                detrend.Callback(detrend, []);
                results = getappdata(fig,'results');
                markers = findall(fig,'Type','line','Marker','v');
                testCase.verifyNumElements(markers, 2, 'One set of peak markers per channel, old ones removed');
                for k = 1:2
                    c = results.channel(k);
                    shown = markers(arrayfun(@(m) isequal(sort(m.XData), sort(results.time(c.peaks.index))), markers));
                    testCase.verifyNotEmpty(shown, sprintf('Markers of %s at its peak frames (detrend %d)', c.name, value));
                end
            end
            % the raw velocity is drawn only when asked for
            lines = @() findall(fig,'Type','line','LineWidth',1,'Marker','none','LineStyle','-');
            testCase.verifyEmpty(lines(), 'No raw velocity by default');
            raw = findall(fig,'Type','uicontrol','Style','checkbox','String','Show raw velocity');
            raw.Value = 1;
            raw.Callback(raw, []);
            testCase.verifyNumElements(lines(), 2, 'Raw velocity of both channels');
        end

        function zScoreRescalesTheVelocityAxis(testCase)
            % velocities in um/s (amplitude ~20); Z-score brings them to
            % SD units, and the y axis must follow both ways
            series = synthetic(2);
            series.values = 20 * series.values;
            fig = openCorrelationAnalysis(series, struct('title','zscore'));
            axesList = findall(fig,'Type','axes');
            ax = axesList(arrayfun(@(a) startsWith(string(a.Title.String), 'Analyzed velocity'), axesList));
            zscore = findall(fig,'Type','uicontrol','Style','checkbox','String','Z-score (divide by SD)');
            [ylims, ranges, labels] = deal(cell(1,3));
            for step = 1:3   % off -> on -> off
                if step > 1
                    zscore.Value = 1 - zscore.Value;
                    zscore.Callback(zscore, []);
                end
                results = getappdata(fig,'results');
                values = [results.channel.processed];
                ranges{step} = [min(values) max(values)];
                ylims{step} = ylim(ax);
                labels{step} = ax.YLabel.String;
            end
            for step = 1:3
                testCase.verifyLessThanOrEqual(ylims{step}(1), ranges{step}(1), 'The whole curve is shown');
                testCase.verifyGreaterThanOrEqual(ylims{step}(2), ranges{step}(2), 'The whole curve is shown');
                testCase.verifyLessThan(diff(ylims{step}), 3*diff(ranges{step}), 'The axis fits the curve, not an old range');
            end
            testCase.verifyLessThan(max(abs(ranges{2})), 4, 'Z-scored values in SD units');
            testCase.verifySubstring(labels{2}, 'z-score');
            testCase.verifySubstring(labels{3}, 'um/s');
            testCase.verifyEqual(ylims{3}, ylims{1}, 'Back to the um/s range');
        end

        function manualPeakCorrection(testCase)
            fig = openCorrelationAnalysis(synthetic(2), struct('title','edits'));
            click = getappdata(fig,'clickVelocityPlot');
            results = getappdata(fig,'results');
            a = results.channel(1);
            nAuto = numel(a.peaks.index);
            i = a.peaks.index(3);
            peakTime = results.time(i); peakValue = a.processed(i); peakFrame = results.frames(i);
            % click on a peak: it is removed, marked with a grey cross and listed
            click(peakTime, peakValue);
            results = getappdata(fig,'results');
            testCase.verifyEqual(numel(results.channel(1).peaks.index), nAuto - 1);
            testCase.verifyEqual(results.edits(1).removed, peakFrame);
            testCase.verifyNotEmpty(findall(fig,'Type','line','Marker','x'));
            table = findall(fig,'Type','uitable');
            testCase.verifyTrue(any(strcmp(table.Data(:,1),'A: manual peak edits')));
            % click there again: the peak comes back
            click(peakTime, peakValue);
            results = getappdata(fig,'results');
            testCase.verifyEqual(numel(results.channel(1).peaks.index), nAuto);
            testCase.verifyEmpty(results.edits(1).removed);
            % with a high prominence, a missed peak can be added by clicking near it (a star)
            prominence = findall(fig,'Type','uicontrol','Tooltip','Minimum prominence of a peak');
            prominence.String = '90';
            prominence.Callback(prominence, []);
            results = getappdata(fig,'results');
            missed = setdiff(a.peaks.index, results.channel(1).peaks.index);
            testCase.assertNotEmpty(missed, 'A high prominence should miss some peaks');
            j = missed(1);
            click(results.time(j) + 2, results.channel(1).processed(j));   % 2 s off: snaps to the peak
            results = getappdata(fig,'results');
            testCase.verifyTrue(ismember(j, results.channel(1).peaks.index));
            testCase.verifyEqual(results.edits(1).added, results.frames(j));
            testCase.verifyNotEmpty(findall(fig,'Type','line','Marker','pentagram'));
            % edits are kept when the segment changes, then Restore Auto-Detection clears them
            select = getappdata(fig,'selectSegmentTimes');
            select(results.time(1) - 3, results.time(end) - 30);
            testCase.verifyEqual(getappdata(fig,'results').edits(1).added, results.frames(j));
            press(fig, 'Restore Auto-Detection');
            results = getappdata(fig,'results');
            testCase.verifyEmpty(results.edits(1).added);
            testCase.verifyEmpty(findall(fig,'Type','line','Marker','pentagram'));
        end

        function settingsAndUnitAndReset(testCase)
            fig = openCorrelationAnalysis(synthetic(2), struct('title','settings'));
            unit = findall(fig,'Type','uicontrol','Style','popupmenu','Tooltip','Display unit');
            unit.Value = 2;   % min
            unit.Callback(unit, []);
            table = findall(fig,'Type','uitable');
            testCase.verifySubstring(table.Data{strcmp(string(table.Data(:,1)),'Offset (mean ± SD)'),2}, ' min');
            smoothing = findall(fig,'Type','uicontrol','Tooltip','Moving-average window; 0 = no smoothing');
            smoothing.String = 'abc';   % invalid: the previous value is kept
            smoothing.Callback(smoothing, []);
            testCase.verifyEqual(smoothing.String, '0');
            press(fig, 'Reset');
            testCase.verifyEqual(unit.Value, 1);
        end

        function buttonInResultsWindow(testCase)
            % the legacy fixture has 3 frames: the window opens and says the segment is too short
            tempFolder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            data = fullfile(tempFolder.Folder,'images','Sphincdata','Output_A','data_sphintest_-2channlel-sub1.tif');
            mkdir(fileparts(data));
            copyfile(fullfile(testCase.Repo,'tests','fixtures','legacy_sub1'), data);
            evalc('createNewMovie_post(data)');
            evalc('postProcessingGUI({data})');
            button = findall(0,'Type','uicontrol','String','Correlation Analysis');
            dropdown = findall(0,'Type','uicontrol','Style','popupmenu');
            dropdown = dropdown(arrayfun(@(c) any(strcmp(cellstr(c.String),'Ring Area')), dropdown));
            testCase.verifyEqual(button.Enable, 'off', 'Off until Instantaneous Velocity is selected');
            for value = [2 3]
                dropdown.Value = value;
                dropdown.Callback(dropdown, []);
                expected = 'off';
                if value == 3, expected = 'on'; end
                testCase.verifyEqual(button.Enable, expected, sprintf('Data over time value %d', value));
            end
            button.Callback(button, []);
            fig = findall(0,'Tag','CorrelationAnalysis');
            testCase.assertNumElements(fig, 1);
            testCase.verifySubstring(fig.Name, 'Results_1.xlsx');
            testCase.verifyEmpty(getappdata(fig,'results').channel, 'Three frames are too short');
            testCase.verifyEmpty(findall(0,'Type','figure','Name','Correlation Analysis'), 'No error dialog');
            % closing the Results window closes the analysis window
            results = findall(0,'Type','figure','Name','Sphinctalyzer: Results');
            results.CloseRequestFcn(results, []);
            testCase.verifyEmpty(findall(0,'Tag','CorrelationAnalysis'));
        end
    end

    methods
        function text = dialogText(testCase, name)
            drawnow
            dialog = findall(0,'Type','figure','Name',name);
            testCase.assertNotEmpty(dialog, sprintf('No "%s" dialog was shown', name));
            text = strjoin(string(get(findall(dialog(1),'Type','text'),'String')), ' ');
            hideAndDelete(dialog);
        end
    end
end

function press(fig, label)
button = findall(fig,'Type','uicontrol','Style','pushbutton','String',label);
button.Callback(button, []);
end

function hideAndDelete(figures)
% hide windows before deleting them (see the development notes on the macOS freeze)
figures = figures(isvalid(figures));
set(figures,'Visible','off');
drawnow
delete(figures);
end

function series = synthetic(seed)
% velocity-like series: 50 frames at 6 s, 40 s non-sinusoidal oscillation,
% B lagging A by 9 s (as in testCorrelationAnalysis)
s = RandStream('mt19937ar','Seed',seed);
dt = 6; n = 49; frames = 3:51; t = (frames - 1.5)*dt;
fine = linspace(-60, 400, 4000);
phase = 2*pi*cumtrapz(fine, (1/40) * (1 + 0.05*sin(2*pi*fine/310)));
shape = @(p) sin(p) + 0.4*sin(2*p + 0.6);
knots = linspace(-60, 400, 14);
a = interp1(knots, 0.7+0.6*rand(s,1,14), t) .* shape(interp1(fine, phase, t)) + 0.1*randn(s,1,n);
b = interp1(knots, 0.7+0.6*rand(s,1,14), t) .* shape(interp1(fine, phase, t - 9)) + 0.1*randn(s,1,n);
series = struct('channelNames', {{'A','B'}}, 'frames', frames, 'time', t, ...
    'values', [a; b] - 0.3, 'validRange', [3 51; 3 51], 'timePerFrame', dt);
end
