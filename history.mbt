///|
#derive(FromJson)
priv struct AnchorHint {
  id : String
  anchor : String
}

///|
#derive(FromJson)
priv struct PriorReport {
  placed : Array[AnchorHint]
}

///|
/// Read just the visible ID/direction pairs from a report. Old rectangles
/// are intentionally ignored. Reject ambiguous IDs and unknown directions.
pub fn parse_anchors(
  input : StringView,
) -> Map[String, Anchor] raise InvalidScene {
  let value = @json.parse(input, reject_duplicate_keys=true) catch {
    err => raise InvalidScene("invalid previous JSON: \{err}")
  }
  let report : PriorReport = @json.from_json(value) catch {
    err => raise InvalidScene("invalid previous report: \{err}")
  }
  let history : Map[String, Anchor] = Map([])
  for i, hint in report.placed {
    guard valid_name(hint.id) && !history.contains(hint.id) else {
      raise InvalidScene("previous placed[\{i}]: invalid or duplicate id")
    }
    history[hint.id] = read_anchor(hint.anchor, "previous placed[\{i}]")
  }
  history
}

///|
fn read_anchor(text : String, path : String) -> Anchor raise InvalidScene {
  match text {
    "E" => E
    "W" => W
    "N" => N
    "S" => S
    "NE" => NE
    "NW" => NW
    "SE" => SE
    "SW" => SW
    _ => {
      for a in slides {
        if a.name() == text {
          return a
        }
      }
      raise InvalidScene("\{path}: invalid anchor")
    }
  }
}
