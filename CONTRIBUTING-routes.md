# Contributing routes and comments

The full, illustrated guide is on the site:
**https://ucsd-race-condition.github.io/routes/contribute/** (source:
[`routes-contribute.md`](routes-contribute.md)). This is the short version.

Everything goes through pull requests. There is no backend or database.

## Add a comment

Append one entry to the **end** of `_data/route_comments/<slug>.yml`. All three
fields are required:

```yaml
- name: Chris P.
  date: 2026-12-08
  text: "Did this at 6am, super quiet. The water fountain at the trailhead is broken."
```

Quote the text if it contains a `:` or `#`, or use `text: >-` with the text
indented on the next lines if it contains quotes or apostrophes. The **Add a comment** button on each
route page opens this file in GitHub's web editor.

## Add a route

One PR with three files, all named with the route's slug (lowercase-with-dashes).
Without write access to the repo, fork it, add all three files to your fork,
then open one PR from the fork:

1. `assets/gpx/<slug>.gpx`: export from Strava (route page → **Export GPX**, or
   activity on strava.com → **⋯** → **Export GPX**). Prefer a planned route over
   a recorded activity; activity exports include timestamps and ignore privacy
   zones. Then run `python3 scripts/clean_gpx.py assets/gpx/<slug>.gpx --in-place`
   to shrink it (and, for an activity, smooth it and strip the timestamps).
2. `_routes/<slug>.md`: copy [`_routes/_template.md`](_routes/_template.md) and
   fill it in.
3. `_data/route_comments/<slug>.yml`: copy
   [`_data/route_comments/_template.yml`](_data/route_comments/_template.yml).

Every field in the template is required except `elevation_gain_ft` (leave it out
when GPS elevation is too noisy), `map_endpoints` (`false` hides the map's
Start/Finish markers, for loops you can start anywhere), `access_notes` and
`strava`. Other fields are rejected.

**Traffic grade = the worst section of the route** (like a bouldering grade comes
from the crux). For grade 3 and up, `traffic_crux` must say where that stretch is,
how long it lasts, and the road speed. The scale is in
[`_data/traffic_levels.yml`](_data/traffic_levels.yml).

Allowed values for `surface`, `good_for`, hazard `type` and the other fields are
defined once in `_data/` (`surfaces.yml`, `good_for.yml`, `hazard_types.yml`,
`route_fields.yml`, `traffic_levels.yml`).

## Validation

CI runs `ruby scripts/validate_routes.rb` on every PR that touches routes. Run
it locally the same way (Ruby 3.x, no gems needed).
