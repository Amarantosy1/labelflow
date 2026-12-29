///|
test "choose stdin, files and explicit strategies" {
  assert_true(options(["-"]).strategy is Repair)
  assert_true(options(["in.json", "--strategy", "right"]).strategy is Right)
  assert_true(options(["in.json", "--strategy", "greedy"]).strategy is Greedy)
  assert_true(
    (Some(options(["-", "--strategy", "bad"])) catch { _ => None }) is None,
  )
}

///|
test "SVG export accepts an explicit strategy" {
  let opts = options(["input.json", "--strategy", "right", "--svg"])
  assert_true(opts.svg && opts.strategy is Right)
}

///|
test "previous report works with stdin and SVG but never consumes stdin twice" {
  let opts = options([
    "-", "--strategy", "greedy", "--previous", "p.json", "--svg",
  ])
  assert_true(
    opts.previous == Some("p.json") && opts.svg && opts.strategy is Greedy,
  )
  assert_true(
    (Some(options(["-", "--previous", "-"])) catch { _ => None }) is None,
  )
  assert_true(
    (Some(options(["-", "--compare", "--previous", "p"])) catch { _ => None })
    is None,
  )
}

///|
test "GeoJSON field selection composes with existing output flags" {
  let opts = options(["-", "--geojson", "--label", "station", "--compare"])
  assert_true(opts.geo_label == Some("station") && opts.compare)
  let svg = options(["-", "--geojson", "--previous", "before.json", "--svg"])
  assert_true(
    svg.geo_label == Some("name") &&
    svg.svg &&
    svg.previous == Some("before.json"),
  )
  for
    args in [
      ["-", "--label", "field"],
      ["-", "--geojson", "--label"],
      ["-", "--geojson", "--label", "--svg"],
    ] {
    assert_true((Some(options(args[:])) catch { _ => None }) is None)
  }
}

///|
test "dense and joint accept lock reservations and may combine them with history" {
  assert_true(
    options(["-", "--strategy", "joint", "--locks", "p.json"]).strategy is Joint,
  )
  let opts = options([
    "-", "--strategy", "dense", "--locks", "p.json", "--previous", "r.json", "--svg",
  ])
  assert_true(
    opts.strategy is Dense && opts.locks == Some("p.json") && opts.svg,
  )
  assert_true(
    (Some(options(["-", "--locks", "p.json"])) catch { _ => None }) is None,
  )
}

///|
test "tracking takes one report and cannot combine with direction-only history" {
  let opts = options([
    "-", "--strategy", "joint", "--locks", "pins", "--track", "before", "--svg",
  ])
  assert_true(opts.tracking && opts.previous == Some("before") && opts.svg)
  for
    args in [
      ["-", "--track", "-"],
      ["-", "--previous", "before", "--track", "after"],
    ] {
    assert_true((Some(options(args[:])) catch { _ => None }) is None)
  }
}
