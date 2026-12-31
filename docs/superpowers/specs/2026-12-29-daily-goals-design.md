# Daily calorie and protein goals

Approved 29 December 2026.

## Why

See how the day compares with the goals, to decide what to eat next without
doing the maths.

## Design

- A note at the top of each day replaces the plain totals: eaten / goal
  and what's left, with calories and protein side by side. No progress bars
  (removed 31 December to keep the note small).
- Tap it to set either goal, both, or clear them.
- With no goals, the plain totals stay, with a small "Set goals" link. With
  one goal, the other nutrient shows only its total.
- Over the calorie goal: "120 over", in a neutral colour. Protein goal met:
  "Goal reached".
- One pair of goals for every day, past days included. Logged food is untouched.
- Goals are stored in the app's database; updating keeps existing data.

Not included: goals per weekday, goal history, a home screen widget.

## Approaches

1. **In the app, at the top of the day** (picked). Next to the totals, updates
   as food is logged.
2. Home screen widget. Visible without opening the app, but a much bigger job.
   Could be added later using the same goals.
