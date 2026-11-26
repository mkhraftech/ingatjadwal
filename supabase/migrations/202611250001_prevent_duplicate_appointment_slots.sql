create or replace function public.guard_appointment_slot() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.deleted_at is not null or new.status not in ('scheduled', 'confirmed') then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    if old.starts_at = new.starts_at and old.facility_id = new.facility_id
      and old.deleted_at is null and old.status in ('scheduled', 'confirmed') then
      return new;
    end if;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(new.facility_id::text, 0)
  );
  if exists (
    select 1 from public.appointments a
    where a.facility_id = new.facility_id
      and a.starts_at = new.starts_at
      and a.id <> new.id
      and a.deleted_at is null
      and a.status in ('scheduled', 'confirmed')
  ) then
    raise exception 'Slot ini sudah terisi. Pilih jam yang lain.' using errcode = '23505';
  end if;
  return new;
end;
$$;

create trigger appointments_guard_slot
before insert or update of starts_at, facility_id, status, deleted_at on public.appointments
for each row execute function public.guard_appointment_slot();
