function SphinctalyzerMoviePlotterMulti(ParentFolderPath, ...
    channelColors,axesNames,darkBackgroundFlag,secondsPerFrame,normalization,legendLocation, micronsPerPixel, ...
    xMinStepMax, ...
    yMinStepMax, ...
    num, ...
    imageFileName,...
    velocityStartStop,...
    moreOptions)

defaultPeakSearchingRadius = getDefaultPeakSearchingRadius();
if nargin == 13
    if size(velocityStartStop,1) == 1
        advancedOptions.velocityStartStop = repmat(velocityStartStop,3,1);
    end
    advancedOptions.peakSearchingRadius = defaultPeakSearchingRadius;
    advancedOptions.closingCheckpoint = 0.75;
    advancedOptions.runInBackgoundFlag = 0;
elseif nargin == 14
    advancedOptions = moreOptions;
    fieldsAll = fieldnames(advancedOptions);
    if isempty(find(strcmp(fieldsAll,'runInBackgroundFlag')))
        advancedOptions.runInBackgroundFlag = 0;  % default is don't run in the background, unless it is explicily set.
    end
end
if ~exist('advancedOptions','var') || ~isfield(advancedOptions,'closingCheckBasis')
    advancedOptions.closingCheckBasis = 'position';  % 'position' (peak location) or 'area' (ring area)
end
advancedOptions.closingCheckBasis = closingCheckBasisOption(advancedOptions.closingCheckBasis);
if ~isfield(advancedOptions,'movieFontSize') || isempty(advancedOptions.movieFontSize)
    advancedOptions.movieFontSize = getDefaultMovieFontSize();  % font size of the movie figure (see movieFontSize)
end
    if nargin == 0
        guiInput = 0;
        channelColors = 0;
        axesNames = 0;
        darkBackgroundFlag = 0;
        secondsPerFrame = 0;
        normalization = 0;
        legendLocation = 'NorthWest';
        micronsPerPixel = 1; %if 1, will display x axis in pixels.  All other values convert to microns
        xMinStepMax = 0;
        yMinStepMax = 0;
        num = 0;
        imageFileName = 0;
        obj.velocityStartStop = [1 2];
    else 
        guiInput = 1;
    end
    
    validnames=dir(fullfile([pwd,'/poi_library'], '*.jar'));
    for i=1:size(validnames,1)
        javaaddpath(fullfile([pwd,'/poi_library'],validnames(i).name));
    end
    h='Yes';
   % i=2;
    path={};
    if guiInput == 0
        path{1}=uigetdir;
    elseif guiInput == 1
        path{1}=ParentFolderPath;
        % without a results file nothing would be written, without any error
        resultsFiles = dir(fullfile(ParentFolderPath,'sphincRedo','*sphinc*.mat'));
        resultsFiles(strncmp({resultsFiles.name}, '._', 2)) = [];
        if isempty(resultsFiles)
            error('No analysis results (sphincRedo/sphinctalyzerResults.mat) were found in %s', ParentFolderPath)
        end
    end
    for i=1:length(path)
        OutlinerFolderLoader(path{i}, ...
            channelColors,axesNames,darkBackgroundFlag,guiInput,secondsPerFrame,normalization,legendLocation, micronsPerPixel, ...
            xMinStepMax, ...
            yMinStepMax, ...
            num, ...
            imageFileName,...
            velocityStartStop,...
            advancedOptions);
    end
end


function LineNo=OutlinerFolderLoader(path, ...
    channelColors,axesNames,darkBackgroundFlag,guiInput,secondsPerFrame,normalization,legendLocation, micronsPerPixel, ...
    xMinStepMax, ...
    yMinStepMax, ...
    num, ...
    imageFileName,...
    velocityStartStop,...
    advancedOptions)

%Run Program on any applicable files in path
if ~isempty(findstr(path, 'sphincRedo'))
validnames=dir(fullfile(path, '*.mat'));
validnames(strncmp({validnames.name}, '._', 2)) = [];  %remove macOS "._" metadata files (e.g. on FAT/exFAT drives)
    LineNo=2;
    for i=1:size(validnames,1)
        CurrentName=validnames(i).name;
        if ~isempty(findstr(CurrentName,'sphinc'))
            LineNo=SphinctalyzerMP(validnames(i).name,path,LineNo, ...
                channelColors,axesNames,darkBackgroundFlag,guiInput,secondsPerFrame,normalization,legendLocation, micronsPerPixel, ...
                xMinStepMax, ...
                yMinStepMax, ...
                num, ...
                imageFileName,...
                velocityStartStop,...
                advancedOptions);
        end
    end
end
%check for subdirectories
allnames=dir(path);
allnames(~[allnames.isdir]) = [];  %remove non-directories
tf = ismember( {allnames.name}, {'.', '..'}) | strncmp({allnames.name}, '._', 2);
allnames(tf) = [];  %remove current and parent directory, and macOS "._" entries.
for i=1:size(allnames,1)
    OutlinerFolderLoader(fullfile(path,allnames(i).name), ...
        channelColors,axesNames,darkBackgroundFlag,guiInput,secondsPerFrame,normalization,legendLocation, micronsPerPixel, ...
        xMinStepMax, ...
        yMinStepMax, ...
        num, ...
        imageFileName,...
        velocityStartStop,...
        advancedOptions);
end
end

function LineNo=SphinctalyzerMP(filename,path,LineNo, ...
    channelColors,axesNames,darkBackgroundFlag,guiInput,secondsPerFrame,normalization,legendLocation, micronsPerPixel, ...
    xMinStepMax, ...
    yMinStepMax, ...
    num, ...
    imageFileName,...
    velocityStartStop,...
    advancedOptions)
frmrate=2; %this is the framerate in frames/second
PreWoundFrame=1;  %Choose 1 to use a pre-wound frame for background removal, 2 for best guess.
normalizationframe= 1; %if choosing to use pre-wound frame for normalization, select frame
InterpolationFrames = 1; %1 for uninterpolated, larger integers for smoother output

SpecifyRange=0; %0 to use full scanned range, 1 to use range from next line
CropRange=3:5; %Format is first frame:last frame.  Frames not scanned in loaded data will not be used.

TimeZeroFrame=1; %This frame will be used as timepoint zero
TimeUnit='seconds'; %This string will be used as the time label

SelectChannels=0; %0 to use all channels, 1 to use only select channels
ChannelsOn=[ 1 2 ]; %Channels listed will be used

if guiInput == 1
    xMinStepMax = positiveXMinStepMax(xMinStepMax); % x axis is the positive distance from wound center
    if micronsPerPixel == 1
        xmin = xMinStepMax(1);
        xstep = xMinStepMax(2);
        xmax = xMinStepMax(3);
    else
        xmin = round(xMinStepMax(1) / micronsPerPixel);
        xmax = round(xMinStepMax(3) / micronsPerPixel);
    end
    ColorMat = channelColors;
    yAxisTitle = axesNames{2};
    xAxisTitle = axesNames{1};
    TimePerFrame = secondsPerFrame; %This is the time between frames during imaging (second/frame)
else
    xmin=0; % minimum x axis (distance from wound center), in pixels
    xmax=150;% maximum x axis (distance from wound center), in pixels
    ColorMat={[1 0 0],[0 .6 0],[0 0 1]}; %These are the color strings for each channel
    yAxisTitle = getDefaultYAxisTitle();
    if micronsPerPixel == 1
        xAxisTitle = 'Distance (pixels) from wound center';
    else
        xAxisTitle = 'Position (Microns) relative to wound center';
    end
    TimePerFrame = 10; %This is the time between frames during imaging (second/frame)
    normalization=1;  %Choose 1 for each color normalized to itself, 2 for percent change, 3 for no normalization, 4 for all frames norm to 100%
    switch normalization
        case 1
            yAxisTitle = getDefaultYAxisTitle();
        case 2
            yAxisTitle = 'Fold over Background';
        case 3
            yAxisTitle = 'Fluorescence Value';
        case 4
            yAxisTitle = getDefaultYAxisTitle();
    end
end
TypeString='Smooth'; %'Mean' 'Median' or 'Smooth'

matResults = load([path,'/',filename],'SphinctalyzerOutputs','InputCells');
SphinctalyzerOutputs = matResults.SphinctalyzerOutputs;
InputCells =  matResults.InputCells;

Range=find([SphinctalyzerOutputs.InRange]==1)';
if SpecifyRange==1
    Range=Range(ismember(Range, CropRange));
end
if SelectChannels==0
       ChannelStrings=InputCells(:,1);
else
    try
        ChannelStrings=InputCells(ChannelsOn,1);
    catch exception
        ChannelStrings=InputCells(:,1);
        display('Selected Channels do not exist, plotting all channels')
    end
end
InterpolationX=InterpolationFrames;
%% Normalization Calculation
if normalization == 1;
    ylims=[-.1,1.1];
    yticks=[0:.2:1];
    ystring=yAxisTitle;
    if PreWoundFrame == 1;
        for i=1:size(ChannelStrings,1)
            IntensityVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
            XVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=max(IntensityVals(XVals<=30&XVals>=-30));
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=mean(mean(double(SphinctalyzerOutputs(normalizationframe).(matlab.lang.makeValidName([ChannelStrings{i},'Data'])))));
        end
    elseif PreWoundFrame == 2;
        for i=1:size(ChannelStrings,1)
            IntensityVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
            XVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=max(IntensityVals(XVals<=30&XVals>=-30));
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=median(IntensityVals);
        end
    end
elseif normalization == 2;
    ylims=[-1 6];
    yticks=[0:1:5];
    ystring=yAxisTitle;
    if PreWoundFrame == 1;
        for i=1:size(ChannelStrings,1)
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=mean(mean(double(SphinctalyzerOutputs(normalizationframe).(matlab.lang.makeValidName([ChannelStrings{i},'Data'])))));
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=2*FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']));
        end
        
    elseif PreWoundFrame == 2;
        for i=1:size(ChannelStrings,1)
            IntensityVals=SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']));
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=median(IntensityVals);
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=2*FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']));
        end
    end
elseif normalization == 3;
    for i=1:size(ChannelStrings,1)
        FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=0;
        FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=1;
    end
    
    ylims=[0 4100];
    yticks=[0:500:4000];
    ystring=yAxisTitle;
elseif normalization == 4
    ylims=[-.1,1.1];
    yticks=[0:.2:1];
    ystring=yAxisTitle;
    if PreWoundFrame == 1;
        for i=1:size(ChannelStrings,1)
            for j=min(Range):max(Range)
                IntensityVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
                XVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
                Max=max(IntensityVals(XVals<=30&XVals>=-30));
                Med=median(median(double([SphinctalyzerOutputs(normalizationframe).(matlab.lang.makeValidName([ChannelStrings{i},'Data']))])));
                [SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))]=(IntensityVals-Med)/(Max-Med)
            end
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=1;
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=0;
        end
    elseif PreWoundFrame == 2;
        for i=1:size(ChannelStrings,1)
            for j=min(Range):max(Range)
                IntensityVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
                XVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
                Max=max(IntensityVals(XVals<=30&XVals>=-30));
                Med=median(median(double(SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'Data'])))));
                [SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))]=(IntensityVals-Med)/(Max-Med)
            end
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=1;
            FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=0;
        end
    end
end

%% Centroid Calculation
if strcmp(SphinctalyzerOutputs(1).RefChannel{:},'Self')
    for i=1:size(ChannelStrings,1)
        VariableNames(i).CentroidOutline={SphinctalyzerOutputs.(matlab.lang.makeValidName([ChannelStrings{i,:},'Outline']))};
    end
    centroids=CentroidfromOutline(VariableNames.CentroidOutline);
    for i = min(Range):max(Range)
        for j = 1:size(ChannelStrings,1)
        Shifts(i).(matlab.lang.makeValidName([ChannelStrings{j},'Shifts']))=OutlineDistfromCentroid(centroids(i,:), {SphinctalyzerOutputs(i).(matlab.lang.makeValidName([ChannelStrings{j},'Outline']))});
        end
    end
else
    centroids=CentroidfromOutline({SphinctalyzerOutputs.(matlab.lang.makeValidName([SphinctalyzerOutputs(1).RefChannel{:}, 'Outline']))}) ;
        for i = min(Range):max(Range)
        for j = 1:size(ChannelStrings,1)
        Shifts(i).(matlab.lang.makeValidName([ChannelStrings{j},'Shifts']))=OutlineDistfromCentroid(centroids(i,:), {SphinctalyzerOutputs(i).(matlab.lang.makeValidName([SphinctalyzerOutputs(1).RefChannel{:},'Outline']))});
        end
    end
end

%% Iteration over data
xprime=[-350:1:350];
yprime=Range;
[xprimegrid,yprimegrid]=meshgrid(xprime,yprime);
x=[xmin:(1/InterpolationX):xmax];
y=[min(Range):1/InterpolationFrames:max(Range)];
[X2,Y2]=meshgrid(xprime,y);
[Xr,Yr]=meshgrid(x,y);
%initialize the peak parameters
channelsNo = size(ChannelStrings,1);
frameInrangeMax = max(Range); %length(min(Range):max(Range)); %maximum frame in range
Peaks=nan(channelsNo,frameInrangeMax);
Halfwidths=nan(channelsNo,frameInrangeMax);
AUCs=nan(channelsNo,frameInrangeMax);
PeakLocs=nan(channelsNo,frameInrangeMax);
RingAreas=nan(channelsNo,frameInrangeMax); % area enclosed by the circle scan contour at the peak
searchingRadiusInMicron = advancedOptions.peakSearchingRadius; 
%convert to pixels
searchingRadiusInPixels = round(searchingRadiusInMicron/micronsPerPixel);

for i=1:size(ChannelStrings,1)
    zprimegrid=NaN(size(xprimegrid));
    for j=min(Range):max(Range)
        XVals=double(SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances'])));
        Intensities=(SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))-FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med'])))/(FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))-FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med'])));
        try
            [PeakIntensity,HalfWidth, PeakAUC, PeakLocation]=IntensityIntegrator(Intensities, XVals,searchingRadiusInPixels);

        Peaks(i,j)=PeakIntensity;
        Halfwidths(i,j)=HalfWidth*micronsPerPixel;
        AUCs(i,j)=PeakAUC*micronsPerPixel;
      %  if strcmp(SphinctalyzerOutputs(1).RefChannel{:},'Self')
        PeakLocs(i,j)=(Shifts(j).(matlab.lang.makeValidName([ChannelStrings{i},'Shifts']))-PeakLocation)*micronsPerPixel; % positive distance from wound center
       % else
       % end
        % use the outline the circle scan was made on
        if strcmp(SphinctalyzerOutputs(1).RefChannel{:},'Self')
            scanOutline = SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'Outline']));
        else
            scanOutline = SphinctalyzerOutputs(j).(matlab.lang.makeValidName([SphinctalyzerOutputs(1).RefChannel{:},'Outline']));
        end
        RingAreas(i,j)=RingAreaFromOutline(scanOutline, PeakLocation)*micronsPerPixel^2;

        catch peakError
            fprintf("peak location calculation error: %s \n", peakError.message)
            Peaks(i,j) = nan;
            PeakLocs(i,j) = nan;
            Halfwidths(i,j) = nan;
            AUCs(i,j) = nan;
            PeakLocs(i,j) = nan;
            RingAreas(i,j) = nan;
            fprintf('peak location, half width, AUCs, ring area are set to NaN for frame %d of Channel %d \n', j,i)
        end
        zprimegrid(j-min(Range)+1, :)=interp1(XVals,Intensities,xprime);
    end
    Z2r=interp2(xprimegrid,yprimegrid,zprimegrid, X2,Y2);
    Zr=zeros(size(Xr));
    ShiftInterp=interp1(Range,[Shifts.(matlab.lang.makeValidName([ChannelStrings{i},'Shifts']))],y);
    for k=1:length(y)
        XVals=xprime-ShiftInterp(k);
        Intensities=Z2r(k,:);
        Zr(k, :)=interp1(XVals,Intensities,-x); % x is the distance from wound center, XVals is negative outward
    end
    % if normalization is 2 (Fold over background), add 1 to the output 
    if normalization == 2
        IntensityOut.(matlab.lang.makeValidName(ChannelStrings{i}))=Zr+1;
    else
        IntensityOut.(matlab.lang.makeValidName(ChannelStrings{i}))=Zr;
    end
end
savepath=[path,'/'];
savename=strrep(filename,'sphinc','Scan movie');
savename = savename(1:end-4);
%% ADD NUMBER TO NAME
if guiInput == 1
    savename=strrep(filename,'sphinc',strcat(imageFileName,'_scan_movie'));
    savename = savename(1:end-4);
    savename = strcat(savename, '_',num2str(num));
    %add corresponding excel file name
    excelSavename = strcat('Results','_',num2str(num),'.xlsx');
else
    excelSavename = 'Results_1.xlsx';
end

if exist(fullfile(savepath, excelSavename),'file')
    delete(fullfile(savepath, excelSavename))
    fprintf('Deleted previous results file: %s \n', fullfile(savepath, excelSavename))
end
writerObj = VideoWriter(fullfile(savepath,strcat([savename,'.avi'])));
set(writerObj,'FrameRate',frmrate*InterpolationFrames);
open(writerObj);
% the movie figure is hidden when running in the background; a progress
% bar shows how far the movie is
% created at the movie size, so every frame has the same size (a size set
% later is applied with a delay, and the first frame could be smaller)
if advancedOptions.runInBackgroundFlag == 1
    gcf1 = figure('Visible','off','Units','pixels','Position',[1 1 1000 500]);
else
    gcf1 = figure('Units','pixels','Position',[1 1 1000 500]);
end
nFrames = size(Zr,1);
progressName = strrep(excelSavename,'.xlsx','');
fprintf('Writing movie %s (%d frames) \n', [savename '.avi'], nFrames);
progress = waitbar(0, sprintf('%s: frame 0 of %d', progressName, nFrames), 'Name', 'Writing Movie');
closeProgress = onCleanup(@() hideAndDelete(progress));
drawnow
% draw only into this figure's own axes: another window can become the
% current figure while the frames are written (a click, a closing dialog)
ax = axes('Parent',gcf1);
for i= 1:size(Zr,1)
    if isvalid(progress)
        waitbar(i/nFrames, progress, sprintf('%s: frame %d of %d', progressName, i, nFrames));
    end
    hold(ax,'off')
    for j = 1:size(ChannelStrings,1)
    plot(ax, x, IntensityOut.(matlab.lang.makeValidName(ChannelStrings{j}))(i,:), 'Color', ColorMat{j}, 'LineWidth', 4)
    hold(ax,'on')
    end
    set(gcf1,'Position',[1 1 1000 500]);
    fontPoints = movieFontSize(advancedOptions.movieFontSize, gcf1); % same fraction of the figure on every computer
    if guiInput == 1
        xlim(ax,[xmin, xmax])
        ylim(ax,[yMinStepMax(1),yMinStepMax(3)])
        set(ax,'YTick',yMinStepMax(1):yMinStepMax(2):yMinStepMax(3))
        set(ax,'XTick',xmin:round(xMinStepMax(2)/micronsPerPixel):xmax)
        set(ax,'XTickLabel',xMinStepMax(1):xMinStepMax(2):xMinStepMax(3))
        set(ax,'XDir','reverse') % keep wound center (0) on the right, as in previous versions
        set(ax,'FontSize',fontPoints)
        set(ax,'FontName','Arial','FontWeight','bold')
        xlabel(ax,sprintf('%s \nTime = %.1f %s', xAxisTitle,(((min(Range)-TimeZeroFrame)+(i-1)/InterpolationFrames)*TimePerFrame),TimeUnit))
    else
        xlim(ax,[xmin xmax]);
        set(ax,'XDir','reverse') % keep wound center (0) on the right, as in previous versions
        ylim(ax,ylims);
        set(ax,'YTick',yticks)
        set(ax,'YTickLabel',yticks)
        set(ax,'FontSize',fontPoints)
        set(ax,'FontName','Arial','FontWeight','bold')
        xlabel(ax,sprintf('%s \nTime = %.1f %s', xAxisTitle,(((min(Range)-TimeZeroFrame)+(i-1)/InterpolationFrames)*TimePerFrame),TimeUnit))
        if micronsPerPixel ~= 1
            set(ax,'XTickLabel',LabelConverter((cellfun(@str2num, get(ax,'XTickLabel')).*micronsPerPixel)))
        end
    end
    lgd = legend(ax,ChannelStrings,'Location',legendLocation,'FontSize',fontPoints,'FontName','Arial');
    set(gcf1, 'Color', 'w')
    set(ax, 'Color', 'w')
    ylabel(ax,ystring)
    if guiInput == 1
        if darkBackgroundFlag == 1
            set(gcf1, 'Color', 'k')
            set(ax, 'Color', 'k')
            set(ax, 'XColor', [1 1 1])
            set(ax, 'YColor', [1 1 1])
            lgd.Color = [0 0 0];
            lgd.TextColor = [1 1 1];
        end
    end
    
    %annotation(gcf,'textbox',...
    %[0.789 .826 .1125 .088],...
    %'String',{'Wound'},...
    %'FitBoxToText','off','FontName','Arial','FontSize',24,'HorizontalAlignment','Center','BackgroundColor',[1 1 1]);
    pause(.01)
    frame=getframe(gcf1);
    % every frame at the movie size (1000x500): a hidden figure, or a high
    % resolution display, can capture it at a multiple of that size
    if ~isequal(size(frame.cdata,[1 2]), [500 1000])
        frame.cdata = imresize(frame.cdata, [500 1000]);
    end
    writeVideo(writerObj,frame);
end
%MovieWriter
close(writerObj);
% movefile([savename,'.avi'],savepath);
% hidden before it is deleted: deleting a visible figure can deadlock MATLAB
% on macOS when the system handles a window focus change at the same moment
hideAndDelete(gcf1)
if isvalid(progress)
    waitbar(1, progress, sprintf('Saving %s...', excelSavename));
end
fprintf('Saving %s \n', excelSavename);
%save parameters to the excel file
parameters_post = cell(18,4); % add searchingRadius, closingCheckpoint, channelNames, closingCheckBasis and movieFontSize
parameters_post{1,1} = 'Channel Colors';
nColors = length(channelColors);
for i = 1:nColors
    parameters_post{1,i+1} = mat2str(channelColors{i});
end
parameters_post{2,1} = 'Axes Names'; 
nAxesNames = length(axesNames);
for i = 1:nAxesNames
    parameters_post{2,i+1} = axesNames{i};
end
parameters_post{3,1} = 'DarkBackgroundFlag'; parameters_post{3,2} = darkBackgroundFlag;
parameters_post{4,1} = 'SecondsPerFrame'; parameters_post{4,2} = secondsPerFrame;
parameters_post{5,1} = 'Normalization'; parameters_post{5,2} = normalization;
parameters_post{6,1} = 'Legend Location'; parameters_post{6,2} = legendLocation;
parameters_post{7,1} = 'MicronsPerPixel'; parameters_post{7,2} = micronsPerPixel;
parameters_post{8,1} = 'xMinStepMax'; parameters_post{8,2} = mat2str(xMinStepMax);
parameters_post{9,1} = 'yMinStepMax'; parameters_post{9,2} = mat2str(yMinStepMax);
parameters_post{10,1} = 'File Index'; parameters_post{10,2} = num; 
parameters_post{11,1} = 'Image Filename'; parameters_post{11,2} = imageFileName;
parameters_post{12,1} = 'Results Folder'; parameters_post{12,2} = savepath;

parameters_post{13,1} = 'velocityStartStop';
velocityStartStop_load = advancedOptions.velocityStartStop;
if size(velocityStartStop_load,1) == 1
    parameters_post{13,2} = mat2str(velocityStartStop_load);
elseif size(velocityStartStop_load,1) > 1
    for iC = 1: size(velocityStartStop_load,1)
        parameters_post{13,1+iC} = mat2str(velocityStartStop_load(iC,:));
    end
else
    parameters_post{13,2} = num2str([1 2]);
end
parameters_post{14,1} = 'peak searching radius';parameters_post{14,2} = advancedOptions.peakSearchingRadius;
parameters_post{15,1} = 'closing check point';parameters_post{15,2} = mat2str(advancedOptions.closingCheckpoint);
parameters_post{16,1} = 'channelNames';
for i = 1:size(ChannelStrings,1)
    parameters_post{16,i+1} = ChannelStrings{i};
end
parameters_post{17,1} = 'closing check basis';parameters_post{17,2} = advancedOptions.closingCheckBasis;
parameters_post{18,1} = 'movie font size';parameters_post{18,2} = advancedOptions.movieFontSize;
writecell(parameters_post,[savepath, excelSavename],'Sheet','parameters','Range','A1');

%% add a sheet of "Closing Velocity and Location" 
% calculate wound closing velocity
% peakLocations = xlsSheets{2};
peakLocations = PeakLocs;
timePerFrame = secondsPerFrame;
% closing_checkpoint_values = [2/3 1/2 1/3];   % 2/3 closing
% closing_checkpoint_strings = {'2/3' '1/2' '1/3'};
closing_checkpoint_values = advancedOptions.closingCheckpoint;
closing_checkpoint_strings = cell(size(closing_checkpoint_values,2),1);
% closing check based on the peak location (default) or on the ring area
if strcmp(advancedOptions.closingCheckBasis,'area')
    checkpointMeasure = RingAreas;
    checkpointUnit = 'um^2';
    checkpointLabelSuffix = ' (area)';
    checkpointBasisName = 'ring area';
else
    checkpointMeasure = peakLocations;
    checkpointUnit = 'um';
    checkpointLabelSuffix = ' (position)';
    checkpointBasisName = 'peak position';
end
fraction_checkpoint_strings = cell(size(closing_checkpoint_values,2),1);
for iCP = 1:size(closing_checkpoint_values,2)
    closing_checkpoint_strings{iCP,1} = sprintf('frame at %3.1f%% open%s',closing_checkpoint_values(1,iCP)*100,checkpointLabelSuffix);
    fraction_checkpoint_strings{iCP,1} = sprintf('actual open fraction at %3.1f%% frame%s',closing_checkpoint_values(1,iCP)*100,checkpointLabelSuffix);
end

nChannels = size(InputCells,1);
nCheckpoints = size(closing_checkpoint_values,2);
% rows: velocity start, end, closing velocity, checkpoint frames, then the
% actual open fraction at each checkpoint frame
closingVelocityLocation_value = nan(3+2*nCheckpoints,nChannels);
closingVelocityLocation_label = [{'Velocity start frame';...
    'Velocity end frame';...
    'Closing velocity (um/second)'};closing_checkpoint_strings;fraction_checkpoint_strings];


% add the options of using different velocity Start and Stop points
try
    velocityStartStop_channel = advancedOptions.velocityStartStop;
    fprintf('Current velocity start and stop frames are used. \n')
catch
    if nChannels>1 & size(velocityStartStop,1)==1
        velocityStartStop_channel = repmat(velocityStartStop,nChannels,1);
        advancedOptions.velocityStartStop = velocityStartStop_channel;
        fprintf('Previous saved velocity start and stop frames are used. \n')
    else
        error('Velocity start and end frames are not set correctly. \n')
    end
end

for b = 1:nChannels
    velocityStart = velocityStartStop_channel(b,1);
    velocityEnd = velocityStartStop_channel(b,2);
    closingVelocityLocation_value(1,b) = velocityStart;
    closingVelocityLocation_value(2,b) = velocityEnd;
    % peak locations are positive distances that shrink as the wound closes, so closing velocity is (start - end)
    if velocityStart >= 1 && velocityEnd > velocityStart && velocityEnd <= size(peakLocations,2)
        woundClosingVelocity = ((peakLocations(b, velocityStart) - peakLocations(b, velocityEnd)) /((velocityEnd - velocityStart) * timePerFrame)); %* obj.micronsPerPixel;
    else
        woundClosingVelocity = nan;
        fprintf('Channel %d: velocity range [%d %d] is not valid, closing velocity is not calculated \n', b, velocityStart, velocityEnd)
    end
    closingVelocityLocation_value(3,b) = woundClosingVelocity;
end
% calculate the nearest frame index corresponding to 2/3, 1/2, 1/3
% of the peak location (or ring area) at velocity start; each channel is
% searched separately so a problem in one channel does not affect the others
fprintf('Closing check based on the %s (%s) \n', checkpointBasisName, checkpointUnit)
for b = 1:nChannels
    try
        [checkpointFrames, checkpointStatus, actualFractions] = closingCheckpointFrames(checkpointMeasure(b,:), ...
            velocityStartStop_channel(b,1), velocityStartStop_channel(b,2), closing_checkpoint_values);
        if ~isempty(checkpointStatus)
            fprintf('Channel %d: closing checkpoints are not calculated, %s \n', b, checkpointStatus)
            continue
        end
        for cp = 1:numel(checkpointFrames)
            if isnan(checkpointFrames(cp))
                fprintf('Channel %d: no frame found near the %s (%3.2f %s) \n', ...
                    b, closing_checkpoint_strings{cp}, closing_checkpoint_values(cp)*checkpointMeasure(b,velocityStartStop_channel(b,1)), checkpointUnit)
            else
                fprintf('Channel %d: %s is frame %d, actual open fraction %3.1f%% (%3.2f of %3.2f %s) \n', ...
                    b, closing_checkpoint_strings{cp}, checkpointFrames(cp), actualFractions(cp)*100, ...
                    checkpointMeasure(b,checkpointFrames(cp)), checkpointMeasure(b,velocityStartStop_channel(b,1)), checkpointUnit)
            end
        end
        % rows stay NaN if the range is not valid
        closingVelocityLocation_value(4:3+nCheckpoints,b) = checkpointFrames;
        closingVelocityLocation_value(4+nCheckpoints:3+2*nCheckpoints,b) = actualFractions;
    catch closingLocationEXP
        fprintf('Channel %d: closing checkpoints are not found, error message: %s \n', b, closingLocationEXP.message)
    end
end

%save results to the excel file
if normalization == 2
    PeaksValues = 1+ Peaks;
else
    PeaksValues = Peaks;
end
writematrix(PeaksValues',[savepath, excelSavename],'Sheet','Peak Intensity','Range','C2');%['C' num2str(LineNo)]);
writematrix(PeakLocs',[savepath, excelSavename],'Sheet','Peak Locations','Range','C2');%['C' num2str(LineNo)]);
writematrix(Halfwidths',[savepath, excelSavename],'Sheet','Halfwidths','Range','C2');%['C' num2str(LineNo)]);
writematrix(AUCs',[savepath, excelSavename],'Sheet','AUCs','Range','C2');%['C' num2str(LineNo)]);
writematrix(Peaks'*100,[savepath, excelSavename],'Sheet','Percent Above Background','Range','C2');%['C' num2str(LineNo)]);
writematrix(RingAreas',[savepath, excelSavename],'Sheet','Ring Area','Range','C2');
writematrix(closingVelocityLocation_value,[savepath, excelSavename],'Sheet','Closing Velocity and Location','Range',['C' num2str(LineNo)]);
% add instantaneous calculations
instantPeaksValues = diff(PeaksValues'); 
instantPeaksValues = [nan(1,nChannels);instantPeaksValues];
instantPeaks = diff(Peaks'); 
instantPeaks = [nan(1,nChannels);instantPeaks];
instantPeakLocs = diff(PeakLocs'); 
instantPeakLocs = [nan(1,nChannels);instantPeakLocs];
instantVelocity = abs(instantPeakLocs/timePerFrame);
instantHalfwidths = diff(Halfwidths'); 
instantHalfwidths = [nan(1,nChannels);instantHalfwidths];
instantAUCs = diff(AUCs'); 
instantAUCs = [nan(1,nChannels); instantAUCs];
instantRingAreas = diff(RingAreas');
instantRingAreas = [nan(1,nChannels); instantRingAreas];
instantColumn1= strcat(char(2+nChannels+1+'A'-1),'2'); 

writematrix(instantPeaksValues,[savepath, excelSavename],'Sheet','Peak Intensity','Range',instantColumn1);
writematrix([instantPeakLocs instantVelocity],[savepath, excelSavename],'Sheet','Peak Locations','Range',instantColumn1);
writematrix(instantHalfwidths,[savepath, excelSavename],'Sheet','Halfwidths','Range',instantColumn1);
writematrix(instantAUCs,[savepath, excelSavename],'Sheet','AUCs','Range',instantColumn1);
writematrix(instantPeaks*100,[savepath, excelSavename],'Sheet','Percent Above Background','Range',instantColumn1);
writematrix(instantRingAreas,[savepath, excelSavename],'Sheet','Ring Area','Range',instantColumn1);

% add frame index in the first row of the output folder
frameIndexes = 1:length(Peaks);
writematrix(frameIndexes',[savepath, excelSavename],'Sheet','Peak Intensity','Range','B2');%['C' num2str(LineNo-1)]);
writematrix(frameIndexes',[savepath, excelSavename],'Sheet','Peak Locations','Range','B2');%['C' num2str(LineNo-1)]);
writematrix(frameIndexes',[savepath, excelSavename],'Sheet','Halfwidths','Range','B2');%['C' num2str(LineNo-1)]);
writematrix(frameIndexes',[savepath, excelSavename],'Sheet','AUCs','Range','B2');%['C' num2str(LineNo-1)]);
writematrix(frameIndexes',[savepath, excelSavename],'Sheet','Percent Above Background','Range','B2');%['C' num2str(LineNo-1)]);
writematrix(frameIndexes',[savepath, excelSavename],'Sheet','Ring Area','Range','B2');

% %% Normalization Calculation
% if normalization == 1
%     ylims=[-.1,1.1];
%     yticks=[0:.2:1];
%     ystring='Normalized gray value ';
%     if PreWoundFrame == 1
%         for i=1:size(ChannelStrings,1)
%             IntensityVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
%             XVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=max(IntensityVals(XVals<=30&XVals>=-30));
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=mean(mean(double(SphinctalyzerOutputs(normalizationframe).(matlab.lang.makeValidName([ChannelStrings{i},'Data'])))));
%         end
%     elseif PreWoundFrame == 2
%         for i=1:size(ChannelStrings,1)
%             IntensityVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
%             XVals=[SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=max(IntensityVals(XVals<=30&XVals>=-30));
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=median(IntensityVals);
%         end
%     end
% elseif normalization == 2
%     ylims=[-1 6];
%     yticks=[0:1:5];
%     ystring='Fold above background';
%     if PreWoundFrame == 1
%         for i=1:size(ChannelStrings,1)
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=mean(mean(double(SphinctalyzerOutputs(normalizationframe).(matlab.lang.makeValidName([ChannelStrings{i},'Data'])))));
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=2*FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']));
%         end
% 
%     elseif PreWoundFrame == 2
%         for i=1:size(ChannelStrings,1)
%             IntensityVals=SphinctalyzerOutputs(Range).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']));
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=median(IntensityVals);
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=2*FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']));
%         end
%     end
% elseif normalization == 3
%     for i=1:size(ChannelStrings,1)
%         FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=0;
%         FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=1;
%     end
% 
%     ylims=[0 4100];
%     yticks=[0:500:4000];
%     ystring='Gray Value';
% elseif normalization == 4
%     ylims=[-.1,1.1];
%     yticks=[0:.2:1];
%     ystring='Normalized gray value ';
%     if PreWoundFrame == 1
%         for i=1:size(ChannelStrings,1)
%             for j=min(Range):max(Range)
%                 IntensityVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
%                 XVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
%                 Max=max(IntensityVals(XVals<=30&XVals>=-30));
%                 Med=median(median(double([SphinctalyzerOutputs(normalizationframe).(matlab.lang.makeValidName([ChannelStrings{i},'Data']))])));
%                 [SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))]=(IntensityVals-Med)/(Max-Med)
%             end
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=1;
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=0;
%         end
%     elseif PreWoundFrame == 2
%         for i=1:size(ChannelStrings,1)
%             for j=min(Range):max(Range)
%                 IntensityVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))];
%                 XVals=[SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances']))];
%                 Max=max(IntensityVals(XVals<=30&XVals>=-30));
%                 Med=median(median(double(SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'Data'])))));
%                 [SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))]=(IntensityVals-Med)/(Max-Med)
%             end
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))=1;
%             FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med']))=0;
%         end
%     end
% end
% 
% %% Centroid Calculation
% if strcmp(SphinctalyzerOutputs(1).RefChannel{:},'Self')
%     for i=1:size(ChannelStrings,1)
%         VariableNames(i).CentroidOutline={SphinctalyzerOutputs.(matlab.lang.makeValidName([ChannelStrings{i,:},'Outline']))};
%     end
%     centroids=CentroidfromOutline(VariableNames.CentroidOutline);
%     for i = min(Range):max(Range)
%         for j = 1:size(ChannelStrings,1)
%         Shifts(i).(matlab.lang.makeValidName([ChannelStrings{j},'Shifts']))=OutlineDistfromCentroid(centroids(i,:), {SphinctalyzerOutputs(i).(matlab.lang.makeValidName([ChannelStrings{j},'Outline']))});
%         end
%     end
% else
%     centroids=CentroidfromOutline({SphinctalyzerOutputs.(matlab.lang.makeValidName([SphinctalyzerOutputs(1).RefChannel{:}, 'Outline']))}) ;
%         for i = min(Range):max(Range)
%         for j = 1:size(ChannelStrings,1)
%         Shifts(i).(matlab.lang.makeValidName([ChannelStrings{j},'Shifts']))=OutlineDistfromCentroid(centroids(i,:), {SphinctalyzerOutputs(i).(matlab.lang.makeValidName([SphinctalyzerOutputs(1).RefChannel{:},'Outline']))});
%         end
%     end
% end
% 
% %% Iteration over data
% xprime=[-350:1:350];
% yprime=Range;
% [xprimegrid,yprimegrid]=meshgrid(xprime,yprime);
% x=[xmin:(1/InterpolationX):xmax];
% y=[min(Range):1/InterpolationFrames:max(Range)];
% [X2,Y2]=meshgrid(xprime,y);
% [Xr,Yr]=meshgrid(x,y);
% for i=1:size(ChannelStrings,1)
%     zprimegrid=NaN(size(xprimegrid));
%     for j=min(Range):max(Range)
%         XVals=double(SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},'XDistances'])));
%         Intensities=(SphinctalyzerOutputs(j).(matlab.lang.makeValidName([ChannelStrings{i},TypeString,'Intensities']))-FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med'])))/(FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Max']))-FuncData.(matlab.lang.makeValidName([ChannelStrings{i},'Med'])));
%         try
%             [PeakIntensity,HalfWidth, PeakAUC, PeakLocation]=IntensityIntegrator(Intensities, XVals);
% 
%         Peaks(i,j)=PeakIntensity;
%         Halfwidths(i,j)=HalfWidth*micronsPerPixel;
%         AUCs(i,j)=PeakAUC*micronsPerPixel;
%       %  if strcmp(SphinctalyzerOutputs(1).RefChannel{:},'Self')
%         PeakLocs(i,j)=(PeakLocation-Shifts(j).(matlab.lang.makeValidName([ChannelStrings{i},'Shifts'])))*micronsPerPixel;
%        % else
%        % end
%                 catch
%             i
%             j
%         end
%         zprimegrid(j-min(Range)+1, :)=interp1(XVals,Intensities,xprime);
%     end
%     Z2r=interp2(xprimegrid,yprimegrid,zprimegrid, X2,Y2);
%     Zr=zeros(size(Xr));
%     ShiftInterp=interp1(Range,[Shifts.(matlab.lang.makeValidName([ChannelStrings{i},'Shifts']))],y);
%     for k=1:length(y)
%         XVals=xprime-ShiftInterp(k);
%         Intensities=Z2r(k,:);
%         Zr(k, :)=interp1(XVals,Intensities,x);
%     end
%     IntensityOut.(matlab.lang.makeValidName(ChannelStrings{i}))=Zr;
% end

% writematrix(Peaks,[savepath, excelSavename],'Sheet','Percent Above Background','Range',['C' num2str(LineNo)]);
%add instantanesous label in the channelstrings
instantStr1 = cell(1,2);
instantStr2 = cell(1,2);
for i = 1:nChannels
    instantStr1{i} = strcat(ChannelStrings{i}, '_Instant');
    instantStr2{i} = strcat(ChannelStrings{i}, '_InstantVelocity');
end

writecell([ChannelStrings' instantStr1],[savepath, excelSavename],'Sheet','Percent Above Background','Range','C1');%['C' num2str(LineNo)]);
writecell([ChannelStrings' instantStr1],[savepath, excelSavename],'Sheet','AUCs','Range','C1');%['C' num2str(LineNo)]);
writecell([ChannelStrings' instantStr1],[savepath, excelSavename],'Sheet','Halfwidths','Range','C1');%['C' num2str(LineNo)]);
writecell([ChannelStrings' instantStr1],[savepath, excelSavename],'Sheet','Peak Intensity','Range','C1');%['C' num2str(LineNo)]);
writecell([ChannelStrings' instantStr1],[savepath, excelSavename],'Sheet','Ring Area','Range','C1');
writecell([ChannelStrings' instantStr1 instantStr2],[savepath, excelSavename],'Sheet','Peak Locations','Range','C1');%['C' num2str(LineNo)]);
writecell(ChannelStrings',[savepath, excelSavename],'Sheet','Closing Velocity and Location','Range',['C' num2str(LineNo-1)]);
writecell(closingVelocityLocation_label,[savepath, excelSavename],'Sheet','Closing Velocity and Location','Range',['B' num2str(LineNo)]);

%add frame Name
frameLabel = {'Frame Index'};
writecell(frameLabel,[savepath, excelSavename],'Sheet','Percent Above Background','Range','B1');%['B' num2str(LineNo-1)]);
writecell(frameLabel,[savepath, excelSavename],'Sheet','AUCs','Range','B1');%['B' num2str(LineNo-1)]);
writecell(frameLabel,[savepath, excelSavename],'Sheet','Halfwidths','Range','B1');%['B' num2str(LineNo-1)]);
writecell(frameLabel,[savepath, excelSavename],'Sheet','Peak Intensity','Range','B1');%['B' num2str(LineNo-1)]);
writecell(frameLabel,[savepath, excelSavename],'Sheet','Peak Locations','Range','B1');%['B' num2str(LineNo-1)]);
writecell(frameLabel,[savepath, excelSavename],'Sheet','Ring Area','Range','B1');


savenamecrop=savename(1:findstr(savename,'scan_movie')-2); % extract the image name
writecell({savenamecrop},[savepath, excelSavename],'Sheet','Percent Above Background','Range','A1');%['A' num2str(LineNo)]);
writecell({savenamecrop},[savepath, excelSavename],'Sheet','AUCs','Range','A1');%['A' num2str(LineNo)]);
writecell({savenamecrop},[savepath, excelSavename],'Sheet','Halfwidths','Range','A1');%['A' num2str(LineNo)]);
writecell({savenamecrop},[savepath, excelSavename],'Sheet','Peak Intensity','Range','A1');%['A' num2str(LineNo)]);
writecell({savenamecrop},[savepath, excelSavename],'Sheet','Peak Locations','Range','A1');%['A' num2str(LineNo)]);
writecell({savenamecrop},[savepath, excelSavename],'Sheet','Ring Area','Range','A1');
writecell({savenamecrop},[savepath, excelSavename],'Sheet','Closing Velocity and Location','Range','A1');%['A' num2str(LineNo)]);

fprintf('Created output results file: %s \n', fullfile([savepath, excelSavename]));
LineNo=LineNo+size(ChannelStrings,1);
end

function hideAndDelete(figures)
% hide figures before deleting them (see the movie figure above)
figures = figures(isgraphics(figures));
if isempty(figures), return; end
set(figures,'Visible','off');
drawnow
delete(figures);
end
