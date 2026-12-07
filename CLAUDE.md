# Sphinctalyzer

MATLAB GUI for analyzing wound-closure movies (Bement lab): track the wound outline, measure the
protein ring by circle scan, and post-process into movies and Results_N.xlsx.

- Main window: `src/sphinctalyzerInitializerGUI.m`; post-processing window: `src/sphinctalyzerOutput.m`
  (opened via `postProcessingGUI.m`); movies and results: `src/SphinctalyzerMoviePlotterMulti.m`.
- `bfmatlab/` is third-party Bio-Formats: don't edit it.
- How the analysis works (outline tracking, line scan, normalization, peak search, Ring Area):
  `docs/development_notes.md`.

## MATLAB
- Use MATLAB R2023b only: `/Applications/MATLAB_R2023b.app/bin/matlab -batch "..."`.
- Tests: `matlab -batch "runtests('tests')"` (about 10 min, opens windows). For a quicker check run one
  file, e.g. `runtests('tests/testPostProcessingErrors.m')`. Run the whole suite before committing
  code.
- The error messages printed while tests run come from tests that check error dialogs on purpose;
  judge by the pass/fail result.

## Conventions in the code
- GUIs are nested functions; every control callback goes through `runCallback(...)`, which shows
  errors in an `errordlg` (the standalone app has no command window). New buttons do the same and
  get a tooltip.
- Set explicit colors on tables and list boxes (`ForegroundColor`/`BackgroundColor`) so they stay
  readable in macOS dark mode.
- Distances from the wound center are positive; plots keep the center on the right with
  `XDir reverse`.
- Font sizes in figures go through `movieFontSize` (same size relative to the figure on Mac and
  Windows).

## Backward compatibility (results from earlier versions must still post-process)
- `parameters_post.xlsx` and the "parameters" sheet of `Results_N.xlsx` share one row layout
  (18 rows). Add new settings as new rows at the end, and default them when the row is missing
  (see `get_postParameters.m`, `update_movieOptions`).
- `tests/testLegacyPostProcessing.m` must keep passing unchanged.
- Each `Results_N.xlsx` records the settings it was made with; `parameters_post.xlsx` is only the
  settings for the next Write All.

## Tests
- `tests/` uses matlab.unittest and drives the GUIs through control callbacks; `tests/stubs`
  replaces `questdlg`/`uigetfile` (answers via `setappdata(groot,...)`).
- Fixtures are in `tests/fixtures` (incl. a hand-drawn outline for the end-to-end test); work on
  temporary copies, never on the fixtures.

## Versions and builds
- The version lives only in `src/sphinctalyzerVersion.m` (e.g. `0.3.0-beta1`, final `0.3.0`).
- Build the standalone app with `build/buildStandalone.m` (see `build/README.md`): it needs a clean
  `src`, runs the tests, and writes to `build/output/` (not tracked).

## Git and docs
- Work on a branch (currently `revise-for-paper`), not `main`.
- Commit code, tests and docs separately, with detailed messages ending in
  `Co-Authored-By: Claude <noreply@anthropic.com>`.
- For each change add an entry to `docs/development_notes.md`, and describe new tests in
  `tests/README.md`.
- Never commit `test_datasets/Spincdata_back/` or `docs/v0.3.0_release_followups.md` (local notes
  with private links).
- The repository is public: no private links, emails or collaborator data in committed files.
- Ask before pushing, tagging or changing GitHub releases.

## When a task is done
1. Run the tests that cover the change; run the whole suite before committing code.
2. Update the docs the change touches:
   - `docs/development_notes.md`: a dated entry (what changed, why, how it was checked);
   - `tests/README.md`: new or changed tests;
   - `build/README.md`: anything about building or the package;
   - `README.md`: anything users see.
3. Commit each task separately, as code, then tests, then docs, each with a detailed message.
4. Say what was committed and what is not pushed; don't push or tag without asking.

The `/finish-task` skill (`.claude/skills/finish-task`) does these steps. For a test build for
collaborators, the user runs `/beta-build` (`.claude/skills/beta-build`).
