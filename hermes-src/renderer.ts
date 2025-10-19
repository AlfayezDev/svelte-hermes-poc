//@ts-ignore
import { createCustomRenderer } from "svelte/renderer";

let pageId: string;

const event_reg_xp =
	/^(bind|catch|capture-bind|capture-catch|global-bind)([A-Za-z]+)$/;
const event_type_map: Record<string, string> = {
	bind: "bindEvent",
	catch: "catchEvent",
	"capture-bind": "capture-bind",
	"capture-catch": "capture-catch",
	"global-bind": "global-bindEvent",
};

interface ElementNode {
	kind: string;
	tagName: string;
	children: ElementNode[];
	attributes: Record<string, any>;
	data?: string;
}

const parents = new WeakMap<ElementNode, ElementNode | FragmentNode>();

export function set_page_id(id: string) {
	pageId = id;
}

interface FragmentNode {
	kind: "fragment";
	children?: ElementNode[];
}

const create_element_map = new Map<string, (...args: any[]) => ElementNode>([
	[
		"view",
		(...view) => {
			const el = {
				kind: "view",
				tagName: "view",
				children: [],
				attributes: {},
			};
			console.log(
				"[view]",
				JSON.stringify(view),
				JSON.stringify(el),
			);
			return el;
		},
	],
	[
		"scroll-view",
		(...scrollView) => {
			const el = {
				kind: "scroll-view",
				tagName: "scroll-view",
				children: [],
				attributes: {},
			};
			console.log(
				"[scrollView]",
				JSON.stringify(scrollView),
				JSON.stringify(el),
			);
			return el;
		},
	],
	[
		"text",
		(...text) => {
			const el = {
				kind: "text",
				tagName: "text",
				children: [],
				attributes: {},
			};
			console.log(
				"[text]",
				JSON.stringify(text),
				JSON.stringify(el),
			);
			return el;
		},
	],
	[
		"list",
		(...list) => {
			const el = {
				kind: "list",
				tagName: "list",
				children: [],
				attributes: {},
			};
			console.log(
				"[list]",
				JSON.stringify(list),
				JSON.stringify(el),
			);
			return el;
		},
	],
	[
		"image",
		(...image) => {
			const el = {
				kind: "image",
				tagName: "image",
				children: [],
				attributes: {},
			};
			console.log(
				"[image]",
				JSON.stringify(image),
				JSON.stringify(el),
			);
			return el;
		},
	],
]);

const __CreateElement = (...p: any[]): ElementNode => {
	const el = {
		kind: p[0] || "element",
		tagName: p[0] || "element",
		children: [],
		attributes: {},
	};
	console.log("[__CreateElement]", JSON.stringify(p), JSON.stringify(el));
	return el;
};

const __CreateRawText = (data: string): ElementNode => {
	const node = {
		kind: "text",
		tagName: "text",
		children: [],
		attributes: {},
		data,
	};
	console.log("[__CreateRawText]", data, JSON.stringify(node));
	return node;
};

const __SetAttribute = (node: ElementNode, key: string, value: any) => {
	console.log(
		"[__SetAttribute]",
		JSON.stringify(node),
		key,
		JSON.stringify(value),
	);
	if (node) node.attributes[key] = value;
};

const __FlushElementTree = (node: ElementNode | null) => {
	console.log("[__FlushElementTree]", JSON.stringify(node));
};

const __CreateNonElement = (pageId: string): ElementNode => {
	const el = {
		kind: "comment",
		tagName: "comment",
		children: [],
		attributes: {},
	};
	console.log("[__CreateNonElement]", pageId, JSON.stringify(el));
	return el;
};

const __FirstElement = (element: ElementNode): ElementNode | null => {
	const first = element?.children?.[0] || null;
	console.log(
		"[__FirstElement]",
		JSON.stringify(element),
		"->",
		JSON.stringify(first),
	);
	return first;
};

const __NextElement = (element: ElementNode): ElementNode | null => {
	const parent = parents.get(element) as ElementNode;
	if (!parent || !parent.children) {
		console.log(
			"[__NextElement]",
			JSON.stringify(element),
			"-> null (no parent)",
		);
		return null;
	}
	const idx = parent.children.indexOf(element);
	const next = parent.children[idx + 1] || null;
	console.log(
		"[__NextElement]",
		JSON.stringify(element),
		"->",
		JSON.stringify(next),
	);
	return next;
};

const __InsertElementBefore = (
	parent: ElementNode,
	child: ElementNode,
	anchor: ElementNode | null,
) => {
	console.log(
		"[__InsertElementBefore] parent:",
		JSON.stringify(parent),
		"child:",
		JSON.stringify(child),
		"anchor:",
		JSON.stringify(anchor),
	);
	if (!parent.children) parent.children = [];
	if (anchor) {
		const idx = parent.children.indexOf(anchor);
		if (idx !== -1) {
			parent.children.splice(idx, 0, child);
			return;
		}
	}
	parent.children.push(child);
};

const __RemoveElement = (parent: ElementNode, node: ElementNode) => {
	console.log(
		"[__RemoveElement] parent:",
		JSON.stringify(parent),
		"node:",
		JSON.stringify(node),
	);
	if (parent.children) {
		parent.children = parent.children.filter((el) => el !== node);
	}
};

const __GetParent = (element: ElementNode): ElementNode | null => {
	const parent = (parents.get(element) as ElementNode) || null;
	console.log(
		"[__GetParent]",
		JSON.stringify(element),
		"->",
		JSON.stringify(parent),
	);
	return parent;
};

const __AddEvent = (
	element: ElementNode,
	event: string,
	name: string,
	handler: any,
) => {
	console.log(
		"[__AddEvent]",
		JSON.stringify(element),
		event,
		name,
		typeof handler,
	);

	// Store handler directly
	if (typeof handler === "function") {
		element.attributes["__handler"] = handler;
		console.log("[__AddEvent] Stored function");
	} else if (handler && typeof handler === "object") {
		console.log(
			"[__AddEvent] Handler object keys:",
			Object.keys(handler),
		);
	}
};

export default createCustomRenderer({
	createFragment(): FragmentNode {
		return {
			kind: "fragment",
			children: [],
		};
	},
	setAttribute(element: ElementNode, key: string, value: any) {
		console.log(
			"[setAttribute]",
			JSON.stringify(element),
			key,
			JSON.stringify(value),
		);
		if (element) element.attributes[key] = value;
	},
	createElement(name: string): ElementNode {
		const args = [pageId];
		if (!create_element_map.has(name)) {
			args.unshift(name);
		}
		if (name === "list") {
			args.push((...args: any[]) =>
				console.log("component at index", args),
			);
			args.push((...args: any[]) =>
				console.log("enqueue component", args),
			);
		}
		const element = (
			create_element_map.get(name) ?? __CreateElement
		)(...args);
		return element;
	},
	createTextNode(data: string): ElementNode {
		return __CreateRawText(data);
	},
	setText(node: ElementNode, text: string) {
		__SetAttribute(node, "text", text);
		__FlushElementTree(node);
	},
	createComment(): ElementNode {
		return __CreateNonElement(pageId);
	},
	getFirstChild(
		element: ElementNode | FragmentNode,
	): ElementNode | undefined {
		if (element.kind === "fragment") {
			return element.children?.[0];
		}
		return __FirstElement(element as ElementNode) || undefined;
	},
	getNextSibling(element: ElementNode): ElementNode | undefined {
		const parent = parents.get(element);
		if (parent && "kind" in parent && parent.kind === "fragment") {
			const idx = parent.children?.findIndex(
				(el) => el === element,
			);
			return parent.children?.[idx! + 1];
		}
		const sibling = __NextElement(element);
		return sibling || undefined;
	},
	insert(
		parent: ElementNode | FragmentNode,
		element: ElementNode | FragmentNode,
		anchor: ElementNode | null,
	) {
		if (parent?.kind === "fragment") {
			if (parent.children == null) {
				parent.children = [];
			}
			if (element.kind === "fragment") {
				for (let child of element.children || []) {
					const idx = parent.children.findIndex(
						(el) => el === anchor,
					);
					parent.children.splice(
						idx !== -1
							? idx
							: parent.children
									.length,
						0,
						child,
					);
					parents.set(child, parent);
				}
			} else {
				const idx = parent.children.findIndex(
					(el) => el === anchor,
				);
				parent.children.splice(
					idx !== -1
						? idx
						: parent.children.length,
					0,
					element as ElementNode,
				);
				parents.set(element as ElementNode, parent);
			}
		} else {
			const children = (element as FragmentNode).children ?? [
				element as ElementNode,
			];
			for (let child of children) {
				__InsertElementBefore(
					parent as ElementNode,
					child,
					anchor,
				);
				parents.set(child, parent);
			}
			__FlushElementTree(parent as ElementNode);
		}
	},
	remove(node: ElementNode) {
		if (!node) return;
		const parent = parents.get(node);
		if (!parent) return;
		if (parent.kind === "fragment") {
			parent.children = parent.children?.filter(
				(el) => el !== node,
			);
		} else {
			__RemoveElement(parent as ElementNode, node);
			__FlushElementTree(parent as ElementNode);
		}
	},
	getParent(element: ElementNode): ElementNode | undefined {
		return (
			(parents.get(element) as ElementNode) ??
			__GetParent(element) ??
			undefined
		);
	},
	cloneNode(node: ElementNode): ElementNode {
		return { ...node, children: [...node.children] };
	},
	addEventListener(
		element: ElementNode,
		event_name: string,
		handler: any,
	) {
		let match = event_name.match(event_reg_xp);
		if (!match) return;
		const event = event_type_map[match[1]];
		const name = match[2];

		console.log("[addEventListener]", event, name, typeof handler);

		__AddEvent(element, event, name, handler);
		if (typeof globalThis.__AddEvent === "function") {
			globalThis.__AddEvent(element, event, name, handler);
		}
	},
});
