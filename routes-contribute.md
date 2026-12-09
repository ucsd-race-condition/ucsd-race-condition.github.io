---
layout: page
title: Add a route or comment
permalink: /routes/contribute/
---
{%- assign repo = "https://github.com/" | append: site.repository -%}
{%- assign branch = site.repository_branch | default: "main" -%}

Everything in the [routes library]({{ '/routes/' | relative_url }}) is a file
in the club's [GitHub repo]({{ repo }}). New routes, edits and comments are all
pull requests (PRs): you propose a change, someone from the club looks it over,
and it goes live when it's merged. You can do all of it in the browser; you
don't need to know git.

You need a free GitHub account. The first time you edit, GitHub will offer to
"fork" the repo (make your own copy). Say yes; that's how PRs work for people
outside the club's GitHub org.

Rather not make a PR? [Suggest a route in an issue]({{ repo }}/issues/new?template=suggest-route.yml)
(still with a GitHub account) and someone will add it for you.

* TOC
{:toc}

## Add a comment

Comments are tips for the next person: water fountain broken, construction on
the bridge, great at sunrise.

1. Open the route's page and click **Add a comment**. GitHub opens that route's
   comments file (`_data/route_comments/<slug>.yml`) in its editor.
2. Go to the **end of the file** and add your entry. All three fields are
   required. Put no spaces before `- name:`, and line up `date:` and `text:`
   under `name:` (two spaces in):

   ```yaml
   - name: Chris P.
     date: {{ site.time | date: "%Y-%m-%d" }}
     text: "Did this at 6am, super quiet. The water fountain at the trailhead is broken."
   ```

   - `name`: how you want to appear (first name and last initial is fine).
   - `date`: today, as `YYYY-MM-DD`.
   - `text`: put it in `"double quotes"`, especially if it has a colon (`:`)
     or a `#`. If your text has quotes or apostrophes in it, use this form
     instead, with the text indented four spaces on the next lines:

     ```yaml
     - name: Chris P.
       date: {{ site.time | date: "%Y-%m-%d" }}
       text: >-
         The "runner's bathroom" was locked, but the fountain works.
     ```
3. Click **Commit changes…**, then **Propose changes**, then **Create pull
   request**.

Don't edit other people's comments. If a comment is out of date, add a new one
that says so.

## Add a route

### 1. Get a GPX file

The map on each route page is drawn from a GPX file. **A planned route is
better than a recorded activity**: it's a clean line, and it doesn't include
your timestamps, heart rate, or the street where you live.

- **Strava route:** on strava.com, open the route (or make one with the route
  builder), then choose **Export GPX**.
- **Strava activity:** on strava.com (not the app), open the activity, click the
  **⋯** menu on the left, and choose **Export GPX**. Strava's privacy zones are
  *not* applied to exports, so if the run started at home, trim the start or
  draw it as a route instead.
- **On The Go Map, Garmin Connect, Coros, etc.:** look for *Export* → *GPX*.

Keep the file small (under about 1 MB). Long activity files can be shrunk by
exporting a route instead. If you use git and Python, `scripts/clean_gpx.py`
also shrinks a GPX: it drops points that sit on a straight line (about half of
them), and for a recorded activity it also smooths GPS jitter, removes jumps and
strips the timestamps:

```sh
python3 scripts/clean_gpx.py assets/gpx/<slug>.gpx --in-place
```

**Rename the file on your computer** to `<slug>.gpx` (see the next step) before
you upload it. GitHub's upload page can't rename files, and exports come with
names like `Rose_Canyon.gpx`.

### 2. Pick a slug

The slug is the route's ID: lowercase words joined by dashes, like
`rose-canyon` or `torrey-pines-beach-loop`. It's used in three file names and
the page URL (`/routes/<slug>/`). `contribute` is taken.

### 3. Add the three files

All three files go in **one PR**. Add them to your own copy of the repo (a
fork) first, then open the PR from there:

1. **Fork the repo:** open [the fork page]({{ repo }}/fork) and click **Create
   fork**. If you already have a fork, open it and click **Sync fork** first.
2. **In your fork**, add the three files below. For each one, commit straight
   to your fork's `{{ branch }}` branch (**Commit changes…** → **Commit
   changes**).

   | File | How to add it in your fork |
   |---|---|
   | `assets/gpx/<slug>.gpx` | Open the `assets/gpx` folder, then **Add file** → **Upload files**. |
   | `_routes/<slug>.md` | Open the `_routes` folder, then **Add file** → **Create new file**, name it `<slug>.md`, and paste in [the route template]({{ repo }}/blob/{{ branch }}/_routes/_template.md). Fill it in. |
   | `_data/route_comments/<slug>.yml` | Open `_data/route_comments`, then **Add file** → **Create new file**, name it `<slug>.yml`, and paste in [the comments template]({{ repo }}/blob/{{ branch }}/_data/route_comments/_template.yml) as it is. It starts with no comments. |

3. **Open the PR:** on your fork's main page, click **Contribute** → **Open pull
   request**, then **Create pull request**.

If you have write access to the club repo, you can skip the fork: make the
first change, choose **Create a new branch** when you commit it, add the other
two files to that branch, then open the PR.

### 4. Fill in the ratings

**Traffic (1–5) is set by the worst section.** It works like a bouldering grade,
which comes from the crux: a 6-mile trail run with 0.2 mi on the shoulder of a
40 mph road is a **5**, not a 1. Then say where that stretch is in
`traffic_crux` (required for 3 and up) so people can judge for themselves, for
example *"0.2 mi on the shoulder of Gilman by the I-5 ramp, 40 mph"*.

<dl class="traffic-legend">
  {%- for tl in site.data.traffic_levels %}
  <div class="traffic-legend__row">
    <dt><span class="traffic-badge traffic-{{ tl.level }}"><span class="traffic-badge__num">{{ tl.level }}</span><span class="traffic-badge__name">{{ tl.name }}</span></span></dt>
    <dd>{{ tl.description }}</dd>
  </div>
  {%- endfor %}
</dl>

Quick way to grade: walk through the route in your head and find the moment you
were most aware of cars. Grade that moment.

The other fields (all required unless marked optional):

- **title**: the route's name, e.g. `Rose Canyon Trail`.
- **distance_mi**: miles, one decimal place, e.g. `4.2`.
- **elevation_gain_ft** (optional): total climb in feet. Leave it out if the
  GPS elevation is too noisy to trust; say "flat" in the description instead.
- **shape**: `loop`, `out-and-back`, `point-to-point` or `lollipop`.
- **start**: where people meet or park, in words.
- **map_endpoints** (optional): `false` hides the Start and Finish markers on
  the map, for loops you can start anywhere.
- **traffic** and **traffic_crux**: see above.
- **surface**: {% for s in site.data.surfaces %}`{{ s.key }}`{% unless forloop.last %}, {% endunless %}{% endfor %}.
- **night_ok**: `"yes"` (lit or safe in the dark), `partly` (dark stretches, bring a light) or `"no"`.
- **good_for**: any of {% for g in site.data.good_for %}`{{ g.key }}`{% unless forloop.last %}, {% endunless %}{% endfor %}.
- **hazards**: one entry per hazard, with a `type`, `where`, `severity`
  (`low`, `medium` or `high`) and optionally `when` and `tip`. Use
  `hazards: []` if there are none. Types:

  | Type | Means |
  |---|---|
  {%- for h in site.data.hazard_types %}
  | {{ h.icon }} `{{ h.key }}` | {{ h.description }} |
  {%- endfor %}

- **water_restrooms**: where to find them, or `"None"`.
- **access_notes** (optional): hours, closures, tides, permits, parking.
- **gpx**: `/assets/gpx/<slug>.gpx`.
- **strava** (optional): a link to the route on Strava, or `""`.
- **added_by**: your name, e.g. `Chris P.`
- **last_verified**: the last date someone actually ran it, as `YYYY-MM-DD`.
- **status**: `active`, `needs-verification`, `temporarily-closed` or `retired`.

Below the second `---`, write the description in Markdown: how to find the
start, anything confusing along the way, and what a first-timer should know.
Other fields aren't allowed; the check flags them, since they're usually typos.

### 5. Open the PR

A check runs on every PR and leaves a clear message if something's off, like a
typo in a surface name, a missing `traffic_crux`, or a GPX file that's missing
or broken. Fix it in the same place (your fork, or your branch) and the check
runs again. On your first PR, GitHub may wait for a club member to approve the
check before it runs.

## Fix or update a route

On the route page, click **Suggest an edit**. Update whatever changed, set
`last_verified` to today if you just ran it, and propose the change. If a route
is closed, set `status: temporarily-closed` and explain in `access_notes`.

- **New GPX:** in your fork, upload a file with the same name (`<slug>.gpx`) to
  `assets/gpx`; it replaces the old one. Update `distance_mi` if it changed.
- **Rename a route:** the slug is in three file names and in the `gpx` field, so
  all four have to change in one PR. Ask in an issue if you'd rather someone
  else did it.

## Check your files locally (optional)

If you do use git, you can run the same check CI runs:

```sh
ruby scripts/validate_routes.rb
```
