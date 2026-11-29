-- Run this once in Supabase SQL Editor.
-- Solid-food logs, spoon count, and Idris's reaction.

create table if not exists public.food_logs (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  logged_at timestamptz not null default now(),
  food_name text not null check (char_length(trim(food_name)) between 1 and 80),
  spoon_count integer not null check (spoon_count between 1 and 10),
  reaction text not null check (reaction in ('like', 'dislike', 'neutral')),
  logged_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create index if not exists food_logs_family_logged_at_idx
  on public.food_logs (family_id, logged_at desc);

alter table public.food_logs enable row level security;

create policy "Family members can read food logs"
  on public.food_logs for select
  using (
    family_id in (
      select family_id from public.family_members where user_id = auth.uid()
    )
  );

create policy "Family members can insert food logs"
  on public.food_logs for insert
  with check (
    logged_by = auth.uid()
    and family_id in (
      select family_id from public.family_members where user_id = auth.uid()
    )
  );

create policy "Family members can delete food logs"
  on public.food_logs for delete
  using (
    family_id in (
      select family_id from public.family_members where user_id = auth.uid()
    )
  );

alter publication supabase_realtime add table public.food_logs;

-- Make the new table available to the REST API immediately.
notify pgrst, 'reload schema';
