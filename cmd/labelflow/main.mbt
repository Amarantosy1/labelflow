///|
let usage = "Usage: labelflow FILE|- [--strategy right|greedy|repair]"

///|
priv struct Options {
  file : String
  strategy : @flow.Strategy
}

///|
fn options(args : ArrayView[String]) -> Options raise {
  guard args is [file, .. flags] else { fail(usage) }
  let strategy : @flow.Strategy = match flags {
    [] | ["--strategy", "repair"] => Repair
    ["--strategy", "right"] => Right
    ["--strategy", "greedy"] => Greedy
    _ => fail(usage)
  }
  { file, strategy, }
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
  let plan = scene.layout(strategy=opts.strategy)
  let errors = scene.verify(plan, strategy=opts.strategy)
  guard errors.is_empty() else { fail(errors.join("; ")) }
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
