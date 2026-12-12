(function () {
  var DATA = window.VANTA_DATA || { natives: [] };
  var LIMIT = 300;
  var q = document.getElementById("q");
  var nsSel = document.getElementById("ns");
  var list = document.getElementById("list");
  var hint = document.getElementById("hint");
  var detail = document.getElementById("detail");
  var tabs = document.getElementById("tabs");

  function esc(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }
  function num(n) { return Number(n).toLocaleString("en-US"); }

  // ---------------------------------------------------------------- natives
  var natives = DATA.natives.map(function (n) {
    var parts = n.name.split("::");
    var rt = n.rt || null;
    var extra = rt ? [(rt.n || ""), (rt.al || []).join(" ")].join(" ").toLowerCase() : "";
    return {
      ns: parts[0], fn: n.name, hash: n.hash, rva: n.rva,
      sig: n.sig || "", sigc: n.sigc || "",
      conf: n.sigconf || "", src: n.sigsrc || "",
      x: n.x || null, ev: n.ev || null, rt: rt,
      key: (n.name + " " + n.hash + " " + extra).toLowerCase()
    };
  });
  natives.sort(function (a, b) { return a.fn < b.fn ? -1 : a.fn > b.fn ? 1 : 0; });

  var nsCount = {};
  natives.forEach(function (it) { nsCount[it.ns] = (nsCount[it.ns] || 0) + 1; });
  Object.keys(nsCount).sort().forEach(function (k) {
    var o = document.createElement("option");
    o.value = k; o.textContent = k + " (" + nsCount[k] + ")";
    nsSel.appendChild(o);
  });

  var withSig = natives.filter(function (it) { return it.sig || it.sigc; }).length;
  var withX = natives.filter(function (it) { return it.x; }).length;
  var withRt = natives.filter(function (it) { return it.rt; }).length;
  document.getElementById("build").textContent = "build " + (DATA.build || "?");
  document.getElementById("counts").textContent =
    num(natives.length) + " natives | " +
    Object.keys(nsCount).length + " namespaces | " +
    num(withSig) + " signed | " +
    num(withX) + " cross-checked | " +
    num(withRt) + " in ragetools";

  function cells(sig) {
    if (!sig || sig.indexOf("(") < 0) return null;
    var inside = sig.slice(sig.indexOf("(") + 1, sig.lastIndexOf(")"));
    var args = inside.split(",").filter(function (a) { return a.trim(); });
    var n = 0;
    args.forEach(function (a) {
      var t = a.replace(/\*/g, "").trim().split(/\s+/)[0].toLowerCase();
      n += (t === "vector3" || t === "v3") ? 3 : 1;
    });
    return n;
  }

  // VISE signature -> {types (or null for the compact form), arity, value (returns a value)}
  function viseShape(it) {
    if (it.sig && it.sig.indexOf("(") >= 0) {
      var inside = it.sig.slice(it.sig.indexOf("(") + 1, it.sig.lastIndexOf(")"));
      var ret = it.sig.indexOf("->") >= 0 ? it.sig.split("->")[1].trim() : "";
      var types = inside.split(",").filter(function (a) { return a.trim(); }).map(function (a) {
        var m = a.trim().match(/^(.*?)\s*([A-Za-z_]\w*)$/);
        return ((m && m[1]) ? m[1] : a.trim()).replace(/ /g, "");
      });
      return { types: types, arity: types.length, value: ret !== "" && ret.toLowerCase() !== "void", ret: ret };
    }
    if (it.sigc) {
      var p = it.sigc.split("->");
      var args = p[0].split(",").filter(function (a) { return a.trim(); });
      return { types: null, arity: args.length, value: (p[1] || "").trim() !== "", ret: null };
    }
    return null;
  }

  function rtSignature(it) {
    var r = it.rt;
    var name = (r.n || it.fn).split("::")[1];
    return r.r + " " + name + "(" + r.p.map(function (p) { return p[0] + " " + p[1]; }).join(", ") + ");";
  }

  function rtVerdict(it) {
    var v = viseShape(it);
    if (!v) return "";
    var r = it.rt;
    var out = [];
    out.push(v.arity === r.p.length
      ? "<span class=ok>arity matches VISE (" + v.arity + ")</span>"
      : "<span class=bad>arity differs: VISE " + v.arity + ", ragetools " + r.p.length + "</span>");
    var rv = r.r.toLowerCase() !== "void";
    out.push(v.value === rv
      ? "<span class=ok>" + (rv ? "returns a value in both" : "void in both") + "</span>"
      : "<span class=bad>return differs: VISE " + (v.value ? "returns a value" : "void") + ", ragetools " + esc(r.r) + "</span>");
    if (v.types && v.arity === r.p.length) {
      var same = v.ret.toLowerCase() === r.r.toLowerCase() && v.types.every(function (t, i) {
        return t.toLowerCase() === r.p[i][0].replace(/ /g, "").toLowerCase();
      });
      out.push(same ? "<span class=ok>types match</span>" : "<span class=bad>types differ</span>");
    }
    return out.join(" &middot; ");
  }

  function nativeRow(it) {
    var marks = [];
    if (it.sig || it.sigc) marks.push("+");
    if (it.x) marks.push("x");
    return "<span class=dot>" + marks.join("") + "</span>" +
      "<span class=nm>" + esc(it.fn) + "</span><span class=hs>" + esc(it.hash) + "</span>";
  }

  function nativeDetail(it) {
    var short = it.fn.split("::")[1];
    var sigText = it.sig || it.sigc;
    var ret = "";
    if (sigText && sigText.indexOf("->") >= 0) ret = sigText.split("->")[1].trim();

    var html = "<div class=ns-tag>" + esc(it.ns) + "</div>" +
      "<h1>" + esc(short) + "</h1>" +
      "<dl>" +
      "<dt>Native</dt><dd>" + esc(it.fn) + "</dd>" +
      "<dt>Hash (64-bit)</dt><dd>" + esc(it.hash) + "</dd>" +
      "<dt>Handler RVA</dt><dd>" + esc(it.rva) + "</dd>";

    if (sigText) {
      html += "<dt>Returns</dt><dd>" + esc(ret || "void") + "</dd>";
      if (it.conf) html += "<dt>Confidence</dt><dd>" + esc(it.conf) + "</dd>";
      if (it.src) html += "<dt>Source</dt><dd>" + esc(it.src) + "</dd>";
    } else {
      html += "<dt>Signature</dt><dd>not documented by VISE</dd>";
    }
    html += "</dl>";

    if (sigText) {
      html += "<h3>Signature (VISE)</h3><pre>" + esc(sigText) + "</pre>";
      html += "<div class=noteok><strong>Disassembly-derived.</strong> " +
        "Transcribed from VISE handler analysis. Types are inferred from " +
        "instruction usage, not from an official header. Confirm behaviour in game.</div>";
    } else {
      html += "<div class=note><strong>No VISE signature.</strong> VISE has not verified the argument count and types " +
        "of this function. Other sources below may list one: treat it as theirs, and validate in game before trusting the call.</div>";
    }

    if (it.x || it.ev) {
      html += "<h3>Independent checks</h3>";
      if (it.x) {
        var xc = cells(sigText);
        var verdict = "";
        if (xc !== null && it.x.a !== null && it.x.a !== undefined) {
          verdict = xc === it.x.a
            ? "<span class=ok>matches the signature (" + xc + " cells)</span>"
            : "<span class=bad>differs: signature uses " + xc + " cells</span>";
        }
        html += "<p class=chk><b>ScriptHook VI</b> (same build, CC BY 4.0): " +
          esc(it.x.a) + " argument cells" +
          (it.x.c ? ", tier <code>" + esc(it.x.c) + "</code>" : "") + " " + verdict + "</p>";
      }
      if (it.ev) {
        html += "<p class=chk><b>VISE deep RE</b>: " + esc(it.ev.a) + " argument cells, " +
          esc(it.ev.r) + " return cells, confidence <code>" + esc(it.ev.c) + "</code>" +
          (it.ev.n ? ", proposed name <code>" + esc(it.ev.n) + "</code>" : "") + "</p>";
      }
    }

    if (it.rt) html += rtSection(it);

    html += "<h3>Luau call (VISE runtime)</h3>" +
      "<pre>" + esc("local r = " + it.ns + "." + short + "(...)") + "</pre>";
    return html;
  }

  function rtSection(it) {
    var r = it.rt;
    var html = "<h3 class=src>ragetools/vi-natives <span class=srcmeta>separate source, " +
      esc(DATA.rtbuild || "") + "</span></h3>";
    if (r.n) {
      html += "<div class=note><strong>Different name.</strong> ragetools names this hash <code>" + esc(r.n) +
        "</code>. The catalog keeps the VISE name; neither is preferred.</div>";
    }
    html += "<pre>" + esc(rtSignature(it)) + "</pre>";
    var verdict = rtVerdict(it);
    if (verdict) html += "<p class=chk>Against the VISE signature: " + verdict + "</p>";
    html += "<dl>";
    html += "<dt>Confidence</dt><dd>" + esc(r.c || "none") + "</dd>";
    if (r.al) html += "<dt>Aliases</dt><dd>" + r.al.map(esc).join(", ") + "</dd>";
    if (r.v) {
      html += "<dt>Handler RVA</dt><dd>" + esc(r.v) + " " + (r.v.toUpperCase() === it.rva.toUpperCase()
        ? "<span class=ok>same as VISE</span>" : "<span class=bad>differs from VISE " + esc(it.rva) + "</span>") + "</dd>";
    }
    if (r.k !== undefined) html += "<dt>Script calls</dt><dd>" + esc(num(r.k)) + "</dd>";
    if (r.ac !== undefined) html += "<dt>Cells</dt><dd>" + esc(r.ac) + " argument, " + esc(r.rc) + " return</dd>";
    if (r.e) html += "<dt>Evidence</dt><dd class=txt>" + esc(r.e) + "</dd>";
    if (r.es) {
      html += "<dt>Estimate</dt><dd><code>" + esc(r.es) + "</code>" + (r.esc ? " (" + esc(r.esc) + ")" : "") + "</dd>";
      if (r.ese) html += "<dt>Estimate basis</dt><dd class=txt>" + esc(r.ese) + "</dd>";
    }
    html += "</dl>";
    if (r.d) html += "<div class=prose>" + esc(r.d) + "</div>";
    var described = r.p.filter(function (p) { return p[2]; });
    if (described.length) {
      html += "<h4>Parameters</h4><ul class=params>" + described.map(function (p) {
        return "<li><code>" + esc(p[1]) + "</code>: " + esc(p[2]) + "</li>";
      }).join("") + "</ul>";
    }
    if (r.rd) html += "<h4>Return value</h4><div class=prose>" + esc(r.rd) + "</div>";
    if (r.ex) html += "<h4>Examples</h4><pre>" + esc(r.ex) + "</pre>";
    return html;
  }

  // ---------------------------------------------------------- types (lazy)
  var KINDS = {
    natives: { label: "natives" },
    enums: { file: "enums.js", global: "VANTA_ENUMS", label: "enums" },
    structs: { file: "structs.js", global: "VANTA_STRUCTS", label: "structs" },
    events: { file: "events.js", global: "VANTA_EVENTS", label: "game events" }
  };
  var rows = { natives: natives };
  var mode = "natives";

  function typeName(name, h) { return name || "unnamed " + h; }

  function prepare(kind, d) {
    if (kind === "enums") {
      return d.enums.map(function (e) {
        return { id: e[0], label: typeName(e[1], e[0]), named: !!e[1], raw: e,
          key: (e[0] + " " + (e[1] || "") + " " + e[2].map(function (v) { return v[0] || ""; }).join(" ")).toLowerCase() };
      });
    }
    if (kind === "structs") {
      return d.structs.map(function (s) {
        return { id: s[0], label: typeName(s[1], s[0]), named: !!s[1], raw: s,
          key: (s[0] + " " + (s[1] || "")).toLowerCase() };
      });
    }
    return d.events.map(function (e) {
      return { id: e.id, label: e.name || "unnamed " + e.id, named: !!e.name, raw: e,
        key: (e.id + " " + (e.name || "")).toLowerCase() };
    });
  }

  var structIndex = null, enumIndex = null;

  function typeLink(t) {
    // turn "struct 0x..." / "enum 0x..." references into links when we know the target
    return esc(t).replace(/\b(struct|enum) (0x[0-9A-F]{8})\b/g, function (m, k, h) {
      return k + " <a href=\"#" + (k === "struct" ? "structs" : "enums") + "/" + h + "\">" + h + "</a>";
    });
  }

  function typeDetail(kind, it) {
    var r = it.raw, html = "";
    if (kind === "enums") {
      html += "<div class=ns-tag>enum</div><h1>" + esc(it.label) + "</h1><dl><dt>Hash</dt><dd>" + esc(r[0]) +
        "</dd><dt>Values</dt><dd>" + r[2].length + "</dd></dl>";
      html += "<table><thead><tr><th>Name</th><th>Hash</th><th>Value</th></tr></thead><tbody>" +
        r[2].map(function (v) {
          return "<tr><td>" + (v[0] ? esc(v[0]) : "<span class=muted>unknown</span>") + "</td><td>" + esc(v[1]) +
            "</td><td>" + esc(v[2]) + "</td></tr>";
        }).join("") + "</tbody></table>";
    } else if (kind === "structs") {
      var base = r[4] ? (/^0x[0-9A-F]{8}$/.test(r[4]) ? "<a href=\"#structs/" + r[4] + "\">" + r[4] + "</a>" : esc(r[4])) : "none";
      html += "<div class=ns-tag>struct</div><h1>" + esc(it.label) + "</h1><dl><dt>Hash</dt><dd>" + esc(r[0]) +
        "</dd><dt>Size</dt><dd>" + r[2] + " bytes, align " + r[3] + "</dd><dt>Base</dt><dd>" + base + "</dd>" +
        "<dt>Fields</dt><dd>" + r[5].length + "</dd></dl>";
      if (r[5].length) {
        html += "<table><thead><tr><th>Offset</th><th>Name</th><th>Type</th><th>Kind</th><th>Size</th></tr></thead><tbody>" +
          r[5].map(function (f) {
            return "<tr><td>+" + f[2] + "</td><td>" + (f[0] ? esc(f[0]) : "<span class=muted>" + esc(f[1]) + "</span>") +
              "</td><td>" + typeLink(f[5] || "") + "</td><td>" + esc(f[6] || "") + (f[7] ? " " + esc(f[7]) : "") +
              "</td><td>" + f[3] + "</td></tr>";
          }).join("") + "</tbody></table>";
      }
    } else {
      html += "<div class=ns-tag>game event</div><h1>" + esc(it.label) + "</h1><dl>" +
        "<dt>Id</dt><dd>" + esc(r.id) + "</dd><dt>Group</dt><dd>" + esc(r.group) + "</dd>" +
        "<dt>Kind</dt><dd>" + (r.kind === null || r.kind === undefined ? "unknown" : esc(r.kind)) + "</dd>" +
        "<dt>Name match</dt><dd>" + esc(r.name_match || "not found") + "</dd>" +
        (r.same_hash && r.same_hash.length ? "<dt>Same hash</dt><dd>" + r.same_hash.map(esc).join(", ") + "</dd>" : "") +
        "<dt>Seen in game</dt><dd>" + (r.seen ? "yes" : "no") + "</dd>" +
        "<dt>Data size</dt><dd>" + (r.data_size === null || r.data_size === undefined ? "unknown" : esc(r.data_size)) + "</dd></dl>";
    }
    html += "<div class=noteok><strong>ragetools/vi-natives</strong>, " + esc(KINDS[kind].build || "") +
      ", from the game's parser data. Names are recovered by hash; unknown names stay unknown.</div>";
    return html;
  }

  function load(kind, done) {
    var k = KINDS[kind];
    if (rows[kind]) return done();
    hint.textContent = "loading " + k.label + "…";
    var s = document.createElement("script");
    s.src = k.file;
    s.onload = function () {
      var d = window[k.global];
      k.build = d.build;
      rows[kind] = prepare(kind, d);
      done();
    };
    s.onerror = function () { hint.textContent = "could not load " + k.file; };
    document.body.appendChild(s);
  }

  // ---------------------------------------------------------------- list UI
  function render() {
    var term = q.value.trim().toLowerCase();
    var ns = nsSel.value;
    var src = rows[mode] || [];
    var out = [], total = 0;
    for (var i = 0; i < src.length; i++) {
      var it = src[i];
      if (mode === "natives" && ns && it.ns !== ns) continue;
      if (term && it.key.indexOf(term) < 0) continue;
      total++;
      if (out.length < LIMIT) out.push(it);
    }
    hint.textContent = num(total) + (total === 1 ? " result" : " results") +
      (total > LIMIT ? " (showing " + LIMIT + ")" : "");
    var frag = document.createDocumentFragment();
    out.forEach(function (it) {
      var li = document.createElement("li");
      if (mode === "natives") {
        li.dataset.id = it.fn;
        li.innerHTML = nativeRow(it);
      } else {
        li.dataset.id = it.id;
        li.innerHTML = "<span class=dot></span><span class=\"nm" + (it.named ? "" : " muted") + "\">" + esc(it.label) +
          "</span><span class=hs>" + esc(it.id) + "</span>";
      }
      frag.appendChild(li);
    });
    list.innerHTML = "";
    list.appendChild(frag);
  }

  function setMode(kind, then) {
    mode = kind;
    var bs = tabs.querySelectorAll("button");
    for (var i = 0; i < bs.length; i++) bs[i].classList.toggle("on", bs[i].dataset.kind === kind);
    nsSel.style.display = kind === "natives" ? "" : "none";
    q.placeholder = kind === "natives" ? "Search natives by name, hash or ragetools alias…" : "Search " + KINDS[kind].label + " by name or hash…";
    load(kind, function () { render(); if (then) then(); });
  }

  var current = null;

  function show(kind, id) {
    var src = rows[kind] || [], it = null;
    for (var i = 0; i < src.length; i++) {
      if ((kind === "natives" ? src[i].fn : src[i].id) === id) { it = src[i]; break; }
    }
    if (!it) { detail.innerHTML = "<div class=empty><h2>Not found</h2></div>"; return; }
    var lis = list.children;
    for (var k = 0; k < lis.length; k++) lis[k].classList.toggle("on", lis[k].dataset.id === id);
    detail.innerHTML = kind === "natives" ? nativeDetail(it) : typeDetail(kind, it);
    detail.scrollTop = 0;
    current = kind === "natives" ? id : kind + "/" + id;
    location.hash = kind === "natives" ? encodeURIComponent(id) : kind + "/" + id;
  }

  function route(h) {
    if (!h || h === current) return;
    var m = h.match(/^(enums|structs|events)\/(.+)$/);
    if (m) {
      if (mode !== m[1]) setMode(m[1], function () { show(m[1], m[2]); });
      else show(m[1], m[2]);
    } else {
      if (mode !== "natives") setMode("natives");
      show("natives", h);
    }
  }

  list.addEventListener("click", function (e) {
    var li = e.target.closest("li");
    if (li) show(mode, li.dataset.id);
  });
  tabs.addEventListener("click", function (e) {
    var b = e.target.closest("button");
    if (b && b.dataset.kind !== mode) setMode(b.dataset.kind);
  });
  q.addEventListener("input", render);
  nsSel.addEventListener("change", render);
  window.addEventListener("hashchange", function () {
    route(decodeURIComponent(location.hash.slice(1)));
  });

  render();
  route(decodeURIComponent(location.hash.slice(1)));
})();
