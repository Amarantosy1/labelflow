///|
fn strategy_for(mode : String) -> @flow.Strategy? {
  match mode {
    "right" => Some(Right)
    "greedy" => Some(Greedy)
    "repair" => Some(Repair)
    "dense" => Some(Dense)
    "joint" => Some(Joint)
    _ => None
  }
}

///|
/// String boundary for the standalone demo. Scene validation, strategy
/// selection and geometry checks stay in the same library as the native CLI.
#export_name("place")
pub fn place(input : String, mode : String, previous : String) -> String {
  try {
    let scene = @flow.Scene::parse(input[:])
    guard strategy_for(mode) is Some(strategy) else {
      return "{\"error\":\"unknown strategy\"}"
    }
    let plan = if previous.is_empty() {
      scene.checked_layout(strategy~)
    } else {
      scene.relayout(@flow.parse_anchors(previous[:]), strategy~)
    }
    (if strategy.uses_leaders() {
      scene.leader_report(plan)
    } else {
      plan.report()
    }).stringify()
  } catch {
    @flow.InvalidScene(message) => {
      let err : @json.Json = { "error": message }
      err.stringify()
    }
  }
}

///|
/// Project the entire regional dataset once, before any pan or zoom.
#export_name("project_geo")
pub fn project_geo(input : String) -> String {
  try {
    let raw = @json.parse(input[:])
    let pairs : Array[(Double, Double)] = @json.from_json(raw)
    let result = pairs.map(pair => @geo.project(pair.0, pair.1))
    @json.to_json(result).stringify()
  } catch {
    _ => "{\"error\":\"invalid coordinates\"}"
  }
}

///|
/// Import in memory, keeping the same initial scene as the Native CLI.
#export_name("import_geojson")
pub fn import_geojson(input : String, label : String) -> String {
  try {
    let rows = @geo.parse_geojson(input[:], label~, max_points=1000)
    let fit = @geo.fit_points(rows)
    let result : @json.Json = {
      "center": @json.to_json(fit.center),
      "worldSize": fit.world_size,
      "scene": @json.to_json(fit.scene),
      "positions": @json.to_json(fit.positions),
      "locations": @json.to_json(rows),
    }
    result.stringify()
  } catch {
    @geo.InvalidGeoJSON(message) => {
      let err : @json.Json = { "error": message }
      err.stringify()
    }
  }
}

///|
/// Convert visible map features to the same obstacles used by the Native API.
#export_name("protect_features")
pub fn protect_features(
  input : String,
  width : Int32,
  height : Int32,
) -> String {
  try {
    let features : @geo.Features = @json.from_json(@json.parse(input[:]))
    @json.to_json(features.obstacles(width, height)).stringify()
  } catch {
    _ => "{\"error\":\"invalid map features\"}"
  }
}

///|
/// Keep the original three-argument export backwards compatible.
#export_name("place_locked")
pub fn place_locked(
  input : String,
  raw_locks : String,
  previous : String,
) -> String {
  locked_report(input, raw_locks, previous, Dense)
}

///|
#export_name("place_joint_locked")
pub fn place_joint_locked(
  input : String,
  raw_locks : String,
  previous : String,
) -> String {
  locked_report(input, raw_locks, previous, Joint)
}

///|
fn locked_report(
  input : String,
  raw_locks : String,
  previous : String,
  strategy : @flow.Strategy,
) -> String {
  try {
    let scene = @flow.Scene::parse(input[:])
    let locks = @flow.parse_locks(raw_locks[:])
    let previous = if previous.is_empty() {
      None
    } else {
      Some(@flow.parse_anchors(previous[:]))
    }
    let plan = scene.locked_layout(locks, previous?, strategy~)
    scene.leader_report(plan, locks~).stringify()
  } catch {
    @flow.InvalidScene(message) => {
      let err : @json.Json = { "error": message }
      err.stringify()
    }
  }
}

///|
/// All scene types use the same motion-aware layout engine.
#export_name("track")
pub fn track(
  input : String,
  mode : String,
  previous : String,
  locks : String,
) -> String {
  motion_report(input, mode, previous, locks, paired=false)
}

///|
/// The demo compares both layouts on each committed motion frame.
#export_name("track_pair")
pub fn track_pair(
  input : String,
  mode : String,
  previous : String,
  locks : String,
) -> String {
  motion_report(input, mode, previous, locks, paired=true)
}

///|
fn motion_report(
  input : String,
  mode : String,
  previous : String,
  locks : String,
  paired~ : Bool,
) -> String {
  try {
    let scene = @flow.Scene::parse(input[:])
    guard strategy_for(mode) is Some(strategy) else {
      return "{\"error\":\"unknown strategy\"}"
    }
    let pins = @flow.parse_locks(locks[:])
    let history = @flow.parse_motion(previous[:])
    fn report(plan : @flow.Layout) -> Json raise @flow.InvalidScene {
      if strategy.uses_leaders() {
        scene.leader_report(plan, locks=pins)
      } else {
        plan.report()
      }
    }
    if paired {
      let (plain, current) = scene.track_pair(history, strategy~, locks=pins)
      let pair : Json = {
        "independent": report(plain),
        "current": report(current),
      }
      pair.stringify()
    } else {
      report(scene.track(history, strategy~, locks=pins)).stringify()
    }
  } catch {
    @flow.InvalidScene(message) => {
      let err : @json.Json = { "error": message }
      err.stringify()
    }
  }
}
