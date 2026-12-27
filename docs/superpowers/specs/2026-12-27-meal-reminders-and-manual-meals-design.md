# Meal reminders and meals without ingredients

Approved 27 December 2026.

## Why

Days end up half-logged because a meal is forgotten, or because its recipe
isn't written down yet.

## Meal reminders

- Defaults: breakfast 9:00, lunch 13:00, dinner 21:00. No snack reminder. Each
  time can be changed or turned off in the app.
- A meal already logged that day gets no reminder. Logging it clears a reminder
  that is showing.
- Phone unlocked: the banner stays until swiped away or tapped. Tapping opens
  that meal's add sheet.
- Phone locked: a "Log your lunch" screen with **Add meal** and **Dismiss** is
  waiting after unlocking.
- A reminder belongs to the day it fired for. Opened on a later day, it shows
  the date before anything is logged.

### Approaches

1. **Full-screen intent notification** (picked). Android keeps its banner up
   while unlocked and opens the activity behind the lock screen while locked.
2. Ordinary high-priority notification. Simpler, but the banner hides after a
   few seconds and isn't shown again on unlock.
3. Foreground service drawing an overlay. More control, but needs a permanent
   notification and the "draw over other apps" permission.

### Decisions

- Reminders are exact alarms, queued 30 days ahead and updated whenever the log
  or the settings change.
- Android uses the same intent for a tap and for the automatic opening, so
  `MainActivity` records whether the phone was locked when it arrived.
- Opening a reminder never closes other screens, so unsaved edits survive.
- Weight reminders no longer cancel every pending notification.

## Meals without ingredients

- With no ingredients, the meal editor shows calories (required) and protein
  (optional). Adding an ingredient hides them and the ingredients' total is
  used; removing them all brings the fields back.
- Stored on the recipe and only when it has no lines. Logging one creates an
  entry with fixed calories, linked to the recipe. Later changes to the meal
  never affect past days.
- Alternative considered: a hidden placeholder ingredient. No schema change,
  but it would leak into ingredient lists and the editor.

## Checks

Unit, database and widget tests cover the logic. Banner and unlock behaviour
depend on the phone and must be checked on a real one.
