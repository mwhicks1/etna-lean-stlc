import Basalt.Combinators
import BasaltStlc.Naive
/-!
# ETNA STLC: a well-scoped Basalt term generator

Between `BasaltStlc.Naive` and `genTypedSized`: closed terms, every variable bound, with types
left to chance.
-/

namespace BasaltStlc
open STLC Typ Expr

/-- `genExprScoped d n`: a term of depth at most `d` under `n` binders, well scoped: every de Bruijn
index is below the number of `Abs` enclosing it (below `n` at the top). The constructors are
`genExprNaive`'s, equally likely, except that `Var` is left out when no binder is in scope; each
`Abs`'s annotation is `genTypNaive`'s, so the term has a type only by chance. -/
def genExprScoped [Gen G] : Nat → Nat → G Expr
  | 0, 0 => EBool <$> oneOf! [fun _ => pure true, fun _ => pure false]
  | 0, n + 1 => oneOf! [
      fun _ => Var <$> chooseNat 0 n,
      fun _ => EBool <$> oneOf! [fun _ => pure true, fun _ => pure false]]
  | d + 1, 0 => oneOf! [
      fun _ => EBool <$> oneOf! [fun _ => pure true, fun _ => pure false],
      fun _ => do return Abs (← genTypNaive d) (← genExprScoped d 1),
      fun _ => do return App (← genExprScoped d 0) (← genExprScoped d 0)]
  | d + 1, n + 1 => oneOf! [
      fun _ => Var <$> chooseNat 0 n,
      fun _ => EBool <$> oneOf! [fun _ => pure true, fun _ => pure false],
      fun _ => do return Abs (← genTypNaive d) (← genExprScoped d (n + 2)),
      fun _ => do return App (← genExprScoped d (n + 1)) (← genExprScoped d (n + 1))]

end BasaltStlc
