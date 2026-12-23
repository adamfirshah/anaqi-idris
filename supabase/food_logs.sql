-- Run this once in Supabase SQL Editor.
-- Solid-food logs, amount eaten, and Idris's reaction.

create table if not exists public.food_logs (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  logged_at timestamptz not null default now(),
  food_name text not null check (char_length(trim(food_name)) between 1 and 80),
  spoon_count integer check (spoon_count between 1 and 10),
  amount_eaten text not null default 'half'
    check (amount_eaten in ('finish', 'half', 'not_finish')),
  reaction text not null check (reaction in ('like', 'dislike', 'neutral')),
  food_status text not null default 'tried_before'
    check (food_status in ('first_try', 'tried_before', 'favourite')),
  allergens text[] not null default '{}',
  allergy_reaction text not null default 'none'
    check (
      allergy_reaction in (
        'none', 'rash', 'vomiting', 'diarrhoea', 'swelling', 'other'
      )
    ),
  logged_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

-- Upgrade installations created before amount_eaten replaced the spoon slider.
alter table public.food_logs
  add column if not exists amount_eaten text not null default 'half';
alter table public.food_logs
  add column if not exists food_status text not null default 'tried_before';
alter table public.food_logs
  add column if not exists allergens text[] not null default '{}';
alter table public.food_logs
  add column if not exists allergy_reaction text not null default 'none';
alter table public.food_logs
  alter column spoon_count drop not null;
alter table public.food_logs
  drop constraint if exists food_logs_amount_eaten_check;
alter table public.food_logs
  add constraint food_logs_amount_eaten_check
  check (amount_eaten in ('finish', 'half', 'not_finish'));
alter table public.food_logs
  drop constraint if exists food_logs_food_status_check;
alter table public.food_logs
  add constraint food_logs_food_status_check
  check (food_status in ('first_try', 'tried_before', 'favourite'));
alter table public.food_logs
  drop constraint if exists food_logs_allergy_reaction_check;
alter table public.food_logs
  add constraint food_logs_allergy_reaction_check
  check (
    allergy_reaction in (
      'none', 'rash', 'vomiting', 'diarrhoea', 'swelling', 'other'
    )
  );

create index if not exists food_logs_family_logged_at_idx
  on public.food_logs (family_id, logged_at desc);

alter table public.food_logs enable row level security;

drop policy if exists "Family members can read food logs" on public.food_logs;
create policy "Family members can read food logs"
  on public.food_logs for select
  using (
    family_id in (
      select family_id from public.family_members where user_id = auth.uid()
    )
  );

drop policy if exists "Family members can insert food logs" on public.food_logs;
create policy "Family members can insert food logs"
  on public.food_logs for insert
  with check (
    logged_by = auth.uid()
    and family_id in (
      select family_id from public.family_members where user_id = auth.uid()
    )
  );

drop policy if exists "Family members can delete food logs" on public.food_logs;
create policy "Family members can delete food logs"
  on public.food_logs for delete
  using (
    family_id in (
      select family_id from public.family_members where user_id = auth.uid()
    )
  );

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'food_logs'
  ) then
    alter publication supabase_realtime add table public.food_logs;
  end if;
end
$$;

-- Make the new table available to the REST API immediately.
notify pgrst, 'reload schema';
