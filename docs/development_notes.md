# Development Notes

## Skip macOS "._" files when listing results (2026-10-30)

### Problem
Analyzing images saved on a flash drive connected to a Mac skipped every image with this error:

```
Analysis of Object 1  did not go through, error message: Unable to read MAT-file
/Volumes/<drive>/.../data_<image>.tif/sphinc/._sphinctalyzerResults.mat. Not a binary MAT-file.
```

### Cause
When macOS writes a file to a drive that is not Mac-formatted (exFAT/FAT32 flash drives, some network
shares), it also creates a hidden "AppleDouble" companion file named `._<original name>` that holds Finder
metadata. Writing `sphinctalyzerResults.mat` therefore also creates `._sphinctalyzerResults.mat`.

The code found results files with `dir(fullfile(path, '*.mat'))`, then kept every name containing
`'sphinc'`. The `._` file matched that check, and `load` failed on it because it is not a real MAT-file.

The problem only occurs where macOS has written to a non-Mac-formatted drive. Windows and Linux never create
`._` files, but a drive written on a Mac carries them along when it is opened on another system.

### Fix
After each `dir` call that lists results, remove entries whose names start with `._`:

```matlab
validnames(strncmp({validnames.name}, '._', 2)) = [];
```

Applied in:
- `SphincRescue.m`: `.mat` lookup (the source of the error above) and the subfolder recursion
- `SphinctalyzerMoviePlotterMulti.m`: `.mat` lookup and the subfolder recursion
- `sphinctalyzerInitializerGUI.m`: `.avi` lookup in `sphincRedo`
- `sphinctalyzerOutput.m`: `.avi` lookup in `sphincRedo`

The unused `SphinctalyzerMoviePlotterMultinew.m`, `SphinctalyzerMoviePlotterMultiPercentage.m` and
`SphinctalyzerMoviePlotterMultiPercentageInvert.m` were not changed. Apply the same line if they are put
back into use.

### Testing
- Verified on macOS (MATLAB R2023b) with images on an exFAT flash drive: analysis completes.
- A scripted test in R2023b checked the filter on a normal folder (nothing removed, including names with
  `._` in the middle), a folder with `._` companions (only those removed), and an empty folder (no error).
- On Windows, `dir` and `strncmp` behave the same. Nothing is filtered unless the drive contains `._` files
  left by a Mac.

### For new code
Any new `dir(...)` listing of files or folders that the program reads should filter out `._` names the
same way. Alternatively, reformat Mac-only data drives as APFS or Mac OS Extended, or run
`dot_clean /Volumes/<drive>` to remove existing `._` files.

## Positive x axis (distance from wound center) in output movies (2026-11-02)

Commits: `065d915` (code), `5b975ef` (tests).

### Problem
The x axis of the line-scan movies ran from -30 to 0 (default `xMinStepMax = [-30 10 0]`), and the
"Peak Locations" sheet of `Results_N.xlsx` stored negative values, although both describe a distance
from the wound center.

### Cause
`CircleScanOutlineAvg.m` measures each pixel's signed distance to the outline (positive inside, negative
outside). `SphinctalyzerMoviePlotterMulti.m` shifts it by the centroid-to-outline distance
(`OutlineDistfromCentroid.m`), so 0 is the wound center and the plotted x equals -(distance from center).

### Fix
Only the output is changed. The scan data in `sphinctalyzerResults.mat` and the peak search in
`IntensityIntegrator.m` keep the internal signed coordinate.

`SphinctalyzerMoviePlotterMulti.m`:
- `x` is the positive distance grid, and the profiles are sampled at `-x`:
  `Zr(k, :)=interp1(XVals,Intensities,-x);`
- `set(gca,'XDir','reverse')` keeps the earlier orientation: wound center (0) on the right, maximum
  distance on the left. The curves are drawn exactly where they were before; only the tick labels lose
  their minus sign. The non-GUI defaults changed from -150..0 to 0..150 pixels.
- Peak location is stored as `(shift - PeakLocation)*micronsPerPixel`, a positive distance.
- Closing velocity is `(location at start - location at end)/time`, so it stays positive for a closing
  wound, as before. Checkpoint frames and the instantaneous velocity (an absolute value) do not depend on
  the sign and are unchanged.

`SphinctalyzerImageSlider.m`: its closing velocity uses the same convention.

Defaults: `sphinctalyzerInitializerGUI.m` uses `[0 10 30]`; `src/parameters.mat` and `src/parameters.csv`
use `[0 9.6 28.8]`.

### Backward compatibility
Earlier analyses store the negative range in `parameters.mat`, `parameters_post.xlsx` and the "parameters"
sheet of `Results_N.xlsx`. The new `positiveXMinStepMax.m` converts it when it is read
(`[-30 10 0]` -> `[0 10 30]`) and leaves positive ranges unchanged. It is applied in:
- `Image.m` (constructor), which covers every place an analysis object is built
- `get_postParameters.m` (used by `createNewMovie_post.m`)
- `sphinctalyzerOutput.m`, when parameters are reloaded from a results folder
- `SphinctalyzerMoviePlotterMulti.m`, as a safety net

Old analyses need no migration: post-processing them writes the converted range into the new results.
Loading a saved `Image` object from a `.mat` file does not run the constructor, which is why
`get_postParameters.m` converts `parameters.mat` explicitly.

The unused movie plotters (`SphinctalyzerMoviePlotter.m`, `SphinctalyzerMoviePlotterMultinew.m`,
`SphinctalyzerMoviePlotterMultiPercentage*.m`, `SphinctalyzerMoviePlotterZeroNorm*.m`,
`SphinctalyzerMultiFramePlotter*.m`) still use the negative convention.

### Testing
- In R2023b, three previously analyzed folders from `test_datasets/Sphincdata` were post-processed with
  the old and the new code (on copies, because post-processing overwrites `Results_1.xlsx`). Peak locations
  were exactly -1 x the old values; peak intensity, half-widths, AUCs, percent above background, closing
  velocity and checkpoint frames were identical; movie frames differed only in the tick-label strip.
- Not tested: data analyzed in pixels (`micronsPerPixel == 1`, none available), clicking through the GUIs,
  and `SphinctalyzerImageSlider.m` (it reads an older `Results.xls` file).
- Automated tests were added in `tests/` (see `tests/README.md`), run with `runtests('tests')` from the
  repository root:
  - `testPositiveXMinStepMax`: the conversion of legacy ranges.
  - `testLegacyPostProcessing`: post-processes `tests/fixtures/legacy_sub1` (an analyzed folder saved with
    `[-28.8 9.6 0]`) and compares the results with `tests/fixtures/legacy_sub1_expected.mat`, the values
    the code produced before this change (commit `bda1fe0`). Run against the old code, its peak-location
    and x-axis checks fail.

### For new code
- Report distances from the wound center as positive numbers. Convert at output time, not in the scan data.
- Pass any `xMinStepMax` read from a file through `positiveXMinStepMax`.
- If a plotter shown in the GUI changes the axis, keep `XDir` reversed so movies stay comparable with
  earlier ones.
- Run `runtests('tests')` before committing changes to post-processing. Regenerate
  `legacy_sub1_expected.mat` only when the peak calculation is changed on purpose.

## Ring area and area-based closing check (issue #18, 2026-11-02)

### Request
[Issue #18](https://github.com/uw-loci/BementLabSphinctalyzer/issues/18): add a wound area measurement based on the
protein ring to the output, and an option to find the frame at some percent wound closure from that area instead of
from the peak position.

### What the area measures
The circle scan (`CircleScanOutlineAvg.m`) bins intensities by each pixel's signed distance to the wound outline
(positive inside, negative outside). The peak position found by `IntensityIntegrator.m` is a value on that distance
axis, so it defines a contour that follows the outline shape at the peak. The ring area is the number of pixels inside
that contour × `micronsPerPixel`². It is computed by the new `RingAreaFromOutline.m`, which builds the distance map the
same way as `CircleScanOutlineAvg.m`. The outline is the one the scan was made on: the channel's own outline when the
reference channel is `Self`, otherwise the reference channel's outline.

For a round wound the area is close to π × (peak location)²; on `test-peak-location-exp049a.tif` the two agree within
1% for channel 2 and 4–7% for channel 1, whose outline is less circular.

### Changes
- `SphinctalyzerMoviePlotterMulti.m`:
  - new "Ring Area" sheet in `Results_N.xlsx` (µm², or pixel² when `micronsPerPixel == 1`), laid out like the other
    sheets, with the frame index in column B, channels from column C and `_Instant` change columns
  - new option `advancedOptions.closingCheckBasis`: `position` (default, unchanged output) or `area`. With `area`, the
    checkpoint frames are found on the ring area instead of the peak location, using the same search, and labeled
    e.g. `frame at 66.7% open (area)`. Closing velocity stays position-based.
  - the "parameters" sheet now has 17 rows: row 16 `channelNames`, row 17 `closing check basis`
- `save_post_parameters.m` / `get_postParameters.m`: save and read row 17. `closingCheckBasisOption.m` turns the
  stored value into `area` or `position`; empty or missing values (files from earlier versions) give `position`.
- `sphinctalyzerOutput.m` (post-processing GUI):
  - "Check Basis" popup ({Peak position, Ring area}) under "Closing Check", restored from the results file
  - "Ring Area" in the data-over-time dropdown; results without the sheet show a message to write the movie again
  - `update_movieOptions` now reads the advanced options for any parameters sheet with 15 or more rows (it required
    exactly 15, so 16- and 17-row sheets were skipped)

### Notes
- Area fractions are not radius fractions: area ∝ r², so 50% of the starting area is reached at about 70.7% of the
  starting radius. Area-based checkpoints are therefore reached earlier than position-based ones with the same
  fractions (on exp049a channel 1: 66.7% at frame 20 by area vs. frame 25 by position).
- The checkpoint search kept its existing behavior here, including a single `try` around all channels. This was
  changed afterwards; see "Closing checkpoints searched per channel" below.
- The image data panel in the post-processing window did not show the ring area at first; see "Ring area and
  frame lookup in the image data table" below.

### Testing
- `tests/testRingAreaFromOutline.m`: synthetic circular outline (areas within 2% of π(R±k)²).
- `tests/testLegacyPostProcessing.m`: the existing checks still pass with the default basis, which shows its output is
  unchanged; added checks for the Ring Area sheet, the saved basis, and a second run with the `area` basis.
- Real data (`Output_02-Feb-2025_15-30-02/data_test-peak-location-exp049a.tif`, on copies): both bases run, and
  results other than the checkpoint rows are identical.
- Post-processing GUI, driven through its control callbacks in R2023b: the basis is restored from the results file,
  the Ring Area plot is drawn, and switching the basis updates the option. Not tested by hand: the layout of the new
  popup on screen, and the message for results files without a "Ring Area" sheet.

## Closing checkpoints searched per channel (2026-11-03)

### Problem
The search for the "frame at X% open" checkpoints in `SphinctalyzerMoviePlotterMulti.m` ran inside one `try` around
all channels. An error in one channel was printed and every remaining channel's checkpoints were left empty. Errors
came from:
- a velocity range whose end frame is not after its start frame. The d1 test dataset
  (`Output_24-Jul-2025_16-00-23/data_sphintest_-2channlel.tif`) was saved with `[20 5]`; the frame range is empty
  and the assignment fails. The velocity-range boxes only checked for two positive numbers, so such ranges could be
  saved.
- a range outside the analyzed frames (index error)
- no peak (NaN) at the start frame: the target is NaN and `find` returns nothing
- two frames equally close to the target: `find` returns two frames. More likely with the ring area basis, whose
  values are whole pixel counts and can repeat.

A quieter problem: with no peak at the end frame, the tolerance (average change per frame) was NaN, so `min > NaN`
was false and a frame was accepted however far it was from the target.

### Fix
- New `closingCheckpointFrames.m` searches one channel. If the range is not valid (not whole numbers, end not after
  start, outside the analyzed frames, or no peak at the start or end frame) all checkpoints are NaN and the returned
  status says why. Otherwise the search is the same as before; frames without a peak inside the range are skipped,
  and on a tie the earliest frame is used (logged).
- `SphinctalyzerMoviePlotterMulti.m` calls it once per channel, each in its own `try`, for both the position and the
  area basis. Closing velocity is left empty when the range is not valid.
- `sphinctalyzerOutput.m`: the velocity-range boxes (C1-C3) reject a range whose end is not after its start.

### Impact on existing results
A read-only scan of 89 `Results_*.xlsx` files in `test_datasets/Sphincdata` (178 channels; 130 files with an older
layout were skipped) found no channel whose checkpoint frames change. The only invalid ranges were d1's two channels,
which are empty before and after; they now log e.g. "velocity end frame (5) is not after start frame (20)".

### Testing
- `tests/testClosingCheckpointFrames.m`: normal search (same frames as the previous search), checkpoint beyond the
  range, reversed and equal ranges, range outside the frames, no peak at start or end, a frame without a peak
  inside the range, and ties.
- d1, d2 and d4 post-processed again: all Results sheets identical to the previous output.
- Post-processing GUI, driven through the control callbacks: `20 5` and `12 12` are refused with an error dialog
  and the previous range is restored; `12 28` is accepted.

## Ring area and frame lookup in the image data table (2026-11-03)

### Changes
`sphinctalyzerOutput.m`, image data table next to the image:
- New "Ring Area" row after "% Abv Backg", filled from the "Ring Area" sheet. Results from earlier versions have no
  such sheet and show "N/A". "Closing Vel" and the checkpoint rows move down one row.
- Values are now looked up by frame number. The table used the slider position as the sheet column
  (`sheet(m, iTimepoint)`), but the slider counts from the first analyzed frame while the sheets (read from `B2`
  since `fe9548d`) start at frame 1. Whenever an analysis did not start at frame 1, the table showed another frame's
  values: on `test-peak-location-exp049a.tif` (frames 10-30) the title said frame 10 and the table showed frame 1
  (all NaN). It now uses `timepointStart + slider position - 1` and the frame-index column (`xlsFrameNums`); a frame
  not in the results shows "N/A". The Results files and the data-over-time plot were not affected.

### Results files from before 18 Jul 2025
Results written before `0af2809` ("Saving the measurements in columns") have frames across columns and channels in
rows. The GUI reader has assumed frames down rows since March 2026, so for these files the table already showed values
from the wrong cells; it now shows "N/A" for the measurements. Writing the movie again ("Write One") rewrites the
Results file in the current layout.

### Testing
Post-processing GUI on exp049a, driven through the control callbacks:
- new results: every row (peak intensity, location, half-width, AUC, % above background, ring area) equals frame 10
  in `Results_1.xlsx`; closing velocity and the `(area)` checkpoint rows follow
- results in the pre-July-2025 layout: the table loads, measurements show "N/A", closing velocity and checkpoints show

## Closing check basis in labels, and actual open fraction (2026-11-03)

### Request
1. The closing check can be based on the peak position or on the ring area, but only the area labels said so
   ("frame at 66.7% open (area)"); the position labels read "frame at 66.7% open".
2. Each checkpoint reports the frame closest to the target fraction, not how open the wound actually is at that frame.

### Changes
- Labels name the basis for both options: `frame at 66.7% open (position)` / `frame at 66.7% open (area)`.
- `closingCheckpointFrames.m` returns a third output, the actual open fraction at each checkpoint frame:
  value at that frame ÷ value at the velocity start frame, where the value is the peak location or the ring area
  (the same quantity the target is computed from). NaN where no frame was found.
- `SphinctalyzerMoviePlotterMulti.m`:
  - "Closing Velocity and Location" gets one row per checkpoint after the checkpoint-frame rows, e.g.
    `actual open fraction at 66.7% frame (area)` = 0.659. The existing rows keep their positions.
  - the command window prints the basis ("Closing check based on the ring area (um^2)") and, per checkpoint, e.g.
    "Channel 1: frame at 66.7% open (area) is frame 20, actual open fraction 65.9% (1090.36 of 1655.30 um^2)".
- `sphinctalyzerOutput.m`, image data table: checkpoint and fraction rows are found by their labels; each checkpoint
  cell shows the frame and the actual fraction, e.g. `20 (65.9%)`. Results without fraction rows show the frame only;
  labels without a basis (earlier versions, peak position only) are shown with " (position)".

### Compatibility
- Checkpoint frames, closing velocity and all other sheets are unchanged; only the label text and the appended rows
  are new.
- Scripts outside this repository that look up rows by label text must use the new labels
  ("frame at 66.7% open" is now "frame at 66.7% open (position)").
- An older version of the GUI opening a new Results file lists the fraction rows as additional checkpoint rows, with
  their own labels.

### Testing
- `tests/testClosingCheckpointFrames.m`: actual fractions at found frames; NaN without a frame or for an invalid range.
- `tests/testLegacyPostProcessing.m`: velocity and checkpoint-frame rows still equal the saved expected values; the
  fraction rows equal the Peak Locations / Ring Area values at the frame ÷ the start value; labels end in
  `(position)` or `(area)`.
- exp049a, both bases: frames and closing velocity unchanged, fractions match the sheets (e.g. area basis channel 1:
  frames 20, 23, 30 at 65.9%, 51.0%, 35.6%).
- Post-processing GUI, driven through the control callbacks: new results show `20 (65.9%)`; results without fraction
  rows show `20`; older results show `frame at 66.7% open (position)`.

## Channel renaming in post-processing (2026-11-03)

### Problem
Users of the standalone app (reported on Intel Macs) pressed "Change Channel Name" in the post-processing window,
entered names, and nothing changed, with no message.

### Cause
Nothing in the code is platform-specific; the failures are only invisible in the standalone app, which has no command
window. `updateChannelNamesInResultsMatFile.m` reported everything with `disp`/`fprintf`, and errors in a GUI callback
are written only to the console in a compiled app.

The rename itself worked only when every channel got a new name made of letters and digits. Per-channel fields in
`sphinctalyzerResults.mat` are named `matlab.lang.makeValidName([channelName suffix])` (`Portain A` ->
`PortainAOutline`, `mCh-wGBD` -> `mCh_wGBDOutline`, `488nm` -> `x488nmOutline`), but the rename replaced the raw names
as text, added the new fields and removed the old ones:

| Rename | Before the fix |
|---|---|
| New name with a space, hyphen or leading digit | error `Invalid field name: 'GFP actinFilename'` |
| Rename only one channel | quit: a check aborted whenever an old field name equalled a new one, which an unchanged channel always does |
| Swap two names | quit: sequential text replacement maps both to the same name |
| Current names with spaces (`Portain A`) | quit: the text `Portain A` does not occur in `PortainAOutline` |

After an early quit the window took the new names while the `.mat` file kept the old ones, so the next movie and
Results used the old names. The "save common parameters for all" path also skipped the rename unless every name
changed (`if strcmp(old,new) ~= 1` on cell arrays).

### Fix
- `updateChannelNamesInResultsMatFile.m` (rewritten), returns `[SphinctalyzerOutputs, message]`:
  - the current names are always taken from `InputCells` in the `.mat` file
  - new names are checked first: one per channel, none empty, all different, different after `makeValidName`
    (`GFP-1` and `GFP_1`), not `Self`, and short enough for MATLAB field names. Unchanged names return without
    rewriting the file.
  - each field is assigned to the channel whose `makeValidName` prefix it starts with (longest prefix) followed by a
    known suffix (`Filename`, `Data`, `Outline`, `XDistances`, `MeanIntensities`, `IntensityStDev`, `PointsPerGroup`,
    `MedianIntensities`, `SmoothIntensities`, `cpX`, `cpY`), and a new struct is built with the new field names; other
    fields are kept. `RefChannel` is set to the renamed reference channel by exact match (`Self` is kept).
  - the backup `sphinctalyzerResults_bak.mat` is written as before; a failed save returns the error text
- `sphinctalyzerOutput.m`, "Change Channel Name": Cancel does nothing; an empty entry keeps that channel's name; the
  result is shown in a dialog (success with a reminder to write the movie again, or the reason it failed); the window
  takes the new names only after the file is saved; any other error is shown with `errordlg`. The callback no longer
  overwrites the window's outline data (`SphinctalyzerOutputs`) with the renamed results.
- `save_post_parameters.m` returns the reason a rename failed; "save common parameters for all" renames whenever any
  name differs and shows one summary of movies whose rename failed.

### Testing
- `tests/testUpdateChannelNames.m` on copies of the legacy fixture: both channels, spaces/hyphens/leading digits, one
  channel, swapped names (the data follows the channel), current names with spaces, rejected names (file
  byte-for-byte unchanged), unchanged names (file not rewritten), and post-processing after a rename (Results headers
  show the new names, values unchanged).
- Post-processing window, button driven through its callback with `inputdlg` replaced by a stub: Cancel, duplicate
  names (error dialog, file unchanged), a rename with a space and a hyphen (success dialog, file updated), the same
  names again ("unchanged"), and the outline view after the rename.
- Not tested in a compiled app (no build setup in the repository).

### For future reports from the standalone app
The app's console output (including messages from `fprintf` and errors in callbacks) is visible when it is started
from Terminal: `/Applications/<App name>.app/Contents/MacOS/<App name>`.

## Problems shown in dialogs in the post-processing window (2026-11-03)

### Problem
The standalone app has no command window. In the post-processing window, anything reported with `disp`/`fprintf`,
and any error inside a control's callback, was invisible: a failed movie, save or view just appeared to do nothing.

### Changes
- `sphinctalyzerOutput.m`: all 31 control callbacks and the frame-slider listener run through a nested
  `runCallback(callbackFcn, title, ...)`, which runs the callback in `try/catch`, writes the full report to the
  console (`getReport`), and shows `errordlg`: "<title> did not complete. Error: <message>". The callbacks' own input
  checks and dialogs are unchanged.
- Write One: a dialog names the movie and Results file written (create new and overwrite).
- Write All: each movie is written in its own `try`, with a progress bar; one summary lists how many were written and
  which failed (as `Output_<date>/data_<image>: reason`), so one failure no longer stops the rest.
- Save Parameters: a dialog confirms where the parameters were saved (current movie or all movies).
- "Post Process" in the main window (`sphinctalyzerInitializerGUI.m`): a folder without results shows a dialog
  explaining which folder to choose; movie writing continues past failures and lists them; any other error while
  opening the window is shown in a dialog. `postProcessingGUI`'s "PLEASE SELECT A VALID DATA FOLDER" error is now
  visible this way.
- `SphinctalyzerMoviePlotterMulti.m`: when called for one folder (from the GUI or `createNewMovie_post`) without a
  results file in `sphincRedo`, it now stops with "No analysis results ... were found in <folder>". Before, it wrote
  nothing and raised no error, so the movie counted as written.

Bugs fixed on the way:
- "Overwrite Existing" took the movie number from the last character of its name, so `..._12` overwrote movie 2.
  It now uses the number after the last `_`.
- Write All and the "Post Process" launcher checked for `results_1.xlsx`; on a case-sensitive disk the file
  (`Results_1.xlsx`) was never found and movie 1 was written twice.
- Typos in the Write All / Post Process questions ("Overwirte the Resluts_1 using pararmeters").

### Testing
- `tests/testPostProcessingErrors.m` opens the window on temporary copies of the legacy fixture (with the source image,
  as an analysis folder) and drives it through the control callbacks; `questdlg` is replaced by a stub in
  `tests/stubs`:
  - a deleted movie: selecting it shows an error dialog, and the image view still works afterwards
  - Save Parameters: confirmation naming `parameters_post.xlsx`; with a folder in place of that file, an error dialog
  - Write All with two movies, one without its results file: "Movies written: 1 of 2", the failed one is named, and
    the good movie's Results file is rewritten
  - Overwrite Existing with 12 movies listed: choosing movie 12 writes `Results_12.xlsx` (not `Results_2.xlsx`), the
    confirmation names it, and its peak locations equal `createNewMovie_post`'s
- "Post Process" launcher with `uigetdir`/`questdlg` stubbed: a folder without results shows the dialog; a valid
  folder opens the post-processing window.
- Note: on macOS, MATLAB overwrites a file even when it is marked read-only, so a read-only `parameters_post.xlsx` does
  not make the save fail.

### Not changed
- Other buttons in the main (analysis) window.
- Validation messages of the settings fields, which already used `errordlg`.

## Problems shown in dialogs in the main analysis window (2026-11-03)

### Problem
As in the post-processing window, the main window (`sphinctalyzerInitializerGUI.m`) reported through the console
only, which the standalone app does not have. In addition, Sphinctalyze disables all buttons while it runs; an error
outside its per-image `try` left them disabled, so the app looked frozen. Skipped images and their reasons were only
printed, and when every image was skipped `skip_handling` raised `error('All is skipped...')`, which was invisible.

### Changes
- All 26 control callbacks (including the channel table edits, the slice selection and the frame-slider listener) run
  through a nested `runCallback`: it records the buttons' enable states, runs the callback in `try/catch`, and on an
  error restores those states, writes the full report to the console and shows `errordlg`.
- Sphinctalyze: skipped images are collected with the stage ("path annotation" or "analysis") and the reason, and
  shown in one dialog ("Analyzed: 3 of 4 images ... Skipped: img2.tif (analysis): <reason>"). When none were
  analyzed it is an error dialog with "Load new image(s) to proceed" and the buttons are enabled; otherwise a warning,
  and the results window opens for the analyzed images. `skip_handling` no longer raises an error. Cancel shows no
  dialog.
- Open Image(s): an image that cannot be read gives "<file> could not be opened: <reason>".
- Load Parameters: if the `.mat` file that belongs with the chosen `.csv` is missing, a dialog explains that both
  files must be in the same folder. "Load Parameters" being disabled after images are opened (or a parameters file is
  loaded) is explained in its tooltip instead of only the console.
- Update Parameters: confirms where the default parameters files were saved, or shows the folder and reason if they
  could not be saved.

### Default parameters location
"Update Parameters" saves `parameters.csv`/`parameters.mat` in the current folder (`pwd`). In the standalone app this
is the folder where the app is located. If that folder is not writable for the user, the save now fails with a dialog
naming the folder instead of silently.

### Testing
- `tests/testAnalysisWindowErrors.m` opens the main window in a temporary folder and drives it through the control
  callbacks, with `uigetfile` and `questdlg` stubbed (`tests/stubs`):
  - opening a text file named `.tif`: dialog naming the file; button states restored
  - Load Parameters with a `.csv` but no `.mat`: dialog explaining both files belong together
  - Update Parameters: confirmation and `parameters.csv` written; with a folder in place of `parameters.csv`, a dialog
    naming the folder
  - Sphinctalyze with the opened image deleted: "Analyzed: 0 of 1", the image and stage listed, buttons enabled
- A complete analysis needs the wound outline drawn by hand and is not covered by the tests. It was run by hand on
  `sphintest_-2channlel-sub1.tif` after this change and went through (results in
  `test_datasets/Sphincdata/Output_03-Nov-2026_22-52-08`, boundary saved in `test_datasets/Sphincdata/savedPath/`).

## End-to-end analysis test (2026-11-03)

`tests/testEndToEndAnalysis.m` runs a complete analysis the way a user does, in the main window: Load Parameters ->
Open Image(s) -> Sphinctalyze. A full analysis normally needs the wound outline drawn by hand; the test reuses an
outline drawn by hand for `test_datasets/sphintest_-2channlel-sub1.tif`.

How the outline is reused: before drawing, `validateSavedPath.m` looks for
`<image folder>/Sphincdata/savedPath/SavedPath_<image>_ref_[<reference channel>]_framePosition_[<frame>].mat`. If it
matches the image, reference channel and frame, it asks "Reuse Saved Path / Draw New Path"; the `questdlg` stub answers
"Reuse Saved Path". The reference channel (CH1) and frame (2) come from the run's `parameters.csv`/`.mat`, loaded
with Load Parameters.

Fixtures (`tests/fixtures`):
- `e2e_sub1/`: `parameters.csv`, `parameters.mat` and the outline, from the run by hand
  (`test_datasets/Sphincdata/Output_03-Nov-2026_22-52-08`, not tracked by git)
- `e2e_sub1_expected.mat`: that run's Results (six measurement sheets, closing sheet, parameters, movie frames),
  recorded with `make_e2e_expected.m`. Regenerate it only when analysis results are meant to change.

The scripted run reproduced the run by hand exactly (all sheets identical). If a future change adds a prompt the test
does not answer, a timer stops the run after 3 minutes and the test fails with the names of the open windows (checked
by answering "Draw New Path", which leaves the drawing window waiting).

## Automated standalone build and Mac launcher (2026-11-04)

Previously the app was built by moving `bfmatlab` into `src`, running `mcc` there with a hand-edited version and
date, and moving the generated files out. Now:
- `src/sphinctalyzerVersion.m` holds the version; the main window title and the build use it. The `mcc` command
  history in `sphinctalyzerInitializerGUI.m` was replaced by a pointer to the build script.
- `build/buildStandalone.m` checks MATLAB/Compiler/git, runs the tests, runs `mcc` with `src` and `bfmatlab` added
  in place into `build/output/Sphinctalyzer_v<version>_<platform>2023b_<date>/`, adds the Mac launcher and
  `build_info.txt`, and zips the folder (`ditto` on a Mac). `build/output/` is ignored by git.
- `bfmatlab` does not have to be inside `src`: `bfCheckJavaPath.m` locates `bioformats_package.jar` relative to its
  own file.
- `Launch Sphinctalyzer.command` (from `build/launch_sphinctalyzer.command.template`) lets Mac users start the app
  by double-clicking, instead of Show Package Contents -> applauncher. It is based on the earlier
  `launch_sphinctalyzer_command` script (conda deactivation, run script with the Runtime folder) and adds the Runtime
  check with a download link, a processor check, removing the download quarantine, and a log in
  `~/Library/Logs/Sphinctalyzer`.

Checked on an Intel Mac (R2023b, Runtime R2023b installed): the build ran the 53 tests and produced the folder and a
57.5 MB zip; the app started through the launcher with the v0.3.0 startup message and wrote the log; a copy of the
launcher that cannot find the Runtime shows the download link. See `build/README.md`.

## Light appearance in macOS dark mode (2026-11-04)

In the standalone app on a Mac in dark mode, the scroll bars of the list boxes and the data table were dark, the data
table text was white, and the "Check Basis" choices were unreadable: those parts followed dark mode while the windows
use light colors. Fixed by:
- `build/buildStandalone.m`: adds `NSRequiresAquaSystemAppearance = true` to the app's `Info.plist`, so the app
  always uses the light appearance (checked after adding; the build fails otherwise). Confirmed by hand on a Mac in
  dark mode: scroll bars, table text and the Check Basis choices are fixed.
- black text on a white background set explicitly for the data table and list boxes in the post-processing window
  and the channel table and image list in the main window.

## Mac launcher: app icon and Runtime search (2026-11-04)

- **Icon:** in Finder, `Launch Sphinctalyzer.command` showed a shell-script icon. `build/set_launcher_icon.js`
  (run by `buildStandalone.m` through `osascript`) gives it the app's icon (`membrane.icns`) and hides its `.command`
  extension, so it shows as "Launch Sphinctalyzer". Both are kept in the zip made by `ditto --sequesterRsrc` and
  restored when the zip is opened in Finder. Checked by zipping and unzipping a copy.
- **Runtime search:** on another Intel Mac the launcher said "MATLAB Runtime R2023b (maci64) was not found" while
  opening the app from Finder worked. The app's own launcher (`applauncher`) also looks for a MATLAB R2023b
  installation (`/Applications/MATLAB_R2023b.app`) and a Runtime folder saved in its preferences; ours only looked in
  `/Applications/MATLAB/MATLAB_Runtime`. The launcher now also checks `/Applications/MATLAB_R2023b.app` and
  `~/Applications/MATLAB_R2023b.app`, and if it finds nothing it starts the app with `open`, i.e. with the app's own
  launcher (no log in that case). Both paths were tried with stand-ins for the app; the rebuilt package then started
  on the Mac that had shown the error.

## Default parameters files in the standalone package (2026-11-04)

Users who want to change parameters before an analysis had to save a parameters file first (Update Parameters) or
copy one from an earlier analysis. The package now has `parameters.csv` and `parameters.mat` next to the app, where
"Load Parameters" opens when the app is started with the launcher.
- `src/defaultImageParameters.m` holds the built-in defaults that were written out in `load_image` of
  `sphinctalyzerInitializerGUI.m`; `load_image` now calls it, so the app and the shipped files share one set of values.
- `src/writeDefaultParameters.m` writes the pair with those defaults, with `timepointStart`/`timepointEnd` = -1
  (`load_image` then uses all frames of each image) and channel rows for up to three channels. `build/buildStandalone.m`
  calls it for every platform.
- `src/parameters.csv`/`.mat` in the repository are left from a test run (frames 22-26, `[0 9.6 28.8]`, Windows
  paths) and are not shipped as defaults.

`tests/testDefaultParameters.m` checks the written values and that loading the files gives the same settings as
opening the image without a parameters file (all settings saved by Update Parameters, except the output folder name,
which has the time in it).

## Display frame outside the movie was kept (2026-11-05)

In the main window's Cell Inputs table, typing a Display Frame outside the movie showed an error and put the old value
back in the table, but `cell_inputs_callback` still stored the invalid value for the image (a `return` was missing
after the error). The analysis would then start tracking from that frame. Fixed by returning after the error.
`testAnalysisWindowErrors/displayFrameOutOfRangeIsNotKept` types frame 99 into the 3-frame test image and checks the
table and the parameters saved by Update Parameters; it fails without the fix.

## Font size of the movie and "Data over time" figures (2026-11-16)

Collaborators found the text in the movies too small and preferred the earlier look. The font size had been changed
from 24 to 16 (`ade5b9a`, 2026-03-06). A fixed point size cannot look the same everywhere: MATLAB font sizes are in
points and figure sizes in pixels, and a pixel is 1 point on a Mac (72 pixels per inch) but 0.75 point on Windows
(96). So 16-point text in the 1000×500-pixel movie figure is 16 pixels tall on a Mac and 21 on Windows.

- `src/movieFontSize.m` converts a font size, given as it looks in the 1000×500 movie figure on a Mac, into points for
  a given figure: font size × figure height in points / 500. Text is then the same fraction of the figure on every
  computer and display.
- One setting, "Font Size", in the Movie Plot panel of the post-processing window (default 24,
  `getDefaultMovieFontSize.m`; 8 to 48, checked by `movieFontSizeOption.m`). Edit X Axis and Edit Y Axis now share a
  row to make room.
  - It is stored as `advancedOptions.movieFontSize` and saved as row 18 ("movie font size") of `parameters_post.xlsx`
    and of the parameters sheet of `Results_N.xlsx`.
  - Results from earlier versions have no row 18 and use 24.
- Movie figure (`SphinctalyzerMoviePlotterMulti.m`): axes and legend use it. The figure size is unchanged
  (1000×500).
- "Data over time" figure (`show_data_over_time_plot` in `sphinctalyzerOutput.m`):
  - it is now 1000×500 pixels like the movie, instead of 25% of the screen width at 4:3, so it no longer depends on
    the display; it is smaller only if the screen is;
  - it uses the same font size (Arial), with 3-point lines;
  - the top margin for the Frame axis grows with the font, so its label is not cut off;
  - changing Font Size redraws an open plot.

Checked on this Mac: a movie frame at 24 matches the earlier look; at 32 the text is larger; the data plot at 24 and
32 with the Frame axis. Not checked on Windows.
- Follow-up: in the Peak Locations data plot, the y label is always on two lines ("Peak Location" /
  "(µm from wound center)"); on one line it was too long for the figure at the default font size.

## Write All: create new results or overwrite Results_1 (2026-11-16)

Write All in the post-processing window could only overwrite `Results_1` in every results folder, so testing several
parameter sets in batch (Save Parameters → "Save common parameters for all", then Write All) lost the earlier
results. Write One already offered Create New / Overwrite Existing for one movie.

- The Write All question now has **Create New**, **Overwrite Results_1** and **Cancel**. It reminds the user that
  each folder's `parameters_post.xlsx` is used and names the new results: one line when every folder gets the same
  number, otherwise one line per folder (up to 10).
- **Create New** writes the next free number in each folder (`src/nextResultsIndex.m`: 1 + the highest number among
  `Results_<n>.xlsx` and `*_scan_movietalyzerResults_<n>.avi` in `sphincRedo`, ignoring "._" files). Numbers stay
  consecutive per folder, which the viewer's movie list relies on. The new movie is added to each image's movie list
  and, for the current image, to the viewer.
- `createNewMovie_post(outputPath, movieIndex)` takes the results number (default 1, as before).
- The summary lists the results written in each folder.

## Which settings are used: parameters_post.xlsx and Results_N.xlsx (2026-11-16)

With Write All able to create new results, `parameters_post.xlsx` need not match `Results_1.xlsx`. Nothing changed in
what is computed or saved; the window's text now says which settings are used:
- `parameters_post.xlsx` holds the settings for the next batch run: written by Save Parameters, read by Write All
  and the main window's Post Process.
- Write One uses the settings shown in the window.
- Each `Results_N.xlsx` records the settings it was made with (sheet "parameters"); selecting a result shows them.

Updated: the tooltips of Write One, Save Parameters and Write All (Write All no longer says it always writes
Results_1), the Save Parameters confirmations, and the Write All question.

## Clean up extra results (2026-11-16)

With Write One and Write All both able to create new results, results folders fill up. Two buttons under the movie
list in View Options (the list is a little shorter to make room):
- **Clean Up This Movie:** for the selected image.
- **Clean Up All Movies:** for every image in the image list.

They delete, after a confirmation (default Cancel), the results after the first in each image's `sphincRedo`
folder: `Results_N.xlsx`, `*_scan_movietalyzerResults_N.avi` and saved data plots `Results_N_*.tif` for N ≥ 2,
with their "._" files (`src/extraResultsFiles.m`).
- **Kept:** `Results_1`, its movie, `sphinctalyzerResults.mat` and every other file.
- **Reset:** `parameters_post.xlsx` is reset to the "parameters" sheet of `Results_1.xlsx` (same layout), so the
  saved settings match the remaining results.
- **No restore:** files are deleted, not moved, so there is no restore.

The question lists the results to delete per folder; the movie list then shows only Results_1, and an open Data over
time plot is closed.

## Post Process freeze, movies drawn into other windows, moved results folders (2026-12-07)

**Freeze after the movie is written.** Post Process (YES) and Write One froze every time on one Mac, right after the
movie file was complete. `Results_1.xlsx` was never written; the Command Window stopped after "number of closing
checkpoint(s) is 1".
- A sample of the frozen MATLAB showed a deadlock: MATLAB was closing the movie figure (`close(gcf1)`:
  `Figure::hgclose` → `destroyPeerWindow`) while the macOS main thread handled a window focus change for Accessibility
  (`NSAccessibilityHandleFocusChangedForce`), which waited for MATLAB's Java window.
- It depends on the computer's state: the beta1 app, which worked before on the same Mac, froze too. It did not
  happen in automated runs, nor after turning off Google Drive or the Accessibility permissions. It is still worth
  avoiding in the program, since other Macs can be in the same state.
- The trigger was the computer's state: after a restart (with Google Drive quit), both beta1 and the current code
  work again. The program now makes the freeze less likely:
  - **"Run in the background"** (main window) is on by default and enabled from the start. It also applies to Post
    Process: the movie is drawn in a hidden figure (`getframe` works on hidden figures), so no visible window is
    closed.
  - **The Results window has its own "Run in the background" checkbox,** next to Write One / Save Parameters / Write
    All, which start with the main window's setting. It applies to Write One and Write All
    (`advancedOptions.runInBackgroundFlag`; `createNewMovie_post(path, n, runInBackground)`).
  - **When the movie window is shown,** it is hidden before it is deleted.
  - **Same movie size in both modes.** The movie figure is created at 1000×500 pixels, and any frame captured at
    another size is scaled to 1000×500 before it is written. This fixes two problems:
    - setting the size inside the frame loop could lag, so the first frame came out 560×420 and `writeVideo` failed
      with "Frame must be 560 by 420";
    - a hidden figure was captured at double resolution on this Mac (2000×1000).
  - **A progress bar** ("Results_N: frame i of n", then "Saving Results_N.xlsx...") shows how far each movie is. It
    is hidden and deleted when done, also after an error. The same steps are printed, so the launcher's log records
    them.

**Movie drawn into another window.** The movie code created its figure but then drew with the current axes (`plot`
through `eval`, `gca`, `xlabel`, `legend`). If another window became the current figure while frames were written,
the curves went there, e.g. into the analysis window. It now creates `ax = axes('Parent', gcf1)` and passes it to
every drawing call.

**Moved results folders.** `postProcessingGUI.m` re-based paths only for the first folder, and only when both paths
contained "Sphincdata"; otherwise it built a relative path and failed with "Unable to find file". The
`<image folder>/Sphincdata/Output_<date>/data_<image>` layout is kept:
- each chosen folder is re-based on the folder above its "Sphincdata";
- results and movie paths come from the chosen folder;
- the image is optional (only the "Image Timepoints" view needs it).

Post Process in the main window now shows an error, before anything is written, when the chosen folder is not inside
a "Sphincdata" folder.

**Answer NO with a missing or unreadable Results_1.xlsx.** The window used to say the file was "probably created by
an earlier version". Now:
- it opens with one message: "No valid Results_1.xlsx in <folder>", saying whether the file is missing (and whether
  its movie exists, i.e. an earlier post-processing stopped) or could not be read, and to answer YES to create it;
- the data table shows N/A and the settings are kept.

`tests/testPostProcessButton.m` covers both workflows (with and without opening the images first) and both answers,
a decoy window that keeps becoming current while a movie is written, a folder outside "Sphincdata", the movie window
following "Run in the background" with a progress bar, and the Results window's checkbox starting from the main
window's. New stub:
`tests/stubs/uigetdir.m`.


## Movies drawn in a shown window again; "Run in the background" minimizes (2026-12-07)

The hidden movie figure from the entry above made the text in movies about half as large as before. On a high
resolution Mac display, MATLAB draws a hidden figure at double resolution (2000×1000) with text at its normal size, so
after reduction to 1000×500 the text was half size. Doubling the font for hidden figures gave the right text size, but
the layout (legend box, axes margins) was computed for the doubled size and still differed from a shown figure;
`print` captures and an off-screen figure did not help either (macOS moves the window back on screen).

So the movie is drawn in a shown figure again, as in beta1, and looks the same as before in every mode:
- **"Run in the background"** (main window, on by default; Results window, next to the Write buttons) now minimizes
  the main or Results window while movies are written (Post Process, Write One, Write All), and restores it
  afterwards.
- **Kept from the entry above:**
  - the progress bar;
  - creating the figure at 1000×500 and writing every frame at that size;
  - drawing into the movie's own axes;
  - hiding the figure before it is deleted.

`testPostProcessButton/movieWindowShownWithProgressBar` checks that the movie window and the progress bar are shown
with either setting and that the movie is 1000×500. `resultsWindowMinimizedWhileWriting` checks that the Results
window is minimized during Write One and restored afterwards.


## "Run in the background" no longer applies to post-processing (2026-12-07)

With the movie drawn in a shown window again, post-processing has no use for "Run in the background". The
post-processing part of the two entries above is removed:
- The main window's checkbox is back to how it was: off by default, enabled once images are loaded, and only for the
  analysis.
- The Results window's checkbox is removed, and the Write One / Save Parameters / Write All buttons have their
  earlier widths.
- No window is minimized while movies are written. `createNewMovie_post`, `postProcessingGUI` and
  `sphinctalyzerOutput` no longer take the setting.

Kept: the progress bar for each movie, the 1000×500 movie figure and frames, drawing into the movie's own axes, and
hiding the movie figure before it is deleted. `testPostProcessButton/movieWindowShownWithProgressBar` checks the movie
window and the progress bar; the two tests of the checkbox were removed.

## Auto- and cross-correlation of the instantaneous velocity: computation (2026-12-07, beta2, phase 1)

The planned analysis window (Results window → Data over time → Instantaneous Velocity → Correlation Analysis) is built
in phases. Phase 1 adds the computation, independent of the GUI and tested on synthetic data:
- **`correlationFeatureSeries`:** velocity per channel as in the Data over time plot: (peak location at f − at f−1) /
  timePerFrame, for the steps inside the channel's `velocityStartStop` range, at the midpoint between the frames. A
  value is indexed by the frame that ends its step, so a channel's valid range is [start+1, stop]. The default segment
  for a pair is [later start + 1, earlier end], e.g. [16 45] and [18 48] give [19 45].
- **`correlationPreprocess`:** fills NaN gaps of up to `maxGap` frames linearly and reports longer ones; detrends
  (none / linear / polynomial / moving-average baseline); smooths; removes the mean; optional z-score.
- **`correlationPeaks`:**
  - `findpeaks` with a minimum prominence (default 10% of the range) and distance (2 frames);
  - parabolic sub-sample peak times;
  - periods between adjacent peaks;
  - manual edits: removed peaks, and added ones snapped to the nearest local maximum.
- **`correlationPairPeaks`:** one-to-one pairing, the closest pairs first, within a window (default half the period);
  offset = t(B) − t(A), positive when A (the first selected channel) leads.
- **`correlationXcorr`:**
  - normalized auto-correlation: the first positive peak gives the period, plus the 1/e decay time;
  - normalized cross-correlation computed as `xcorr(y, x)`, which peaks at +d when y lags x by d, the same sign as
    the paired offset;
  - the cross-correlation peak is the **highest** peak within half a period of lag 0. With a non-sinusoidal shape,
    the plain "nearest peak" picked small side bumps (−3 s instead of +9 s).
- **`correlationSurrogates`:** 95% band and p-value of the peak, against surrogates of the second series. The p-value
  uses the largest r over all lags, which accounts for searching for the peak. **Phase randomization is the default.**
  On synthetic data (8 seeds), circular shifts could not separate a coupled pair (p 0.11–0.19) from independent noise
  (p 0.001–1). Phase randomization gave p 0.005–0.018 for coupled pairs and p > 0.1 for independent series. Its own
  random stream (seed) keeps results repeatable without touching the global random state.
- **`correlationSpectrum`:** Lomb-Scargle periodogram (`plomb`) and the dominant period.
- **`correlationAnalyze`** runs it all on the chosen segment and channels (one or two), and returns one struct with
  warnings and notes:
  - warnings: a segment too short; fewer than 3 cycles, peaks or pairs; long NaN gaps;
  - notes: about the samples per cycle (~6–7 for this data, so offsets are limited to about the frame interval); the
    resolution of the period difference; the sign convention.
- **The default maximum lag is half the segment**, not a quarter as first planned. A quarter of ~30 points is shorter
  than one period, so the auto-correlation could not show its first period peak.
- **Toolboxes:** `findpeaks` and `plomb` need the Signal Processing Toolbox (MATLAB Compiler packages it).

`tests/testCorrelationAnalysis.m` uses 50 frames at 6 s, with a non-sinusoidal 40 s period drifting ±5%, varying
peak heights and noise, and B lagging by 9 s, over 8 seeds. Results:
- periods (peaks, auto-correlation and spectrum) within 6/3/4 s;
- the paired offset and the cross-correlation lag within 2 s of 9 s;
- the sign convention, one-to-one pairing, significance, repeatability, NaN gaps, short segments, 1/2/3 channels
  and manual edits are also checked.

## The Results window opens without the original image (2026-12-07)

Opening the original images is optional in post-processing, but the Results window read the image when it opened, to
show its first frame (`update_parameters` → `bf_reader`). Without the image it failed with "No such file" and did not
open. This was found by the correlation window's test on a copy of the legacy fixture without its image; the Post
Process tests had always copied the image along.
- Now the first frame is shown only if the image is there; otherwise the window opens without it and prints a note.
- Choosing the "Image Timepoints" view without the image shows an error dialog: the movies and results work without
  it.
- `testPostProcessButton/postProcessWithoutOriginalImage` covers it, and fails without the fix.

## Correlation Analysis window (2026-12-07, beta2, phase 2)

**Entry point.** The Results window has a **Correlation Analysis** button next to the Data over time dropdown (which is
narrower to make room). It is enabled only when the dropdown shows Instantaneous Velocity, and is disabled again when
another result is selected or the data plot is closed.
- It builds the velocity series of the selected image and Results_N from what the window already holds: the Peak
  Locations sheet, the frame numbers, timePerFrame and each channel's velocity range (`correlationFeatureSeries`).
  It then opens `openCorrelationAnalysis`.
- Selecting another result and closing the Results window close the analysis window.

**`openCorrelationAnalysis.m`** is a classic `figure` + `uicontrol` window like the rest of the app, with errors shown
in dialogs.

On the left:
- channel checkboxes: one or two; a third is refused with a message; with one, the pair settings are off;
- the segment in frames, with the default and the current range shown and a **Default Segment** button;
- preprocessing, peak, pairing, correlation and significance settings, and the time unit (s or min);
- **Run** and **Reset**;
- a list of warnings (!) and notes.

On the right:
- the velocity of the selected channels, with the segment shaded, the peaks (triangles) and the pairs (dotted). The
  segment can be dragged on this plot;
- auto-correlation (the period dashed, 1/e dotted);
- cross-correlation with the 95% surrogate band and the main peak;
- the offset per paired cycle with its mean ± SD;
- the periodogram (the dominant period dashed);
- a results table.

**When it computes.** Changing a setting recomputes at once without the significance test, and the table then says
"press Run". **Run** also computes the surrogates, which takes about 2–3 s for 1000.

Checked by hand on a 49-frame test analysis (velocity range [16 49], so the default segment is [17 49]). That movie
oscillates weakly, so its numbers are only a check that the window works.

`tests/testCorrelationWindow.m`:
- the window on synthetic data: the default segment, the offset, "press Run" and then p, and five plots;
- at most two channels, one channel, and pairs with a third channel;
- the segment fields and drag kept in sync and clamped, and Default Segment;
- the time unit, invalid input and Reset;
- the button in the Results window: enabled only for Instantaneous Velocity, opening the window, the 3-frame fixture
  reported as too short without an error, and closing with the Results window.

## Correlation Analysis: plot the analyzed series; dominant period; guide (2026-12-07)

- **Markers off the peaks.** The velocity plot drew the raw velocity, but peaks are found on the preprocessed series
  (detrended, possibly smoothed), and the markers were placed at the sub-sample peak time with the raw value. Some
  markers therefore sat beside the visible bumps. The plot now draws the analyzed series (bold) with the markers on
  its peak frames and the pair lines between them. The raw velocity is drawn faintly over the whole range, shifted by
  its segment mean, to help choose a segment. The measures still use the sub-sample peak times.
- **Periodogram.** The dominant period was the highest peak over all frequencies, so leftover slow drift could win:
  on the 49-frame test movie it gave 158–198 s, about the whole segment, while the auto-correlation gave about 16 s.
  Now only periods that fit at least twice in the segment are searched (frequency ≥ 2 / duration), and the plot marks
  that limit (dotted). The same movie now gives 16.5 s, matching the auto-correlation.
  `testCorrelationAnalysis/dominantPeriodIgnoresSlowDrift` checks it with a strong drift and no detrending.
- **`docs/correlation_analysis_guide.md`:** a user guide covering:
  - the workflow, and how to read each plot and table row;
  - every parameter, with its default and when to change it (including what Min distance and the auto pairing window
    are);
  - the surrogate significance test and why phase randomization is the default;
  - limits, suggested methods text and references.

## Correlation Analysis: markers follow the settings; raw velocity optional (2026-12-07)

- **Markers did not follow the settings.** Changing Detrend (or any setting) did not seem to move the peak markers.
  The peaks were recomputed, but `cla` does not delete objects with `HandleVisibility 'off'`: the markers, pair
  lines, guide lines and segment shading. So old markers stayed on screen next to the new ones, and their number grew
  with each change. Each plot is now cleared with `delete(allchild(ax))`.
- **Two lines per channel.** The faint raw velocity ran almost parallel to the analyzed curve inside the segment and
  looked like a doubled line. It is now drawn only when **Show raw velocity** (below the segment) is ticked; it is
  off by default.

`testCorrelationWindow/plotFollowsSettingsAndRawIsOptional` changes Detrend three times and checks that there is
exactly one marker set per channel, at the current peak frames, and that the raw velocity appears only with the
checkbox. It fails without the fix.

## Correlation Analysis: manual peak correction (2026-12-07, beta2, phase 3)

On the velocity plot of the Correlation Analysis window:
- **A click on a peak marker removes that peak:** the nearest marker within about 0.6 frame and 8% of the plot height.
  A grey × marks it.
- **A click elsewhere near a curve adds a peak:** on the closest curve, within 15% of the plot height, snapped to the
  nearest local maximum (`correlationSnapToPeak`, now shared with `correlationPeaks`). A star marks it.
- **Undo:** clicking a star removes it again; clicking near a grey × brings that peak back. **Restore Auto-Detection**
  clears all edits.
- **Click versus drag:** a click is told from a segment drag by the distance moved (less than one frame interval).

Edits are stored per channel as frame numbers (`results.edits`, to be saved with the parameters in phase 4). They are
turned into segment indices for `correlationAnalyze` on each run, so they survive segment and setting changes. The
results table lists the added and removed peaks per channel.

`testCorrelationWindow/manualPeakCorrection` covers removing and restoring a peak, adding a peak missed at a high
prominence (clicked 2 s off and snapped), edits kept across a segment change, and Restore Auto-Detection.

## Correlation Analysis: saving settings and exporting (2026-12-07, beta2, phase 4)

**`correlationParameterFile`** writes and reads a "parameters" sheet: one setting per row, the name in column A and
the values from column B, like `parameters_post.xlsx`.
- **What it holds:** channels (by name), segment, all settings, and the manual peak edits per channel name.
- **Reading is by name,** so files with missing or reordered rows still load, with defaults for missing settings.
  Channels and edits are matched by channel name.
- **In the window:**
  - Save Parameters writes `sphincRedo/correlation_parameters.xlsx`, for this image or all images in the Results
    window. Edits are saved for this image only.
  - Load Parameters reads any such file.
  - The window loads the file automatically when it opens. The Results window passes the folder, the source
    Results_N.xlsx, the results name and all images' folders.

**`correlationExportResults`** writes `Correlation_Results_N_<ch1>-<ch2>.xlsx` (Export Results; the significance is
computed first if needed) with four sheets:
- results (the table as shown);
- periods (per cycle);
- offsets (per paired cycle);
- parameters (the rows above plus software version, date and source).

All times are in seconds.

**`correlationExportPlot`**, from a right-click menu on each of the five plots:
- **an image** through `print`: PNG/TIFF at a dpi, or PDF/EPS vector, with an optional width, height (cm) and font
  size. `exportgraphics` was tried first, but it crops the margins, so a plot set to 10 cm came out about 9 cm;
- **"Edit in New Window",** a copy in a normal figure;
- **a `.fig` plus a CSV** of every plotted line (series, x, y).

The plotted curves no longer catch clicks (`HitTest off`), so the menu, peak editing and dragging work anywhere on a
plot.

**Layout:** the settings panel rows are slightly more compact to make room for the new buttons. With three channels
the warnings list keeps about 8% of the panel height.

**Tests:** `tests/testCorrelationExport.m`, with new `uiputfile` and `inputdlg` stubs.

## Correlation Analysis guide: how the peaks are found (2026-12-08)

**Request:** explain in the guide how `findpeaks` finds the peaks.

**Added to the guide** (Parameters, "Peaks and pairing"): the steps `correlationPeaks` and `findpeaks` take, in order:
1. local maxima (the first point of a flat top; never the segment's ends);
2. the Min prominence filter, measured on the whole curve;
3. Min distance, from the tallest peak down;
4. manual corrections;
5. the parabolic sub-frame time.

There is also a worked example for Min distance.

**Correction:** the Min distance description. In `findpeaks` a smaller peak *at* Min distance from a taller one is
also removed (the test is inclusive), so peaks must be more than Min distance frames apart. With the default 2, kept
peaks are at least 3 frames apart. The guide said the default "rarely removes anything"; it removes a bump 2 frames
from a taller peak.

**Checked against:**
- the R2023b source (`findpeaks.m`: `findLocalMaxima`, `findExtents`, `findPeaksSeparatedByMoreThanMinPeakDistance`);
- a run in MATLAB: `findpeaks([0 1 0 2 0 0 1.5 0],'MinPeakDistance',2)` gives peaks 4 and 7 (2 is dropped);
- `findpeaks([0 1 1 0 2 0])` gives 2 (the first point of the flat top) and 5;
- `findpeaks([3 1 2 1 3])` gives only 3 (no peaks at the ends).

No code changed.

## Correlation Analysis: the velocity axis follows Z-score (2026-12-08)

**Problem:** switching **Z-score** on left the velocity plot's y axis at the old µm/s range. The z-scored curve (SD
units, mostly within ±3) was squeezed into a thin band around 0.

**Cause:** `finish_time_axes` reads the y limits to draw the segment shading over the full height and then sets them
again with `ylim`. That switches the axis to manual limits, so later redraws kept the first range.

**Fix** (`openCorrelationAnalysis`):
- `draw` sets `YLimMode` back to `'auto'` before drawing, so the limits fit the current curves.
- With Z-score, the optional raw velocity is divided by its SD in the segment, on the same scale as the analyzed
  curve.
- The y label reads "Velocity, processed (z-score, SD units)".
- The Z-score checkbox has a tooltip (mean 0, SD 1, mostly within −3 to 3; periods, correlations and offsets
  unchanged), and the prominence tooltip says absolute values are in SD units with Z-score.

**Guide:** a paragraph on Z-score: the name (z = (value − mean) / SD); the range after it (±1.4 for a sine-like
rhythm, 2–3 for sharp pulses); what it doesn't change; and when it helps (channels with very different amplitudes; an
absolute prominence threshold in SD units).

**Test:** `testCorrelationWindow/zScoreRescalesTheVelocityAxis` (velocities ×20). Off → on → off: each time the
axis contains the whole curve, is less than 3× its range, and the label matches; it returns to the first limits. It
fails on the previous code.

## Correlation Analysis: regularity from the auto-correlation; correlation time explained (2026-12-08)

**Problem:** the guide called the correlation time (where the auto-correlation first falls below 1/e) "a measure of
regularity". For an oscillation it is set mainly by the period. A regular rhythm of period P has the
auto-correlation cos(2πτ/P), which falls below 1/e at acos(1/e)/2π ≈ 0.19 P, however regular the rhythm is.

**Change:**
- `correlationXcorr` also returns `periodR`, the height of the first auto-correlation peak. It uses a parabolic
  height, like the parabolic lag, and is corrected for the overlap at that lag (× n/(n − lag)).
  - The correction is needed because `xcorr(...,'coeff')` divides by the energy of the whole series: a perfect
    rhythm with a 7-frame period in 49 frames would otherwise show 0.86.
  - The plotted curve stays uncorrected.
- The results table (and so the exported results sheet) has a row, "regularity (auto-correlation at one period)",
  after the auto-correlation period. The correlation time stays.

**Checked on synthetic signals** (49 frames at 6 s, 40 s period):

| Signal | Regularity | Correlation time |
|---|---|---|
| pure sine | 0.99 | 7.4 s |
| sine with a harmonic | 0.97 | 6.7 s |
| 15% period jitter | 0.93 | 7.4 s |
| sine + noise SD 0.5 | 0.71 | 6.8 s |
| white noise | 0.19 | 3.2 s |

The correlation time hardly moves for the rhythms, as expected.

**Guide:** the auto-correlation plot section and the results table explain both measures, with a rough guide for
regularity: above 0.7 steady, 0.3–0.7 variable or noisy, below 0.3 little rhythm.

**Tests:**
- `testCorrelationAnalysis/regularityAndCorrelationTime`: a pure sine gives about 1; noise lowers it; noise alone
  is lowest; the correlation time of a sine is 0.19 × its period.
- `testCorrelationWindow` checks the new table row.

## Correlation Analysis guide: why and how the trend is removed (2026-12-08)

**Request:** explain how the trend is found, whether the curve is zero-centered after detrending, and why
detrending is needed.

**Added to the guide** (Parameters, Preprocessing):
- **Why detrend:** a slow trend in the velocity disturbs each method.
  - Peaks are tilted or missed, and a trend inflates the range behind "% of range".
  - The auto-correlation decays slowly.
  - Two channels with a common trend correlate spuriously.
  - The periodogram is dominated by low frequencies.
- **How the trend is found:** fitted to the segment only, per channel.
  - Linear and Polynomial: least squares through `detrend`.
  - Baseline: `movmean` with `'Endpoints','shrink'`.
- **The order of the steps:** fill gaps, detrend, smooth, subtract the mean, Z-score.
- **Consequences:**
  - the analyzed curve always has mean 0, even with None;
  - the trend changes with the segment.
- **How to choose a method:** start with Linear; move to Polynomial or Baseline if the curve still bends or drifts;
  use the least flexible method that works.

Checked against `correlationPreprocess` and `correlationAnalyze`. No code changed.
