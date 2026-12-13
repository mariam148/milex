-- MILEX local backend. Privileged operations use server-owned roles, never JWT user metadata.
create extension if not exists btree_gist with schema extensions;

create table public.admin_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
alter table public.admin_roles enable row level security;
revoke all on public.admin_roles from public, anon, authenticated;

create function public.is_milex_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.admin_roles where user_id = (select auth.uid()));
$$;
revoke all on function public.is_milex_admin() from public;
grant execute on function public.is_milex_admin() to authenticated;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text, phone_country_code text, phone_number text,
  phone_e164 text, phone_verified boolean not null default false,
  country text, city text, district text, street text, building text, apartment text, postal_code text,
  photo_path text, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  constraint verified_phone_format check (not phone_verified or (phone_e164 is not null and phone_e164 ~ '^\+[1-9][0-9]{1,14}$')),
  constraint profile_photo_path check (photo_path is null or split_part(photo_path, '/', 1) = id::text)
);
create unique index profiles_verified_phone_unique on public.profiles(phone_e164) where phone_verified;
alter table public.profiles enable row level security;
create policy profiles_read on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy profiles_insert on public.profiles for insert to authenticated with check (id = (select auth.uid()) and not phone_verified and phone_e164 is null);
create policy profiles_update on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant insert (id, full_name, phone_country_code, phone_number, country, city, district, street, building, apartment, postal_code, photo_path) on public.profiles to authenticated;
grant update (full_name, country, city, district, street, building, apartment, postal_code, photo_path) on public.profiles to authenticated;

-- Phone edits clear trusted verification; verifying a number requires a future trusted provider.
create function public.set_profile_phone(p_country_code text, p_number text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'authentication required'; end if;
  update public.profiles set phone_country_code = p_country_code, phone_number = p_number,
    phone_e164 = null, phone_verified = false, updated_at = now() where id = auth.uid();
  if not found then raise exception 'profile not found'; end if;
end $$;
revoke all on function public.set_profile_phone(text,text) from public;
grant execute on function public.set_profile_phone(text,text) to authenticated;

create table public.driver_licenses (
  id uuid primary key default gen_random_uuid(), owner_id uuid not null unique references auth.users(id) on delete cascade,
  license_number text not null check (btrim(license_number) <> ''), issuing_country text not null check (btrim(issuing_country) <> ''),
  expiry_date date not null, verification_status text not null default 'pending_verification'
    check (verification_status in ('pending_verification','verified','rejected','expired')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique(id, owner_id)
);
create table public.user_documents (
  id uuid primary key default gen_random_uuid(), owner_id uuid not null references auth.users(id) on delete cascade,
  license_id uuid not null, kind text not null check (kind in ('license_front','license_back')),
  object_path text not null unique, created_at timestamptz not null default now(),
  foreign key (license_id, owner_id) references public.driver_licenses(id, owner_id) on delete cascade,
  check (split_part(object_path, '/', 1) = owner_id::text), unique(license_id, kind)
);
create index user_documents_owner_idx on public.user_documents(owner_id);
alter table public.driver_licenses enable row level security;
alter table public.user_documents enable row level security;
create policy licenses_read on public.driver_licenses for select to authenticated using (owner_id = (select auth.uid()) or (select public.is_milex_admin()));
create policy docs_read on public.user_documents for select to authenticated using (owner_id = (select auth.uid()) or (select public.is_milex_admin()));
revoke all on public.driver_licenses, public.user_documents from anon, authenticated;
grant select on public.driver_licenses, public.user_documents to authenticated;

create function public.save_license(p_number text, p_country text, p_expiry date) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if auth.uid() is null then raise exception 'authentication required'; end if;
  if p_expiry <= current_date then raise exception 'license must expire in the future'; end if;
  insert into public.driver_licenses(owner_id,license_number,issuing_country,expiry_date)
    values(auth.uid(),p_number,p_country,p_expiry)
  on conflict(owner_id) do update set license_number=excluded.license_number, issuing_country=excluded.issuing_country,
    expiry_date=excluded.expiry_date, verification_status='pending_verification', updated_at=now()
  returning id into v_id;
  return v_id;
end $$;
create function public.register_license_document(p_license uuid, p_kind text, p_path text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  if auth.uid() is null or split_part(p_path,'/',1) <> auth.uid()::text then raise exception 'unauthorized'; end if;
  if not exists(select 1 from public.driver_licenses where id=p_license and owner_id=auth.uid()) then raise exception 'license not found'; end if;
  if not exists(select 1 from storage.objects where bucket_id='identity-documents' and name=p_path and owner_id=auth.uid()::text) then raise exception 'object not found'; end if;
  insert into public.user_documents(owner_id,license_id,kind,object_path) values(auth.uid(),p_license,p_kind,p_path) returning id into v_id;
  update public.driver_licenses set verification_status='pending_verification', updated_at=now() where id=p_license;
  return v_id;
end $$;
create function public.delete_license_document(p_document uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare v_path text; v_license uuid;
begin
  delete from public.user_documents where id=p_document and owner_id=auth.uid() returning object_path,license_id into v_path,v_license;
  if not found then raise exception 'document not found'; end if;
  update public.driver_licenses set verification_status='pending_verification',updated_at=now() where id=v_license;
  return v_path; -- Client must subsequently delete the object through Storage API.
end $$;
create function public.review_license(p_license uuid, p_status text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_milex_admin() then raise exception 'admin required'; end if;
  if p_status not in ('verified','rejected') then raise exception 'invalid review'; end if;
  if p_status='verified' and (select count(*) from public.user_documents where license_id=p_license) <> 2 then raise exception 'both license images required'; end if;
  update public.driver_licenses set verification_status=p_status, updated_at=now() where id=p_license and expiry_date > current_date;
  if not found then raise exception 'license missing or expired'; end if;
end $$;
revoke all on function public.save_license(text,text,date), public.register_license_document(uuid,text,text), public.delete_license_document(uuid), public.review_license(uuid,text) from public;
grant execute on function public.save_license(text,text,date), public.register_license_document(uuid,text,text), public.delete_license_document(uuid), public.review_license(uuid,text) to authenticated;

create table public.car_categories (
 id uuid primary key default gen_random_uuid(), seed_key text not null unique, name text not null unique,
 image_asset_path text not null, sort_order integer not null, published boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.cars (
 id uuid primary key default gen_random_uuid(), seed_key text not null unique, category_id uuid not null references public.car_categories(id),
 brand text not null, model text not null, model_year integer not null, show_year boolean not null,
 image_asset_path text, daily_price_minor bigint not null check(daily_price_minor between 0 and 100000000),
 currency text not null check(currency ~ '^[A-Z]{3}$'), rating numeric(3,2) not null check(rating between 0 and 5),
 trip_count integer not null check(trip_count >= 0), location text not null, distance_miles numeric(8,2) not null check(distance_miles >= 0),
 transmission text not null, fuel_type text not null, seat_count integer not null check(seat_count > 0),
 instant_book_eligible boolean not null, published boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index cars_catalog_category_idx on public.cars(published,category_id);
create index cars_catalog_price_idx on public.cars(published,daily_price_minor);
alter table public.car_categories enable row level security;
alter table public.cars enable row level security;
create policy categories_published on public.car_categories for select to anon,authenticated using (published);
create policy cars_published on public.cars for select to anon,authenticated using (published and exists(select 1 from public.car_categories c where c.id=category_id and c.published));
grant select on public.car_categories, public.cars to anon,authenticated;

create table public.favorites (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
 car_id uuid not null references public.cars(id), created_at timestamptz not null default now(), unique(owner_id,car_id)
);
create index favorites_car_idx on public.favorites(car_id);
alter table public.favorites enable row level security;
create policy favorites_read on public.favorites for select to authenticated using(owner_id=(select auth.uid()));
create policy favorites_insert on public.favorites for insert to authenticated with check(owner_id=(select auth.uid()) and exists(select 1 from public.cars where id=car_id));
create policy favorites_delete on public.favorites for delete to authenticated using(owner_id=(select auth.uid()));
grant select,insert,delete on public.favorites to authenticated;

create table public.bookings (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references auth.users(id), car_id uuid not null references public.cars(id),
 reference text not null unique default ('MILEX-' || upper(replace(gen_random_uuid()::text,'-',''))), request_key uuid not null,
 status text not null default 'pending' check(status in ('pending','confirmed','cancelled','completed')),
 pickup_at timestamptz not null, return_at timestamptz not null check(return_at > pickup_at),
 pickup_timezone text not null, return_timezone text not null, pickup_location text not null check(btrim(pickup_location)<>''),
 dropoff_location text not null check(btrim(dropoff_location)<>''), current_quote_id uuid,
 car_name_snapshot text not null, car_image_asset_snapshot text,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(owner_id,request_key),
 exclude using gist (car_id with =, tstzrange(pickup_at, return_at, '[)') with &&) where (status='confirmed')
);
create index bookings_owner_idx on public.bookings(owner_id,created_at desc);
create table public.booking_quotes (
 id uuid primary key default gen_random_uuid(), booking_id uuid not null references public.bookings(id),
 daily_price_minor bigint not null check(daily_price_minor>=0), rental_days integer not null check(rental_days>0),
 subtotal_minor bigint not null check(subtotal_minor>=0), service_fee_minor bigint not null check(service_fee_minor>=0),
 tax_minor bigint not null check(tax_minor>=0), total_minor bigint not null check(total_minor=subtotal_minor+service_fee_minor+tax_minor),
 currency text not null, accepted_at timestamptz not null default now(), unique(id,booking_id)
);
alter table public.bookings add constraint booking_current_quote_fk foreign key(current_quote_id,id) references public.booking_quotes(id,booking_id);
create index booking_quotes_booking_idx on public.booking_quotes(booking_id);
create table public.booking_status_history (
 id uuid primary key default gen_random_uuid(), booking_id uuid not null references public.bookings(id),
 from_status text, to_status text not null, actor_id uuid references auth.users(id), created_at timestamptz not null default now()
);
create index booking_history_idx on public.booking_status_history(booking_id,created_at);
alter table public.bookings enable row level security;
alter table public.booking_quotes enable row level security;
alter table public.booking_status_history enable row level security;
create policy bookings_read on public.bookings for select to authenticated using(owner_id=(select auth.uid()) or (select public.is_milex_admin()));
create policy quotes_read on public.booking_quotes for select to authenticated using(exists(select 1 from public.bookings b where b.id=booking_id));
create policy history_read on public.booking_status_history for select to authenticated using(exists(select 1 from public.bookings b where b.id=booking_id));
revoke all on public.bookings,public.booking_quotes,public.booking_status_history from anon,authenticated;
grant select on public.bookings,public.booking_quotes,public.booking_status_history to authenticated;

create function public.accept_booking_quote(p_booking uuid, p_expected_daily bigint, p_expected_currency text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare b public.bookings%rowtype; c public.cars%rowtype; q uuid; d integer; s bigint;
begin
 select * into b from public.bookings where id=p_booking and owner_id=auth.uid() for update;
 if not found or b.status <> 'pending' then raise exception 'pending booking not found'; end if;
 select * into c from public.cars where id=b.car_id and published for share;
 if not found or c.daily_price_minor <> p_expected_daily or c.currency <> p_expected_currency then raise exception 'quote changed'; end if;
 d := ceil(extract(epoch from (b.return_at-b.pickup_at)) / 86400)::integer;
 if d > 100000 then raise exception 'duration out of range'; end if;
 s := c.daily_price_minor*d;
 insert into public.booking_quotes(booking_id,daily_price_minor,rental_days,subtotal_minor,service_fee_minor,tax_minor,total_minor,currency)
 values(b.id,c.daily_price_minor,d,s,(s*5+50)/100,(s*8+50)/100,s+(s*5+50)/100+(s*8+50)/100,c.currency) returning id into q;
 update public.bookings set current_quote_id=q,updated_at=now() where id=b.id;
 return q;
end $$;
create function public.create_booking(p_car uuid,p_request_key uuid,p_pickup timestamptz,p_return timestamptz,p_pickup_tz text,p_return_tz text,p_pickup_location text,p_dropoff_location text,p_daily bigint,p_currency text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare c public.cars%rowtype; v_id uuid; existing public.bookings%rowtype;
begin
 if auth.uid() is null then raise exception 'authentication required'; end if;
 select * into existing from public.bookings where owner_id=auth.uid() and request_key=p_request_key;
 if found then
   if existing.car_id <> p_car or existing.pickup_at <> p_pickup or existing.return_at <> p_return or existing.pickup_timezone <> p_pickup_tz or existing.return_timezone <> p_return_tz or existing.pickup_location <> p_pickup_location or existing.dropoff_location <> p_dropoff_location then raise exception 'idempotency key reused'; end if;
   return existing.id;
 end if;
 if p_return <= p_pickup or p_pickup is null or p_return is null then raise exception 'invalid dates'; end if;
 if not exists(select 1 from pg_catalog.pg_timezone_names where name=p_pickup_tz) or not exists(select 1 from pg_catalog.pg_timezone_names where name=p_return_tz) then raise exception 'invalid timezone'; end if;
 select * into c from public.cars where id=p_car and published and exists(select 1 from public.car_categories where id=cars.category_id and published) for share;
 if not found then raise exception 'car unavailable'; end if;
 insert into public.bookings(owner_id,car_id,request_key,pickup_at,return_at,pickup_timezone,return_timezone,pickup_location,dropoff_location,car_name_snapshot,car_image_asset_snapshot)
 values(auth.uid(),p_car,p_request_key,p_pickup,p_return,p_pickup_tz,p_return_tz,p_pickup_location,p_dropoff_location,c.brand||' '||c.model||case when c.show_year then ' '||c.model_year else '' end,c.image_asset_path) returning id into v_id;
 perform public.accept_booking_quote(v_id,p_daily,p_currency);
 insert into public.booking_status_history(booking_id,to_status,actor_id) values(v_id,'pending',auth.uid());
 return v_id;
end $$;
create function public.transition_booking(p_booking uuid,p_status text) returns void
language plpgsql security definer set search_path = '' as $$
declare b public.bookings%rowtype; q public.booking_quotes%rowtype; c public.cars%rowtype; admin boolean;
begin
 if auth.uid() is null then raise exception 'authentication required'; end if;
 admin := public.is_milex_admin();
 select * into b from public.bookings where id=p_booking for update;
 if not found then raise exception 'booking not found'; end if;
 if not ((b.status='pending' and p_status='cancelled' and (b.owner_id=auth.uid() or admin)) or
         (admin and ((b.status='pending' and p_status='confirmed') or (b.status='confirmed' and p_status in ('cancelled','completed'))))) then raise exception 'transition not permitted'; end if;
 if p_status='confirmed' then
   select * into c from public.cars where id=b.car_id for share;
   select * into q from public.booking_quotes where id=b.current_quote_id;
   if not c.published or q.id is null or c.daily_price_minor<>q.daily_price_minor or c.currency<>q.currency then raise exception 'customer must accept updated quote'; end if;
 end if;
 update public.bookings set status=p_status,updated_at=now() where id=b.id;
 insert into public.booking_status_history(booking_id,from_status,to_status,actor_id) values(b.id,b.status,p_status,auth.uid());
end $$;
revoke all on function public.create_booking(uuid,uuid,timestamptz,timestamptz,text,text,text,text,bigint,text), public.accept_booking_quote(uuid,bigint,text), public.transition_booking(uuid,text) from public;
grant execute on function public.create_booking(uuid,uuid,timestamptz,timestamptz,text,text,text,text,bigint,text), public.accept_booking_quote(uuid,bigint,text), public.transition_booking(uuid,text) to authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values
 ('identity-documents','identity-documents',false,10485760,array['image/jpeg','image/png','image/webp']),
 ('profile-photos','profile-photos',false,10485760,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
create policy milex_storage_read on storage.objects for select to authenticated using(bucket_id in ('identity-documents','profile-photos') and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy milex_storage_insert on storage.objects for insert to authenticated with check(bucket_id in ('identity-documents','profile-photos') and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy milex_storage_delete on storage.objects for delete to authenticated using(bucket_id in ('identity-documents','profile-photos') and (storage.foldername(name))[1]=(select auth.uid())::text);
