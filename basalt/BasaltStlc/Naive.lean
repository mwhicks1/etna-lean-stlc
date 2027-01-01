import Basalt.Combinators
import EtnaLean.STLC.Base
/-!
# ETNA STLC: a naive Basalt term generator

The Basalt counterpart of the workload's Plausible `typeBased` strategy (derived `Arbitrary` for
`Typ` and `Expr`): every constructor uniformly, recursion bounded by a depth, variables drawn from
`0 … varRange` whatever the context, so most terms are ill-typed and the properties discard them.
It is the weak generator against which coverage guidance is measured.
-/

namespace BasaltStlc
open STLC Typ Expr

/-- A type of depth at most `d`: `TBool`, or an arrow of two smaller types. -/
def genTypNaive [Gen G] : Nat → G Typ
  | 0 => pure TBool
  | d + 1 => oneOf! [
      fun _ => pure TBool,
      fun _ => do return TFun (← genTypNaive d) (← genTypNaive d)]

/-- The range of a naive variable's index. -/
def varRange : Nat := 4

/-- A term of depth at most `d`, every constructor equally likely, untyped. -/
def genExprNaive [Gen G] : Nat → G Expr
  | 0 => oneOf! [
      fun _ => Var <$> chooseNat 0 varRange,
      fun _ => EBool <$> oneOf! [fun _ => pure true, fun _ => pure false]]
  | d + 1 => oneOf! [
      fun _ => Var <$> chooseNat 0 varRange,
      fun _ => EBool <$> oneOf! [fun _ => pure true, fun _ => pure false],
      fun _ => do return Abs (← genTypNaive d) (← genExprNaive d),
      fun _ => do return App (← genExprNaive d) (← genExprNaive d)]

end BasaltStlc
