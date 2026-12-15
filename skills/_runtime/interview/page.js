"use strict";
// The interview page. Everything the agent sent is put on the page as text, never as markup.
// Every request is relative, so it carries the session secret that starts this page's path.

const history = document.getElementById("history");
const current = document.getElementById("current");
let shown = "";

function el(tag, attrs, ...children) {
  const node = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {})) {
    if (k === "text") node.textContent = v;
    else node.setAttribute(k, v);
  }
  for (const c of children) if (c) node.append(c);
  return node;
}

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
    el("p", { class: "body", text: q.body }),
    list,
    a.text ? el("p", { text: a.text }) : null);
}

function renderForm(q) {
  const type = q.multiple ? "checkbox" : "radio";
  const fieldset = el("fieldset", {},
    el("legend", {}, el("p", { class: "body", id: "q-body", text: q.body })));
  if (q.options.length) {
    fieldset.append(el("p", { class: "quiet", text: q.multiple ? "Choose any." : "Choose one." }));
  }
  q.options.forEach((o, i) => {
    const id = "opt-" + i;
    fieldset.append(el("div", { class: "option" },
      el("label", { for: id },
        el("input", { type, name: "choice", value: o.id, id }),
        el("span", { text: o.label })),
      el("details", {},
        el("summary", { text: "Add a note to this alternative" }),
        el("textarea", { "data-note": o.id, rows: "2", "aria-label": "Note on " + o.label }))));
  });
  const status = el("span", { class: "quiet", role: "status" });
  const form = el("form", { "aria-labelledby": "q-body" },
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
    if (r.status !== 200 && r.status !== 409) throw new Error((await r.json()).error);
    status.textContent = "Sent.";
    poll();
  } catch (e) {
    form.querySelector("button").disabled = false;
    status.textContent = "Not sent: " + (e.message || "the server did not answer") + ".";
  }
}

function render(state) {
  const answered = state.questions.filter((q) => q.answer);
  const pending = state.questions.find((q) => !q.answer);
  const key = [state.questions.length, answered.length, state.over].join(":");
  if (key === shown) return;
  shown = key;

  history.replaceChildren(...answered.map(renderAnswered));
  if (state.over) {
    current.replaceChildren(el("p", { class: "over", text: "The interview is over. You can close this page." }));
  } else if (pending) {
    const form = renderForm(pending);
    current.replaceChildren(form);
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
    }
    return;
  }
  render(state);
  if (!state.over) timer = setTimeout(poll, 1000);
}

poll();
