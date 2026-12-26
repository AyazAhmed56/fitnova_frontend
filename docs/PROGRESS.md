# Progress tracking and analytics

The **Progress** tab has three views, OVERALL, DIET and WORKOUT, each split into
short pages. The calendar button picks 7 days, 30 days, 3 months, 6 months,
1 year or a custom range. The download button saves a PDF report with charts for
that range.

Logging happens where the plans are:

- **Diet** tab: tick meals, skip or edit them, add extra food and water.
- **Today's workout**: tick exercises, adjust reps and weight, then save.

## Setup

1. **Database (required).** Open Supabase, then SQL Editor, paste all of
   `supabase/migrations/001_progress_tracking.sql` and run it. Running it again
   is safe. Until then the tab says tracking is not set up.
2. **Check storage.** Under Storage there should be a private bucket named
   `progress-photos`.
3. **Backend (for the AI weekly report only).** Push the backend and let Render
   redeploy. It uses variables the service already needs: `SUPABASE_URL`,
   `SUPABASE_SERVICE_ROLE_KEY` and `GEMINI_API_KEY`. The service role key stays
   on the server.
4. **App.** `flutter pub get`, then release as usual with `tool/release.py`.

## How data flows

Activity is logged by the user, stored in tracking tables, summarised by
`lib/progress/analytics.dart`, then shown on the three dashboards. The weekly
report sends those totals to the backend, which asks Gemini to write them up.

| Table | Holds |
| --- | --- |
| `daily_plans` | What the active plans scheduled for a day |
| `meal_logs` | Meals eaten or skipped, and extra food |
| `water_logs`, `weight_logs` | One row per entry |
| `workout_logs`, `exercise_logs` | Sessions and their exercises |
| `body_logs` | Measurements and photo paths |
| `habit_logs` | Sleep and steps, typed in |
| `user_achievements`, `weekly_reports` | Earned badges, saved reports |

Tracking tables do not reference the plan tables, so the 48 hour diet expiry and
30 day workout expiry never remove history. Row Level Security limits every
table and the photo folder to its owner.

## Rules used in the calculations

- A day with nothing logged is unknown. It is left out of averages, not counted
  as zero.
- A meal counts as eaten only after an explicit tick or button. Opening a recipe
  does nothing.
- A workout counts only after it is saved and the duration confirmed. It is *partial*
  when any exercise was skipped or left empty. There is one session per day.
- *Missed* means a workout was scheduled on a past day and none was logged.
- Streaks continue over scheduled rest days.
- Days are calendar days in the device's local time zone.

### Fitness score (0 to 100)

| Part | Weight | Measure |
| --- | --- | --- |
| Diet consistency | 30 | Planned meals eaten |
| Workout consistency | 30 | Scheduled sessions done |
| Nutrition achievement | 20 | Closeness to calorie and protein targets |
| Healthy habits | 20 | Water, sleep (8 h) and steps (8000) |

A part without data is left out and the others are reweighted. Weights and
goals are constants at the top of `analytics.dart`.

## Limits

- The schedule is recorded when the app is opened. Days after a plan was made
  are filled in while that plan is still stored; if a plan is replaced after a
  long absence, the days in between have no schedule.
- Sleep and steps are manual. There is no phone health integration.
- Meals, water, weight and workouts are logged for today only.
- Exercise ticks on Home and Today's Workout are the same list. They join the
  history only when the workout is saved.

## Testing

`flutter test test/progress_analytics_test.dart` covers the calculations.

Manual check after the migration:

1. New account: every view shows empty states, no invented numbers.
2. Tick a meal on the Diet tab, open Progress > DIET: it shows as eaten.
3. Skip a meal, add extra food, add water and undo it.
4. Log two weights: both stay in the history.
5. Save a workout with one exercise unticked: it saves as partial.
6. Regenerate a plan: earlier history is still there.
7. Sign in as a second user: nothing from the first account is visible.

## Profile photos

Run `supabase/migrations/002_profile_photos.sql` once in the Supabase SQL Editor. It creates the private `profile-photos` bucket with per-user policies.
