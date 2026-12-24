///|
/// A named point and the dimensions of its premeasured label, in pixels.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Point {
  id : String
  text : String
  x : Int32
  y : Int32
  w : Int32
  h : Int32
  priority : Int32
}

///|
/// Screen coordinates increase to the right and down. Obstacles are no-label zones.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Scene {
  width : Int32
  height : Int32
  points : Array[Point]
  obstacles : Array[Rect]
}

///|
#derive(Debug)
pub suberror InvalidScene {
  InvalidScene(String)
}

///|
/// Keep all box edges and candidate arithmetic safely within Int32.
fn dimension(v : Int32) -> Bool {
  v > 0 && v <= 10000000
}

///|
fn valid_name(s : String) -> Bool {
  if s.trim().is_empty() {
    return false
  }
  for ch in s {
    if ch < ' ' || ch == '\u{fffe}' || ch == '\u{ffff}' {
      return false
    }
  }
  true
}

///|
pub fn Scene::validate(self : Scene) -> Unit raise InvalidScene {
  guard dimension(self.width) && dimension(self.height) else {
    raise InvalidScene("viewport dimensions must be 1..10000000")
  }
  let ids : Map[String, Bool] = Map([])
  for i, p in self.points {
    guard valid_name(p.id) && valid_name(p.text) else {
      raise InvalidScene(
        "points[\{i}]: expected a nonblank id and single-line text",
      )
    }
    guard !ids.contains(p.id) else {
      raise InvalidScene("points[\{i}]: duplicate id \{p.id}")
    }
    ids[p.id] = true
    guard p.x >= 0 && p.x < self.width && p.y >= 0 && p.y < self.height else {
      raise InvalidScene("points[\{i}]: point outside viewport")
    }
    guard dimension(p.w) && dimension(p.h) else {
      raise InvalidScene("points[\{i}]: label dimensions must be 1..10000000")
    }
  }
  for i, r in self.obstacles {
    guard dimension(r.w) &&
      dimension(r.h) &&
      r.x >= 0 &&
      r.y >= 0 &&
      r.x <= self.width - r.w &&
      r.y <= self.height - r.h else {
      raise InvalidScene(
        "obstacles[\{i}]: expected a positive box inside viewport",
      )
    }
  }
}
