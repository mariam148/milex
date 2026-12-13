create table public.onboarding_drafts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  step text not null default 'photo' check (step in ('photo','license','address','complete')),
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
alter table public.onboarding_drafts enable row level security;
create policy onboarding_owner_select on public.onboarding_drafts for select to authenticated using (user_id = (select auth.uid()));
create policy onboarding_owner_insert on public.onboarding_drafts for insert to authenticated with check (user_id = (select auth.uid()));
create policy onboarding_owner_update on public.onboarding_drafts for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
revoke all on public.onboarding_drafts from public, anon, authenticated;
grant select, insert, update on public.onboarding_drafts to authenticated;
