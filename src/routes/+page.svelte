<script lang="ts">
	import { scheduleDuration } from "#lib/schedule-duration";
	const settingsSections = [
		{ id: 'locations', label: 'Master lokasi / ruang' },
		{ id: 'slots', label: 'Master slot jadwal' },
		{ id: 'notifications', label: 'Notifikasi perangkat' },
		{ id: 'templates', label: 'Template pesan WhatsApp' }
	] as const;
	let settingsSection = $state<(typeof settingsSections)[number]['id']>('locations');
	const slotDays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
	let slotDialog = $state<HTMLDialogElement>();
	let slotError = $state('');
	let slotDay = $state(0);
	let slotStart = $state('');
	let slotEnd = $state('');
	const slotDuration = $derived(scheduleDuration(slotStart, slotEnd));
	function openSlotDialog(day: number) {
		slotError = '';
		slotDay = day;
		slotStart = '';
		slotEnd = '';
		slotDialog?.showModal();
	}
	import { enhance } from '$app/forms';
	import Pagination from '#lib/components/Pagination.svelte';
	import LayoutDashboard from '@lucide/svelte/icons/layout-dashboard';
	import CalendarDays from '@lucide/svelte/icons/calendar-days';
	import Bell from '@lucide/svelte/icons/bell';
	import Users from '@lucide/svelte/icons/users';
	import Settings from '@lucide/svelte/icons/settings';
	import Search from '@lucide/svelte/icons/search';
	import LogOut from '@lucide/svelte/icons/log-out';
	import Plus from '@lucide/svelte/icons/plus';
	import Trash2 from '@lucide/svelte/icons/trash-2';
	import Check from '@lucide/svelte/icons/check';
	import Send from '@lucide/svelte/icons/send';
	import UserCheck from '@lucide/svelte/icons/user-check';

	import Clock3 from '@lucide/svelte/icons/clock-3';
	import Sparkles from '@lucide/svelte/icons/sparkles';
	import ArrowRight from '@lucide/svelte/icons/arrow-right';
	import { siWhatsapp } from 'simple-icons';
	import ScheduleCalendar from '#lib/components/ScheduleCalendar.svelte';
	import PushPreferences from '#lib/components/PushPreferences.svelte';
	import type { PageProps } from './$types';
	let { data, form }: PageProps = $props();
	const canManageSettings = $derived(['owner', 'admin'].includes(data.facility.role));
	const visibleSettingsSections = $derived(settingsSections.filter((section) =>
		canManageSettings || section.id === 'notifications'
	));
	const activeSettingsSection = $derived(canManageSettings ? settingsSection : 'notifications');
	let patientPageSize = $state(15);
	let schedulePageSize = $state(15);
	let reminderSizes = $state<Record<string, number>>({});
	let patientSearch = $state('');
	let requestedPatientPage = $state(1);
	let requestedSchedulePage = $state(1);
	let reminderPages = $state<Record<string, number>>({});
	const matchedPatients = $derived(data.patients.filter((patient) =>
		(patient.name + ' ' + patient.phone + ' ' + (patient.medical_record_ref ?? '')).toLowerCase().includes(patientSearch.trim().toLowerCase())
	));
	const patientPage = $derived(clampPage(requestedPatientPage, matchedPatients.length, patientPageSize));
	const schedulePage = $derived(clampPage(requestedSchedulePage, data.upcoming.length, schedulePageSize));

	function clampPage(page: number, total: number, size: number) {
		return Math.min(page, Math.max(1, Math.ceil(total / size)));
	}
	function pageItems<T>(items: T[], page: number, size: number) {
		return items.slice((page - 1) * size, page * size);
	}
	const nav = [
		{ id: 'dashboard', label: 'Ringkasan' },
		{ id: 'jadwal', label: 'Jadwal' },
		{ id: 'pengingat', label: 'Pengingat' },
		{ id: 'pasien', label: 'Pasien' },
		{ id: 'pengaturan', label: 'Pengaturan' }
	];
	const dateLabel = new Intl.DateTimeFormat('id-ID', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric', timeZone: 'Asia/Jakarta' }).format(new Date());
	function dateTime(value: string) { return new Intl.DateTimeFormat('id-ID', { weekday: 'short', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit', timeZone: 'Asia/Jakarta' }).format(new Date(value)); }
	function timeOnly(value: string) { return new Intl.DateTimeFormat('id-ID', { hour: '2-digit', minute: '2-digit', timeZone: 'Asia/Jakarta' }).format(new Date(value)); }
	function stageLabel(stage: string | null) { return stage === 'today' ? 'Hari ini' : stage === 'h1' ? 'H-1' : stage === 'h2' ? 'H-2' : 'Akan datang'; }
	function stageMessage(stage: string | null) { return stage === 'today' ? 'hari ini' : stage === 'h1' ? 'besok' : 'dalam dua hari'; }
	function waLink(phone: string, name: string, startsAt: string, location: string, stage: string | null) {
		const day = new Intl.DateTimeFormat('id-ID', { weekday: 'long', day: 'numeric', month: 'long', timeZone: 'Asia/Jakarta' }).format(new Date(startsAt));
		const templateStage = stage === 'today' ? 'day_of' : stage ?? 'h2';
		const messageTemplate = data.templates.find((template) => template.stage === templateStage)?.body ?? '{{nama_pasien}}, jadwal terapi Anda pada {{tanggal}} pukul {{jam}} di {{lokasi}}.';
		const message = messageTemplate.replaceAll('{{nama_pasien}}', name).replaceAll('{{tanggal}}', day).replaceAll('{{jam}}', timeOnly(startsAt)).replaceAll('{{lokasi}}', location).replaceAll('{{tahap}}', stageLabel(stage));
		return `https://wa.me/${phone}?text=${encodeURIComponent(message)}`;
	}
	const reminderTotal = $derived(data.reminderCounts.today + data.reminderCounts.h1 + data.reminderCounts.h2);
	const attention = $derived(data.upcoming.filter((item) => item.stage && !['sent', 'confirmed'].includes(item.reminder_status ?? '')));
	const reminderGroups = [
		{ key: 'pending', label: 'Belum dikirim' },
		{ key: 'sent', label: 'Menunggu balasan' },
		{ key: 'follow_up', label: 'Perlu dihubungi lagi' },
		{ key: 'confirmed', label: 'Pasien akan hadir' }
	] as const;
	const reminderButtons = [
		{ value: 'sent', label: 'Tandai sudah dikirim', icon: Send },
		{ value: 'confirmed', label: 'Pasien akan hadir', icon: UserCheck },
		{ value: 'follow_up', label: 'Hubungi lagi nanti', icon: Clock3 }
	];
	let savingReminder = $state('');
	function reminderGroup(status: string | null) {
		return status === 'sent' || status === 'confirmed' || status === 'follow_up' ? status : 'pending';
	}
	const todaySessions = $derived(data.upcoming.filter((item) => item.stage === 'today'));
	const upcoming = $derived(data.upcoming.filter((item) => item.stage));
</script>

<div class="app-shell">
	<aside class="sidebar">
		<a class="brand" href="/?view=dashboard" aria-label="IngatJadwal, ringkasan">
			<span class="brand-mark">ij<span>.</span></span>
			<span class="brand-name">ingat<span>jadwal</span><small>{data.facility.name.toUpperCase()}</small></span>
		</a>
		<div class="nav-label">MENU UTAMA</div>
		<nav aria-label="Navigasi utama" data-sveltekit-preload-data="hover">
			{#each nav as item}
				<a class:active={data.view === item.id} href={`/?view=${item.id}`}><span class="nav-icon">{#if item.id === 'dashboard'}<LayoutDashboard size={18} strokeWidth={1.8} />{:else if item.id === 'jadwal'}<CalendarDays size={18} strokeWidth={1.8} />{:else if item.id === 'pengingat'}<Bell size={18} strokeWidth={1.8} />{:else if item.id === 'pasien'}<Users size={18} strokeWidth={1.8} />{:else}<Settings size={18} strokeWidth={1.8} />{/if}</span><span>{item.label}</span>{#if item.id === 'pengingat' && reminderTotal}<span class="nav-count">{reminderTotal}</span>{/if}</a>
			{/each}
		</nav>
		<div class="sidebar-bottom">
			<div class="demo-note"><span class="demo-dot"></span><span>Workspace aktif<small>Data terpisah per unit</small></span></div>
			<div class="profile"><div class="avatar">IJ</div><div><strong>{data.facility.role === 'owner' ? 'Pemilik unit' : data.facility.role === 'admin' ? 'Admin unit' : 'Petugas'}</strong><small>{data.facility.name}</small></div><form method="POST" use:enhance action="?/logout"><button class="logout-button" type="submit"><LogOut size={14} /> Keluar</button></form></div>
		</div>
	</aside>

	<main class="main-area">
		<header class="topbar">
			<div class="mobile-brand"><span class="brand-mark">ij<span>.</span></span> ingatjadwal</div>
			<div class="breadcrumbs">Layanan <span>/</span> <strong>{nav.find((item) => item.id === data.view)?.label ?? 'Ringkasan'}</strong></div>
			<div class="top-actions"><span class="today-label">{data.facility.name} &middot; {dateLabel}</span><div class="avatar small-avatar">IJ</div></div>
		</header>

		<div class="content-wrap">
			{#if data.reminderCounts.today > 0}
				<section class="reminder-banner" aria-label="Pengingat hari ini">
					<Bell size={20} />
					<strong>{data.reminderCounts.today} pengingat hari ini belum ditangani</strong>
					<a class="button primary" href="/?view=pengingat">Lihat pengingat</a>
				</section>
			{/if}
			{#if form?.success}<div class="flash success"><Check size={14} /> {form.success}</div>{/if}
			{#if form?.error}<div class="flash error">{form.error}</div>{/if}

			{#if data.view === 'pasien'}
				<section class="page-heading"><div><p class="eyebrow">DATA PASIEN</p><h1>Daftar pasien</h1><p class="subheading">Kelola kontak pasien untuk kebutuhan pengingat jadwal.</p></div><a class="button primary" href="#form-pasien"><Plus size={16} /> Tambah pasien</a></section>
				<div class="panel" id="form-pasien"><div class="panel-heading"><div><h2>Tambah pasien</h2><p>Simpan hanya informasi yang diperlukan untuk tindak lanjut jadwal.</p></div></div><form method="POST" use:enhance action="/?view=pasien&/patient" class="form-grid"><label>Nama pasien<input name="name" placeholder="Contoh: Sari Puspita" required maxlength="100" /></label><label>Nomor WhatsApp<input name="phone" inputmode="tel" placeholder="62812..." required minlength="10" maxlength="15" /><small>Gunakan kode negara, misalnya 62 untuk Indonesia.</small></label><label>Nomor rekam medis <span class="muted">(opsional)</span><input name="medical_record_ref" placeholder="Opsional" /></label><div class="form-submit"><button class="button primary" type="submit">Simpan pasien</button></div></form></div>
				<div class="panel table-panel"><div class="panel-heading"><div><h2>Semua pasien <span class="soft-count">{matchedPatients.length}</span></h2><p>Daftar kontak yang aktif.</p></div><div class="search-box"><Search size={16} /><input aria-label="Cari pasien" placeholder="Cari nama, nomor, atau rekam medis" bind:value={patientSearch} oninput={() => requestedPatientPage = 1} /></div></div><div class="table-scroll"><table><thead><tr><th>PASIEN</th><th>NOMOR WHATSAPP</th><th>NO. REKAM MEDIS</th><th>SESI TERCATAT</th></tr></thead><tbody>{#each pageItems(matchedPatients, patientPage, patientPageSize) as patient (patient.uid)}<tr><td><div class="patient-cell"><span class="patient-avatar">{patient.name.slice(0,1)}</span><strong>{patient.name}</strong></div></td><td>+{patient.phone}</td><td>{patient.medical_record_ref ?? '\u2014'}</td><td>{patient.sessions} sesi</td></tr>{:else}<tr><td colspan="4">Tidak ada pasien yang cocok.</td></tr>{/each}</tbody></table></div><Pagination total={matchedPatients.length} size={patientPageSize} page={patientPage} onSize={(size) => { patientPageSize = size; requestedPatientPage = 1; }} label="Halaman daftar pasien" onPage={(page) => requestedPatientPage = page} /></div>
			{:else if data.view === 'pengaturan'}
				<section class="page-heading"><div><p class="eyebrow">KONFIGURASI UNIT</p><h1>Pengaturan</h1><p class="subheading">Atur slot jadwal berulang, template pengingat, dan lokasi terapi.</p></div></section>
				<nav class="schedule-view-toggle settings-submenu" aria-label="Submenu pengaturan">
					{#each visibleSettingsSections as section (section.id)}
						<button type="button" aria-pressed={activeSettingsSection === section.id} onclick={() => settingsSection = section.id}>{section.label}</button>
					{/each}
				</nav>
				<div class="settings-content">
					{#if activeSettingsSection === 'notifications'}
						<PushPreferences />
					{:else if activeSettingsSection === 'templates'}
					<section class="panel settings-panel"><div class="panel-heading"><div><h2>Template pesan WhatsApp</h2><p>Template digunakan saat petugas membuka WhatsApp untuk mengingatkan pasien.</p></div></div><div class="template-help">Variabel tersedia: <code>{'{{nama_pasien}}'}</code> <code>{'{{tanggal}}'}</code> <code>{'{{jam}}'}</code> <code>{'{{lokasi}}'}</code> <code>{'{{tahap}}'}</code></div>{#each data.templates as template (template.stage)}<form method="POST" use:enhance action="/?view=pengaturan&/template" class="template-form"><input type="hidden" name="stage" value={template.stage} /><label>{template.stage === 'h2' ? 'H-2' : template.stage === 'h1' ? 'H-1' : 'Hari H'}<textarea name="body" rows="4" maxlength="2000" required>{template.body}</textarea></label><button class="button outline" type="submit">Simpan template</button></form>{/each}</section>
					{:else if activeSettingsSection === 'locations'}
					<section class="panel settings-panel"><div class="panel-heading"><div><h2>Master lokasi / ruang</h2><p>Lokasi aktif tersedia saat petugas membuat jadwal.</p></div></div><form method="POST" use:enhance action="/?view=pengaturan&/location" class="location-form"><label>Nama lokasi<input name="name" placeholder="Contoh: Ruang Terapi 2" maxlength="100" required /></label><button class="button primary" type="submit"><Plus size={16} /> Tambah lokasi</button></form><div class="location-list">{#each data.locations as location (location.uid)}<div class="location-row"><span><strong>{location.name}</strong><small>Aktif</small></span><form method="POST" use:enhance action="/?view=pengaturan&/deleteLocation" onsubmit={(event) => { if (!confirm(`Nonaktifkan lokasi ${location.name}?`)) event.preventDefault(); }}><input type="hidden" name="location_uid" value={location.uid} /><button class="button danger" type="submit">Nonaktifkan</button></form></div>{/each}</div></section>
					{:else}
					<section class="panel settings-panel schedule-master">
						<div class="panel-heading"><div><h2>Master slot jadwal</h2><p>Slot berulang setiap minggu sesuai hari yang dipilih.</p></div></div>
						<div class="schedule-slot-list schedule-master-days">
							{#each slotDays as day, index (day)}
								<section class="schedule-slot-day">
									<div class="slot-day-heading">
										<h3>{day}</h3>
										<button class="button outline" type="button" onclick={() => openSlotDialog(index)}><Plus size={16} /> Tambah slot</button>
									</div>
									<div class="schedule-slot-chips">
										{#each data.scheduleSlots.filter((slot) => slot.weekday === index + 1) as slot (slot.uid)}
											<div class="schedule-slot-chip">
												<span>{slot.slot_time.slice(0, 5)}?{slot.slot_end.slice(0, 5)} ? {scheduleDuration(slot.slot_time.slice(0, 5), slot.slot_end.slice(0, 5))} menit</span>
												<form method="POST" use:enhance action="/?view=pengaturan&/deleteScheduleSlot" onsubmit={(event) => { if (!confirm('Hapus slot ' + day + ' pukul ' + slot.slot_time.slice(0, 5) + '?')) event.preventDefault(); }}>
													<input type="hidden" name="schedule_slot_uid" value={slot.uid} />
													<button type="submit" aria-label="Hapus slot {day} pukul {slot.slot_time.slice(0, 5)}"><Trash2 size={14} /></button>
												</form>
											</div>
										{:else}
											<small>Belum ada slot</small>
										{/each}
									</div>
									
								</section>
							{/each}
						</div>
					<dialog class="slot-master-dialog" bind:this={slotDialog} aria-labelledby="slot-master-title">
							<h2 id="slot-master-title">Tambah slot &middot; {slotDays[slotDay]}</h2>
							<form method="POST" use:enhance={() => async ({ result, update }) => {
								await update({ reset: false });
								if (result.type === 'success') slotDialog?.close();
								if (result.type === 'failure') slotError = String(result.data?.error ?? 'Slot gagal disimpan.');
							}} action="/?view=pengaturan&/scheduleSlot" class="calendar-modal-form">
								<input type="hidden" name="weekday" value={slotDay + 1} />
								<label>Jam mulai<input name="slot_time" type="time" bind:value={slotStart} required /></label>
								<label>Jam selesai<input name="slot_end" type="time" bind:value={slotEnd} required /></label>
								<label>Durasi<input value={slotDuration ? slotDuration + ' menit' : '-'} readonly /></label>
								{#if slotStart && slotEnd && (slotDuration < 15 || slotDuration > 240)}
									<p class="slot-form-error" role="alert">Durasi slot harus 15 sampai 240 menit.</p>
								{/if}
								{#if slotError}<p class="slot-form-error" role="alert">{slotError}</p>{/if}
								<div class="calendar-modal-actions">
									<button class="button outline" type="button" onclick={() => slotDialog?.close()}>Batal</button>
									<button class="button primary" type="submit" disabled={slotDuration < 15 || slotDuration > 240}>Simpan slot</button>
								</div>
							</form>
						</dialog>
					</section>
				{/if}
				</div>
			{:else if data.view === 'jadwal' && data.scheduleView !== 'table'}
				<ScheduleCalendar data={data} />
			{:else if data.view === 'jadwal'}
				<section class="page-heading"><div><p class="eyebrow">OPERASIONAL</p><h1>Jadwal</h1><p class="subheading">Catat setiap sesi sesuai ketersediaan.</p></div><div class="schedule-heading-actions"><div class="schedule-view-toggle"><a href="/?view=jadwal&mode=calendar">Kalender</a><a class="active" href="/?view=jadwal&mode=table">Tabel</a></div><a class="button primary" href="/?view=jadwal"><Plus size={16} /> Buat jadwal</a></div></section>
				<div class="panel table-panel"><div class="panel-heading"><div><h2>Sesi mendatang <span class="soft-count">{data.upcoming.length}</span></h2><p>Semua waktu ditampilkan dalam WIB. Pesan dibuka di WhatsApp untuk dikirim manual.</p></div></div><div class="table-scroll"><table><thead><tr><th>PASIEN</th><th>JADWAL</th><th>DURASI</th><th>LOKASI</th><th>STATUS</th><th>AKSI</th></tr></thead><tbody>{#each pageItems(data.upcoming, schedulePage, schedulePageSize) as item (item.uid)}<tr><td><div class="patient-cell"><span class="patient-avatar">{item.name.slice(0,1)}</span><strong>{item.name}</strong></div></td><td>{dateTime(item.starts_at)}</td><td>{item.duration_minutes} menit</td><td>{item.location}</td><td><span class="status-pill">{item.status === 'confirmed' ? 'Dikonfirmasi' : 'Terjadwal'}</span></td><td><a class="button whatsapp" href={waLink(item.phone,item.name,item.starts_at,item.location,null)} target="_blank" rel="noreferrer"><svg class="brand-icon" viewBox="0 0 24 24" aria-hidden="true"><path d={siWhatsapp.path} /></svg> <span>Kirim WhatsApp</span></a></td></tr>{:else}<tr><td colspan="6">Belum ada sesi mendatang.</td></tr>{/each}</tbody></table></div><Pagination total={data.upcoming.length} size={schedulePageSize} page={schedulePage} onSize={(size) => { schedulePageSize = size; requestedSchedulePage = 1; }} label="Halaman sesi mendatang" onPage={(page) => requestedSchedulePage = page} /></div>
			{:else if data.view === 'pengingat'}
				<section class="page-heading"><div><p class="eyebrow">FOLLOW-UP PASIEN</p><h1>Pengingat</h1><p class="subheading">Tinjau pesan lalu kirim sendiri melalui WhatsApp.</p></div><span class="date-chip"><Clock3 size={14} /> &nbsp; H-2 &middot; H-1 &middot; Hari H</span></section>
				<div class="reminder-summary"><div><span class="summary-icon coral"><Clock3 size={16} /></span><span><strong>{attention.length}</strong><small>Belum ditindaklanjuti</small></span></div><div><span class="summary-icon green"><Check size={16} /></span><span><strong>{data.actions.length}</strong><small>Sudah dicatat</small></span></div><div><span class="summary-icon lavender"><CalendarDays size={16} /></span><span><strong>{todaySessions.length}</strong><small>Sesi hari ini</small></span></div></div>
				<div class="reminder-groups">
					{#each reminderGroups as group (group.key)}
						{@const items = upcoming.filter((item) => reminderGroup(item.reminder_status) === group.key)}
						{@const reminderPageSize = reminderSizes[group.key] ?? 6}
						{@const page = clampPage(reminderPages[group.key] ?? 1, items.length, reminderPageSize)}
						<section class="panel reminder-panel" data-status={group.key}>
							<div class="panel-heading"><h2>{group.label} <span class="soft-count">{items.length}</span></h2></div>
							<div class="reminder-column-items">
							{#each pageItems(items, page, reminderPageSize) as item (item.reminder_uid)}
								<article class="reminder-row reminder-direct-row">
									<div class="reminder-info"><strong>{item.name}</strong><span>{stageLabel(item.stage)} &middot; {dateTime(item.starts_at)}</span><small>{item.location}</small></div>
									<div class="reminder-actions reminder-direct-actions">
										<a class="button whatsapp reminder-icon-action" href={waLink(item.phone,item.name,item.starts_at,item.location,item.stage)} target="_blank" rel="noreferrer" aria-label="Buka WhatsApp" title="Buka WhatsApp"><svg class="brand-icon" viewBox="0 0 24 24" aria-hidden="true"><path d={siWhatsapp.path} /></svg></a>
										<form method="POST" action="/?view=pengingat&/reminder" use:enhance={({ cancel }) => {
											if (savingReminder) return cancel();
											savingReminder = item.reminder_uid;
											return async ({ update }) => {
												try { await update(); } finally { savingReminder = ''; }
											};
										}}>
											<input type="hidden" name="reminder_uid" value={item.reminder_uid} />
											{#each reminderButtons.filter((button) => button.value !== group.key) as button (button.value)}
												<button class="button outline reminder-icon-action" type="submit" name="status" value={button.value} disabled={Boolean(savingReminder)} aria-label={button.label} title={button.label}><button.icon size={16} aria-hidden="true" /></button>
											{/each}
											{#if savingReminder === item.reminder_uid}<small role="status">Menyimpan...</small>{/if}
										</form>
									</div>
								</article>
							{:else}
								<p class="empty-small">Belum ada pengingat di kelompok ini.</p>
							{/each}
							</div>
						<Pagination total={items.length} size={reminderPageSize} sizes={[3, 6, 10, 15]} {page} onSize={(size) => { reminderSizes[group.key] = size; reminderPages[group.key] = 1; }} label={group.label} onPage={(next) => reminderPages[group.key] = next} />
						</section>
					{/each}
				</div>
			{:else}
				<section class="welcome-row"><div><p class="eyebrow">{dateLabel.toUpperCase()}</p><h1>Selamat datang, Admin</h1><p class="subheading">Berikut ringkasan jadwal dan tindak lanjut unit hari ini.</p></div><a class="button primary" href="/?view=jadwal"><Plus size={16} /> Buat jadwal</a></section>
				{#if !data.locations.length || !data.scheduleSlots.length || !data.patientCount}
					<section class="panel first-steps">
						<h2>Mulai menggunakan IngatJadwal</h2>
						<ol>
							<li>{#if data.locations.length}Lokasi sudah tersedia{:else if data.facility.role !== 'staff'}<a href="/?view=pengaturan" onclick={() => settingsSection = 'locations'}>Tambah lokasi</a>{:else}Minta admin menambah lokasi{/if}</li>
							<li>{#if data.scheduleSlots.length}Slot mingguan sudah tersedia{:else if data.facility.role !== 'staff'}<a href="/?view=pengaturan" onclick={() => settingsSection = 'slots'}>Buat slot mingguan</a>{:else}Minta admin membuat slot mingguan{/if}</li>
							<li>{#if data.patientCount}Pasien sudah tersedia{:else}<a href="/?view=pasien#form-pasien">Tambah pasien</a>{/if}</li>
							<li><a href="/?view=jadwal">Buka kalender untuk membuat jadwal</a></li>
						</ol>
					</section>
				{/if}
				<div class="stats-grid"><article class="stat-card"><div class="stat-top"><span>Pasien aktif</span><span class="summary-icon lavender"><CalendarDays size={16} /></span></div><strong>{data.patientCount}</strong><small>Kontak tersimpan</small><span class="stat-decoration lavender-bg"><Users size={44} /></span></article><article class="stat-card"><div class="stat-top"><span>Sesi hari ini</span><span class="summary-icon blue"><CalendarDays size={16} /></span></div><strong>{todaySessions.length}</strong><small>Jadwal terapi</small><span class="stat-decoration blue-bg"><CalendarDays size={44} /></span></article><article class="stat-card"><div class="stat-top"><span>Perlu follow-up</span><span class="summary-icon coral"><Clock3 size={16} /></span></div><strong>{reminderTotal}</strong><small>Pengingat belum dicatat</small><span class="stat-decoration coral-bg"><Bell size={44} /></span></article><article class="stat-card"><div class="stat-top"><span>Tindak lanjut</span><span class="summary-icon green"><Check size={16} /></span></div><strong>{data.actions.length}</strong><small>Dicatat di demo ini</small><span class="stat-decoration green-bg"><Check size={44} /></span></article></div>
				<div class="dashboard-grid"><section class="panel today-panel"><div class="panel-heading"><div><h2>Jadwal hari ini</h2><p>Sesi terapi yang berlangsung hari ini.</p></div><a href="/?view=jadwal" class="text-link">Lihat jadwal <ArrowRight size={14} /></a></div>{#if todaySessions.length}{#each todaySessions as item}<div class="today-row"><div class="time-block"><strong>{timeOnly(item.starts_at)}</strong><small>{item.duration_minutes} menit</small></div><div class="timeline-line"></div><span class="patient-avatar">{item.name.slice(0,1)}</span><div class="today-info"><strong>{item.name}</strong><span>{item.service_label} &middot; {item.location}</span></div><span class="status-pill">{item.status === 'confirmed' ? 'Dikonfirmasi' : 'Terjadwal'}</span></div>{/each}{:else}<div class="empty-small">Tidak ada sesi hari ini.</div>{/if}</section>
					<section class="panel attention-panel"><div class="panel-heading"><div><h2>Perlu diingatkan</h2><p>Pengingat pada H-2, H-1, dan hari H.</p></div><a href="/?view=pengingat" class="text-link">Semua <ArrowRight size={14} /></a></div><div class="reminder-stage-counts">
						<span>Hari ini <strong>{data.reminderCounts.today}</strong></span>
						<span>H-1 <strong>{data.reminderCounts.h1}</strong></span>
						<span>H-2 <strong>{data.reminderCounts.h2}</strong></span>
					</div>
					{#if data.reminderCounts.today}{#each attention.filter((item) => item.stage === 'today').slice(0, 3) as item}<div class="attention-row"><span class="attention-icon"><Clock3 size={16} /></span><div><strong>{item.name}</strong><span>{stageLabel(item.stage)} &middot; {dateTime(item.starts_at)}</span></div><span class="attention-dot"></span></div>{/each}{:else}<div class="empty-small">Tidak ada pengingat hari ini yang menunggu tindak lanjut.</div>{/if}<a class="button outline full-button" href="/?view=pengingat">Buka daftar pengingat</a></section></div>
				<div class="demo-banner"><span class="banner-icon"><Sparkles size={16} /></span><div><strong>IngatJadwal masih dalam tahap pengembangan</strong><p>Gunakan data sintetis sampai kebijakan unit, backup, retensi, dan prosedur pemulihan ditinjau bersama fasilitas.</p></div><span class="banner-tag">PILOT</span></div>
			{/if}
			<footer>IngatJadwal <span>&middot;</span> Workspace {data.facility.name} <span>&middot;</span> Semua waktu dalam WIB</footer>
		</div>
	</main>
</div>

