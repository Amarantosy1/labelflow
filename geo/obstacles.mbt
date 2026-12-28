///|
/// Screen-space features in the same pixel coordinates as a layout scene.
/// Each area has an outer ring and optional holes. Rings close implicitly.
#derive(FromJson)
pub(all) struct Features {
  symbols : Array[(Double, Double)]
  lines : Array[Array[(Double, Double)]]
  areas : Array[Array[Array[(Double, Double)]]]
}

///|
priv struct Mask {
  width : Int32
  height : Int32
  rects : Array[@flow.Rect]
}

///|
fn Mask::add(
  self : Mask,
  left : Double,
  top : Double,
  right : Double,
  bottom : Double,
) -> Unit {
  let w = self.width.to_double()
  let h = self.height.to_double()
  let x = left.clamp(min=0.0, max=w).floor().to_int()
  let y = top.clamp(min=0.0, max=h).floor().to_int()
  let end_x = right.clamp(min=0.0, max=w).ceil().to_int()
  let end_y = bottom.clamp(min=0.0, max=h).ceil().to_int()
  if end_x > x && end_y > y {
    self.rects.push({ x, y, w: end_x - x, h: end_y - y, })
  }
}

///|
fn check_pixel(p : (Double, Double)) -> Unit raise InvalidCoordinate {
  guard p.0.abs() <= 1.0e16 && p.1.abs() <= 1.0e16 else {
    raise InvalidCoordinate("expected finite screen coordinates within ±1e16")
  }
}

///|
/// Enclose each short stretch separately, so a diagonal doesn't reserve
/// its entire bounding box. Clip the scan range before stepping.
fn Mask::stroke(
  self : Mask,
  a : (Double, Double),
  b : (Double, Double),
  pad : Double,
) -> Unit {
  let (x0, x1) = @cmp.minmax(a.0, b.0)
  let (y0, y1) = @cmp.minmax(a.1, b.1)
  if x1 + pad <= 0 ||
    y1 + pad <= 0 ||
    x0 - pad >= self.width.to_double() ||
    y0 - pad >= self.height.to_double() {
    return
  }
  if x1 - x0 <= 2 || y1 - y0 <= 2 {
    self.add(x0 - pad, y0 - pad, x1 + pad, y1 + pad)
    return
  }
  // Step along the longer axis. The other axis then varies by at most 2px.
  let horizontal = x1 - x0 >= y1 - y0
  let (u, v, end, limit) = if horizontal {
    (x0, if a.0 < b.0 { a.1 } else { b.1 }, x1, self.width)
  } else {
    (y0, if a.1 < b.1 { a.0 } else { b.0 }, y1, self.height)
  }
  let slope = if horizontal {
    (b.1 - a.1) / (b.0 - a.0)
  } else {
    (b.0 - a.0) / (b.1 - a.1)
  }
  let mut start = @cmp.maximum(u, -pad)
  let last = @cmp.minimum(end, limit.to_double() + pad)
  while start < last {
    let next = @cmp.minimum(start + 2, last)
    let (low, high) = @cmp.minmax(
      v + (start - u) * slope,
      v + (next - u) * slope,
    )
    if horizontal {
      self.add(start - pad, low - pad, next + pad, high + pad)
    } else {
      self.add(low - pad, start - pad, high + pad, next + pad)
    }
    start = next
  }
}

///|
/// Include coast pixels, then pair crossings on scanline centers using the
/// SVG even-odd rule. A half-open edge test counts shared vertices once.
fn Mask::fill(
  self : Mask,
  polygon : Array[Array[(Double, Double)]],
) -> Unit raise InvalidCoordinate {
  let rows : Map[Int32, Array[Double]] = Map([])
  for ring in polygon {
    guard ring.length() >= 3 else {
      raise InvalidCoordinate("expected at least three vertices per ring")
    }
    let mut a = ring[ring.length() - 1]
    check_pixel(a)
    for b in ring {
      check_pixel(b)
      self.stroke(a, b, 1.0)
      let (lo, hi) = @cmp.minmax(a.1, b.1)
      let h = self.height.to_double()
      let start = (lo - 0.5).clamp(min=0.0, max=h).ceil().to_int()
      let end = (hi - 0.5).clamp(min=0.0, max=h).ceil().to_int()
      for y in start..<end {
        let t = (y.to_double() + 0.5 - a.1) / (b.1 - a.1)
        rows.get_or_init(y, () => []).push(a.0 + t * (b.0 - a.0))
      }
      a = b
    }
  }
  for y, row in rows {
    row.sort()
    for i = 1; i < row.length(); i = i + 2 {
      self.add(row[i - 1], y.to_double(), row[i], (y + 1).to_double())
    }
  }
}

///|
/// Turn projected symbols, polylines and polygons into conservative, clipped
/// obstacles for Scene. Dimensions and padding are in logical pixels.
pub fn Features::obstacles(
  self : Features,
  width : Int32,
  height : Int32,
  symbol_radius~ : Double = 8.0,
  line_padding~ : Double = 1.5,
) -> Array[@flow.Rect] raise InvalidCoordinate {
  guard width > 0 &&
    width <= 10000000 &&
    height > 0 &&
    height <= 10000000 &&
    symbol_radius > 0 &&
    symbol_radius <= 10000 &&
    line_padding > 0 &&
    line_padding <= 10000 else {
    raise InvalidCoordinate("invalid viewport size or feature padding")
  }
  let mask : Mask = { width, height, rects: [], }
  for p in self.symbols {
    check_pixel(p)
    mask.add(
      p.0 - symbol_radius,
      p.1 - symbol_radius,
      p.0 + symbol_radius,
      p.1 + symbol_radius,
    )
  }
  for line in self.lines {
    guard line.length() >= 2 else {
      raise InvalidCoordinate("expected at least two vertices per line")
    }
    check_pixel(line[0])
    for i in 1..<line.length() {
      check_pixel(line[i])
      mask.stroke(line[i - 1], line[i], line_padding)
    }
  }
  for area in self.areas {
    mask.fill(area)
  }
  mask.rects
}
