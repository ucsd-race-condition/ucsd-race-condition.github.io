---
# ROUTE TEMPLATE. Jekyll never publishes this file (its name starts with "_").
# Copy it to _routes/<slug>.md, where <slug> is lowercase-with-dashes, e.g.
# _routes/rose-canyon.md. Then fill in the fields (all are required unless
# marked optional) and delete these comments if you like. Full guide: https://ucsd-race-condition.github.io/routes/contribute/

title: Rose Canyon Trail
distance_mi: 4.2                # miles, one decimal is plenty
elevation_gain_ft: 220          # total climb in feet (Strava "Elevation"); optional:
                                # leave it out if GPS elevation is too noisy to trust
shape: out-and-back             # loop | out-and-back | point-to-point | lollipop
start: "Genesee Ave trailhead"  # where people meet / park
# map_endpoints: false          # optional; hides the Start/Finish markers on the map
#                               # (for loops you can start anywhere)

# Traffic 1-5 is set by the WORST stretch of the route, not the average:
#   1 Car-free      no road beside you; crossings go over/under the road
#   2 Buffered      sidewalk with a planter strip / parked cars / barrier; signalized crossings
#   3 Curbside      sidewalk right on the curb of a busy road, or short gaps (< ~1/4 mi)
#   4 Painted line  bike lane or wide shoulder (4 ft+) for long stretches
#   5 Exposed       narrow or no shoulder; cars pass within a few feet
traffic: 1
traffic_crux: ""                # REQUIRED if traffic is 3+: where, how long, road speed
                                # e.g. "0.2 mi on the shoulder of Gilman by the I-5 ramp, 40 mph"

surface: mostly-dirt            # all-paved | mostly-paved | mixed | mostly-dirt | sand
night_ok: "no"                  # "yes" | partly | "no"
water_restrooms: "None on trail"
good_for: [recovery, long-run]  # any of: long-run, tempo, hills, recovery, track-alt, scenic

# One entry per hazard; use `hazards: []` if there are none.
# type: personal-security | tide-dependent | cliff-edge | poor-footing | wildlife |
#       no-shade-heat | mud-flooding | restricted-access | crowds-bikes | stray-golf-balls
hazards:
  - type: personal-security
    where: "Underpasses near the rail crossing"
    severity: medium            # low | medium | high
    when: "Early morning / dusk"  # optional
    tip: "Run with a buddy"       # optional

access_notes: "Closed after heavy rain"  # hours, closures, tides, permits ("" if none)
gpx: /assets/gpx/rose-canyon.gpx         # must be /assets/gpx/<slug>.gpx
strava: ""                               # optional link to a Strava route/segment
added_by: "Your Name"
last_verified: 2026-12-08                # YYYY-MM-DD, the last time someone ran it
status: active                  # active | needs-verification | temporarily-closed | retired
---
Write a few sentences about the route: how to get to the start, which way to
go at confusing junctions, what makes it good (views, shade, a great hill), and
anything a first-timer should know. Markdown works here.
