import Basalt.Fuzz.Measure
import Basalt.Fuzz.Runner
import Basalt.IO.Backend
import EtnaLean.STLC.Spec
import BasaltStlc.Props
/-!
# The `basalt_fuzz` executable

    basalt_fuzz [--backend=fuzz|io-cov|measure|…] <generator>/<property> [Basalt and libFuzzer flags]

Each of `BasaltStlc.strategies`' generators with each property of `STLC.Spec.props`, as
`etna_basalt` runs them in-process. Built by Basalt's `fuzz-run/build.sh`, never by `lake build`,
since it links libFuzzer; `etna_basalt` runs it for the `<generator><Mode>` strategies
(`BasaltStlc.Modes`).
-/

open Basalt.Fuzz Basalt.PBT BasaltStlc

def properties : List (String × Property) :=
  strategies.flatMap fun st => (tests st.gen STLC.Spec.props).map fun (n, p) => (s!"{st.name}/{n}", p)

def main (args : List String) : IO Unit := do
  let (fuzz, others) := (registered_backends% : List Backend).partition (·.name == fuzzBackend.name)
  dispatch "basalt_fuzz" properties args (fuzz ++ others)
