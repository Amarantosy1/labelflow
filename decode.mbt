///|
/// Decode a scene with no duplicate object keys. Field errors include a path.
pub fn Scene::parse(input : StringView) -> Scene raise InvalidScene {
  let value = @json.parse(input, reject_duplicate_keys=true) catch {
    err => raise InvalidScene("invalid JSON: \{err}")
  }
  let scene : Scene = @json.from_json(value) catch {
    err => raise InvalidScene("invalid scene: \{err}")
  }
  scene.validate()
  scene
}
