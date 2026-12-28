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
