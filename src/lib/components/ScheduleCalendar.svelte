<script lang="ts">
	import { scheduleDuration } from "#lib/schedule-duration";
	import { enhance, type SubmitFunction } from '$app/forms';
	import { goto } from '$app/navigation';
	import ArrowLeftRight from '@lucide/svelte/icons/arrow-left-right';
	import ArrowRight from '@lucide/svelte/icons/arrow-right';
	
	import CalendarDays from '@lucide/svelte/icons/calendar-days';
	import ChevronLeft from '@lucide/svelte/icons/chevron-left';
	import ChevronRight from '@lucide/svelte/icons/chevron-right';
	import Maximize from '@lucide/svelte/icons/maximize';
	import Minimize from '@lucide/svelte/icons/minimize';
	import Plus from '@lucide/svelte/icons/plus';
	import Trash2 from '@lucide/svelte/icons/trash-2';
	import { siWhatsapp } from 'simple-icons';
	import { tick } from 'svelte';
	import { fade, scale } from 'svelte/transition';
	import { cubicOut } from 'svelte/easing';

	type Appointment = {
		uid: string;
		patient_uid: string;
		name: string;
		phone: string;
		starts_at: string;
		duration_minutes: number;
		location: string;
		service_label: string;
		status: string;
	};
	type ScheduleSlot = { uid: string; weekday: number; slot_time: string; slot_end: string };
	type Patient = { uid: string; name: string; phone?: string };
	type MessageTemplate = { stage: string; body: string };
	type CalendarData = {
		scheduleView: 'calendar' | 'week' | 'table';
		calendarMonth: string;
		previousMonth: string;
		nextMonth: string;
		calendarWeekStart: string;
		calendarWeekEnd: string;
		previousWeek: string;
		nextWeek: string;
		calendarAppointments: Appointment[];
		scheduleSlots: ScheduleSlot[];
		patients: Patient[];
		locations: { uid: string; name: string }[];
		templates: MessageTemplate[];
	};
	let { data }: { data: CalendarData } = $props();

	const weekdays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
	let calendarFullscreen = $state(false);
	let focusedDay = $state('');
	let showCalendarModal = $state(false);
	let selectedCalendarDate = $state('');
	let selectedCalendarTime = $state('');
	let selectedSlot = $state<ScheduleSlot | undefined>();
	let selectedEnd = $state('');
	const duration = $derived(scheduleDuration(selectedCalendarTime, selectedEnd));
	let modalPatient = $state('');
	let patientSearch = $state('');
	let moving = $state<Appointment>();
	let savingAppointment = $state(false);
	let appointmentError = $state('');
	let highlightedUid = $state('');
	let moveSlotUid = $state('');
	let destinationRows = $state<{ uid: string; starts_at: string; name: string; location: string }[]>([]);
	let destinationLoading = $state(false);
	let destinationError = $state('');
	let patientPickerOpen = $state(false);
	const moveSlot = $derived(moving && selectedCalendarDate
		? slotsForDay(selectedCalendarDate).find((slot) => slot.uid === moveSlotUid) : undefined);
	const target = $derived(moveSlot
		? destinationRows.find((item) => timeKey(item.starts_at) === moveSlot.slot_time.slice(0, 5)) : undefined);
	$effect(() => {
		const day = selectedCalendarDate;
		if (!moving || !day || !showCalendarModal) return;
		const controller = new AbortController();
		destinationLoading = true;
		destinationError = '';
		destinationRows = [];
		void fetch('/api/calendar-day?date=' + encodeURIComponent(day), { signal: controller.signal })
			.then(async (response) => {
				if (!response.ok) throw new Error();
				const rows = await response.json();
				if (!controller.signal.aborted) destinationRows = rows;
			})
			.catch(() => { if (!controller.signal.aborted) destinationError = 'Slot tujuan gagal dimuat. Ubah tanggal untuk mencoba lagi.'; })
			.finally(() => { if (!controller.signal.aborted) destinationLoading = false; });
		return () => controller.abort();
	});

	const matchingPatients = $derived(data.patients.filter((patient) =>
		patient.uid === modalPatient || (patient.name + ' ' + (patient.phone ?? '')).toLowerCase().includes(patientSearch.trim().toLowerCase())
	));
	let modalLocation = $state('');
	const patientName = $derived(data.patients.find((patient) => patient.uid === modalPatient)?.name);
	const locationName = $derived(data.locations.find((location) => location.uid === modalLocation)?.name);
	const dateFormatter = new Intl.DateTimeFormat('id-ID', { dateStyle: 'full', timeZone: 'UTC' });
	let selectedPatientUids = $state<string[]>([]);
	let selectedWeekDay = $state('');
	const filteredAppointments = $derived(selectedPatientUids.length
		? data.calendarAppointments.filter((item) => selectedPatientUids.includes(item.patient_uid))
		: data.calendarAppointments);
	const monthLabel = $derived(new Intl.DateTimeFormat('id-ID', { month: 'long', year: 'numeric', timeZone: 'UTC' }).format(new Date(`${data.calendarMonth}-01T00:00:00Z`)));
	const weekLabel = $derived(`${new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'short', timeZone: 'UTC' }).format(new Date(`${data.calendarWeekStart}T00:00:00Z`))} – ${new Intl.DateTimeFormat('id-ID', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' }).format(new Date(`${data.calendarWeekEnd}T00:00:00Z`))}`);
	const monthDays = $derived.by(() => {
		const [year, month] = data.calendarMonth.split('-').map(Number);
		const firstDay = new Date(Date.UTC(year, month - 1, 1));
		const mondayOffset = (firstDay.getUTCDay() + 6) % 7;
		const firstVisible = new Date(Date.UTC(year, month - 1, 1 - mondayOffset));
		return Array.from({ length: 42 }, (_, index) => {
			const day = new Date(firstVisible);
			day.setUTCDate(day.getUTCDate() + index);
			return day.toISOString().slice(0, 10);
		});
	});
	const weekDays = $derived(Array.from({ length: 7 }, (_, index) => {
		const day = new Date(`${data.calendarWeekStart}T00:00:00Z`);
		day.setUTCDate(day.getUTCDate() + index);
		return day.toISOString().slice(0, 10);
	}));
	const today = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' }).format(new Date());
	const appointmentsForDay = (day: string) => filteredAppointments.filter((item) => dateInJakarta(item.starts_at) === day);
	const matchesPatientFilter = (day: string) => selectedPatientUids.length > 0 && appointmentsForDay(day).length > 0;
	function slotsForDay(day: string) {
		const weekday = new Date(`${day}T00:00:00Z`).getUTCDay() || 7;
		return data.scheduleSlots.filter((slot) => slot.weekday === weekday);
	};
	const isSlotTaken = (day: string, slotTime: string) => data.calendarAppointments.some((item) =>
		dateInJakarta(item.starts_at) === day && timeKey(item.starts_at) === slotTime.slice(0, 5)
	);

	const activeWeekDay = $derived(weekDays.includes(selectedWeekDay)
		? selectedWeekDay : weekDays.includes(today) ? today : weekDays[0]);

	function timeline(day: string) {
		const slots = slotsForDay(day);
		const appointments = appointmentsForDay(day);
		const sessions = appointments.map((item) => {
			const time = timeKey(item.starts_at);
			return { kind: 'session' as const, key: item.uid, time, item, manual: !slots.some((slot) => slot.slot_time.slice(0, 5) === time) };
		});
		const unlistedSlots = slots
			.filter((slot) => !sessions.some((session) => !session.manual && session.time === slot.slot_time.slice(0, 5)))
			.map((slot) => ({ kind: 'slot' as const, key: slot.uid, time: slot.slot_time.slice(0, 5), slot, taken: isSlotTaken(day, slot.slot_time) }));
		return [...sessions, ...unlistedSlots].sort((a, b) => a.time.localeCompare(b.time));
	}

	function dateInJakarta(value: string) {
		const parts = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jakarta', year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(new Date(value));
		const values = Object.fromEntries(parts.map((part) => [part.type, part.value]));
		return `${values.year}-${values.month}-${values.day}`;
	}
	function timeKey(value: string) {
		return new Intl.DateTimeFormat('en-GB', { timeZone: 'Asia/Jakarta', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }).format(new Date(value));
	}
	function timeOnly(value: string) {
		return new Intl.DateTimeFormat('id-ID', { timeZone: 'Asia/Jakarta', hour: '2-digit', minute: '2-digit' }).format(new Date(value));
	}
	function appointmentTimeRange(item: Appointment) {
		const end = new Date(Date.parse(item.starts_at) + item.duration_minutes * 60_000).toISOString();
		const nextDay = dateInJakarta(end) !== dateInJakarta(item.starts_at);
		return timeOnly(item.starts_at) + ' - ' + timeOnly(end) + (nextDay ? ' (+1 hari)' : '');
	}
	function dateTime(value: string) {
		return new Intl.DateTimeFormat('id-ID', { weekday: 'short', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'Asia/Jakarta' }).format(new Date(value));
	}
	function openCalendarModal(day: string, slot?: ScheduleSlot) {
		moving = undefined;
		patientSearch = '';
		patientPickerOpen = false;
		moveSlotUid = '';
		appointmentError = '';
		modalPatient = '';
		modalLocation = '';
		selectedCalendarDate = day;
		selectedSlot = slot;
		selectedCalendarTime = slot?.slot_time.slice(0, 5) ?? '';
		selectedEnd = slot?.slot_end.slice(0, 5) ?? '';
		showCalendarModal = true;
	}
	function openMoveModal(item: Appointment, day: string) {
		openCalendarModal(day);
		moving = item;
		modalPatient = item.patient_uid;
		modalLocation = data.locations.find((location) => location.name === item.location)?.uid ?? '';
	}

	const submitAppointment: SubmitFunction<Record<string, unknown>, Record<string, unknown>> = ({ cancel, formData }) => {
		if (savingAppointment) return cancel();
		if (formData.get('move_mode') === 'replace') {
			if (!moving || !target || !moveSlot) return cancel();
			const time = moveSlot.slot_time.slice(0, 5) + ' - ' + moveSlot.slot_end.slice(0, 5);
			if (!confirm(`Batalkan sesi ${target.name} pada ${selectedCalendarDate} pukul ${time} dan pindahkan ${moving.name} ke slot itu?`)) return cancel();
		}
		savingAppointment = true;
		appointmentError = '';
		const day = selectedCalendarDate;
		return async ({ result, update }) => {
			try {
				if (result.type === 'failure') {
					appointmentError = String(result.data?.error ?? 'Jadwal gagal disimpan.');
					return;
				}
				await update({ reset: false });
				if (result.type !== 'success') return;
				highlightedUid = String(result.data?.appointmentUid ?? '');
				showCalendarModal = false;
				selectedPatientUids = [];
				selectedWeekDay = day;
				if (focusedDay || data.scheduleView === 'calendar') focusedDay = day;
				const outside = data.scheduleView === 'week'
					? !weekDays.includes(day) : day.slice(0, 7) !== data.calendarMonth;
				if (outside) {
					await goto(data.scheduleView === 'week' ? '/?view=jadwal&mode=week&week=' + day
						: '/?view=jadwal&mode=calendar&month=' + day.slice(0, 7));
				}
			} finally {
				savingAppointment = false;
			}
		};
	};

	function toggleCalendarFullscreen() {
		const next = !calendarFullscreen;
		const documentWithTransitions = document as Document & { startViewTransition?: (callback: () => Promise<void>) => unknown };
		if (documentWithTransitions.startViewTransition) {
			documentWithTransitions.startViewTransition(async () => { calendarFullscreen = next; await tick(); });
		} else calendarFullscreen = next;
	}
	function waLink(item: Appointment) {
		const day = new Intl.DateTimeFormat('id-ID', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'Asia/Jakarta' }).format(new Date(item.starts_at));
		const template = data.templates.find((entry) => entry.stage === 'h2')?.body ?? '{{nama_pasien}}, jadwal terapi Anda pada {{tanggal}} pukul {{jam}} di {{lokasi}}.';
		const message = template.replaceAll('{{nama_pasien}}', item.name).replaceAll('{{tanggal}}', day).replaceAll('{{jam}}', timeOnly(item.starts_at)).replaceAll('{{lokasi}}', item.location).replaceAll('{{tahap}}', 'Akan datang');
		return `https://wa.me/${item.phone}?text=${encodeURIComponent(message)}`;
	}
	const appointmentAction = $derived(data.scheduleView === 'week'
		? `/?view=jadwal&mode=week&week=${data.calendarWeekStart}&/appointment`
		: `/?view=jadwal&mode=calendar&month=${data.calendarMonth}&/appointment`);
	const deleteAction = (day: string) => data.scheduleView === 'week'
		? `/?view=jadwal&mode=week&week=${data.calendarWeekStart}&/deleteAppointment`
		: `/?view=jadwal&mode=calendar&month=${day.slice(0, 7)}&/deleteAppointment`;
</script>

{#snippet appointmentCard(item: Appointment, day: string, manual: boolean, actions: boolean)}
	<article class="calendar-event" class:patient-match={selectedPatientUids.includes(item.patient_uid)} class:new-session={highlightedUid === item.uid}><div class="session-time"><strong>{appointmentTimeRange(item)}</strong><span>{manual ? "Jadwal manual" : "Terisi"}</span></div><strong class="session-patient">{item.name}</strong><small>{item.duration_minutes} menit · {item.location}</small>{#if actions}<div class="calendar-event-actions"><button class="button outline" type="button" onclick={() => openMoveModal(item, day)}>Pindahkan jadwal</button><a class="button whatsapp" href={waLink(item)} target="_blank" rel="noreferrer"><svg class="brand-icon" viewBox="0 0 24 24" aria-hidden="true"><path d={siWhatsapp.path} /></svg> Kirim</a><form method="POST" use:enhance action={deleteAction(day)} onsubmit={(event) => { if (!confirm(`Batalkan jadwal ${item.name} pada ${dateTime(item.starts_at)}?`)) event.preventDefault(); }}><input type="hidden" name="appointment_uid" value={item.uid} /><button class="button danger" type="submit"><Trash2 size={14} /> Batalkan</button></form></div>{/if}</article>
{/snippet}

{#snippet dayTimeline(day: string, actions: boolean)}
	<div class="calendar-timeline">
		{#each timeline(day) as entry (entry.key)}
			{#if entry.kind === 'session'}
				{@render appointmentCard(entry.item, day, entry.manual, actions)}
			{:else}
				{@const range = entry.time.replace(':', '.') + ' - ' + entry.slot.slot_end.slice(0, 5).replace(':', '.')}
				{#if entry.taken}
					<div class="timeline-slot occupied"><strong>{range}</strong><span>Terisi</span></div>
				{:else}
					<button class="timeline-slot available" type="button" onclick={() => openCalendarModal(day, entry.slot)}>
						<strong>{range}</strong><span><Plus size={13} /> Kosong</span>
					</button>
				{/if}
			{/if}
		{:else}
			<p class="timeline-empty">Belum ada slot atau jadwal.</p>
		{/each}
	</div>
{/snippet}

{#snippet expandDate(day: string)}
	<button class="calendar-day-add" type="button" aria-label="Layar penuh tanggal {day}" title="Layar penuh tanggal {day}" onclick={() => focusedDay = day}><Maximize size={14} /></button>
{/snippet}

{#snippet slotSummary(day: string)}
	{@const slots = slotsForDay(day)}
	{@const taken = slots.filter((slot) => isSlotTaken(day, slot.slot_time)).length}
	<div class="calendar-slot-summary" title="{taken} slot terisi dari {slots.length}">
		<span aria-label="{taken} slot terisi dari {slots.length}">{taken}/{slots.length} slot terisi</span>
	</div>
{/snippet}

<svelte:window onkeydown={(event) => { if (event.key === 'Escape' && focusedDay && !showCalendarModal) focusedDay = ''; }} />

<section class="page-heading">
	<div><p class="eyebrow">OPERASIONAL</p><h1>Jadwal</h1><p class="subheading">Atur sesi berdasarkan slot waktu yang tersedia.</p></div>
	<div class="schedule-heading-actions">
		<div class="schedule-view-toggle">
			<a class:active={data.scheduleView === 'week'} href={`/?view=jadwal&mode=week&week=${data.calendarWeekStart}`}>Mingguan</a>
			<a class:active={data.scheduleView === 'calendar'} href={`/?view=jadwal&mode=calendar&month=${data.calendarMonth}`}><CalendarDays size={15} /> Bulanan</a>
		</div>
	</div>
</section>

<div class="panel calendar-panel" class:fullscreen={calendarFullscreen}>
	<div class="calendar-toolbar">
		<div><h2>{data.scheduleView === 'week' ? weekLabel : monthLabel}</h2><p>{filteredAppointments.length} jadwal ditampilkan{data.scheduleSlots.length ? ` · ${data.scheduleSlots.length} pola slot mingguan` : ''}</p></div>
		<div class="calendar-controls">
			<button class="button outline calendar-fullscreen-toggle" type="button" aria-label={calendarFullscreen ? 'Keluar layar penuh' : 'Layar penuh'} title={calendarFullscreen ? 'Keluar layar penuh' : 'Layar penuh'} class:active={calendarFullscreen} onclick={toggleCalendarFullscreen}>{#if calendarFullscreen}<Minimize size={18} strokeWidth={1.8} />{:else}<Maximize size={18} strokeWidth={1.8} />{/if}</button>
			<details class="calendar-patient-filter"><summary>Pasien: {selectedPatientUids.length ? `${selectedPatientUids.length} dipilih` : 'Semua pasien'}</summary><div class="calendar-filter-options"><button type="button" class="calendar-filter-reset" onclick={() => selectedPatientUids = []}>Tampilkan semua pasien</button>{#each data.patients as patient (patient.uid)}<label><input type="checkbox" value={patient.uid} bind:group={selectedPatientUids} />{patient.name}</label>{/each}</div></details>
			{#if data.scheduleView === 'week'}
				<a class="button outline" href={`/?view=jadwal&mode=week&week=${data.previousWeek}`} aria-label="Minggu sebelumnya"><ChevronLeft size={16} /></a>
				<a class="button outline" href="/?view=jadwal&mode=week" aria-label="Minggu ini">Minggu ini</a>
				<a class="button outline" href={`/?view=jadwal&mode=week&week=${data.nextWeek}`} aria-label="Minggu berikutnya"><ChevronRight size={16} /></a>
			{:else}
				<a class="button outline" href={`/?view=jadwal&mode=calendar&month=${data.previousMonth}`} aria-label="Bulan sebelumnya"><ChevronLeft size={16} /></a>
				<a class="button outline" href="/?view=jadwal&mode=calendar" aria-label="Bulan ini">Bulan ini</a>
				<a class="button outline" href={`/?view=jadwal&mode=calendar&month=${data.nextMonth}`} aria-label="Bulan berikutnya"><ChevronRight size={16} /></a>
			{/if}
		</div>
	</div>

	{#if data.scheduleView === 'calendar'}
		{#if !filteredAppointments.length && !data.scheduleSlots.length}
			<div class="calendar-empty"><p>Belum ada slot untuk bulan ini. Buat slot mingguan di Pengaturan, lalu pilih slot kosong di kalender.</p></div>
		{/if}
		<div class="calendar-weekdays">{#each weekdays as weekday}<div>{weekday}</div>{/each}</div>
		<div class="calendar-month-grid calendar-summary-grid">
			{#each monthDays as day (day)}
				{#if day.slice(0, 7) === data.calendarMonth}
					<button class="calendar-day-cell calendar-month-summary" class:today={day === today} class:patient-match={matchesPatientFilter(day)} type="button" onclick={() => focusedDay = day} aria-label="Lihat jadwal tanggal {day}{matchesPatientFilter(day) ? ', ada jadwal pasien yang dipilih' : ''}">
						<span class="calendar-day-number">{Number(day.slice(8, 10))}</span>
						{@render slotSummary(day)}
						{#if !slotsForDay(day).length && appointmentsForDay(day).length}
							<small>{appointmentsForDay(day).length} jadwal</small>
						{/if}
					</button>
				{:else}
					<div class="calendar-day-cell outside"><span class="calendar-day-number">{Number(day.slice(8, 10))}</span></div>
				{/if}
			{/each}
		</div>
	{:else}
		<div class="calendar-week-picker" role="group" aria-label="Pilih tanggal">
			{#each weekDays as day, index (day)}
				<button type="button" class:patient-match={matchesPatientFilter(day)} aria-pressed={activeWeekDay === day} aria-label="{weekdays[index]}, {day}{matchesPatientFilter(day) ? ', ada jadwal pasien yang dipilih' : ''}" onclick={() => selectedWeekDay = day}>
					<span>{weekdays[index].slice(0, 3)}</span><strong>{Number(day.slice(8, 10))}</strong>
				</button>
			{/each}
		</div>
		<div class="calendar-week-grid calendar-week-readable">
			{#each weekDays as day, index (day)}
				<section class="calendar-week-day" class:today={day === today} class:chosen={activeWeekDay === day} class:patient-match={matchesPatientFilter(day)}>
					<header>
						<div><span>{weekdays[index]}</span><strong>{Number(day.slice(8, 10))}</strong></div>
						<div class="calendar-date-actions">
							{@render expandDate(day)}
						</div>
					</header>
					{@render slotSummary(day)}
					{@render dayTimeline(day, false)}
				</section>
			{/each}
		</div>
	{/if}
</div>

{#if focusedDay}
	{@const day = focusedDay}
	<section
		class="calendar-date-fullscreen"
		aria-labelledby="calendar-date-title"
		in:scale={{ start: 0.97, duration: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 240, easing: cubicOut }}
		out:scale={{ start: 0.985, opacity: 0.86, duration: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 220 }}
	>
		<header class="calendar-toolbar">
			<div>
				<h2 id="calendar-date-title">{new Intl.DateTimeFormat('id-ID', { dateStyle: 'full', timeZone: 'UTC' }).format(new Date(day + 'T00:00:00Z'))}</h2>
				{@render slotSummary(day)}
			</div>
			<div class="calendar-controls">
				<button class="button outline calendar-fullscreen-toggle" type="button" aria-label="Keluar layar penuh tanggal" title="Keluar layar penuh tanggal" onclick={() => focusedDay = ''}><Minimize size={18} /></button>
			</div>
		</header>
		<div class="calendar-date-body">
			<h3>Jadwal dan slot</h3>
			{@render dayTimeline(day, true)}
		</div>
	</section>
{/if}

{#if showCalendarModal}
	<div class="calendar-modal-backdrop" role="presentation" transition:fade={{ duration: 160 }} onclick={(event) => { if (!savingAppointment && event.target === event.currentTarget) showCalendarModal = false; }}>
		<dialog open class="calendar-modal" aria-labelledby="calendar-modal-title" transition:scale={{ duration: 190, start: 0.96 }}>
			<div class="calendar-modal-heading"><div><p class="eyebrow">JADWAL TERAPI</p><h2 id="calendar-modal-title">{moving ? "Pindahkan jadwal" : "Tambah jadwal"}</h2></div><button class="calendar-modal-close" type="button" aria-label="Tutup" disabled={savingAppointment} onclick={() => showCalendarModal = false}>&times;</button></div>
			<form method="POST" use:enhance={submitAppointment} action={appointmentAction} class="calendar-modal-form">
				{#if moving}
					<input type="hidden" name="appointment_uid" value={moving.uid} />
					<input type="hidden" name="source_start" value={moving.starts_at} />
					<input type="hidden" name="target_uid" value={target?.uid ?? ''} />
					<p class="calendar-modal-summary">Jadwal lama <strong>{dateTime(moving.starts_at)}</strong> &middot; <strong>{appointmentTimeRange(moving)}</strong> &middot; {moving.location}</p>
					<label>Tanggal tujuan<input name="date" type="date" bind:value={selectedCalendarDate} onchange={() => moveSlotUid = ''} required /></label>
					<label>Slot tujuan
						<select name="schedule_slot_uid" bind:value={moveSlotUid} required disabled={destinationLoading || Boolean(destinationError)}>
							<option value="">Pilih slot</option>
							{#each selectedCalendarDate ? slotsForDay(selectedCalendarDate) : [] as slot (slot.uid)}
								{@const occupant = destinationRows.find((row) => timeKey(row.starts_at) === slot.slot_time.slice(0, 5))}
								<option value={slot.uid} disabled={occupant?.uid === moving.uid}>{slot.slot_time.slice(0, 5)} - {slot.slot_end.slice(0, 5)} &middot; {occupant ? 'Terisi: ' + occupant.name : 'Kosong'}</option>
							{/each}
						</select>
					</label>
					{#if destinationLoading}<p class="calendar-modal-summary" role="status">Memuat slot...</p>{/if}
					{#if destinationError}<p class="calendar-modal-summary" role="alert">{destinationError}</p>{/if}
					{#if selectedCalendarDate && !slotsForDay(selectedCalendarDate).length}<p class="calendar-modal-summary">Tidak ada slot master pada tanggal ini.</p>{/if}
					{#if moveSlot && !destinationLoading && !destinationError}
						<p class="calendar-modal-summary">
							<strong>{moving.name}</strong> akan pindah ke <strong>{selectedCalendarDate}, {moveSlot.slot_time.slice(0, 5)} - {moveSlot.slot_end.slice(0, 5)}</strong>.
							{#if target}Slot ini ditempati <strong>{target.name}</strong> di <strong>{target.location}</strong>.{/if}
						</p>
						{#if target}
							<div class="move-options-summary">
								<p><strong>Tukar jadwal:</strong> {moving.name} pindah ke slot {target.name}, dan {target.name} pindah ke slot lama {moving.name}.</p>
								<p><strong>Batalkan sesi {target.name}:</strong> jadwal {target.name} di slot tersebut dibatalkan, lalu {moving.name} menempatinya.</p>
							</div>
						{/if}
					{/if}
				{:else}
					<input type="hidden" name="date" value={selectedCalendarDate} />
					<div class="calendar-patient-picker">
						<label>Pasien<input type="search" value={patientSearch} placeholder="Cari nama atau nomor WhatsApp" onfocus={() => patientPickerOpen = true} oninput={(event) => {
							patientSearch = event.currentTarget.value;
							modalPatient = '';
							patientPickerOpen = true;
						}} onkeydown={(event) => { if (event.key === 'Escape') patientPickerOpen = false; }} /></label>
						<input type="hidden" name="patient_uid" value={modalPatient} />
						{#if patientPickerOpen}
							<div class="patient-picker-results" aria-label="Hasil pencarian pasien">
								{#each matchingPatients as patient (patient.uid)}
									<button type="button" onclick={() => { modalPatient = patient.uid; patientSearch = patient.name; patientPickerOpen = false; }}>
										<strong>{patient.name}</strong>{#if patient.phone}<small>{patient.phone}</small>{/if}
									</button>
								{:else}<p>Tidak ada pasien yang cocok.</p>{/each}
							</div>
						{/if}
					</div>
				{/if}
				{#if !moving || (moveSlot && !target)}<label>Lokasi / ruang<select name="location_uid" bind:value={modalLocation} required><option value="">Pilih lokasi</option>{#each data.locations as location (location.uid)}<option value={location.uid}>{location.name}</option>{/each}</select></label>{/if}
				{#if !moving}
				{#if selectedSlot}<input type="hidden" name="schedule_slot_uid" value={selectedSlot.uid} />{/if}
				<p class="calendar-modal-summary">
					{#if duration}
						Pasien <strong>{patientName ?? 'yang dipilih'}</strong> akan dijadwalkan pada
						<strong>{selectedCalendarDate ? dateFormatter.format(new Date(selectedCalendarDate + 'T00:00:00Z')) : 'tanggal yang dipilih'}</strong>
						dari pukul <strong>{selectedCalendarTime.replace(':', '.')} &ndash; {selectedEnd.replace(':', '.')}{selectedEnd < selectedCalendarTime ? ' (+1 hari)' : ''}</strong>
						dengan durasi <strong>{duration} menit</strong> di <strong>{locationName ?? 'ruang yang dipilih'}</strong>.
					{:else}
						Jadwal untuk <strong>{dateFormatter.format(new Date(selectedCalendarDate + 'T00:00:00Z'))}</strong>. Pilih slot kosong dari kalender.
					{/if}
				</p>
				{/if}
				{#if appointmentError}<p class="calendar-modal-summary flash error" role="alert">{appointmentError}</p>{/if}
				<div class="calendar-modal-actions">
					<button class="button outline" type="button" disabled={savingAppointment} onclick={() => showCalendarModal = false}>Batal</button>
					{#if moving}
						{#if target}
							<button class="button outline" type="submit" name="move_mode" value="swap" disabled={savingAppointment || destinationLoading || Boolean(destinationError)}><ArrowLeftRight size={16} /> Tukar jadwal</button>
							<button class="button danger" type="submit" name="move_mode" value="replace" disabled={savingAppointment || destinationLoading || Boolean(destinationError)}><ArrowRight size={16} /> Batalkan sesi {target.name} dan pindahkan {moving.name}</button>
						{:else}
							<button class="button primary" type="submit" name="move_mode" value="move" disabled={savingAppointment || !moveSlot || destinationLoading || Boolean(destinationError)}>Pindahkan jadwal</button>
						{/if}
						{#if savingAppointment}<small role="status">Menyimpan...</small>{/if}
					{:else}
						<button class="button primary" type="submit" disabled={savingAppointment || !selectedSlot || !modalPatient || duration < 15 || duration > 240}>{savingAppointment ? 'Menyimpan...' : 'Simpan jadwal'}</button>
					{/if}
				</div>
			</form>
		</dialog>
	</div>
{/if}
