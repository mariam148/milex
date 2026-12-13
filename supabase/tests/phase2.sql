\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values
 ('10000000-0000-0000-0000-000000000001','phase2-user1@example.test'),
 ('10000000-0000-0000-0000-000000000002','phase2-user2@example.test'),
 ('10000000-0000-0000-0000-000000000003','phase2-admin@example.test');
insert into public.admin_roles(user_id) values ('10000000-0000-0000-0000-000000000003');
insert into public.onboarding_drafts(user_id,step) values
 ('10000000-0000-0000-0000-000000000001','complete'),
 ('10000000-0000-0000-0000-000000000002','complete');
create temporary table test_ids(k text primary key, v uuid);
grant all on test_ids to authenticated;

do $$ begin
 if (select count(*) from public.cars) <> 30 or (select count(*) from public.car_categories) <> 6 then raise exception 'catalog count'; end if;
 if (select count(*) from public.cars where image_asset_path is null) <> 28 then raise exception 'image preservation'; end if;
end $$;
set local role anon;
do $$ begin
 if (select count(*) from public.cars) <> 30 then raise exception 'anonymous catalog unavailable'; end if;
 begin perform * from public.profiles; raise exception 'anonymous profile access'; exception when insufficient_privilege then null; end;
 begin perform * from public.bookings; raise exception 'anonymous booking access'; exception when insufficient_privilege then null; end;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true);
update public.profiles set full_name='User One' where id=auth.uid();
insert into public.favorites(car_id) select id from public.cars where seed_key='sentra';
do $$ begin
 begin insert into public.favorites(car_id) select id from public.cars where seed_key='sentra'; raise exception 'duplicate favorite accepted'; exception when unique_violation then null; end;
 begin update public.profiles set phone_verified=true where id=auth.uid(); raise exception 'phone verification writable'; exception when insufficient_privilege then null; end;
 begin insert into public.admin_roles(user_id) values(auth.uid()); raise exception 'admin role writable'; exception when insufficient_privilege then null; end;
 begin perform public.review_license(gen_random_uuid(),'verified'); raise exception 'non-admin reviewed'; exception when raise_exception then if sqlerrm <> 'admin required' then raise; end if; end;
end $$;
insert into test_ids select 'booking1', public.create_booking(id,'20000000-0000-0000-0000-000000000001','2030-01-01 10:00+00','2030-01-04 10:00+00','Africa/Cairo','Africa/Cairo','Brooklyn','New York',5500,'USD') from public.cars where seed_key='sentra';
do $$ declare q public.booking_quotes%rowtype; begin
 select * into q from public.booking_quotes where booking_id=(select v from test_ids where k='booking1');
 if q.rental_days<>3 or q.subtotal_minor<>16500 or q.service_fee_minor<>825 or q.tax_minor<>1320 or q.total_minor<>18645 then raise exception 'incorrect price'; end if;
 begin perform public.transition_booking((select v from test_ids where k='booking1'),'confirmed'); raise exception 'customer confirmed booking'; exception when raise_exception then if sqlerrm <> 'transition not permitted' then raise; end if; end;
 begin update public.bookings set status='confirmed'; raise exception 'direct status update allowed'; exception when insufficient_privilege then null; end;
 begin perform public.create_booking((select id from public.cars where seed_key='sentra'),gen_random_uuid(),'2030-01-04','2030-01-01','UTC','UTC','A','B',5500,'USD'); raise exception 'invalid dates accepted'; exception when raise_exception then if sqlerrm <> 'invalid dates' then raise; end if; end;
end $$;
insert into test_ids select 'license', public.save_license('TEST123','Egypt','2035-01-01');
insert into storage.objects(bucket_id,name,owner_id) values
 ('identity-documents','10000000-0000-0000-0000-000000000001/front.png',auth.uid()::text),
 ('identity-documents','10000000-0000-0000-0000-000000000001/back.png',auth.uid()::text);
insert into test_ids select 'front', public.register_license_document((select v from test_ids where k='license'),'license_front','10000000-0000-0000-0000-000000000001/front.png');
insert into test_ids select 'back', public.register_license_document((select v from test_ids where k='license'),'license_back','10000000-0000-0000-0000-000000000001/back.png');
do $$ begin
 if (select verification_status from public.driver_licenses where id=(select v from test_ids where k='license')) <> 'pending_verification' then raise exception 'license auto-verified'; end if;
 begin insert into storage.objects(bucket_id,name) values('identity-documents','10000000-0000-0000-0000-000000000002/forged.png'); raise exception 'foreign storage allowed'; exception when insufficient_privilege then null; end;
end $$;

select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000002',true);
do $$ begin
 if (select count(*) from public.profiles)<>1 or exists(select 1 from public.profiles where id<>auth.uid()) or (select count(*) from public.favorites)<>0 or (select count(*) from public.bookings)<>0 or (select count(*) from public.driver_licenses)<>0 then raise exception 'cross-user read'; end if;
 if (select count(*) from storage.objects where bucket_id='identity-documents')<>0 then raise exception 'cross-user document read'; end if;
 begin perform public.transition_booking((select v from test_ids where k='booking1'),'cancelled'); raise exception 'cross-user cancellation'; exception when raise_exception then if sqlerrm <> 'transition not permitted' then raise; end if; end;
end $$;
insert into test_ids select 'booking2', public.create_booking(id,'20000000-0000-0000-0000-000000000002','2030-01-02 10:00+00','2030-01-05 10:00+00','Africa/Cairo','Africa/Cairo','Brooklyn','New York',5500,'USD') from public.cars where seed_key='sentra';

select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000003',true);
select public.review_license((select v from test_ids where k='license'),'verified');
select public.transition_booking((select v from test_ids where k='booking1'),'confirmed');
do $$ begin
 begin perform public.transition_booking((select v from test_ids where k='booking2'),'confirmed'); raise exception 'overlap accepted'; exception when exclusion_violation then null; end;
end $$;
select public.transition_booking((select v from test_ids where k='booking1'),'cancelled');
select public.transition_booking((select v from test_ids where k='booking2'),'confirmed');
select public.transition_booking((select v from test_ids where k='booking2'),'completed');
reset role;

-- Price change cannot be confirmed without a fresh customer acceptance.
update public.cars set daily_price_minor=5600 where seed_key='sentra';
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true);
do $$ begin
 begin perform public.create_booking((select id from public.cars where seed_key='sentra'),gen_random_uuid(),'2030-02-01','2030-02-02','UTC','UTC','A','B',5500,'USD'); raise exception 'stale price accepted'; exception when raise_exception then if sqlerrm <> 'quote changed' then raise; end if; end;
end $$;
insert into test_ids select 'booking3', public.create_booking(id,gen_random_uuid(),'2030-02-01','2030-02-02','UTC','UTC','A','B',5600,'USD') from public.cars where seed_key='sentra';
reset role;
update public.cars set daily_price_minor=5700 where seed_key='sentra';
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000003',true);
do $$ begin
 begin perform public.transition_booking((select v from test_ids where k='booking3'),'confirmed'); raise exception 'stale quote confirmed'; exception when raise_exception then if sqlerrm <> 'customer must accept updated quote' then raise; end if; end;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true);
select public.delete_license_document((select v from test_ids where k='front'));
do $$ begin
 if (select verification_status from public.driver_licenses where id=(select v from test_ids where k='license')) <> 'pending_verification' then raise exception 'document deletion did not reset verification'; end if;
end $$;
select public.accept_booking_quote((select v from test_ids where k='booking3'),5700,'USD');
do $$ begin
 if (select count(*) from public.booking_quotes where booking_id=(select v from test_ids where k='booking3')) <> 2 then raise exception 'old quote lost'; end if;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000003',true);
select public.transition_booking((select v from test_ids where k='booking3'),'confirmed');
reset role;
rollback;
\echo 'Phase 2 SQL checks passed (transaction rolled back)'
