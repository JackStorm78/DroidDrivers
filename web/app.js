"use strict";
const el = id => document.getElementById(id);
const pick = (es, en) => english ? en : es;
const entries = catalog.devices;
const drivers = new Set(entries.map(row => row[1]));
const reports = new Set(catalog.reports.map(r => r.usb_id));
const perPage = 8;
const isID = value => /^[0-9a-f]{4}:[0-9a-f]{4}$/.test(value);
const hash = location.hash.slice(1).toLowerCase();
let english = (navigator.language || "").startsWith("en");
let page = 0;
if (isID(hash)) el("q").value = hash;
const query = () => el("q").value.trim().toLowerCase();

function render() {
  const q = query();
  const found = entries.filter(row => row.some(value => value.toLowerCase().includes(q)));
  const pages = Math.ceil(found.length / perPage);
  const number = q ? pick(" resultados", " results") : pick(" IDs USB", " USB IDs");
  el("count").textContent = found.length + (found.length === 1 ? pick(" resultado", " result") : number)
      + (q ? "" : " · "+drivers.size+pick(" controladores", " drivers"));
  el("notice").textContent = "";
  el("copy").hidden = !isID(q);
  el("copy").textContent = pick("Copiar enlace del ID", "Copy ID link");
  el("rows").replaceChildren();
  if (!found.length) {
    el("notice").textContent = catalog.excluded.includes(q)
      ? pick("ID ambiguo. Se excluyó de la selección automática. Revisa el chipset y la revisión exacta.",
             "Ambiguous ID. Excluded from automatic selection. Check the exact chipset and revision.")
      : pick("Sin coincidencias. Verifica los cuatro dígitos a cada lado de los dos puntos o busca por chipset.",
             "No match. Check the four digits on each side of the colon or search by chipset.");
  }
  document.querySelector(".table").hidden = !found.length;
  for (const [id, driver, chip] of found.slice(page*perPage, (page+1)*perPage)) {
    const tr = document.createElement("div");
    tr.className = "row";
    const reported = reports.has(id);
    const state = reported ? pick("Ver prueba física", "View field test") : pick("Solo catálogo", "Catalog only");
    for (const [tag, value] of [["b",id],["span",chip],["code",driver],["span",state]]) {
      const td = document.createElement(tag);
      if (value === state && reported) {
        td.className = "verified";
        const link = document.createElement("a");
        link.href = "#test";
        link.textContent = state;
        td.append(link);
      } else td.textContent = value;
      tr.append(td);
    }
    el("rows").append(tr);
  }
  document.querySelector(".paging").style.display = pages <= 1 ? "none" : "flex";
  el("prev").disabled = page === 0;
  el("next").disabled = page+1 >= pages;
  el("page").textContent = (page+1) + " / " + pages;
}
function translate() {
  document.documentElement.lang = english ? "en" : "es";
  document.title = "Android USB WiFi · " + pick("Catálogo OTG","OTG catalog");
  document.querySelectorAll("[data-en]").forEach(node => {
    if (!node.dataset.es) node.dataset.es = node.textContent;
    node.textContent = pick(node.dataset.es,node.dataset.en);
  });
  el("language").textContent = pick("English","Español");
  el("language").lang = english ? "es" : "en";
  render();
}
function search(value) {
  el("q").value = value;
  page = 0;
  render();
}
function move(delta) {
  page += delta;
  render();
  el("count").scrollIntoView({block:"start"});
}
el("q").oninput = () => { page = 0; render(); };
el("clear").onclick = () => { search(""); el("q").focus(); };
document.querySelectorAll("[data-key]").forEach(b => b.onclick = () => search(b.dataset.key));
el("language").onclick = () => { english = !english; translate(); };
el("prev").onclick = () => move(-1);
el("next").onclick = () => move(1);
el("copy").onclick = async () => {
  if (!isID(query())) return;
  const link = "https://android-usb-wifi.drawntiger64.chatgpt.site/#"+query();
  try {
    await navigator.clipboard.writeText(link);
    el("copy").textContent = pick("Enlace copiado","Link copied");
  } catch {
    el("notice").textContent = link;
  }
};
window.addEventListener("hashchange", () => {
  const key = location.hash.slice(1).toLowerCase();
  if (isID(key)) { search(key); el("q").scrollIntoView(); }
});
translate();
