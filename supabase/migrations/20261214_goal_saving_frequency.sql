-- Run once in Supabase SQL Editor to sync daily/weekly/monthly goal schedules.
alter table public.goals
  add column if not exists saving_frequency text not null default 'monthly';

alter table public.goals
  drop constraint if exists goals_saving_frequency_check;

alter table public.goals
  add constraint goals_saving_frequency_check
  check (saving_frequency in ('daily', 'weekly', 'monthly'));
