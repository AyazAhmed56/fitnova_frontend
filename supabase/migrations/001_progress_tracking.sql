-- FitNova progress tracking. Run once in Supabase > SQL Editor.
-- Safe to run again. Tracking rows never reference meal_plans or workout_plans,
-- so plan expiry and regeneration cannot remove history.

-- What was scheduled on a day, copied from the plan that was active then.
create table if not exists public.daily_plans (
  user_id uuid not null references auth.users(id) on delete cascade,
  log_date date not null,
  calories numeric,
  protein_g numeric,
  carbs_g numeric,
  fat_g numeric,
  water_ml integer,
  planned_meals integer,
  workout_planned boolean,
  diet_plan_at timestamptz,
  workout_plan_at timestamptz,
  updated_at timestamptz not null default now(),
  primary key (user_id, log_date)
);

create table if not exists public.meal_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  log_date date not null,
  meal_key text not null,
  meal_type text not null default 'Meal',
  title text not null default '',
  status text not null check (status in ('completed', 'skipped')),
  planned boolean not null default true,
  calories numeric check (calories between 0 and 10000),
  protein_g numeric check (protein_g between 0 and 1000),
  carbs_g numeric check (carbs_g between 0 and 2000),
  fat_g numeric check (fat_g between 0 and 1000),
  diet_plan_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, log_date, meal_key)
);

create table if not exists public.water_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  log_date date not null,
  amount_ml integer not null check (amount_ml between 1 and 5000),
  created_at timestamptz not null default now()
);

-- Insert only: a new weight is a new row.
create table if not exists public.weight_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  log_date date not null,
  weight_kg numeric not null check (weight_kg between 20 and 400),
  created_at timestamptz not null default now()
);

create table if not exists public.workout_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  log_date date not null,
  day_name text not null default '',
  focus text not null default '',
  status text not null check (status in ('completed', 'partial')),
  duration_minutes integer check (duration_minutes between 0 and 600),
  planned_exercises integer not null default 0,
  completed_exercises integer not null default 0,
  workout_plan_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, log_date)
);

create table if not exists public.exercise_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  workout_log_id uuid not null references public.workout_logs(id) on delete cascade,
  log_date date not null,
  exercise_key text not null,
  exercise_name text not null,
  muscle_group text not null default 'Other',
  sets jsonb not null default '[]'::jsonb,
  set_count integer not null default 0,
  total_reps integer not null default 0,
  top_weight_kg numeric not null default 0,
  volume_kg numeric not null default 0,
  duration_seconds integer not null default 0,
  skipped boolean not null default false
);

create table if not exists public.body_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  log_date date not null,
  chest_cm numeric check (chest_cm between 20 and 300),
  waist_cm numeric check (waist_cm between 20 and 300),
  hips_cm numeric check (hips_cm between 20 and 300),
  arm_cm numeric check (arm_cm between 10 and 100),
  thigh_cm numeric check (thigh_cm between 20 and 150),
  body_fat_pct numeric check (body_fat_pct between 2 and 75),
  photo_path text,
  created_at timestamptz not null default now()
);

-- Manually entered habits, one row per day.
create table if not exists public.habit_logs (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  log_date date not null,
  sleep_hours numeric check (sleep_hours between 0 and 24),
  steps integer check (steps between 0 and 200000),
  updated_at timestamptz not null default now(),
  primary key (user_id, log_date)
);

create table if not exists public.user_achievements (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  achievement_key text not null,
  earned_at timestamptz not null default now(),
  primary key (user_id, achievement_key)
);

create table if not exists public.weekly_reports (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  week_start date not null,
  report jsonb not null,
  created_at timestamptz not null default now(),
  primary key (user_id, week_start)
);

create index if not exists water_logs_user_date on public.water_logs (user_id, log_date);
create index if not exists weight_logs_user_date on public.weight_logs (user_id, log_date);
create index if not exists exercise_logs_user_date on public.exercise_logs (user_id, log_date);
create index if not exists exercise_logs_user_key on public.exercise_logs (user_id, exercise_key, log_date);
create index if not exists exercise_logs_session on public.exercise_logs (workout_log_id);
create index if not exists body_logs_user_date on public.body_logs (user_id, log_date);

create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

do $$
declare t text;
begin
  foreach t in array array['daily_plans', 'meal_logs', 'workout_logs', 'habit_logs'] loop
    execute format('drop trigger if exists touch on public.%I', t);
    execute format(
      'create trigger touch before update on public.%I
       for each row execute function public.touch_updated_at()', t);
  end loop;

  -- Every table: a signed-in user sees and changes only their own rows.
  foreach t in array array['daily_plans', 'meal_logs', 'water_logs', 'weight_logs',
    'workout_logs', 'exercise_logs', 'body_logs', 'habit_logs',
    'user_achievements', 'weekly_reports'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists own_rows on public.%I', t);
    execute format(
      'create policy own_rows on public.%I for all to authenticated
       using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- An exercise row must belong to a workout of the same user.
drop policy if exists own_rows on public.exercise_logs;
create policy own_rows on public.exercise_logs for all to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid() and exists (
      select 1 from public.workout_logs w
      where w.id = workout_log_id and w.user_id = auth.uid()));

-- Saves one day's workout and its exercises together, replacing an earlier save.
create or replace function public.save_workout(session jsonb, exercises jsonb)
returns uuid language plpgsql security invoker set search_path = public as $$
declare session_id uuid;
begin
  insert into workout_logs (log_date, day_name, focus, status, duration_minutes,
    planned_exercises, completed_exercises, workout_plan_at)
  values ((session->>'log_date')::date, coalesce(session->>'day_name', ''),
    coalesce(session->>'focus', ''), session->>'status',
    (session->>'duration_minutes')::integer,
    (session->>'planned_exercises')::integer,
    (session->>'completed_exercises')::integer,
    (session->>'workout_plan_at')::timestamptz)
  on conflict (user_id, log_date) do update set
    day_name = excluded.day_name, focus = excluded.focus, status = excluded.status,
    duration_minutes = excluded.duration_minutes,
    planned_exercises = excluded.planned_exercises,
    completed_exercises = excluded.completed_exercises,
    workout_plan_at = excluded.workout_plan_at
  returning id into session_id;

  delete from exercise_logs where workout_log_id = session_id;

  insert into exercise_logs (workout_log_id, log_date, exercise_key, exercise_name,
    muscle_group, sets, set_count, total_reps, top_weight_kg, volume_kg,
    duration_seconds, skipped)
  select session_id, (session->>'log_date')::date, e->>'exercise_key',
    e->>'exercise_name', coalesce(e->>'muscle_group', 'Other'),
    coalesce(e->'sets', '[]'::jsonb), (e->>'set_count')::integer,
    (e->>'total_reps')::integer, (e->>'top_weight_kg')::numeric,
    (e->>'volume_kg')::numeric, (e->>'duration_seconds')::integer,
    (e->>'skipped')::boolean
  from jsonb_array_elements(exercises) e;

  return session_id;
end $$;

-- All-time totals, counted in the database.
create or replace function public.progress_totals()
returns jsonb language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'meals', (select count(*) from meal_logs
              where user_id = auth.uid() and status = 'completed'),
    'full_diet_days', (select count(*) from daily_plans p
              where p.user_id = auth.uid() and p.planned_meals > 0
              and p.planned_meals <= (select count(*) from meal_logs m
                where m.user_id = p.user_id and m.log_date = p.log_date
                and m.planned and m.status = 'completed')),
    'workouts', (select count(*) from workout_logs
              where user_id = auth.uid() and status = 'completed'),
    'records', (select count(*) from (
              select top_weight_kg > max(top_weight_kg) over (
                partition by exercise_key order by log_date
                rows between unbounded preceding and 1 preceding) as better
              from exercise_logs
              where user_id = auth.uid() and top_weight_kg > 0) r where better),
    'nutrition_days', (select count(*) from daily_plans p
              where p.user_id = auth.uid() and p.calories > 0
              and (select sum(m.calories) from meal_logs m
                where m.user_id = p.user_id and m.log_date = p.log_date
                and m.status = 'completed')
                between p.calories * 0.9 and p.calories * 1.1),
    'active_dates', (select coalesce(jsonb_agg(d order by d), '[]'::jsonb) from (
              select log_date d from meal_logs
                where user_id = auth.uid() and status = 'completed'
              union select log_date from workout_logs where user_id = auth.uid()) a),
    'workout_dates', (select coalesce(jsonb_agg(log_date order by log_date), '[]'::jsonb)
              from workout_logs where user_id = auth.uid()));
$$;

-- Best lift and reps per exercise, over all time.
create or replace view public.exercise_bests with (security_invoker = true) as
  select user_id, exercise_key, max(exercise_name) as exercise_name,
    max(muscle_group) as muscle_group, max(top_weight_kg) as best_weight_kg,
    max(total_reps) as best_reps, max(volume_kg) as best_volume_kg,
    max(duration_seconds) as best_duration_seconds, count(*) as times
  from public.exercise_logs where not skipped
  group by user_id, exercise_key;

revoke all on public.exercise_bests from anon;
grant select on public.exercise_bests to authenticated;
revoke execute on function public.save_workout(jsonb, jsonb) from public, anon;
revoke execute on function public.progress_totals() from public, anon;
grant execute on function public.save_workout(jsonb, jsonb) to authenticated;
grant execute on function public.progress_totals() to authenticated;

-- Private progress photos: each user has a folder named after their id.
do $$
begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public)
    values ('progress-photos', 'progress-photos', false)
    on conflict (id) do update set public = false;

    drop policy if exists own_progress_photos on storage.objects;
    create policy own_progress_photos on storage.objects for all to authenticated
      using (bucket_id = 'progress-photos'
             and (storage.foldername(name))[1] = auth.uid()::text)
      with check (bucket_id = 'progress-photos'
             and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
end $$;
