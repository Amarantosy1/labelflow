///|
let usage = "Usage: labelflow FILE|- [--geojson [--label FIELD]] [--strategy right|greedy|repair|dense] [--previous REPORT.json] [--svg] | labelflow FILE|- [--geojson [--label FIELD]] --compare"

///|
priv struct Options {
  file : String
  geo_label : String?
  svg : Bool
  previous : String?
  compare : Bool
  strategy : @flow.Strategy
}

///|
fn options(args : ArrayView[String]) -> Options raise {
  guard args is [file, .. flags] else { fail(usage) }
  let (geo_label, flags) = match flags {
    ["--geojson", "--label", label, .. rest] if !label.trim().is_empty() &&
      !label.has_prefix("--") => (Some(label), rest)
    ["--geojson", .. rest] => (Some("name"), rest)
    _ => (None, flags)
  }
  if flags is ["--compare"] {
    return {
      file,
      geo_label,
      previous: None,
      svg: false,
      compare: true,
      strategy: Repair,
    }
  }
  let (flags, svg) = match flags {
    [.. rest, "--svg"] => (rest, true)
    _ => (flags, false)
  }
  let (flags, previous) = match flags {
    [.. rest, "--previous", path] if path != "-" => (rest, Some(path))
    _ => (flags, None)
  }
  let strategy : @flow.Strategy = match flags {
    [] | ["--strategy", "repair"] => Repair
    ["--strategy", "right"] => Right
    ["--strategy", "greedy"] => Greedy
    ["--strategy", "dense"] => Dense
    _ => fail(usage)
  }
  { file, geo_label, strategy, svg, previous, compare: false, }
}

///|
async fn run(args : ArrayView[String]) -> Unit {
  if args is ["--help"] || args is ["-h"] {
    println(usage)
    return
  }
  let opts = options(args)
  let data = if opts.file == "-" {
    @stdio.stdin.text.read_all()
  } else {
    @fs.read_text(opts.file[:]) catch {
      e => fail("cannot read \{opts.file}: \{e}")
    }
  }
  let scene = match opts.geo_label {
    None => @flow.Scene::parse(data[:])
    Some(label) => @geo.fit_points(@geo.parse_geojson(data[:], label~)).scene
  }
  if opts.compare {
    println(@svg.compare(scene))
    return
  }
  let previous = match opts.previous {
    None => None
    Some(path) => {
      let old = @fs.read_text(path[:]) catch {
        e => fail("cannot read previous report \{path}: \{e}")
      }
      Some(@flow.parse_anchors(old[:]))
    }
  }
  if opts.svg {
    println(
      match previous {
        None => @svg.render(scene, strategy=opts.strategy)
        Some(history) =>
          @svg.render_frame(scene, history, strategy=opts.strategy)
      },
    )
    return
  }
  let plan = match previous {
    None => scene.checked_layout(strategy=opts.strategy)
    Some(history) => scene.relayout(history, strategy=opts.strategy)
  }
  println(
    (if opts.strategy is Dense {
      scene.leader_report(plan)
    } else {
      plan.report()
    }).stringify(indent=2),
  )
}

///|
async fn main {
  run(@env.args()[1:]) catch {
    @geo.InvalidGeoJSON(message) | @flow.InvalidScene(message) => {
      @stdio.stderr.text.write_string("labelflow: \{message}\n")
      @env.exit(1)
    }
    err => {
      @stdio.stderr.text.write_string("labelflow: \{err}\n")
      @env.exit(1)
    }
  }
}
