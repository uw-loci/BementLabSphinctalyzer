function folder = uigetdir(varargin)
% Test stub for uigetdir: returns the folder set with
% setappdata(groot,'testUigetdir',folder) instead of opening a folder
% dialog. Only on the path while tests that need it run (PathFixture).
folder = getappdata(groot,'testUigetdir');
end
