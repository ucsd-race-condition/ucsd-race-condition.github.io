// Draws a route's GPX track on a Leaflet map (route pages only).
// The GPX is parsed in the browser with DOMParser: <trkpt> points, falling
// back to <rtept> for route-only files. Each <trkseg>/<rte> is its own line.
(function () {
  "use strict";

  var el = document.getElementById("route-map");
  if (!el) return;

  var TRACK_COLOR = "#00629B"; // site theme color
  var LOOP_THRESHOLD_M = 150; // start/finish closer than this → one marker

  function showError(msg) {
    el.innerHTML = "";
    var p = document.createElement("p");
    p.className = "route-map__fallback";
    p.textContent = msg;
    el.appendChild(p);
  }

  function readPoints(parent, tag) {
    var pts = [];
    // getElementsByTagNameNS("*", …) also matches prefixed tags like <gpx:trkpt>.
    var nodes = parent.getElementsByTagNameNS("*", tag);
    for (var i = 0; i < nodes.length; i++) {
      var lat = parseFloat(nodes[i].getAttribute("lat"));
      var lon = parseFloat(nodes[i].getAttribute("lon"));
      if (isFinite(lat) && isFinite(lon)) pts.push([lat, lon]);
    }
    return pts;
  }

  function parseGpx(text) {
    var doc = new DOMParser().parseFromString(text, "application/xml");
    if (doc.getElementsByTagName("parsererror").length) {
      throw new Error("GPX file is not valid XML");
    }
    var lines = [];
    var segs = doc.getElementsByTagNameNS("*", "trkseg");
    for (var i = 0; i < segs.length; i++) {
      var pts = readPoints(segs[i], "trkpt");
      if (pts.length > 1) lines.push(pts);
    }
    if (!lines.length) {
      var rtes = doc.getElementsByTagNameNS("*", "rte");
      for (var j = 0; j < rtes.length; j++) {
        var rpts = readPoints(rtes[j], "rtept");
        if (rpts.length > 1) lines.push(rpts);
      }
    }
    if (!lines.length) throw new Error("GPX file has no track or route points");
    return lines;
  }

  function endpoint(map, latlng, label, cls) {
    L.circleMarker(latlng, {
      radius: 7,
      weight: 3,
      color: "#fff",
      fillColor: cls === "finish" ? "#b3261e" : "#1b7f3b",
      fillOpacity: 1
    })
      .bindTooltip(label, { permanent: true, direction: "top", offset: [0, -8], className: "route-map__label" })
      .addTo(map);
  }

  function draw(lines) {
    el.innerHTML = "";
    var map = L.map(el, { scrollWheelZoom: false });
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
    }).addTo(map);

    var track = L.featureGroup(
      lines.map(function (pts) {
        return L.polyline(pts, { color: TRACK_COLOR, weight: 4, opacity: 0.9 });
      })
    ).addTo(map);
    // Set the view before adding markers: permanent tooltips need one.
    map.fitBounds(track.getBounds(), { padding: [24, 24] });

    // Routes you can start anywhere (map_endpoints: false) get no markers.
    if (el.getAttribute("data-endpoints") !== "none") addEndpoints(map, lines);

    // Let people scroll the page past the map; wheel-zoom only after a click.
    map.once("focus click", function () { map.scrollWheelZoom.enable(); });
  }

  function addEndpoints(map, lines) {
    var first = lines[0][0];
    var lastLine = lines[lines.length - 1];
    var last = lastLine[lastLine.length - 1];
    if (map.distance(first, last) < LOOP_THRESHOLD_M) {
      endpoint(map, first, "Start / Finish", "start");
    } else {
      endpoint(map, last, "Finish", "finish");
      endpoint(map, first, "Start", "start");
    }
  }

  function init() {
    if (typeof L === "undefined") {
      showError("The map library didn't load. You can still download the GPX below.");
      return;
    }
    fetch(el.getAttribute("data-gpx"))
      .then(function (res) {
        if (!res.ok) throw new Error("GPX file not found (" + res.status + ")");
        return res.text();
      })
      .then(function (text) { draw(parseGpx(text)); })
      .catch(function (err) {
        console.error("route-map:", err);
        showError("Couldn't draw the map: " + err.message + ".");
      });
  }

  // Leaflet is loaded with `defer` in <head>, so it runs before this script.
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", init);
  } else {
    init();
  }
})();
