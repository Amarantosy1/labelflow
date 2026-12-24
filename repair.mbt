///|
priv enum Blockers {
  Clear
  Single(Int32)
  Multiple
}

///|
/// Stop at two blockers because a single move cannot displace both.
fn RectIndex::conflicts(
  self : RectIndex,
  r : Rect,
  skip~ : Int32 = -1,
) -> Blockers {
  let mut blocker = Clear
  let multiple = self.any_hit(r, id => {
    if id == skip {
      false
    } else if blocker is Single(_) {
      true
    } else {
      blocker = Single(id)
      false
    }
  })
  if multiple {
    Multiple
  } else {
    blocker
  }
}

///|
/// Commit a move only after both new rectangles are proven feasible.
fn try_move(
  i : Int32,
  groups : Array[Candidates],
  result : Array[Placement?],
  occupied : RectIndex,
) -> Unit {
  for candidate in groups[i].choices {
    match occupied.conflicts(candidate.rect) {
      Multiple => continue
      Clear => {
        occupied.insert(i, candidate.rect)
        result[i] = Some(candidate)
        return
      }
      Single(j) =>
        for alt in groups[j].choices {
          if !alt.rect.overlaps(candidate.rect) &&
            occupied.conflicts(alt.rect, skip=j) is Clear {
            occupied.relocate(j, alt.rect)
            occupied.insert(i, candidate.rect)
            result[j] = Some(alt)
            result[i] = Some(candidate)
            return
          }
        }
    }
  }
}
