---
name: finish-task
description: Wrap up a finished change in Sphinctalyzer - run the tests that cover it, update the docs it touches (development notes, tests/README, build/README, README), and commit it as separate code, tests and docs commits. Use when the user says a task is done, asks to commit a change, or runs /finish-task.
---

# Finish a task

Wrap up the change the user has been working on. Work through the steps in order and report at the end.

## 1. See what changed
- `git status --short` and `git diff` (plus `git diff --cached`). Leave out files that must never be committed:
  `test_datasets/Spincdata_back/`, `docs/v0.3.0_release_followups.md`, anything under `build/output/`, `.asv` files.
- Group the changes into code (`src/`, `build/*.m`, `build/*.template`, `build/*.js`), tests (`tests/`), and docs
  (`*.md`, `docs/`). If the changes cover more than one task, ask which belong together before committing.

## 2. Run the tests
- MATLAB R2023b only: `/Applications/MATLAB_R2023b.app/bin/matlab -batch "..."`.
- Run the test files that cover the change first, then the whole suite if code changed:
  `r = runtests('tests'); fprintf('RESULT %d passed, %d failed\n', nnz([r.Passed]), nnz(~[r.Passed]))`.
  The whole suite takes about 10 minutes; run it in the background and wait for it.
- Error messages printed during the run come from tests that check error dialogs on purpose; judge by the result line.
- If something fails, stop, show the failure and fix it with the user before committing.
- If the change added behavior with no test, say so and offer to add one.

## 3. Update the docs the change touches
- `docs/development_notes.md`: add a dated section (`## <Title> (YYYY-MM-DD)`) at the end: what changed, why, and
  how it was checked. Match the style of the entries above it.
- `tests/README.md`: describe new or changed tests in the table (and stubs or fixtures if they changed).
- `build/README.md`: anything about building, the launcher or the package.
- `README.md`: anything users see (new controls, changed defaults, new files in results folders).
- If the change affects what the manual should say, add a line to the "Later" manual notes in
  `docs/v0.3.0_release_followups.md` (local file, not committed).

## 4. Commit
- Separate commits, in this order, each only with its own files: code, then tests, then docs.
- Messages: a short imperative subject (what the change does for users), a blank line, then a body explaining
  what changed and why, wrapped at about 72 characters. End every message with
  `Co-Authored-By: Claude <noreply@anthropic.com>`.
- Write each message to a file in the scratchpad and use `git commit -F <file>` (`-F -` does not work here).
- Do not push, tag, or change GitHub releases unless the user asks.

## 5. Report
In a few lines: the commits (short hash and subject), the test result, the docs updated, anything left out on
purpose, and that nothing is pushed.
