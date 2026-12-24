///|
/// A review sheet for two layouts of the same scene. Only label positions
/// change; both panels share identical point and obstacle geometry.
pub fn compare(scene : @flow.Scene) -> String raise @flow.InvalidScene {
  let right = scene.checked_layout(strategy=Right)
  let repair = scene.checked_layout(strategy=Repair)
  let n = scene.points.length()
  let pw = scene.width.clamp(min=304, max=10000000)
  let w = 2 * pw + 72
  let h = scene.height + 164
  let shift = (pw - scene.width) / 2
  let offset = pw + 48
  (
    $|<svg xmlns="http://www.w3.org/2000/svg" width="\{w}" height="\{h}" viewBox="0 0 \{w} \{h}" font-family="system-ui,sans-serif">
    $|<title>LabelFlow: fixed right \{right.placed.length()} vs repaired \{repair.placed.length()} of \{n}</title>
    $|<rect width="\{w}" height="\{h}" fill="#ffffff"/>
    $|<g fill="#18364a">
    $|<text x="24" y="38" font-size="26" font-weight="700">LabelFlow</text>
    $|<text x="\{w-24}" y="36" text-anchor="end" font-size="14" fill="#526979">Same points · same label sizes</text>
    $|<path d="M24 56 H\{w-24}" stroke="#dce5eb"/>
    $|<text x="24" y="86" font-size="18" font-weight="600">Fixed right</text>
    $|<text x="\{pw+24}" y="86" text-anchor="end" font-size="18">\{right.placed.length()} / \{n}</text>
    $|<text x="\{offset}" y="86" font-size="18" font-weight="600">Eight anchors + repair</text>
    $|<text x="\{w-24}" y="86" text-anchor="end" fill="#087c71" font-size="18" font-weight="700">\{repair.placed.length()} / \{n}</text>
    $|</g>
    $|<g transform="translate(\{24+shift} 102)">\{layer(scene,right)}</g>
    $|<g transform="translate(\{offset+shift} 102)">\{layer(scene,repair)}</g>
    $|<g transform="translate(24 \{h-28})" font-size="14" fill="#526979">
    $|<circle r="4" fill="#087c71"/><text x="12" y="5">Visible</text>
    $|<circle cx="100" r="4" stroke="#bc542d" fill="none" stroke-width="2"/><text x="112" y="5">Hidden</text>
    $|<rect x="198" y="-6" width="16" height="12" rx="2" fill="#dce5eb"/><text x="222" y="5">Reserved area</text>
    $|</g></svg>
  )
}
