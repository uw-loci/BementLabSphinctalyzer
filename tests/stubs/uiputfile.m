function [fileName, filePath, filterIndex] = uiputfile(varargin)
% Test stub for uiputfile: returns the {fileName, filePath} pair set with
% setappdata(groot,'testUiputfile',{fileName, filePath}) instead of opening
% a save dialog. Only on the path while tests that need it run (PathFixture).
selection = getappdata(groot,'testUiputfile');
fileName = selection{1};
filePath = selection{2};
filterIndex = 1;
end
