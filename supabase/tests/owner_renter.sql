\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values
 ('30000000-0000-0000-0000-000000000001','owner-test@example.test'),
 ('30000000-0000-0000-0000-000000000002','renter-test@example.test');
insert into public.admin_roles(user_id) values ('30000000-0000-0000-0000-000000000001');
update public.profiles set full_name='Test renter' where id='30000000-0000-0000-0000-000000000002';
-- A forged metadata role must never confer privileges.
update auth.users set raw_user_meta_data='{"role":"owner","account_type":"owner"}'::jsonb
where id='30000000-0000-0000-0000-000000000002';
do $$ begin
  begin
    insert into public.admin_roles(user_id) values ('30000000-0000-0000-0000-000000000002');
    raise exception 'second owner allowed';
  exception when unique_violation then null; end;
end $$;
set local role authenticated;
select set_config('request.jwt.claim.sub','30000000-0000-0000-0000-000000000002',true);
do $$ begin
 if public.current_account_type() <> 'renter' then raise exception 'incorrect renter role'; end if;
 begin insert into public.admin_roles(user_id) values(auth.uid()); raise exception 'self elevation allowed'; exception when insufficient_privilege then null; end;
 update public.cars set daily_price_minor=1 where seed_key='sentra';
 if found then raise exception 'renter changed catalog'; end if;
 update public.car_categories set name='FORGED' where seed_key='Economy';
 if found then raise exception 'renter changed categories'; end if;
 begin
   insert into public.car_categories(seed_key,name,image_asset_path,sort_order)
   values('forged-category','FORGED','assets/images/demo_sedan.png',99);
   raise exception 'renter created category';
 exception when insufficient_privilege then null; end;
 begin
   insert into public.cars(seed_key,category_id,brand,model,model_year,show_year,daily_price_minor,currency,rating,trip_count,location,distance_miles,transmission,fuel_type,seat_count,instant_book_eligible)
   select 'forged-car',id,'Forged','Car',2026,true,100,'USD',0,0,'Cairo',0,'Automatic','Petrol',5,false from public.car_categories limit 1;
   raise exception 'renter created car';
 exception when insufficient_privilege then null; end;
 if exists(select 1 from public.profiles where id<>auth.uid()) then raise exception 'renter read another profile'; end if;
 if exists(select 1 from public.onboarding_drafts where user_id<>auth.uid()) then raise exception 'renter read another draft'; end if;
end $$;
select set_config('request.jwt.claim.sub','30000000-0000-0000-0000-000000000001',true);
do $$ begin
 if public.current_account_type() <> 'owner' then raise exception 'incorrect owner role'; end if;
 if (select count(*) from public.profiles where full_name='Test renter') <> 1 then raise exception 'owner cannot see renter'; end if;
 update public.cars set daily_price_minor=1 where seed_key='sentra';
 if not found then raise exception 'owner cannot update catalog'; end if;
 update public.car_categories set sort_order=99 where seed_key='Economy';
 if not found then raise exception 'owner cannot update categories'; end if;
 insert into public.car_categories(seed_key,name,image_asset_path,sort_order,published)
 values('owner-test-category','Owner private test category','assets/images/demo_sedan.png',100,false);
 insert into public.cars(seed_key,category_id,brand,model,model_year,show_year,daily_price_minor,currency,rating,trip_count,location,distance_miles,transmission,fuel_type,seat_count,instant_book_eligible,published)
 select 'owner-test-car',id,'Owner','Test car',2026,true,100,'USD',0,0,'Cairo',0,'Automatic','Petrol',5,false,false
 from public.car_categories where seed_key='owner-test-category';
 if not exists(select 1 from public.cars where seed_key='owner-test-car') then raise exception 'owner cannot create private car'; end if;
end $$;
select set_config('request.jwt.claim.sub','30000000-0000-0000-0000-000000000002',true);
do $$ begin
 if exists(select 1 from public.car_categories where seed_key='owner-test-category') then raise exception 'renter saw private category'; end if;
 if exists(select 1 from public.cars where seed_key='owner-test-car') then raise exception 'renter saw private car'; end if;
end $$;
reset role;
set local role anon;
do $$ begin
 begin perform * from public.profiles; raise exception 'anonymous profile access'; exception when insufficient_privilege then null; end;
 begin perform * from public.bookings; raise exception 'anonymous booking access'; exception when insufficient_privilege then null; end;
 begin perform * from public.onboarding_drafts; raise exception 'anonymous draft access'; exception when insufficient_privilege then null; end;
 begin insert into public.admin_roles(user_id) values('30000000-0000-0000-0000-000000000002'); raise exception 'anonymous self elevation'; exception when insufficient_privilege then null; end;
 if exists(select 1 from public.car_categories where seed_key='owner-test-category') then raise exception 'anonymous private category access'; end if;
 if exists(select 1 from public.cars where seed_key='owner-test-car') then raise exception 'anonymous private car access'; end if;
end $$;
reset role;
rollback;
\echo 'Owner/Renter permission checks passed'
