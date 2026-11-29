// Shared helpers. Loaded before each page's own script, which uses these as globals.

const DATA = "/data/";

async function loadJSON(file) {
	const res = await fetch(DATA + file);
	return res.json();
}

function formatNum(n) {
	return Number(n).toLocaleString();
}
