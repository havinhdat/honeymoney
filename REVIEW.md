# Review Guide

Instructions for a review of a change in this repo, by a person or by Claude.

## Before the review

Read `CLAUDE.md` and each file in `.claude/rules/` whose `paths` match the changed files.

## Severity

| Level | Meaning | Examples |
|-------|---------|----------|
| Blocker | Do not merge | Wrong money result, data loss, crash, leaked secret or real expense data, log statement |
| Major | Correct before merge | Broken rule, hidden error, no test for a money calculation, no accessibility label |
| Minor | Optional | Unclear name, view that is too long |

## Check

1. **Money:** no `Double`, VND stored, original amount and rate kept for foreign expenses, hidden major total shown.
2. **Data:** no lost input or records, stored fields not removed or renamed.
3. **Two people:** the change works when both people edit at the same time, and when one is offline.
4. **Privacy:** no secrets, no real data, no third party that gets data. Only the iCloud of the owner has it.
5. **Logging:** no `print`, `Logger`, `os_log`, `NSLog`, `dump` or `debugPrint`.
6. **UI:** system components, no extra tap to enter an expense, works in dark mode, with large text and with VoiceOver.
7. **Tests:** new behavior has a test, and the full suite passes.

## Do not report

- Formatting that Xcode corrects
- Problems in code that the change does not touch, unless they are blockers
- Personal preference with no rule behind it

## Format

For each finding, give the severity, `file:line`, the input or state that fails, and a proposed correction. If there are no findings, say so.
