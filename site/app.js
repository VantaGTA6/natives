(function () {
  var DATA = window.VANTA_DATA || { natives: [] };
  var LIMIT = 300;
  var q = document.getElementById("q");
  var nsSel = document.getElementById("ns");
  var list = document.getElementById("list");
  var hint = document.getElementById("hint");
  var detail = document.getElementById("detail");

  var items = DATA.natives.map(function (n) {
    var parts = n.name.split("::");
    return { ns: parts[0], fn: n.name, hash: n.hash, rva: n.rva };
  });
  items.sort(function (a, b) { return a.fn < b.fn ? -1 : a.fn > b.fn ? 1 : 0; });

  var nsCount = {};
  items.forEach(function (it) { nsCount[it.ns] = (nsCount[it.ns] || 0) + 1; });
  Object.keys(nsCount).sort().forEach(function (k) {
    var o = document.createElement("option");
    o.value = k; o.textContent = k + " (" + nsCount[k] + ")";
    nsSel.appendChild(o);
  });

  document.getElementById("build").textContent = "build " + (DATA.build || "?");
  document.getElementById("counts").textContent =
    items.length.toLocaleString("pt-BR") + " natives - " +
    Object.keys(nsCount).length + " namespaces";

  var current = -1;

  function esc(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  function render() {
    var term = q.value.trim().toLowerCase();
    var ns = nsSel.value;
    var out = [];
    for (var i = 0; i < items.length && out.length < LIMIT; i++) {
      var it = items[i];
      if (ns && it.ns !== ns) continue;
      if (term && it.fn.toLowerCase().indexOf(term) < 0 && it.hash.toLowerCase().indexOf(term) < 0) continue;
      out.push(it);
    }
    var total = 0;
    for (var j = 0; j < items.length; j++) {
      var t = items[j];
      if (ns && t.ns !== ns) continue;
      if (term && t.fn.toLowerCase().indexOf(term) < 0 && t.hash.toLowerCase().indexOf(term) < 0) continue;
      total++;
    }
    hint.textContent = total + (total === 1 ? " resultado" : " resultados") +
      (total > LIMIT ? " (mostrando " + LIMIT + ")" : "");
    var frag = document.createDocumentFragment();
    out.forEach(function (it) {
      var li = document.createElement("li");
      li.dataset.fn = it.fn;
      li.innerHTML = "<span class=nm>" + esc(it.fn) + "</span><span class=hs>" + esc(it.hash) + "</span>";
      frag.appendChild(li);
    });
    list.innerHTML = "";
    list.appendChild(frag);
  }

  function show(fn) {
    var it = null;
    for (var i = 0; i < items.length; i++) if (items[i].fn === fn) { it = items[i]; break; }
    if (!it) { detail.innerHTML = "<div class=empty><h2>Não encontrada</h2></div>"; return; }
    var rows = [".list li"];
    var lis = list.children;
    for (var k = 0; k < lis.length; k++) lis[k].classList.toggle("on", lis[k].dataset.fn === fn);
    detail.innerHTML =
      "<div class=ns-tag>" + esc(it.ns) + "</div>" +
      "<h1>" + esc(it.fn.split("::")[1]) + "</h1>" +
      "<dl>" +
      "<dt>Native</dt><dd>" + esc(it.fn) + "</dd>" +
      "<dt>Hash (64-bit)</dt><dd>" + esc(it.hash) + "</dd>" +
      "<dt>RVA do handler</dt><dd>" + esc(it.rva) + "</dd>" +
      "<dt>Parâmetros</dt><dd>não documentados</dd>" +
      "</dl>" +
      "<div class=note><strong>Sem assinatura.</strong> Quantidade e tipos de argumento " +
      "não foram verificados para esta função. Valide em jogo antes de confiar na chamada.</div>" +
      "<h3 style=\"font-size:14px;margin:22px 0 8px\">Chamada em Luau (runtime VISE)</h3>" +
      "<pre>" + esc("local r = " + it.ns + "." + it.fn.split("::")[1] + "(...)") + "</pre>";
    location.hash = encodeURIComponent(fn);
    current = fn;
  }

  list.addEventListener("click", function (e) {
    var li = e.target.closest("li");
    if (li) show(li.dataset.fn);
  });
  q.addEventListener("input", render);
  nsSel.addEventListener("change", render);
  window.addEventListener("hashchange", function () {
    var h = decodeURIComponent(location.hash.slice(1));
    if (h && h !== current) show(h);
  });

  render();
  var initial = decodeURIComponent(location.hash.slice(1));
  if (initial) show(initial);
})();
