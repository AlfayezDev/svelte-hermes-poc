<svelte:options customRenderer="./renderer.ts" />

<script>
	let todo = $state('');
	let todos = $state([]);
</script>

<view class="main">
	{#key todos.length}
		<image src="https://github.com/sveltejs/branding/blob/master/svelte-logo-square.png?raw=true"
		></image>
	{/key}
	<view class="add">
		<text class="title">Svelte + Hermes Todo</text>
		<view class="input">
			<input
				onbindinput={(e) => {
					todo = e.detail.value;
				}}
			/>
			<view
				onbindtap={() => {
					console.log('pressed');
					if (todo) {
						todos.push({ todo, done: false });
					}
				}}
				class="button"><text>Add Todo 123 </text></view
			>
		</view>
	</view>
</view>
