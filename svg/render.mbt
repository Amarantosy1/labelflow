///|
fn escape(s : String) -> String {
  let out = StringBuilder()
  for ch in s {
    match ch {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      '"' => out.write_string("&quot;")
      _ => out.write_char(ch)
    }
  }
  out.to_string()
}

///|
fn layer(scene : @flow.Scene, plan : @flow.Layout) -> String {
  let out = StringBuilder()
  let names : Map[String, @flow.Placement] = Map([])
  for item in plan.placed {
    names[item.id] = item
  }
  out.write_string(
    "<rect width=\"\{scene.width}\" height=\"\{scene.height}\" rx=\"8\" fill=\"#f5f8fa\"/>\n",
  )
  for r in scene.obstacles {
    out.write_string(
      "<rect x=\"\{r.x}\" y=\"\{r.y}\" width=\"\{r.w}\" height=\"\{r.h}\" rx=\"3\" fill=\"#dce5eb\"><title>Reserved</title></rect>\n",
    )
  }
  for p in scene.points {
    let active = names.contains(p.id)
    let color = if active { "#087c71" } else { "#bc542d" }
    let fill = if active { color } else { "#ffffff" }
    out.write_string(
      "<circle cx=\"\{p.x}\" cy=\"\{p.y}\" r=\"3\" stroke=\"\{color}\" stroke-width=\"1.5\" fill=\"\{fill}\"><title>\{escape(p.text)}</title></circle>\n",
    )
    if names.get(p.id) is Some(site) {
      let r = site.rect
      let line = p.leader(site)
      let x = line.x2
      let y = line.y2
      let size = (r.h * 7 / 10).clamp(min=1, max=15)
      let len = (r.w - 6).clamp(min=1, max=r.w)
      out.write_string(
        "<path d=\"M\{p.x} \{p.y}L\{x} \{y}\" stroke=\"#087c71\" stroke-width=\"1\"/>\n",
      )
      out.write_string(
        "<text x=\"\{r.x+r.w/2}\" y=\"\{r.y+r.h/2}\" text-anchor=\"middle\" dominant-baseline=\"central\" fill=\"#18364a\" font-size=\"\{size}\" textLength=\"\{len}\" lengthAdjust=\"spacingAndGlyphs\">\{escape(p.text)}</text>\n",
      )
    }
  }
  out.to_string()
}

///|
/// Render a self-contained SVG preview. All text comes from the input scene.
pub fn render(
  scene : @flow.Scene,
  strategy~ : @flow.Strategy = Repair,
) -> String raise @flow.InvalidScene {
  let plan = scene.checked_layout(strategy~)
  document(scene, plan)
}

///|
/// Render a checked frame with the same history semantics as Scene::relayout.
pub fn render_frame(
  scene : @flow.Scene,
  previous : Map[String, @flow.Anchor],
  strategy~ : @flow.Strategy = Repair,
) -> String raise @flow.InvalidScene {
  document(scene, scene.relayout(previous, strategy~))
}

///|
fn document(scene : @flow.Scene, plan : @flow.Layout) -> String {
  let w = scene.width
  let h = scene.height
  (
    $|<svg xmlns="http://www.w3.org/2000/svg" width="\{w}" height="\{h}" viewBox="0 0 \{w} \{h}" font-family="system-ui,sans-serif">
    $|<title>LabelFlow · \{plan.placed.length()} of \{scene.points.length()} labels visible</title>
    $|\{layer(scene,plan)}</svg>
  )
}

///|
/// Render a dense frame with stable point-relative reservations.
pub fn render_locked(
  scene : @flow.Scene,
  locks : Array[@flow.LabelLock],
  previous? : Map[String, @flow.Anchor],
  strategy~ : @flow.Strategy = Dense,
) -> String raise @flow.InvalidScene {
  document(scene, scene.locked_layout(locks, previous?, strategy~))
}

///|
/// Render a checked frame using point-relative motion hints and optional locks.
pub fn render_tracked(
  scene : @flow.Scene,
  hints : Map[String, (@flow.Anchor, Int32)],
  strategy~ : @flow.Strategy = Repair,
  locks~ : Array[@flow.LabelLock] = [],
) -> String raise @flow.InvalidScene {
  document(scene, scene.track(hints, strategy~, locks~))
}
