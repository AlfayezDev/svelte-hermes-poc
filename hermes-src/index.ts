import Test from "./test.svelte";
import renderer, { set_page_id } from "./renderer.js";

type PageElement = unknown;
type ElementID = string;

declare global {
	function __CreatePage(id: string, index: number): PageElement;
	function __GetElementUniqueID(page: PageElement): ElementID;

	var queueMicrotask: (callback: () => void) => void;
	var renderPage: () => void;
	var updatePage: () => void;
	var processData: () => void;
	var runWorklet: <T extends unknown[]>(
		value: ((...args: T) => void) | unknown,
		params: T,
	) => void;
	var _page: any;
}

declare global {
	function __AddEvent(
		element: any,
		event: string,
		name: string,
		handler: any,
	): void;
}

if (typeof console === "undefined") {
	globalThis.console = {
		log: (...args: any[]) => print(...args),
		warn: (...args: any[]) => print(...args),
		error: (...args: any[]) => print(...args),
	} as Console;
}
if (typeof __CreatePage === "undefined") {
	globalThis.__CreatePage = (id: string, index: number) => {
		console.log("[__CreatePage]", id, index);
		return { id, index, kind: "page" };
	};
}

if (typeof __GetElementUniqueID === "undefined") {
	globalThis.__GetElementUniqueID = (page: any) => {
		console.log("[__GetElementUniqueID]", page);
		return page.id || "page-0";
	};
}

globalThis.queueMicrotask = function (callback) {
	Promise.resolve().then(callback);
};

globalThis.renderPage = function () {
	let page = __CreatePage("0", 0);
	let pageId = __GetElementUniqueID(page);
	set_page_id(pageId);
	const fragment = renderer.createFragment();
	renderer.render(Test, { target: fragment });
	renderer.insert(page, fragment, null);
	globalThis._page = page; // Move to end - after tree complete
};

globalThis.updatePage = function () {};
globalThis.processData = function () {};
globalThis.runWorklet = function (value, params) {
	if (typeof value === "function") {
		value(...params);
	}
};

renderPage();
