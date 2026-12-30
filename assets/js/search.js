// Search: the button in the banner, its shortcut and the dialog in _includes/search.liquid.
//
// Focus stays in the input while the arrow keys move through the results, so
// aria-activedescendant tells screen readers which one is selected.
const MAX_RESULTS = 10;
const OPTIONS = {
  idField: "url",
  fields: ["title", "categories", "tags", "excerpt"],
  storeFields: ["type", "title", "excerpt"],
  searchOptions: {
    boost: { title: 8, categories: 3, tags: 3 },
    combineWith: "AND",
    fuzzy: 0.3,
    prefix: true,
  },
};

const find = (name, parent = document) =>
  parent.querySelector(`[data-search${name && `-${name}`}]`);
const dialog = find("");
const input = find("input");
const list = find("results");

let index;
let loading;
let failed = false;
let selected;
let enterPressed = false; // before there were any results

// The library and the posts are only downloaded once someone opens search. After a
// failure, opening it again tries again.
function load() {
  loading ??= Promise.all([
    import("/assets/js/minisearch.js"),
    fetch("/search.json").then((response) => {
      if (!response.ok) throw new Error(`search.json: ${response.status}`);
      return response.json();
    }),
  ])
    .then(([{ default: MiniSearch }, entries]) => {
      index = new MiniSearch(OPTIONS);
      index.addAll(entries);
    })
    .catch(() => {
      failed = true;
      loading = undefined;
    })
    .then(() => {
      render();
      if (enterPressed) selected?.click();
    });
}

function render() {
  const text = input.value.trim();
  const found = index && text ? index.search(text).slice(0, MAX_RESULTS) : [];

  list.replaceChildren(...found.map(createResult));
  list.hidden = found.length === 0;
  list.scrollTop = 0;
  input.setAttribute("aria-expanded", String(found.length > 0));
  select(list.firstElementChild);

  find("query").textContent = text;
  find("empty").hidden = !(index && text && found.length === 0);
  find("failed").hidden = !failed;
}

function createResult({ id: url, type, title, excerpt }, i) {
  // Not cloneNode, because links in a template don't know which site they're on
  const result = document.importNode(
    find("result").content.firstElementChild,
    true
  );

  result.id = `search-result-${i}`;
  result.href = url;
  find("title", result).textContent = title;
  find("type", result).textContent = type;
  if (excerpt) find("excerpt", result).textContent = excerpt;
  else find("excerpt", result).remove();
  if (result.origin === location.origin) find("external", result).remove();
  return result;
}

function select(result) {
  selected?.setAttribute("aria-selected", "false");
  selected = result;
  if (!selected) {
    input.removeAttribute("aria-activedescendant");
    return;
  }
  selected.setAttribute("aria-selected", "true");
  selected.scrollIntoView({ block: "nearest", behavior: "instant" });
  input.setAttribute("aria-activedescendant", selected.id);
}

function open() {
  if (dialog.open) return;
  input.value = "";
  failed = false;
  enterPressed = false;
  render();
  dialog.showModal();
  load();
}

find("button").addEventListener("click", open);
find("close").addEventListener("click", () => dialog.close());
dialog.addEventListener("close", () => {
  enterPressed = false;
});
input.addEventListener("input", () => {
  enterPressed = false;
  render();
});

input.addEventListener("keydown", (event) => {
  // Some languages use these keys to finish a word
  if (event.isComposing) return;

  const actions = {
    ArrowDown: () => select(selected?.nextElementSibling ?? selected),
    ArrowUp: () => select(selected?.previousElementSibling ?? selected),
    Enter: () => {
      enterPressed = !index;
      selected?.click();
    },
  };
  if (!Object.hasOwn(actions, event.key)) return;
  event.preventDefault();
  actions[event.key]();
});

// Clicking anything else would move focus out of the input
dialog.addEventListener("mousedown", (event) => {
  if (event.target !== input) event.preventDefault();
});

// On a Mac, Ctrl+K already deletes the rest of a line
const isApple = /Mac|iPhone|iPad/.test(navigator.platform);
addEventListener("keydown", (event) => {
  const { altKey, ctrlKey, key, metaKey, shiftKey } = event;
  const modified = isApple ? metaKey && !ctrlKey : ctrlKey && !metaKey;
  if (!modified || altKey || shiftKey || key.toLowerCase() !== "k") return;
  event.preventDefault();
  open();
});
