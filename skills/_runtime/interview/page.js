"use strict";
// The interview page. A question's body is Markdown, rendered with raw HTML switched off, so
// any tag the agent sends shows as text; everything else the agent sent is put on the page as
// text, never as markup. The one exception is the "html" of a question or an alternative, which
// is shown in a sandboxed frame, apart from the page. Every request is relative, so it carries the session secret that
// starts this page's path.

const history = document.getElementById("history");
const current = document.getElementById("current");
let shown = "";
let generated = new Set(); // names of the images that came from the image API
const md = window.markdownit({ html: false });

function el(tag, attrs, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {})) {
    if (k === "text") node.textContent = v;
    else node.setAttribute(k, v);
  }
  for (const c of children) if (c) node.append(c);
  return node;
}

function markdown(text) {
  const box = el("div", { class: "body" });
  box.innerHTML = md.render(text);
  for (const a of box.querySelectorAll("a")) {
    a.target = "_blank"; // following a link must not lose an answer being written
    a.rel = "noopener noreferrer";
  }
  for (const img of box.querySelectorAll("img")) {
    if (!generated.has((img.getAttribute("src") || "").replace(/^images\//, ""))) continue;
    const figure = el("figure", { class: "generated" });
    img.replaceWith(figure);
    figure.append(img, el("figcaption", { text: "Image generated through OpenAI" }));
  }
  return box;
}

// Agent-written HTML goes into a frame and nowhere else (feature 0001, ADR 0002). An empty
// sandbox attribute takes away script, forms, popups and the page's origin, so what is in the
// frame cannot reach this page or its API; it never becomes part of this page's own document.
function frame(html, label) {
  if (typeof html !== "string") return null;
  // An alternative can show a generated image only through its HTML, so the caption looks there.
  const made = [...generated].some((name) => html.includes("images/" + name));
  return el("figure", { class: "mockup" },
    el("figcaption", { text: made ? "Contains an image generated through OpenAI" : "Mockup drawn by the agent" }),
    el("iframe", { class: "frame", sandbox: "", srcdoc: html, title: label })); // guard:sandbox
}

// A mermaid block becomes a diagram once the library has loaded. Offline, or when a
// diagram does not parse, the block stays as its source.
let diagrams = 0;
async function drawDiagrams(root) {
  if (!window.mermaid) return;
  if (!diagrams) {
    window.mermaid.initialize({ startOnLoad: false, securityLevel: "strict",
      theme: matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "default" });
  }
  for (const code of root.querySelectorAll("pre > code.language-mermaid")) {
    const id = "diagram-" + ++diagrams;
    const source = code.textContent;
    try {
      const { svg } = await window.mermaid.render(id, source);
      const figure = el("figure", { class: "diagram" });
      figure.innerHTML = svg;
      figure.append(el("details", {}, el("summary", { text: "Diagram source" }), el("pre", { text: source })));
      code.parentNode.replaceWith(figure);
    } catch {
      document.getElementById("d" + id)?.remove(); // what mermaid leaves behind on a parse error
    }
  }
}
document.getElementById("mermaid").addEventListener("load", () => drawDiagrams(document.body));

function divider(q) {
  return q.divider ? el("h2", { class: "divider", text: q.divider }) : null;
}

function renderRecap(text) {
  return el("section", { class: "recap" }, el("h2", { text: "Recap" }), markdown(text));
}

const WHERE = { page: "on the page", conversation: "in the conversation" };

function renderAnswered(q) {
  const a = q.answer;
  const list = el("ul");
  for (const o of q.options) {
    const picked = a.choices.includes(o.id);
    const item = el("li", { class: picked ? "chosen" : "", text: (picked ? "Chosen: " : "") + o.label });
    if (a.notes[o.id]) item.append(el("div", { class: "quiet", text: "Note: " + a.notes[o.id] }));
    list.append(item);
  }
  return el("section", {},
    divider(q),
    markdown(q.body),
    frame(q.html, "Mockup for the question"),
    list,
    a.text ? el("p", { text: a.text }) : null,
    el("p", { class: "quiet", text: "Answered " + (WHERE[a.source] || a.source) + "." }));
}

function renderForm(q) {
  const type = q.multiple ? "checkbox" : "radio";
  const body = markdown(q.body);
  body.id = "q-body";
  const mockup = frame(q.html, "Mockup for the question");
  const heading = divider(q);
  const fieldset = el("fieldset", { "aria-labelledby": "q-body" });
  if (q.options.length) {
    fieldset.append(el("p", { class: "quiet", text: q.multiple ? "Choose one or more." : "Choose one." }));
  }
  q.options.forEach((o, i) => {
    const id = "opt-" + i;
    fieldset.append(el("div", { class: "option" },
      el("label", { for: id },
        el("input", { type, name: "choice", value: o.id, id }),
        el("span", { text: o.label })),
      frame(o.html, "Mockup of " + o.label),
      el("details", {},
        el("summary", { text: "Add a note to this alternative" }),
        el("textarea", { "data-note": o.id, rows: "2", "aria-label": "Note on " + o.label }))));
  });
  const status = el("span", { class: "quiet", role: "status" });
  const form = el("form", { "aria-labelledby": "q-body" },
    heading,
    body,
    mockup,
    fieldset,
    el("label", { class: "free", for: "free", text: "Anything else (optional)" }),
    el("textarea", { id: "free", rows: "5" }),
    el("div", { class: "actions" }, el("button", { type: "submit", text: "Send answer" }), status));
  form.addEventListener("submit", (event) => send(event, q, form, status));
  return form;
}

async function send(event, q, form, status) {
  event.preventDefault();
  const choices = [...form.querySelectorAll("input[name=choice]:checked")].map((i) => i.value);
  const notes = {};
  for (const t of form.querySelectorAll("textarea[data-note]")) {
    if (t.value.trim()) notes[t.dataset.note] = t.value;
  }
  const text = form.querySelector("#free").value;
  if (!choices.length && !text.trim()) {
    status.textContent = "Choose an alternative or write something first.";
    return;
  }
  form.querySelector("button").disabled = true;
  status.textContent = "Sending.";
  try {
    const r = await fetch("api/answer", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ n: q.n, choices, notes, text }),
    });
    const reply = await r.json();
    if (r.status !== 200 && r.status !== 409) throw new Error(reply.error);
    status.textContent = r.status === 409
      ? "Already answered " + (WHERE[reply.answer.source] || reply.answer.source) + "."
      : "Sent.";
    poll();
  } catch (e) {
    form.querySelector("button").disabled = false;
    status.textContent = "Not sent: " + (e.message || "the server did not answer") + ".";
  }
}

function render(state) {
  generated = new Set(state.generated || []);
  if (state.project && !document.title.endsWith(state.project)) {
    document.title = "Interview: " + state.project;
    document.querySelector("header h1").textContent = document.title;
  }
  const answered = state.questions.filter((q) => q.answer);
  const pending = state.questions.find((q) => !q.answer);
  const key = [state.recap ? 1 : 0, state.questions.length, answered.length, state.over].join(":");
  if (key === shown) return;
  shown = key;

  history.replaceChildren(...(state.recap ? [renderRecap(state.recap)] : []), ...answered.map(renderAnswered));
  drawDiagrams(history);
  if (state.over) {
    current.replaceChildren(el("p", { class: "over", text: "The interview is over. You can close this page." }));
  } else if (pending) {
    const form = renderForm(pending);
    current.replaceChildren(form);
    drawDiagrams(form);
    const first = form.querySelector("input, textarea");
    if (first) first.focus();
  } else {
    current.replaceChildren(el("p", { class: "quiet", text: state.questions.length
      ? "Answer sent. Waiting for the next question."
      : "Waiting for the first question." }));
  }
}

let timer = null;
async function poll() {
  clearTimeout(timer);
  let state;
  try {
    const r = await fetch("api/state", { cache: "no-store" });
    if (!r.ok) throw new Error();
    state = await r.json();
  } catch {
    if (!shown.endsWith(":true")) {
      current.replaceChildren(el("p", { class: "over",
        text: "The interview's server is not answering. If the agent starts a new page, it will give you its address." }));
      shown = "gone";
      timer = setTimeout(poll, 3000); // it may only have been slow; once it answers, the tab counts again
    }
    return;
  }
  render(state);
  if (!state.over) timer = setTimeout(poll, 1000);
}

poll();
