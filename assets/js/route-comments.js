// Route page comments: relative dates ("3 weeks ago", full date stays in the
// tooltip) and avatar colors picked from a hash of the commenter's name.
(function () {
  "use strict";

  // All of these keep white initials above 4.5:1 contrast.
  var AVATAR_COLORS = [
    "#1d5f8a", "#6a3fa0", "#a1352f", "#2b6e33",
    "#7a4f00", "#00695c", "#9c1c5b", "#455a64"
  ];

  function hash(str) {
    var h = 0;
    for (var i = 0; i < str.length; i++) {
      h = (h * 31 + str.charCodeAt(i)) | 0;
    }
    return Math.abs(h);
  }

  function parseDay(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso || "");
    return m ? new Date(+m[1], +m[2] - 1, +m[3]) : null;
  }

  function relative(day) {
    var today = new Date();
    today.setHours(0, 0, 0, 0);
    var days = Math.round((today - day) / 86400000);
    if (days <= 0) return "today";
    if (days === 1) return "yesterday";
    if (days < 7) return days + " days ago";
    if (days < 30) {
      var w = Math.floor(days / 7);
      return w === 1 ? "1 week ago" : w + " weeks ago";
    }
    if (days < 365) {
      var mo = Math.floor(days / 30);
      return mo === 1 ? "1 month ago" : mo + " months ago";
    }
    var y = Math.floor(days / 365);
    return y === 1 ? "1 year ago" : y + " years ago";
  }

  document.querySelectorAll(".comment__avatar[data-name]").forEach(function (el) {
    var name = el.getAttribute("data-name").trim().toLowerCase();
    el.style.backgroundColor = AVATAR_COLORS[hash(name) % AVATAR_COLORS.length];
  });

  document.querySelectorAll("time.comment__date[datetime]").forEach(function (el) {
    var day = parseDay(el.getAttribute("datetime"));
    if (day) el.textContent = relative(day);
  });
})();
