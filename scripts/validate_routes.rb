#!/usr/bin/env ruby
# frozen_string_literal: true

# Validates the routes library: route front matter in _routes/, GPX files in
# assets/gpx/, and comments in _data/route_comments/. Allowed values come from
# the vocabularies in _data/ so they are defined in one place.
#
# Usage (from the repo root, Ruby 3.x, standard library only):
#   ruby scripts/validate_routes.rb
#
# Exits 1 if there are errors. Warnings are printed but don't fail the run.
# On GitHub Actions, problems are also emitted as file annotations.

require "date"
require "yaml"
require "rexml/document"

# Route files and comments are UTF-8 (names with accents, emoji, "−"). Don't
# depend on the shell's locale, which may be ASCII on CI or a bare terminal.
Encoding.default_external = Encoding::UTF_8

ROOT = File.expand_path("..", __dir__)
ROUTES_DIR = "_routes"
GPX_DIR = "assets/gpx"
COMMENTS_DIR = "_data/route_comments"
SLUG_RE = /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/
RESERVED_SLUGS = %w[contribute].freeze
COMMENT_FIELDS = %w[name date text].freeze
ROUTE_FIELDS = %w[
  title distance_mi elevation_gain_ft shape map_endpoints start
  traffic traffic_crux surface night_ok water_restrooms good_for hazards
  access_notes gpx strava added_by last_verified status
].freeze
DISTANCE_TOLERANCE = 0.15
GPX_WARN_BYTES = 1_000_000

class Report
  attr_reader :errors, :warnings

  def initialize
    @errors = []
    @warnings = []
  end

  def error(file, msg)
    @errors << [file, msg]
  end

  def warn(file, msg)
    @warnings << [file, msg]
  end

  def print_and_exit(checked)
    gha = ENV["GITHUB_ACTIONS"] == "true"
    @warnings.each do |file, msg|
      puts "warning: #{file}: #{msg}"
      puts "::warning file=#{file}::#{msg}" if gha
    end
    @errors.each do |file, msg|
      puts "ERROR: #{file}: #{msg}"
      puts "::error file=#{file}::#{msg}" if gha
    end
    puts
    if @errors.empty?
      puts "OK: #{checked} route(s) checked, #{@warnings.size} warning(s)."
      exit 0
    else
      puts "FAILED: #{@errors.size} error(s), #{@warnings.size} warning(s) in #{checked} route(s)."
      puts "See https://ucsd-race-condition.github.io/routes/contribute/ for the format."
      exit 1
    end
  end
end

def rel(path)
  path.sub("#{ROOT}/", "")
end

def load_yaml(text)
  YAML.safe_load(text, permitted_classes: [Date], aliases: false)
end

# Turns any YAML failure into a message a non-programmer can act on.
# `line_offset` maps a front-matter line number back to the file (the --- line).
def yaml_problem(e, line_offset: 0)
  case e
  when Psych::SyntaxError
    "YAML syntax error near line #{e.line + line_offset}: #{e.problem}. Check the indentation on that " \
      "line and the one before it (comments: no spaces before `- name:`, and `date:` and `text:` " \
      "lined up under `name:`), and put text with a colon or # in \"double quotes\" or after `text: >-`."
  when Psych::DisallowedClass
    if e.message.include?("Time")
      "a date includes a time of day; write just the date, like 2026-12-08"
    else
      "a value starts with a character YAML treats specially (such as `:`); put it in \"double quotes\""
    end
  when Psych::AliasesNotEnabled, Psych::BadAlias
    "a value starts with & or *, which YAML treats specially; put it in \"double quotes\""
  else
    "YAML error: #{e.message}. Put text values in \"double quotes\""
  end
end

def load_yaml_file(path, report)
  load_yaml(File.read(path))
rescue Psych::Exception => e
  report.error(rel(path), yaml_problem(e))
  :invalid
end

def keys_of(path, key_field)
  data = load_yaml(File.read(File.join(ROOT, path)))
  abort "#{path} must be a list" unless data.is_a?(Array)
  data.map { |entry| entry.fetch(key_field).to_s }
end

def vocab
  fields = load_yaml(File.read(File.join(ROOT, "_data/route_fields.yml")))
  {
    traffic: keys_of("_data/traffic_levels.yml", "level").map(&:to_i),
    surface: keys_of("_data/surfaces.yml", "key"),
    hazard: keys_of("_data/hazard_types.yml", "key"),
    good_for: keys_of("_data/good_for.yml", "key"),
    shape: fields.fetch("shapes").map { |e| e.fetch("key").to_s },
    night_ok: fields.fetch("night_ok").map { |e| e.fetch("key").to_s },
    severity: fields.fetch("severities").map { |e| e.fetch("key").to_s },
    status: fields.fetch("statuses").map { |e| e.fetch("key").to_s }
  }
end

def blank?(value)
  value.nil? || (value.respond_to?(:strip) && value.strip.empty?)
end

def present_string?(value)
  value.is_a?(String) && !value.strip.empty?
end

def list(values)
  values.join(", ")
end

def parse_date(value)
  return value if value.is_a?(Date)
  return Date.strptime(value, "%Y-%m-%d") if value.is_a?(String) && value.match?(/\A\d{4}-\d{2}-\d{2}\z/)

  nil
rescue Date::Error
  nil
end

# YAML reads bare yes/no as booleans; accept both spellings.
def night_key(value)
  case value
  when true then "yes"
  when false then "no"
  else value.to_s
  end
end

def front_matter(path, report)
  text = File.read(path)
  match = text.match(/\A---\s*\n(.*?)\n---\s*(?:\n|\z)/m)
  unless match
    report.error(rel(path), "missing front matter: the file must start with a line containing only --- " \
                            "and the fields must end with another --- line")
    return nil
  end
  data = load_yaml(match[1])
  unless data.is_a?(Hash)
    report.error(rel(path), "front matter must be a set of `field: value` lines")
    return nil
  end
  [data, text[match.end(0)..].to_s]
rescue Psych::Exception => e
  report.error(rel(path), "front matter: #{yaml_problem(e, line_offset: 1)}")
  nil
end

def haversine_mi(a, b)
  rad = Math::PI / 180
  dlat = (b[0] - a[0]) * rad
  dlon = (b[1] - a[1]) * rad
  h = Math.sin(dlat / 2)**2 + Math.cos(a[0] * rad) * Math.cos(b[0] * rad) * Math.sin(dlon / 2)**2
  2 * 3958.8 * Math.asin(Math.sqrt(h))
end

# Returns the GPX track length in miles, or nil if the file is unusable.
def check_gpx(path, report)
  file = rel(path)
  if File.size(path) > GPX_WARN_BYTES
    report.warn(file, "GPX is #{(File.size(path) / 1_000_000.0).round(1)} MB; " \
                      "export a planned route instead of an activity, or shrink it with " \
                      "python3 scripts/clean_gpx.py #{file} --in-place")
  end
  doc = begin
    REXML::Document.new(File.read(path))
  rescue REXML::ParseException => e
    report.error(file, "GPX is not valid XML: #{e.message.lines.first&.strip}")
    return nil
  end
  unless doc.root&.name == "gpx"
    report.error(file, "not a GPX file (the root element is <#{doc.root&.name}>, expected <gpx>)")
    return nil
  end

  segments = []
  REXML::XPath.each(doc, "//*[local-name()='trkseg']") do |seg|
    segments << REXML::XPath.match(seg, "*[local-name()='trkpt']")
  end
  if segments.flatten.empty?
    REXML::XPath.each(doc, "//*[local-name()='rte']") do |rte|
      segments << REXML::XPath.match(rte, "*[local-name()='rtept']")
    end
  end

  bad = 0
  lines = segments.map do |points|
    points.filter_map do |pt|
      lat = Float(pt.attributes["lat"], exception: false)
      lon = Float(pt.attributes["lon"], exception: false)
      if lat.nil? || lon.nil? || lat.abs > 90 || lon.abs > 180
        bad += 1
        next
      end
      [lat, lon]
    end
  end
  report.error(file, "#{bad} point(s) have a missing or invalid lat/lon") if bad.positive?

  # The map draws each segment as its own line, so one needs at least 2 points.
  if lines.none? { |pts| pts.size >= 2 }
    report.error(file, "GPX has no track (<trkpt>) or route (<rtept>) line with at least 2 points to draw")
    return nil
  end

  if REXML::XPath.first(doc, "//*[local-name()='trkpt']/*[local-name()='time']")
    report.warn(file, "GPX contains timestamps (it's a recorded activity). Make sure it doesn't start or end " \
                      "at someone's home; Strava privacy zones are not applied to exports")
  end

  lines.sum { |pts| pts.each_cons(2).sum { |a, b| haversine_mi(a, b) } }
end

def check_route(path, v, report)
  file = rel(path)
  slug = File.basename(path, File.extname(path))

  unless slug.match?(SLUG_RE)
    report.error(file, "file name must be a slug: lowercase letters, numbers and dashes (e.g. rose-canyon.md)")
  end
  report.error(file, "'#{slug}' is reserved; pick another file name") if RESERVED_SLUGS.include?(slug)

  parsed = front_matter(path, report)
  return unless parsed

  fm, body = parsed
  err = ->(msg) { report.error(file, msg) }

  # Unknown fields are usually typos (acess_notes), and Jekyll fields such as
  # permalink or layout would change where or how the page is published.
  (fm.keys.map(&:to_s) - ROUTE_FIELDS).each do |extra|
    err.call("unknown field '#{extra}'. Allowed fields: #{list(ROUTE_FIELDS)}")
  end

  err.call("title is required") unless present_string?(fm["title"])

  unless fm["distance_mi"].is_a?(Numeric) && fm["distance_mi"].positive?
    err.call("distance_mi must be a number of miles greater than 0 (got #{fm['distance_mi'].inspect})")
  end
  # Optional: leave it out when GPS elevation is too noisy to trust.
  if !fm["elevation_gain_ft"].nil? && !(fm["elevation_gain_ft"].is_a?(Numeric) && fm["elevation_gain_ft"] >= 0)
    err.call("elevation_gain_ft must be a number of feet, 0 or more, or left out (got #{fm['elevation_gain_ft'].inspect})")
  end
  unless v[:shape].include?(fm["shape"].to_s)
    err.call("shape must be one of: #{list(v[:shape])} (got #{fm['shape'].inspect})")
  end
  err.call("start is required (where the route begins)") unless present_string?(fm["start"])

  if fm.key?("map_endpoints") && ![true, false].include?(fm["map_endpoints"])
    err.call("map_endpoints must be true or false (got #{fm["map_endpoints"].inspect})")
  end

  traffic = fm["traffic"]
  if traffic.is_a?(Integer) && v[:traffic].include?(traffic)
    if traffic >= 3 && !present_string?(fm["traffic_crux"])
      err.call("traffic is #{traffic}, so traffic_crux is required: say where the worst stretch is, " \
               "how long it lasts, and the road speed")
    end
  else
    err.call("traffic must be a whole number from #{v[:traffic].min} to #{v[:traffic].max} (got #{traffic.inspect})")
  end

  unless v[:surface].include?(fm["surface"].to_s)
    err.call("surface must be one of: #{list(v[:surface])} (got #{fm['surface'].inspect})")
  end
  unless v[:night_ok].include?(night_key(fm["night_ok"]))
    err.call("night_ok must be one of: #{list(v[:night_ok])} (got #{fm['night_ok'].inspect})")
  end
  unless present_string?(fm["water_restrooms"])
    err.call("water_restrooms is required (\"None\" is a fine answer)")
  end

  good = fm["good_for"]
  if good.is_a?(Array) && !good.empty?
    (good.map(&:to_s) - v[:good_for]).each do |bad|
      err.call("good_for has '#{bad}', which isn't allowed. Use any of: #{list(v[:good_for])}")
    end
  else
    err.call("good_for must be a list with at least one of: #{list(v[:good_for])}, e.g. [recovery, scenic]")
  end

  hazards = fm["hazards"]
  if hazards.nil? || !fm.key?("hazards")
    err.call("hazards is required; use `hazards: []` if there are none")
  elsif !hazards.is_a?(Array)
    err.call("hazards must be a list (each entry starts with `- type:`), or [] if there are none")
  else
    hazards.each_with_index do |h, i|
      label = "hazards entry #{i + 1}"
      unless h.is_a?(Hash)
        err.call("#{label} must have type, where and severity fields")
        next
      end
      unless v[:hazard].include?(h["type"].to_s)
        err.call("#{label}: type must be one of: #{list(v[:hazard])} (got #{h['type'].inspect})")
      end
      err.call("#{label}: where is required") unless present_string?(h["where"])
      unless v[:severity].include?(h["severity"].to_s)
        err.call("#{label}: severity must be one of: #{list(v[:severity])} (got #{h['severity'].inspect})")
      end
      %w[when tip].each do |opt|
        if h.key?(opt) && !h[opt].nil? && !h[opt].is_a?(String)
          err.call("#{label}: #{opt} must be text; put it in \"double quotes\" (e.g. #{opt}: \"6:30 am\")")
        end
      end
      (h.keys - %w[type where severity when tip]).each do |extra|
        report.warn(file, "#{label}: unknown field '#{extra}' (allowed: type, where, severity, when, tip)")
      end
    end
  end

  if fm.key?("access_notes") && !fm["access_notes"].nil? && !fm["access_notes"].is_a?(String)
    err.call("access_notes must be text")
  end

  strava = fm["strava"]
  unless blank?(strava) || (strava.is_a?(String) && strava.match?(%r{\Ahttps://(www\.)?strava\.(com|app\.link)/}))
    err.call("strava must be empty or a Strava link (https://www.strava.com/... or " \
             "https://strava.app.link/...) (got #{strava.inspect})")
  end

  err.call("added_by is required") unless present_string?(fm["added_by"])

  verified = parse_date(fm["last_verified"])
  if verified.nil?
    err.call("last_verified must be a date like 2026-12-08 (got #{fm['last_verified'].inspect})")
  elsif verified > Date.today + 1
    err.call("last_verified (#{verified}) is in the future")
  end

  unless v[:status].include?(fm["status"].to_s)
    err.call("status must be one of: #{list(v[:status])} (got #{fm['status'].inspect})")
  end

  report.warn(file, "the description (text below the front matter) is empty") if body.strip.empty?

  # GPX
  expected_gpx = "/#{GPX_DIR}/#{slug}.gpx"
  if fm["gpx"] != expected_gpx
    err.call("gpx must be #{expected_gpx} (got #{fm['gpx'].inspect})")
  end
  gpx_path = File.join(ROOT, GPX_DIR, "#{slug}.gpx")
  if File.file?(gpx_path)
    length = check_gpx(gpx_path, report)
    dist = fm["distance_mi"]
    if length && dist.is_a?(Numeric) && dist.positive? && ((length - dist).abs / dist) > DISTANCE_TOLERANCE
      report.warn(file, "distance_mi is #{dist} but the GPX track measures #{length.round(2)} mi")
    end
  else
    # A common slip: the GPX kept its export name (Rose_Canyon.gpx).
    unused = Dir[File.join(ROOT, GPX_DIR, "*.gpx")].map { |f| File.basename(f) }
                                                  .reject { |n| File.file?(File.join(ROOT, ROUTES_DIR, n.sub(/\.gpx\z/, ".md"))) }
    hint = unused.empty? ? "" : ". If you uploaded it as #{unused.join(' or ')}, rename it to #{slug}.gpx"
    err.call("GPX file #{GPX_DIR}/#{slug}.gpx is missing#{hint}")
  end

  # Comments file must exist so the "Add a comment" link has something to edit.
  comments_path = File.join(ROOT, COMMENTS_DIR, "#{slug}.yml")
  unless File.file?(comments_path)
    err.call("#{COMMENTS_DIR}/#{slug}.yml is missing; copy #{COMMENTS_DIR}/_template.yml to create it")
  end
end

def check_comments(path, report)
  file = rel(path)
  data = load_yaml_file(path, report)
  return if data == :invalid
  return if data.nil? || data == false # no comments yet (file has only # lines)

  unless data.is_a?(Array)
    report.error(file, "comments must be a list: each comment starts with `- name:`")
    return
  end

  data.each_with_index do |c, i|
    label = "comment #{i + 1}"
    label += " (by #{c['name']})" if c.is_a?(Hash) && present_string?(c["name"])
    unless c.is_a?(Hash)
      report.error(file, "#{label} must have name, date and text fields")
      next
    end
    report.error(file, "#{label}: name is required") unless present_string?(c["name"])
    date = parse_date(c["date"])
    if date.nil?
      report.error(file, "#{label}: date must be a date like 2026-12-08 (got #{c['date'].inspect})")
    elsif date > Date.today + 1
      report.error(file, "#{label}: date #{date} is in the future")
    end
    report.error(file, "#{label}: text is required and can't be empty") unless present_string?(c["text"])
    (c.keys - COMMENT_FIELDS).each do |extra|
      report.error(file, "#{label}: unknown field '#{extra}' (only name, date and text are allowed)")
    end
  end
end

report = Report.new
v = vocab

route_files = Dir[File.join(ROOT, ROUTES_DIR, "*")].reject { |f| File.basename(f).start_with?("_", ".") }.sort
route_files.each do |path|
  if File.extname(path) == ".md"
    check_route(path, v, report)
  else
    report.error(rel(path), "route files must end in .md")
  end
end
slugs = route_files.map { |f| File.basename(f, ".md") }

Dir[File.join(ROOT, COMMENTS_DIR, "*")].reject { |f| File.basename(f).start_with?("_", ".") }.sort.each do |path|
  unless File.extname(path) == ".yml"
    report.error(rel(path), "comments files must end in .yml")
    next
  end
  check_comments(path, report)
  slug = File.basename(path, ".yml")
  unless slugs.include?(slug)
    report.error(rel(path), "no route named '#{slug}' (expected #{ROUTES_DIR}/#{slug}.md)")
  end
end

Dir[File.join(ROOT, GPX_DIR, "*.gpx")].sort.each do |path|
  slug = File.basename(path, ".gpx")
  next if slugs.include?(slug)

  if slug.match?(SLUG_RE)
    report.warn(rel(path), "no route uses this GPX file (expected #{ROUTES_DIR}/#{slug}.md)")
  else
    report.warn(rel(path), "no route uses this GPX file. Name it after its route file, e.g. " \
                           "rose-canyon.gpx for #{ROUTES_DIR}/rose-canyon.md")
  end
end

report.print_and_exit(route_files.size)
