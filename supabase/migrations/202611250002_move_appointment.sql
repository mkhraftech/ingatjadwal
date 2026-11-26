create function public.move_appointment_to_slot(
  p_facility uuid, p_source uuid, p_source_start timestamptz,
  p_date date, p_slot uuid, p_location uuid, p_target uuid, p_mode text
) returns uuid
language plpgsql security invoker set search_path = ''
as $$
declare
  source public.appointments%rowtype;
  target public.appointments%rowtype;
  slot public.facility_schedule_slots%rowtype;
  room public.facility_locations%rowtype;
  destination timestamptz;
  duration integer;
  active_count bigint;
  expected_count integer;
begin
  if not public.is_facility_member(p_facility) then
    raise exception 'Akses fasilitas ditolak.';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_facility::text, 0));

  select * into source from public.appointments
  where facility_id = p_facility and uid = p_source and deleted_at is null
    and status in ('scheduled', 'confirmed') for update;
  if not found or source.starts_at <> p_source_start then
    raise exception 'Jadwal asal berubah. Muat ulang kalender.';
  end if;

  select * into slot from public.facility_schedule_slots
  where facility_id = p_facility and uid = p_slot and deleted_at is null
    and weekday = extract(isodow from p_date);
  if not found then raise exception 'Slot tujuan tidak tersedia.'; end if;

  destination := (p_date + slot.slot_time) at time zone 'Asia/Jakarta';
  duration := pg_catalog.mod(extract(epoch from (slot.slot_end - slot.slot_time)) + 86400, 86400) / 60;
  if destination = source.starts_at then raise exception 'Pilih slot lain.'; end if;

  select * into target from public.appointments
  where facility_id = p_facility and starts_at = destination and deleted_at is null
    and status in ('scheduled', 'confirmed') for update;
  if target.uid is distinct from p_target then
    raise exception 'Isi slot tujuan berubah. Pilih ulang tanggal dan slot.';
  end if;
  select count(*) into active_count from public.appointments where facility_id = p_facility
    and starts_at in (source.starts_at, destination) and deleted_at is null
    and status in ('scheduled', 'confirmed');
  expected_count := case when p_target is null then 1 else 2 end;
  if active_count > expected_count then
    raise exception 'Ada jadwal ganda pada jam ini. Rapikan jadwal terlebih dahulu.';
  end if;

  if p_target is null then
    if p_mode is distinct from 'move' then raise exception 'Aksi tidak valid.'; end if;
    select * into room from public.facility_locations
    where facility_id = p_facility and uid = p_location and active and deleted_at is null;
    if not found then raise exception 'Pilih ruang yang masih aktif.'; end if;
  else
    room.id := target.location_id;
    room.name := target.location;
    if p_mode = 'swap' then
      update public.appointments set status = 'cancelled' where id = source.id;
      update public.appointments set starts_at = source.starts_at,
        duration_minutes = source.duration_minutes, location_id = source.location_id,
        location = source.location, status = 'scheduled', updated_by = auth.uid(), updated_at = now()
      where id = target.id;
    elsif p_mode = 'replace' then
      update public.appointments set status = 'cancelled', deleted_at = now(),
        deleted_by = auth.uid(), updated_by = auth.uid(), updated_at = now()
      where id = target.id;
    else
      raise exception 'Pilih tukar jadwal atau batalkan sesi tujuan.';
    end if;
  end if;

  update public.appointments set starts_at = destination, duration_minutes = duration,
    location_id = room.id, location = room.name, status = 'scheduled',
    updated_by = auth.uid(), updated_at = now()
  where id = source.id;
  return source.uid;
end;
$$;

revoke all on function public.move_appointment_to_slot(uuid, uuid, timestamptz, date, uuid, uuid, uuid, text) from public;
grant execute on function public.move_appointment_to_slot(uuid, uuid, timestamptz, date, uuid, uuid, uuid, text) to authenticated;
