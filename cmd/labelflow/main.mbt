///|
let usage = "Usage: labelflow FILE|- [--strategy right|greedy|repair] [--svg] | labelflow FILE|- --compare"

///|
priv struct Options {
  file : String
  svg : Bool
  compare : Bool
  strategy : @flow.Strategy
}

///|
fn options(args : ArrayView[String]) -> Options raise {
  guard args is [file, .. flags] else { fail(usage) }
  if flags is ["--compare"] {
    return { file, svg: false, compare: true, strategy: Repair, }
  }
  let (flags, svg) = match flags {
    [.. rest, "--svg"] => (rest, true)
    _ => (flags, false)
  }
  let strategy : @flow.Strategy = match flags {
    [] | ["--strategy", "repair"] => Repair
    ["--strategy", "right"] => Right
    ["--strategy", "greedy"] => Greedy
    _ => fail(usage)
  }
  { file, strategy, svg, compare: false, }
}

///|
async fn run(args : ArrayView[String]) -> Unit {
  if args is ["--help"] || args is ["-h"] {
    println(usage)
    return
  }
  let opts = options(args)
  let data = if opts.file == "-" {
    @stdio.stdin.text.read_all()
  } else {
    @fs.read_text(opts.file[:]) catch {
      e => fail("cannot read \{opts.file}: \{e}")
    }
  }
  let scene = @flow.Scene::parse(data[:])
  if opts.compare {
    println(@svg.compare(scene))
    return
  }
  if opts.svg {
    println(@svg.render(scene, strategy=opts.strategy))
    return
  }
  let plan = scene.checked_layout(strategy=opts.strategy)
  println(plan.report().stringify(indent=2))
}

///|
async fn main {
  run(@env.args()[1:]) catch {
    @flow.InvalidScene(message) => {
      @stdio.stderr.text.write_string("labelflow: \{message}\n")
      @env.exit(1)
    }
    err => {
      @stdio.stderr.text.write_string("labelflow: \{err}\n")
      @env.exit(1)
    }
  }
}
