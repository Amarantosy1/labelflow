///|
let usage = "Usage: labelflow FILE|- [--geojson [--label FIELD]] [--strategy right|greedy|repair|dense|joint] [--locks LOCKS.json] [--previous REPORT.json | --track REPORT.json] [--svg] | labelflow FILE|- [--geojson [--label FIELD]] --compare"

///|
priv struct Options {
  file : String
  geo_label : String?
  svg : Bool
  previous : String?
  tracking : Bool
  locks : String?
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
      tracking: false,
      locks: None,
      svg: false,
      compare: true,
      strategy: Repair,
    }
  }
  let (flags, svg) = match flags {
    [.. rest, "--svg"] => (rest, true)
    _ => (flags, false)
  }
  let (flags, previous, tracking) = match flags {
    [.. rest, "--previous", path] if path != "-" => (rest, Some(path), false)
    [.. rest, "--track", path] if path != "-" => (rest, Some(path), true)
    _ => (flags, None, false)
  }
  let (flags, locks) = match flags {
    [.. rest, "--locks", path] if path != "-" => (rest, Some(path))
    _ => (flags, None)
  }
  let strategy : @flow.Strategy = match flags {
    [] | ["--strategy", "repair"] => Repair
    ["--strategy", "right"] => Right
    ["--strategy", "greedy"] => Greedy
    ["--strategy", "dense"] => Dense
    ["--strategy", "joint"] => Joint
    _ => fail(usage)
  }
  if locks is Some(_) && !strategy.uses_leaders() {
    fail(usage)
  }
  { file, geo_label, strategy, svg, previous, tracking, locks, compare: false, }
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
  let locks = match opts.locks {
    None => []
    Some(path) => {
      let raw = @fs.read_text(path[:]) catch {
        e => fail("cannot read locks \{path}: \{e}")
      }
      @flow.parse_locks(raw[:])
    }
  }
  let previous = match opts.previous {
    None => None
    Some(path) => {
      let old = @fs.read_text(path[:]) catch {
        e => fail("cannot read previous report \{path}: \{e}")
      }
      if opts.tracking {
        let hints = @flow.parse_motion(old[:])
        if opts.svg {
          println(
            @svg.render_tracked(scene, hints, strategy=opts.strategy, locks~),
          )
        } else {
          let plan = scene.track(hints, strategy=opts.strategy, locks~)
          let report = if opts.strategy.uses_leaders() {
            scene.leader_report(plan, locks~)
          } else {
            plan.report()
          }
          println(report.stringify(indent=2))
        }
        return
      }
      Some(@flow.parse_anchors(old[:]))
    }
  }
  if opts.locks is Some(_) {
    if opts.svg {
      println(
        @svg.render_locked(scene, locks, previous?, strategy=opts.strategy),
      )
    } else {
      let plan = scene.locked_layout(locks, previous?, strategy=opts.strategy)
      println(scene.leader_report(plan, locks~).stringify(indent=2))
    }
    return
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
    (if opts.strategy.uses_leaders() {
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
