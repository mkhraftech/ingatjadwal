<script lang="ts">
	let { total, size, page, label, onPage, onSize, sizes = [5, 10, 15, 25, 50] }: {
		total: number;
		size: number;
		page: number;
		label: string;
		onPage: (page: number) => void;
		onSize: (size: number) => void;
		sizes?: number[];
	} = $props();
	const pages = $derived(Math.max(1, Math.ceil(total / size)));
</script>

	<nav class="list-pagination" aria-label={label}>
		<label>Per halaman
			<select value={size} onchange={(event) => onSize(Number(event.currentTarget.value))}>
				{#each sizes as option (option)}<option value={option}>{option}</option>{/each}
			</select>
		</label>
		<span aria-live="polite">{total ? (page - 1) * size + 1 : 0}–{Math.min(page * size, total)} dari {total}</span>
		<div>
			<button class="button outline" type="button" title="Sebelumnya" aria-label="Halaman sebelumnya" disabled={page <= 1} onclick={() => onPage(page - 1)}>&larr;</button>
			<span>Halaman {page}/{pages}</span>
			<button class="button outline" type="button" title="Berikutnya" aria-label="Halaman berikutnya" disabled={page >= pages} onclick={() => onPage(page + 1)}>&rarr;</button>
		</div>
	</nav>

<style>
	.list-pagination, .list-pagination div { display: flex; align-items: center; gap: 6px; }
	.list-pagination { justify-content: space-between; flex-wrap: wrap; padding: 8px 12px; border-top: 1px solid #dce5dc; color: #435b4b; font-size: 12px; }
	.list-pagination button { min-width: 32px; height: 32px; padding: 0 6px; }
	.list-pagination label { display: inline-flex; align-items: center; gap: 6px; }
	.list-pagination select { border: 1px solid #cbd8cd; border-radius: 6px; padding: 4px; background: #f6f7f4; }
</style>
