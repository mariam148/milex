-- Additive MVP guards. Existing records are preserved.
create function public.guard_mvp_booking() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if public.is_milex_admin() then raise exception 'Owners manage requests; only renters may book'; end if;
  if new.pickup_at < now() then raise exception 'Pickup must be in the future'; end if;
  if new.return_at > new.pickup_at + interval '365 days' then raise exception 'Rental duration exceeds 365 days'; end if;
  if not exists(select 1 from public.onboarding_drafts where user_id=auth.uid() and step='complete') then
    raise exception 'Complete onboarding before booking';
  end if;
  if exists(select 1 from public.bookings b where b.car_id=new.car_id and b.status='confirmed'
    and tstzrange(b.pickup_at,b.return_at,'[)') && tstzrange(new.pickup_at,new.return_at,'[)')) then
    raise exception 'Car is reserved for these dates';
  end if;
  return new;
end $$;
revoke all on function public.guard_mvp_booking() from public;
create trigger guard_mvp_booking before insert on public.bookings for each row execute function public.guard_mvp_booking();

-- Reject publication with missing essential display values.
alter table public.cars add constraint cars_mvp_display check (
  btrim(brand) <> '' and btrim(model) <> '' and btrim(location) <> ''
  and model_year between 1950 and 2200
) not valid;
