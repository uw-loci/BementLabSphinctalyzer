classdef testCorrelationExport < matlab.unittest.TestCase
    % Saving and loading the Correlation Analysis settings
    % (correlation_parameters.xlsx), exporting its results (xlsx) and its
    % plots (image, new window, .fig and CSV), directly and through the
    % window's buttons and right-click menus. uiputfile, inputdlg and
    % questdlg are replaced by stubs (tests/stubs).

    properties
        Repo
        Work
    end

    methods (TestMethodSetup)
        function setUp(testCase)
            import matlab.unittest.fixtures.PathFixture
            testCase.Repo = fullfile(fileparts(mfilename('fullpath')),'..');
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'src')));
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'tests','stubs')));
            tempFolder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.Work = tempFolder.Folder;
            testCase.addTeardown(@() hideAndDelete(findall(0,'Type','figure')));
            testCase.addTeardown(@() setappdata(groot,'testUiputfile',[]));
            testCase.addTeardown(@() setappdata(groot,'testInputdlg',[]));
            testCase.addTeardown(@() setappdata(groot,'testQuestdlgAnswer',[]));
        end
    end

    methods (Test)
        function parameterFileRoundTrip(testCase)
            params = correlationParameters();
            params.channels = [2 3];
            params.segment = [10 40];
            params.detrendMethod = 'baseline';
            params.baselineWindow = 9;
            params.smoothWindow = 3;
            params.zscore = true;
            params.minPeakProminence = 0.02;
            params.prominenceRelative = false;
            params.minPeakDistance = 3;
            params.pairingWindow = 15;
            params.surrogates = 500;
            params.surrogateMethod = 'circular';
            params.seed = 7;
            params.timeUnit = 'min';
            names = {'Rho','Actin','Myosin'};
            edits = repmat(struct('added', [], 'removed', []), 1, 3);
            edits(2).added = [21 33]; edits(3).removed = 18;
            file = fullfile(testCase.Work, 'correlation_parameters.xlsx');
            correlationParameterFile('write', file, params, names, edits);
            [loaded, loadedEdits] = correlationParameterFile('read', file, names);
            testCase.verifyEqual(loaded, params);
            testCase.verifyEqual(loadedEdits(2).added, [21 33]);
            testCase.verifyEqual(loadedEdits(3).removed, 18);
            testCase.verifyEmpty(loadedEdits(1).added);
            % channels are matched by name: another image with other channel order
            [loaded, loadedEdits] = correlationParameterFile('read', file, {'Actin','Rho','Myosin'});
            testCase.verifyEqual(loaded.channels, [1 3]);
            testCase.verifyEqual(loadedEdits(1).added, [21 33]);
            % a file with only some rows: the others keep their defaults
            delete(file);
            writecell({'min peak prominence', 25; 'unknown setting', 1}, file, 'Sheet', 'parameters');
            loaded = correlationParameterFile('read', file, names);
            expected = correlationParameters();
            expected.minPeakProminence = 25;
            testCase.verifyEqual(loaded, expected);
        end

        function windowSavesLoadsAndExports(testCase)
            folder = fullfile(testCase.Work, 'imageA', 'sphincRedo');
            other = fullfile(testCase.Work, 'imageB', 'sphincRedo');
            mkdir(folder); mkdir(other);
            info = struct('title','synthetic', 'folder',folder, 'source',fullfile(folder,'Results_1.xlsx'), ...
                'resultsName','Results_1', 'allFolders',{{folder, other}});
            fig = openCorrelationAnalysis(synthetic(2), info);
            % change settings and remove a peak, then save for all images
            prominence = findall(fig,'Type','uicontrol','Tooltip','Minimum prominence of a peak');
            prominence.String = '20';
            prominence.Callback(prominence, []);
            results = getappdata(fig,'results');
            i = results.channel(1).peaks.index(2);
            click = getappdata(fig,'clickVelocityPlot');
            click(results.time(i), results.channel(1).processed(i));
            setappdata(groot,'testQuestdlgAnswer','All images');
            press(fig, 'Save Parameters');
            closeDialog('Save Parameters');
            testCase.verifyTrue(isfile(fullfile(folder,'correlation_parameters.xlsx')));
            testCase.verifyTrue(isfile(fullfile(other,'correlation_parameters.xlsx')));
            [~, otherEdits] = correlationParameterFile('read', fullfile(other,'correlation_parameters.xlsx'), {'A','B'});
            testCase.verifyEmpty(otherEdits(1).removed, 'Peak edits are saved for this image only');
            removedFrame = results.frames(i);
            hideAndDelete(fig);
            % reopening the window loads the saved settings and edits
            fig = openCorrelationAnalysis(synthetic(2), info);
            prominence = findall(fig,'Type','uicontrol','Tooltip','Minimum prominence of a peak');
            testCase.verifyEqual(prominence.String, '20');
            testCase.verifyEqual(getappdata(fig,'results').edits(1).removed, removedFrame);
            % Export Results (computes the significance first)
            setappdata(groot,'testUiputfile',{'Correlation_Results_1_A-B.xlsx', [folder filesep]});
            press(fig, 'Export Results');
            closeDialog('Export Results');
            file = fullfile(folder,'Correlation_Results_1_A-B.xlsx');
            testCase.verifyEqual(sort(cellstr(sheetnames(file)))', sort({'results','periods','offsets','parameters'}));
            table = readcell(file,'Sheet','results');
            p = table{strcmp(table(:,1),'Significance (p)'),2};
            testCase.verifySubstring(p, 'surrogates', 'The exported results include the significance');
            offsets = readcell(file,'Sheet','offsets');
            testCase.verifyEqual(size(offsets,1) - 1, numel(getappdata(fig,'results').pairs.offset));
            parameters = readcell(file,'Sheet','parameters');
            names = cellfun(@(x) char(string(x)), parameters(:,1), 'UniformOutput', false);
            testCase.verifySubstring(parameters{strcmp(names,'software version'),2}, 'Sphinctalyzer v');
            testCase.verifyEqual(parameters{strcmp(names,'source results'),2}, fullfile(folder,'Results_1.xlsx'));
            testCase.verifyEqual(parameters{strcmp(names,'removed peaks: A'),2}, removedFrame);
        end

        function plotExports(testCase)
            fig = openCorrelationAnalysis(synthetic(2), struct('title','plots', 'folder', testCase.Work));
            plots = findall(fig,'Type','axes');
            testCase.verifyNumElements(plots, 5);
            for ax = plots'
                testCase.verifyNumElements(ax.ContextMenu.Children, 3, 'Right-click menu with three exports');
            end
            ax = plots(arrayfun(@(a) contains(string(a.Title.String),'Auto-correlation'), plots));
            % image: PNG at a set size, and PDF
            correlationExportPlot(ax, 'image', fullfile(testCase.Work,'auto.png'), struct('resolution',100,'width',10,'height',6));
            image = imread(fullfile(testCase.Work,'auto.png'));
            testCase.verifyEqual(size(image,2), round(10/2.54*100), 'AbsTol', 10, 'Width from 10 cm at 100 dpi');
            correlationExportPlot(ax, 'image', fullfile(testCase.Work,'auto.pdf'));
            testCase.verifyTrue(isfile(fullfile(testCase.Work,'auto.pdf')));
            % new window with the same curves
            copy = correlationExportPlot(ax, 'window');
            testCase.verifyEqual(numel(findall(copy,'Type','line')), numel(findall(ax,'Type','line')));
            % .fig and CSV through the menu (dialogs stubbed)
            setappdata(groot,'testUiputfile',{'auto.fig', [testCase.Work filesep]});
            item = findobj(ax.ContextMenu.Children,'Text','Save .fig and Data (CSV)...');
            item.MenuSelectedFcn(item, []);
            testCase.verifyTrue(isfile(fullfile(testCase.Work,'auto.fig')));
            data = readtable(fullfile(testCase.Work,'auto.csv'));
            line = findobj(ax,'Type','line','DisplayName','A');
            testCase.verifyEqual(nnz(strcmp(data.series,'A')), numel(line.XData));
            % image through the menu
            setappdata(groot,'testUiputfile',{'auto2.png', [testCase.Work filesep]});
            setappdata(groot,'testInputdlg',{'150','','',''});
            item = findobj(ax.ContextMenu.Children,'Text','Export Image...');
            item.MenuSelectedFcn(item, []);
            testCase.verifyTrue(isfile(fullfile(testCase.Work,'auto2.png')));
            testCase.verifyEmpty(findall(0,'Type','figure','Name','Correlation Analysis'), 'No error dialog');
        end
    end
end

function press(fig, label)
button = findall(fig,'Type','uicontrol','Style','pushbutton','String',label);
button.Callback(button, []);
end

function closeDialog(name)
drawnow
hideAndDelete(findall(0,'Type','figure','Name',name));
end

function hideAndDelete(figures)
% hide windows before deleting them (see the development notes on the macOS freeze)
figures = figures(isvalid(figures));
set(figures,'Visible','off');
drawnow
delete(figures);
end

function series = synthetic(seed)
% velocity-like series: 49 values at 6 s, 40 s non-sinusoidal oscillation,
% B lagging A by 9 s (as in testCorrelationWindow)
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
