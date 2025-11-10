<script>
	let number = $state(0);
	let doubled = $derived(number * 2);
</script>

<h1>Welcome to SvelteKit</h1>
<p>
	Visit <a href="https://svelte.dev/docs/kit">svelte.dev/docs/kit</a> to read the documentation {doubled}
</p>
<button
	onclick={() => {
		number += 1;
	}}>incr {number}</button
>
