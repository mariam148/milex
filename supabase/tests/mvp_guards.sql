\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values ('40000000-0000-0000-0000-000000000001','mvp-guards-renter@example.test');
set local role authenticated;
select set_config('request.jwt.claim.sub','40000000-0000-0000-0000-000000000001',true);
do $$ declare car public.cars%rowtype; begin
 select * into car from public.cars where seed_key='sentra';
 begin
 perform public.create_booking(car.id,gen_random_uuid(),now()+interval '1 day',now()+interval '3 days','UTC','UTC','Cairo','Cairo',car.daily_price_minor,car.currency);
 raise exception 'incomplete onboarding accepted';
 exception when raise_exception then if sqlerrm <> 'Complete onboarding before booking' then raise; end if; end;
end $$;
insert into public.onboarding_drafts(user_id,step) values(auth.uid(),'complete');
do $$ declare car public.cars%rowtype; begin
 select * into car from public.cars where seed_key='sentra';
 begin
 perform public.create_booking(car.id,gen_random_uuid(),now()-interval '2 days',now()+interval '1 day','UTC','UTC','Cairo','Cairo',car.daily_price_minor,car.currency);
 raise exception 'past pickup accepted';
 exception when raise_exception then if sqlerrm <> 'Pickup must be in the future' then raise; end if; end;
 begin
 perform public.create_booking(car.id,gen_random_uuid(),now()+interval '1 day',now()+interval '400 days','UTC','UTC','Cairo','Cairo',car.daily_price_minor,car.currency);
 raise exception 'excessive duration accepted';
 exception when raise_exception then if sqlerrm <> 'Rental duration exceeds 365 days' then raise; end if; end;
end $$;
reset role;
rollback;
\echo 'MVP booking guards passed; all fixtures rolled back'
