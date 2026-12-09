// Client-side search, filters and sort for /routes/.
// Cards are rendered by Jekyll; this script only shows, hides and reorders
// them, using the JSON index in #routes-data. Filter state lives in the URL
// query string so a filtered view can be shared.
(function () {
  "use strict";

  var dataEl = document.getElementById("routes-data");
  var form = document.getElementById("route-filters");
  var grid = document.getElementById("route-grid");
  if (!dataEl || !form || !grid) return;

  var routes;
  try {
    routes = JSON.parse(dataEl.textContent);
  } catch (err) {
    console.error("routes-index: could not parse route index", err);
    return;
  }

  var HIDDEN_BY_DEFAULT = ["retired", "temporarily-closed"];
  var LIST_PARAMS = ["surface", "good", "avoid"];
  var MORE_PARAMS = ["surface", "good", "avoid", "night", "all"];

  var cards = {};
  Array.prototype.forEach.call(grid.querySelectorAll("[data-slug]"), function (el) {
    cards[el.getAttribute("data-slug")] = el;
  });
  routes.forEach(function (r) {
    r.goodFor = Array.isArray(r.goodFor) ? r.goodFor : [];
    r.hazards = Array.isArray(r.hazards) ? r.hazards : [];
    r.el = cards[r.slug];
  });

  var countEl = document.getElementById("route-count");
  var noneEl = document.getElementById("route-none");
  var moreEl = document.getElementById("route-filters-more");
  var activeEl = document.getElementById("route-filters-active");

  function field(name) {
    return form.elements[name];
  }

  function checkedValues(name) {
    return Array.prototype.filter
      .call(form.querySelectorAll('input[name="' + name + '"]'), function (i) { return i.checked; })
      .map(function (i) { return i.value; });
  }

  function readForm() {
    var nightEl = form.querySelector('input[name="night"]:checked');
    return {
      q: field("q").value.trim(),
      min: field("min").value,
      max: field("max").value,
      traffic: field("traffic").value,
      sort: field("sort").value,
      surface: checkedValues("surface"),
      good: checkedValues("good"),
      avoid: checkedValues("avoid"),
      night: nightEl ? nightEl.value : "",
      all: field("all").checked ? "1" : ""
    };
  }

  function writeForm(state) {
    field("q").value = state.q || "";
    field("min").value = state.min || "";
    field("max").value = state.max || "";
    field("traffic").value = state.traffic || "";
    field("sort").value = state.sort || "distance";
    if (field("sort").selectedIndex < 0) field("sort").value = "distance";
    LIST_PARAMS.forEach(function (name) {
      var wanted = state[name] || [];
      form.querySelectorAll('input[name="' + name + '"]').forEach(function (i) {
        i.checked = wanted.indexOf(i.value) !== -1;
      });
    });
    form.querySelectorAll('input[name="night"]').forEach(function (i) {
      i.checked = i.value === (state.night || "");
    });
    field("all").checked = state.all === "1";
  }

  function stateFromUrl() {
    var p = new URLSearchParams(window.location.search);
    var state = {};
    ["q", "min", "max", "traffic", "sort", "night", "all"].forEach(function (k) {
      state[k] = p.get(k) || "";
    });
    LIST_PARAMS.forEach(function (k) {
      state[k] = (p.get(k) || "").split(",").filter(Boolean);
    });
    return state;
  }

  function stateToUrl(state) {
    var p = new URLSearchParams();
    Object.keys(state).forEach(function (k) {
      var v = state[k];
      if (Array.isArray(v)) v = v.join(",");
      if (k === "sort" && v === "distance") return; // default
      if (v) p.set(k, v);
    });
    var qs = p.toString().replace(/%2C/gi, ",");
    var url = window.location.pathname + (qs ? "?" + qs : "") + window.location.hash;
    window.history.replaceState(null, "", url);
  }

  function num(v) {
    var n = parseFloat(v);
    return isNaN(n) ? null : n;
  }

  function matches(r, s, terms) {
    if (!r.el) return false;
    if (s.all !== "1" && HIDDEN_BY_DEFAULT.indexOf(r.status) !== -1) return false;
    var min = num(s.min), max = num(s.max), traffic = num(s.traffic);
    if (min !== null && r.distance < min) return false;
    if (max !== null && r.distance > max) return false;
    if (traffic !== null && !(r.traffic >= 1 && r.traffic <= traffic)) return false;
    if (s.surface.length && s.surface.indexOf(r.surface) === -1) return false;
    if (s.night === "yes" && r.night !== "yes") return false;
    if (s.night === "partly" && r.night !== "yes" && r.night !== "partly") return false;
    for (var i = 0; i < s.good.length; i++) {
      if (r.goodFor.indexOf(s.good[i]) === -1) return false;
    }
    for (var j = 0; j < s.avoid.length; j++) {
      if (r.hazards.indexOf(s.avoid[j]) !== -1) return false;
    }
    for (var k = 0; k < terms.length; k++) {
      if (r.text.indexOf(terms[k]) === -1) return false;
    }
    return true;
  }

  function compare(sort) {
    if (sort === "name") {
      return function (a, b) { return a.title.localeCompare(b.title); };
    }
    var dir = sort === "-distance" ? -1 : 1;
    return function (a, b) {
      return dir * (a.distance - b.distance) || a.title.localeCompare(b.title);
    };
  }

  function apply() {
    var s = readForm();
    var terms = s.q.toLowerCase().split(/\s+/).filter(Boolean);
    var shown = routes.filter(function (r) { return matches(r, s, terms); });

    routes.forEach(function (r) { if (r.el) r.el.hidden = true; });
    shown.sort(compare(s.sort)).forEach(function (r) {
      r.el.hidden = false;
      grid.appendChild(r.el); // reorder
    });

    var total = routes.filter(function (r) {
      return s.all === "1" || HIDDEN_BY_DEFAULT.indexOf(r.status) === -1;
    }).length;
    countEl.textContent = shown.length === total
      ? "Showing all " + total + " route" + (total === 1 ? "" : "s")
      : "Showing " + shown.length + " of " + total + " route" + (total === 1 ? "" : "s");
    if (noneEl) noneEl.hidden = shown.length !== 0;

    var moreCount = MORE_PARAMS.reduce(function (n, k) {
      var v = s[k];
      return n + (Array.isArray(v) ? v.length : v ? 1 : 0);
    }, 0);
    activeEl.textContent = moreCount ? "(" + moreCount + " active)" : "";

    stateToUrl(s);
  }

  function reset() {
    writeForm({});
    apply();
  }

  var initial = stateFromUrl();
  writeForm(initial);
  if (MORE_PARAMS.some(function (k) {
    var v = initial[k];
    return Array.isArray(v) ? v.length : v;
  })) {
    moreEl.open = true;
  }

  form.hidden = false;
  form.addEventListener("input", apply);
  form.addEventListener("change", apply);
  form.addEventListener("submit", function (e) { e.preventDefault(); apply(); });
  document.getElementById("route-filters-reset").addEventListener("click", reset);
  document.querySelectorAll("[data-reset-filters]").forEach(function (b) {
    b.addEventListener("click", reset);
  });
  apply();
})();
