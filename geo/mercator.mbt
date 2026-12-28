///|
#derive(Debug)
pub suberror InvalidCoordinate {
  InvalidCoordinate(String)
}

///|
/// Convert longitude and latitude in degrees to the normalized Web Mercator
/// square. X increases eastwards, Y southwards. Poles are clipped to the
/// tile boundary. Regional callers must handle antimeridian wrapping separately.
pub fn project(
  longitude : Double,
  latitude : Double,
) -> (Double, Double) raise InvalidCoordinate {
  guard longitude.is_finite() && longitude >= -180.0 && longitude <= 180.0 else {
    raise InvalidCoordinate("longitude must be finite and within -180..180")
  }
  guard latitude.is_finite() && latitude >= -90.0 && latitude <= 90.0 else {
    raise InvalidCoordinate("latitude must be finite and within -90..90")
  }
  let x = (longitude + 180.0) / 360.0
  let y = if latitude >= 85.0511287798066 {
    0.0
  } else if latitude <= -85.0511287798066 {
    1.0
  } else {
    let radians = latitude * @math.PI / 180.0
    (0.5 - @math.asinh(@math.tan(radians)) / (2.0 * @math.PI)).clamp(
      min=0.0,
      max=1.0,
    )
  }
  (x, y)
}
