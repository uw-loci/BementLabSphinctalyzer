function out = correlationExportPlot(ax, action, file, options)
% Export one plot (axes) of the Correlation Analysis window.
%   'image': print to file (.png, .tif, .pdf or .eps). options
%     (optional): resolution (dpi, default 300), width and height (cm) and
%     fontSize; empty fields keep the plot as shown.
%   'window': copy the plot into a new, normal figure to edit with MATLAB's
%     tools and save from there; out is the new figure.
%   'figdata': save the plot as a .fig (file) and its plotted data as CSV
%     next to it (same name, .csv: series, x, y).
if nargin < 4, options = struct(); end
out = [];
switch action
    case 'image'
        resolution = field(options, 'resolution', 300);
        figure_ = copyToFigure(ax, 'off', options);
        cleanup = onCleanup(@() delete(figure_));
        % print keeps the figure's exact size (exportgraphics would crop the
        % margins, so a figure set to 10 cm would come out smaller)
        [~, ~, extension] = fileparts(file);
        formats = struct('png','-dpng', 'tif','-dtiff', 'tiff','-dtiff', 'pdf','-dpdf', 'eps','-depsc');
        format = lower(extension(2:end));
        if ~isfield(formats, format)
            error('Export as .png, .tif, .pdf or .eps (not "%s").', extension);
        end
        set(figure_, 'PaperUnits','centimeters', 'PaperPositionMode','auto');
        figureSize = figure_.Position(3:4);
        set(figure_, 'PaperSize', figureSize);
        if any(strcmp(format, {'pdf','eps'}))
            print(figure_, file, formats.(format), '-vector');
        else
            print(figure_, file, formats.(format), sprintf('-r%d', round(resolution)));
        end
    case 'window'
        out = copyToFigure(ax, 'on', options);
    case 'figdata'
        figure_ = copyToFigure(ax, 'off', options);
        cleanup = onCleanup(@() delete(figure_));
        set(figure_, 'Visible', 'on');   % saved visible, so it opens normally
        savefig(figure_, file);
        set(figure_, 'Visible', 'off');
        [folder, name] = fileparts(file);
        writetable(plottedData(ax), fullfile(folder, [name '.csv']));
    otherwise
        error('Unknown export "%s".', action)
end
end

function figure_ = copyToFigure(ax, visible, options)
% a standalone figure with a copy of the axes and its legend
width = field(options, 'width', []);
height = field(options, 'height', []);
figure_ = figure('Visible', visible, 'Color', 'w', 'Units', 'centimeters');
if ~isempty(width) && ~isempty(height)
    figure_.Position(3:4) = [width height];
else
    figure_.Position(3:4) = [16 10];
end
copy = copyobj(ax, figure_);
set(copy, 'Units', 'normalized', 'OuterPosition', [0 0 1 1], 'UIContextMenu', []);
legendHandle = ax.Legend;
if ~isempty(legendHandle) && isvalid(legendHandle)
    legend(copy, 'Location', legendHandle.Location, 'Box', legendHandle.Box);
end
fontSize = field(options, 'fontSize', []);
if ~isempty(fontSize)
    set(copy, 'FontSize', fontSize);
end
end

function data = plottedData(ax)
% every line of the plot: its name (or "line N"), x and y
lines = findall(ax, 'Type', 'line');
series = {}; x = []; y = [];
for k = numel(lines):-1:1
    name = lines(k).DisplayName;
    if isempty(name)
        name = sprintf('line %d', numel(lines) - k + 1);
    end
    n = numel(lines(k).XData);
    series = [series; repmat({name}, n, 1)]; %#ok<AGROW>
    x = [x; lines(k).XData(:)]; %#ok<AGROW>
    y = [y; lines(k).YData(:)]; %#ok<AGROW>
end
data = table(series, x, y, 'VariableNames', {'series', 'x', 'y'});
end

function value = field(options, name, default)
value = default;
if isfield(options, name) && ~isempty(options.(name))
    value = options.(name);
end
end
