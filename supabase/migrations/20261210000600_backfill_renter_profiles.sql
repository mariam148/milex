-- Preserve existing profiles while making previously registered users visible to the Owner.
insert into public.profiles(id, full_name, phone_number, country)
select id, raw_user_meta_data ->> 'full_name', raw_user_meta_data ->> 'phone_number', raw_user_meta_data ->> 'country'
from auth.users
on conflict (id) do nothing;
