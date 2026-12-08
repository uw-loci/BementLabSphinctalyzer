function answer = inputdlg(varargin)
% Test stub for inputdlg: returns the answers (cell array of text) set with
% setappdata(groot,'testInputdlg',answers) instead of opening a dialog.
% Only on the path while tests that need it run (PathFixture).
answer = getappdata(groot,'testInputdlg');
end
