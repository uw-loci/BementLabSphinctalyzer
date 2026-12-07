---
name: beta-build
description: Make the next Sphinctalyzer beta test build - bump the version to the next beta, commit, tag and push (after asking), build the standalone app with buildStandalone, check the package, and draft "New in betaN" notes for collaborators. Use when the user asks for a beta or test build, or runs /beta-build.
disable-model-invocation: true
---

# Make a beta build

Builds for collaborators to test before a release. The version lives only in `src/sphinctalyzerVersion.m`; see the
"Beta builds" section of `build/README.md`.

## 1. Check the starting point
- On a branch, not `main` (normally `revise-for-paper`), with no uncommitted changes in `src/` or `bfmatlab/`.
  If there are, stop and suggest `/finish-task` first.
- Read the current version in `src/sphinctalyzerVersion.m` and list tags with `git tag -l 'v*'`.
- The next version: `0.3.0-beta1` becomes `0.3.0-beta2`, and so on. Tags are lowercase: `v0.3.0-beta2`.
  Confirm the version with the user.

## 2. Bump the version
- Set the version string in `src/sphinctalyzerVersion.m` (nothing else changes; the build passes only the numeric
  part to MATLAB Compiler).
- Commit it alone: `Set the version to <version> for collaborator testing`, ending with
  `Co-Authored-By: Claude <noreply@anthropic.com>` (message from a file, `git commit -F <file>`).

## 3. Tag and push (ask first)
- Ask the user before tagging and pushing; both are public.
- `git tag -a v<version> -m "Sphinctalyzer v<version> (for collaborator testing)"`, then
  `git push origin <branch>` and `git push origin v<version>`.
- No GitHub release for betas unless the user asks.

## 4. Build
- MATLAB R2023b: `/Applications/MATLAB_R2023b.app/bin/matlab -batch "addpath('build'); buildStandalone"`, run in the
  background (it runs all tests first, then MATLAB Compiler; about 15 minutes). Wait for it to finish.
- Error messages from the tests during the build are expected; check the `Tests:` line and the `Built` / `zip:` lines.

## 5. Check the package
Unzip the zip the way Finder does, into a new folder in the scratchpad: `ditto -x -k <zip> <folder>`. Then check:
- `Launch Sphinctalyzer.command` is executable, has its icon (`xattr` lists `com.apple.FinderInfo` and
  `com.apple.ResourceFork`) and shows the new version.
- `parameters.csv` and `parameters.mat` are in the package.
- `NSRequiresAquaSystemAppearance` is `true` in `sphinctalyzerInitializerGUI.app/Contents/Info.plist`.
- `build_info.txt` shows the version, the tagged commit and all tests passed.
Then reveal the zip in Finder (`open -R <zip>`).

## 6. Notes for collaborators
- Draft "New in <version>" from `git log v<previous>..v<version>` and the development notes: written for lab
  members who use the app, not developers. Group it as new features, changes, fixes, and "please try".
- Remind the user to upload the zip to Drive as a new file and update the Google Doc's title and link.
- Record the build (tag, commit, zip name) in the local `docs/v0.3.0_release_followups.md`.

## 7. Report
The version, tag and commit, the test result, the zip path and size, the package checks, and what was pushed.
