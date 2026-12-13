-- Auth creates the profile; user metadata never controls account privileges.
create function public.create_renter_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(id, full_name, phone_number, country)
  values (new.id, new.raw_user_meta_data ->> 'full_name',
          new.raw_user_meta_data ->> 'phone_number', new.raw_user_meta_data ->> 'country')
  on conflict (id) do nothing;
  return new;
end $$;
revoke all on function public.create_renter_profile() from public;
create trigger milex_create_renter_profile after insert on auth.users
for each row execute function public.create_renter_profile();
