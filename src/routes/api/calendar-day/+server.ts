import { json, type RequestHandler } from '@sveltejs/kit';
import { calendarAppointments, getFacility } from '#lib/server/db';

export const GET: RequestHandler = async ({ locals, url }) => {
	const { user } = await locals.safeGetSession();
	if (!user || !locals.supabase) return json({ error: 'Silakan masuk kembali.' }, { status: 401 });
	const day = url.searchParams.get('date') ?? '';
	const midnight = new Date(day + 'T00:00:00Z');
	if (!/^[0-9]{4}-[0-9]{2}-[0-9]{2}$/.test(day) || !Number.isFinite(midnight.valueOf()) || midnight.toISOString().slice(0, 10) !== day) {
		return json({ error: 'Tanggal tujuan tidak valid.' }, { status: 400 });
	}
	const facility = await getFacility(locals.supabase);
	if (!facility) return json({ error: 'Unit tidak ditemukan.' }, { status: 403 });
	midnight.setUTCDate(midnight.getUTCDate() + 1);
	const rows = await calendarAppointments(locals.supabase, facility.id, day + 'T00:00:00+07:00', midnight.toISOString().slice(0, 10) + 'T00:00:00+07:00');
	return json(rows.map((row) => ({
		uid: row.uid, starts_at: row.starts_at, location: row.location,
		name: (Array.isArray(row.patient) ? row.patient[0] : row.patient)?.display_name ?? 'Pasien'
	})), { headers: { 'cache-control': 'private, no-store' } });
};
