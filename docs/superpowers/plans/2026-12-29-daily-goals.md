# Daily goals Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Show progress against calorie and protein goals at the top of each day.

**Architecture:** One-row drift table read through a stream provider. A
`GoalsNote` widget replaces the totals row in `DayView` and opens a dialog.

**Tech Stack:** Flutter, drift, Riverpod (all already used).

**Spec:** `docs/superpowers/specs/2026-12-29-daily-goals-design.md`

## Global Constraints

- Schema 5 to 6 by migration; existing data is kept.
- Copy: "Set goals", "550 left", "45 g left", "120 over", "Goal reached".
- Going over uses a neutral colour, never the error colour.
- No new dependencies.

## Review Focus

- Goal of 0 or text that isn't a number: refused with a message (Task 2).
- Only one goal set: the other nutrient still shows its total (Task 2).
- Clearing both goals: the plain totals come back (Task 2).
- Decimals: eaten + left always equals the goal as displayed (Task 2).
- Narrow phone with large text: the note does not overflow (Task 2).

### Task 1: Store goals

**Files:** `lib/data/database.dart` (+ generated), `lib/providers.dart`,
`test/goals_test.dart`

**Produces:** table `DailyGoals` (data class `Goals`; `id`, nullable `kcal`,
`protein`), `Stream<Goals?> watchGoals()`,
`Future<void> saveGoals({double? kcal, double? protein})`, `goalsProvider`.

- [x] Test: null before saving; saving twice keeps one row with the last
  values; upgrading a version 5 database keeps its entries and can save goals.
- [x] Run `flutter test test/goals_test.dart`: fails.
- [x] Implement, regenerate with `dart run build_runner build`; test passes.
- [x] Commit.

### Task 2: Show and edit goals

**Files:** `lib/screens/goals_note.dart` (new), `lib/screens/today_screen.dart`,
`README.md`, `test/goals_test.dart`

**Consumes:** Task 1. **Produces:** `GoalsNote({required Nutr total})`,
`showGoalsDialog(BuildContext, {Goals? initial})`.

- [x] Widget tests for the copy above, setting, clearing and every Review
  Focus line.
- [x] Run them: fail. Implement; they pass.
- [x] `flutter test` and `flutter analyze` are clean; check a screenshot.
- [x] Update README; commit.
