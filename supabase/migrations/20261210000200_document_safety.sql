-- A registered license image must be unregistered first, which resets review status.
create function public.protect_registered_license_object() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.bucket_id='identity-documents' and exists
    (select 1 from public.user_documents d where d.object_path=old.name) then
    raise exception 'unregister the license document before deleting the object';
  end if;
  return old;
end $$;
create trigger protect_registered_license_object before delete or update of name, bucket_id on storage.objects
for each row execute function public.protect_registered_license_object();
revoke all on function public.protect_registered_license_object() from public;

-- Expiration is a time-dependent fact; call this before displaying or reviewing a license.
create function public.refresh_license_expiry(p_license uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare v_status text;
begin
  if auth.uid() is null then raise exception 'authentication required'; end if;
  update public.driver_licenses set verification_status='expired',updated_at=now()
   where id=p_license and (owner_id=auth.uid() or public.is_milex_admin())
     and expiry_date < (now() at time zone 'UTC')::date and verification_status <> 'expired';
  select verification_status into v_status from public.driver_licenses
   where id=p_license and (owner_id=auth.uid() or public.is_milex_admin());
  if not found then raise exception 'license not found'; end if;
  return v_status;
end $$;
revoke all on function public.refresh_license_expiry(uuid) from public;
grant execute on function public.refresh_license_expiry(uuid) to authenticated;
