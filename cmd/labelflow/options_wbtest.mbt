///|
test "choose stdin, files and explicit strategies" {
  assert_true(options(["-"]).strategy is Repair)
  assert_true(options(["in.json", "--strategy", "right"]).strategy is Right)
  assert_true(options(["in.json", "--strategy", "greedy"]).strategy is Greedy)
  assert_true(
    (Some(options(["-", "--strategy", "bad"])) catch { _ => None }) is None,
  )
}
