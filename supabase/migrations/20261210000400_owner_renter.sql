-- Existing admin assignments become Owner assignments; prevent multiple Owners.
create unique index milex_one_owner on public.admin_roles ((true));

create function public.current_account_type() returns text
language sql stable security definer set search_path = '' as $$
  select case when auth.uid() is null then null
    when exists(select 1 from public.admin_roles where user_id=auth.uid()) then 'owner'
    else 'renter' end;
$$;
revoke all on function public.current_account_type() from public;
grant execute on function public.current_account_type() to authenticated;

-- Owner catalog and renter management is enforced in PostgreSQL.
create policy owner_profiles_read on public.profiles for select to authenticated using ((select public.is_milex_admin()));
create policy owner_categories_read on public.car_categories for select to authenticated using ((select public.is_milex_admin()));
create policy owner_categories_insert on public.car_categories for insert to authenticated with check ((select public.is_milex_admin()));
create policy owner_categories_update on public.car_categories for update to authenticated using ((select public.is_milex_admin())) with check ((select public.is_milex_admin()));
create policy owner_cars_read on public.cars for select to authenticated using ((select public.is_milex_admin()));
create policy owner_cars_insert on public.cars for insert to authenticated with check ((select public.is_milex_admin()));
create policy owner_cars_update on public.cars for update to authenticated using ((select public.is_milex_admin())) with check ((select public.is_milex_admin()));
grant insert, update on public.car_categories, public.cars to authenticated;
