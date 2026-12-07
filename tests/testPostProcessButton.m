classdef testPostProcessButton < matlab.unittest.TestCase
    % The main window's Post Process button, in both workflows (with or
    % without opening the images first) and with both answers (YES writes
    % Results_1 again, NO opens the results as they are), on a results
    % folder moved since the analysis (parameters.mat is not rewritten).
    % Also checks that the movie is drawn only into its own, hidden figure,
    % even when another window becomes the current figure while it is
    % written.
    % uigetdir, uigetfile and questdlg are replaced by stubs (tests/stubs).

    properties (Constant)
        ImageName = 'sphintest_-2channlel-sub1.tif'
    end

    properties
        Repo
        Work      % temporary folder
        Images    % <Work>/moved images: the image and its Sphincdata folder
        Data      % <Images>/Sphincdata/Output_A/data_<image>
    end

    methods (TestMethodSetup)
        function setUp(testCase)
            import matlab.unittest.fixtures.PathFixture
            testCase.Repo = fullfile(fileparts(mfilename('fullpath')),'..');
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'src')));
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'bfmatlab')));
            testCase.applyFixture(PathFixture(fullfile(testCase.Repo,'tests','stubs')));
            tempFolder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.Work = tempFolder.Folder;
            testCase.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(testCase.Work));
            testCase.addTeardown(@() hideAndDelete(findall(0,'Type','figure')));
            testCase.addTeardown(@() setappdata(groot,'testUigetdir',[]));
            testCase.addTeardown(@() setappdata(groot,'testUigetfile',[]));
            testCase.addTeardown(@() setappdata(groot,'testQuestdlgAnswer',[]));
            % a results folder moved since the analysis, in the usual layout
            testCase.Images = fullfile(testCase.Work,'moved images');
            testCase.Data = fullfile(testCase.Images,'Sphincdata','Output_A',['data_' testCase.ImageName]);
            mkdir(fileparts(testCase.Data));
            copyfile(fullfile(testCase.Repo,'tests','fixtures','legacy_sub1'), testCase.Data);
            copyfile(fullfile(testCase.Repo,'test_datasets',testCase.ImageName), testCase.Images);
        end
    end

    methods (Test)
        function movieIsDrawnOnlyInItsOwnFigure(testCase)
            % a decoy window keeps becoming the current figure, as if clicked
            decoy = figure('Name','decoy');
            decoyAxes = axes('Parent',decoy);
            grab = timer('ExecutionMode','fixedSpacing','Period',0.02, ...
                'TimerFcn',@(~,~) set(groot,'CurrentFigure',decoy));
            testCase.addTeardown(@() delete(grab));
            start(grab);
            evalc('createNewMovie_post(testCase.Data, 1, 0)');   % movie window shown
            stop(grab);
            testCase.verifyEmpty(decoyAxes.Children, 'Nothing should be drawn into another window');
            testCase.verifyEmpty(findall(0,'Type','figure','-not','Name','decoy'), ...
                'The movie window and the progress bar should be closed');
            % the movie frames show the curves (channel 1 is red)
            movie = VideoReader(fullfile(testCase.Data,'sphincRedo',[testCase.ImageName '_scan_movietalyzerResults_1.avi']));
            frame = double(read(movie, 2));
            red = frame(:,:,1) > 200 & frame(:,:,2) < 60 & frame(:,:,3) < 60;
            testCase.verifyGreaterThan(nnz(red), 500, 'The movie frames should show the plotted curves');
        end

        function movieWindowShownWithProgressBar(testCase)
            % windows seen while the movie is written: the movie figure has no
            % name, the progress bar is called "Writing Movie". The movie is
            % drawn in a shown window with either setting (a hidden one is
            % drawn at double resolution on some displays, with smaller text)
            testCase.addTeardown(@() setappdata(groot,'testSeenWindows',[]));
            movieFile = fullfile(testCase.Data,'sphincRedo',[testCase.ImageName '_scan_movietalyzerResults_1.avi']);
            for runInBackground = [1 0]
                setappdata(groot,'testSeenWindows',{});
                watch = timer('ExecutionMode','fixedSpacing','Period',0.02, ...
                    'TimerFcn',@(~,~) recordVisibleWindows());
                start(watch);
                evalc('createNewMovie_post(testCase.Data, 1, runInBackground)');
                stop(watch); delete(watch);
                seen = getappdata(groot,'testSeenWindows');
                testCase.verifyTrue(any(strcmp(seen,'')), 'The movie window should be shown');
                testCase.verifyTrue(any(strcmp(seen,'Writing Movie')), 'A progress bar should be shown');
                testCase.verifyEmpty(findall(0,'Type','figure'), 'No window should be left open');
                movie = VideoReader(movieFile);
                testCase.verifyEqual([movie.Width movie.Height], [1000 500]);
            end
        end

        function resultsWindowMinimizedWhileWriting(testCase)
            evalc('createNewMovie_post(testCase.Data)');
            testCase.openMainWindow();
            testCase.postProcess('NO');
            results = findall(0,'Type','figure','Name','Sphinctalyzer: Results');
            testCase.assertNotEmpty(results);
            testCase.addTeardown(@() setappdata(groot,'testWindowStates',[]));
            setappdata(groot,'testWindowStates',{});
            watch = timer('ExecutionMode','fixedSpacing','Period',0.02, 'TimerFcn',@(~,~) ...
                setappdata(groot,'testWindowStates',[getappdata(groot,'testWindowStates'), {results.WindowState}]));
            start(watch);
            press('Write One');
            press('Create New');
            stop(watch); delete(watch);
            testCase.verifyTrue(any(strcmp(getappdata(groot,'testWindowStates'),'minimized')), ...
                'The Results window should be minimized while the movie is written');
            testCase.verifyEqual(results.WindowState, 'normal', 'The Results window should be restored');
            testCase.verifyTrue(isfile(fullfile(testCase.Data,'sphincRedo','Results_2.xlsx')));
        end

        function resultsWindowStartsWithMainWindowSetting(testCase)
            evalc('createNewMovie_post(testCase.Data)');
            testCase.openMainWindow();
            mainBox = findall(0,'Type','uicontrol','Style','checkbox','String','Run in the background');
            testCase.verifyEqual(mainBox.Value, 1, 'Run in the background is on by default');
            testCase.verifyEqual(mainBox.Enable, 'on', 'It is enabled from the start');
            mainBox.Value = 0;
            testCase.postProcess('NO');
            boxes = findall(0,'Type','uicontrol','Style','checkbox','String','Run in the background');
            resultsBox = boxes(arrayfun(@(b) ~strcmp(ancestor(b,'figure').Tag,'mainGUI'), boxes));
            testCase.assertNumElements(resultsBox, 1);
            testCase.verifyEqual(resultsBox.Value, 0, 'The Results window starts with the main window setting');
        end

        function postProcessWithoutImagesOpensResults(testCase)
            testCase.openMainWindow();
            testCase.postProcess('YES');
            testCase.verifyTrue(isfile(fullfile(testCase.Data,'sphincRedo','Results_1.xlsx')));
            testCase.verifyResultsWindowOpenWithoutError();
        end

        function postProcessAfterOpeningImages(testCase)
            testCase.openMainWindow();
            setappdata(groot,'testUigetfile',{testCase.ImageName, [testCase.Images filesep]});
            press('Open Image(s)');
            testCase.assertEmpty(findall(0,'Type','figure','Name','Open Images'), 'The test image should open');
            testCase.postProcess('YES');
            testCase.verifyTrue(isfile(fullfile(testCase.Data,'sphincRedo','Results_1.xlsx')));
            testCase.verifyResultsWindowOpenWithoutError();
            mainWindow = findall(0,'Type','figure','Tag','mainGUI');
            testCase.verifyEmpty(findall(mainWindow,'Type','line'), 'Nothing should be drawn into the analysis window');
        end

        function postProcessNoKeepsResults(testCase)
            evalc('createNewMovie_post(testCase.Data)');
            resultsFile = fullfile(testCase.Data,'sphincRedo','Results_1.xlsx');
            before = dir(resultsFile).datenum;
            pause(1.1)   % file times have one-second resolution
            testCase.openMainWindow();
            testCase.postProcess('NO');
            testCase.verifyEqual(dir(resultsFile).datenum, before, 'Results_1.xlsx should not be written');
            testCase.verifyResultsWindowOpenWithoutError();
        end

        function postProcessNoWithoutResultsShowsHint(testCase)
            % no Results_1.xlsx (the fixture has none)
            evalc('createNewMovie_post(testCase.Data)');
            resultsFile = fullfile(testCase.Data,'sphincRedo','Results_1.xlsx');
            delete(resultsFile);
            testCase.openMainWindow();
            testCase.postProcess('NO');
            message = testCase.dialogText('Results');
            testCase.verifySubstring(message, 'No valid Results_1.xlsx');
            testCase.verifySubstring(message, 'missing');
            testCase.verifySubstring(message, 'movie exists');
            testCase.verifySubstring(message, 'answer YES');
            testCase.verifyResultsWindowOpenWithoutError();
            % a Results_1.xlsx that cannot be read
            hideAndDelete(findall(0,'Type','figure','-not','Tag','mainGUI'));
            writelines("not a spreadsheet", resultsFile);
            testCase.postProcess('NO');
            message = testCase.dialogText('Results');
            testCase.verifySubstring(message, 'No valid Results_1.xlsx');
            testCase.verifySubstring(message, 'could not be read');
            testCase.verifyResultsWindowOpenWithoutError();
        end

        function postProcessOutsideSphincdataShowsError(testCase)
            outside = fullfile(testCase.Work,'elsewhere','Output_B');
            mkdir(outside);
            copyfile(fileparts(testCase.Data), outside);
            testCase.openMainWindow();
            setappdata(groot,'testUigetdir', outside);
            setappdata(groot,'testQuestdlgAnswer','YES');
            press('Post Process');
            message = testCase.dialogText('Post-Process');
            testCase.verifySubstring(message, 'not inside a Sphincdata folder');
            testCase.verifyEmpty(findall(0,'Type','figure','Name','Sphinctalyzer: Results'));
            testCase.verifyFalse(isfile(fullfile(outside,['data_' testCase.ImageName],'sphincRedo','Results_1.xlsx')), ...
                'No movie should be written');
        end
    end

    methods
        function openMainWindow(~)
            evalc('sphinctalyzerInitializerGUI');
        end

        function postProcess(testCase, answer)
            % Post Process on the Output folder of the moved results
            setappdata(groot,'testUigetdir', fileparts(testCase.Data));
            setappdata(groot,'testQuestdlgAnswer', answer);
            evalc('press(''Post Process'')');
            drawnow
        end

        function verifyResultsWindowOpenWithoutError(testCase)
            testCase.verifyNotEmpty(findall(0,'Type','figure','Name','Sphinctalyzer: Results'), ...
                'The results window should open');
            errors = findall(0,'Type','figure','Name','Post-Process');
            testCase.verifyEmpty(errors, sprintf('Unexpected error: %s', ...
                strjoin(string(get(findall(errors,'Type','text'),'String')), ' ')));
        end

        function text = dialogText(testCase, name)
            drawnow
            dialog = findall(0,'Type','figure','Name',name);
            testCase.assertNotEmpty(dialog, sprintf('No "%s" dialog was shown', name));
            text = strjoin(string(get(findall(dialog(1),'Type','text'),'String')), ' ');
            hideAndDelete(dialog);
        end
    end
end

function press(label)
% press a button of the main window through its callback
button = findall(0,'Type','uicontrol','String',label);
callback = button(1).Callback;
if iscell(callback)
    callback{1}(button(1), [], callback{2:end});
else
    callback(button(1), []);
end
end

function hideAndDelete(figures)
% hide windows before deleting them: deleting a visible window can deadlock
% MATLAB on macOS when the system handles a focus change at the same moment
figures = figures(isvalid(figures));
set(figures,'Visible','off');
drawnow
delete(figures);
end

function recordVisibleWindows()
% add the names of the visible windows to getappdata(groot,'testSeenWindows')
windows = findall(0,'Type','figure','Visible','on');
if isempty(windows), return; end
names = cellstr(get(windows,'Name'));
setappdata(groot,'testSeenWindows',[getappdata(groot,'testSeenWindows'), names(:)']);
end
