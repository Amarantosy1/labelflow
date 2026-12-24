///|
priv enum Blockers {
  Clear
  Single(Int32)
  Multiple
}

///|
/// Stop at two blockers because a single move cannot displace both.
fn conflicts(
  r : Rect,
  result : Array[Placement?],
  skip~ : Int32 = -1,
) -> Blockers {
  let mut blocker = Clear
  for i, site in result {
    if i != skip && site is Some(p) && p.rect.overlaps(r) {
      if blocker is Single(_) {
        return Multiple
      }
      blocker = Single(i)
    }
  }
  blocker
}

///|
/// Commit a move only after both new rectangles are proven feasible.
fn try_move(
  i : Int32,
  groups : Array[Candidates],
  result : Array[Placement?],
) -> Unit {
  for candidate in groups[i].choices {
    match conflicts(candidate.rect, result) {
      Multiple => continue
      Clear => {
        result[i] = Some(candidate)
        return
      }
      Single(j) =>
        for alt in groups[j].choices {
          if !alt.rect.overlaps(candidate.rect) &&
            conflicts(alt.rect, result, skip=j) is Clear {
            result[j] = Some(alt)
            result[i] = Some(candidate)
            return
          }
        }
    }
  }
}
