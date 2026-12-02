---
title: "Compound Assignment Operators in Mini"
subtitle: "Design and implementation report: +=, -= and *="
---

# 1. Purpose

This change adds three compound assignment operators to Mini: `+=`, `-=` and `*=`. Each one updates a variable using its own current value, so `total += i;` means `total = total + i;`. Without them the variable name must be written twice, which is repetitive and easy to get wrong, especially in `for` loop updates such as `i = i + 1`.

The goal was to use as little new code and as few files as possible, and to reuse the compiler's existing abstractions. The change touches four files and adds 31 lines. The resolver, lowering pass, code generator and runtime are unchanged.

# 2. Background

`minic` works in phases: the **lexer** produces tokens, the **parser** builds an abstract syntax tree (AST), **lowering** rewrites `for` loops as `while` loops, the **resolver** links each variable use to its declaration, and the **code generator** emits C++ that calls runtime helpers.

The AST could already represent `x = x + e` with an `AssignmentStatement`, a `BinaryExpression` (with `Add`, `Subtract` or `Multiply`) and a `VariableExpression`. Every later phase already handles these nodes. The whole design rests on this fact.

# 3. Design

## 3.1 Core idea: desugaring

A compound assignment is *syntactic sugar*: a shorter spelling of something the language can already express. The standard technique is *desugaring*: when the parser sees the short form, it builds the AST for the long form. `x += e` becomes:

```text
(assign x (binary + (variable x) e))
```

Later phases cannot tell which spelling was used, so they need no changes.

## 3.2 Design choices

**1. Desugar in the parser rather than add an AST node.** A new `CompoundAssignmentStatement` node would have needed changes to `ast.hpp`, `ast.cpp`, `resolver.cpp`, `lower.cpp` and `codegen.cpp`, duplicating the existing assignment logic. Desugaring keeps all the new logic in one function.

**2. Add real lexer tokens.** A one-file version was possible, where the parser treats a `PLUS` token followed by an `EQUAL` token as `+=`. I rejected it. The lexer drops whitespace, so `x + = 1` would wrongly be accepted unless the parser also checked that the two tokens are adjacent. The `minic tokens` output would also show two tokens for one operator. Proper tokens (`PLUS_EQUAL`, `MINUS_EQUAL`, `STAR_EQUAL`) avoid both problems.

**3. Reuse the lexer's `match('=')` idiom.** The lexer already recognises `!=`, `==`, `<=` and `>=` by calling `match('=')` after the first character. The new operators use the same one-line pattern.

**4. Follow existing naming and ordering.** Each new token kind sits beside its base operator in the enum (`PlusEqual` after `Plus`), mirroring `BangEqual` after `Bang`. Display names follow the `UPPER_SNAKE` convention.

**5. Update `token.cpp`.** Without the new cases, `minic tokens` would print `UNKNOWN` and the build would emit a `-Wswitch` warning. Six lines keep the build warning-free.

**6. Put the logic in `assignmentWithoutSemicolon()`.** Both assignment statements and `for` loop updates go through this function, so `for (...; i += 1)` works with no extra code.

**7. Allow any expression on the right-hand side.** The request said `variable += number`, but restricting the right-hand side to literals would take *extra* code and reduce usefulness. So `x += y * 2` is valid too.

**8. Keep the right-hand side as one subtree.** The parsed right-hand side becomes the right child of the new binary node, so `x *= 1 + 2` means `x = x * (1 + 2)`, as in C, Java and Python. Rewriting the tokens as text would get this wrong.

**9. Give the generated variable node a real source location.** The made-up `VariableExpression` for "current value of `x`" uses the span of the target name, so errors point at real source text.

**10. Record the operator with `std::optional<BinaryOperator>`.** An empty optional means plain `=`. This reuses the existing enum instead of needing a sentinel value or a new type.

**11. Leave out `/=`.** Division is outside this stage of the course and `BinaryOperator` has no `Divide` member.

**12. Add no files to `inputs/` or `checks/`.** The course checker relies on fixed file hashes, so I tested with separate scratch programs.

# 4. Implementation

## 4.1 Tokens (`token.hpp`, `token.cpp`)

```cpp
  Plus,
  PlusEqual,
  Minus,
  MinusEqual,
  Star,
  StarEqual,
```

## 4.2 Lexer (`lexer.cpp`)

```cpp
case '+':
  addToken(match('=') ? TokenKind::PlusEqual : TokenKind::Plus);
  return;
case '-':
  addToken(match('=') ? TokenKind::MinusEqual : TokenKind::Minus);
  return;
case '*':
  addToken(match('=') ? TokenKind::StarEqual : TokenKind::Star);
  return;
```

## 4.3 Parser (`parser.cpp`)

The statement dispatcher now recognises any of the four assignment operators after an identifier:

```cpp
if (check(TokenKind::Identifier) &&
    (checkNext(TokenKind::Equal) || checkNext(TokenKind::PlusEqual) ||
     checkNext(TokenKind::MinusEqual) || checkNext(TokenKind::StarEqual))) {
  return assignmentStatement();
}
```

Desugaring happens in `assignmentWithoutSemicolon()`, using the existing `binaryExpression()` helper:

```cpp
std::optional<BinaryOperator> compound;
if (match(TokenKind::PlusEqual)) {
  compound = BinaryOperator::Add;
} else if (match(TokenKind::MinusEqual)) {
  compound = BinaryOperator::Subtract;
} else if (match(TokenKind::StarEqual)) {
  compound = BinaryOperator::Multiply;
} else {
  consume(TokenKind::Equal, "expected '=' after assignment target");
}
auto value = expression();
if (compound) {
  // Desugar `x op= e` into `x = x op e`.
  value = binaryExpression(
      Expression{name.span, VariableExpression{name.lexeme, std::nullopt}},
      *compound, std::move(value));
}
```

## 4.4 Generated code (generator unchanged)

For `a += 2;`, the unchanged generator emits exactly the C++ it would emit for `a = a + 2;`:

```cpp
const mini::Value mini_temp_1 = mini_variable_0;
const mini::Value mini_temp_2 = mini::Value{2.0};
const mini::Value mini_temp_3 = mini::addValues(mini_temp_1, mini_temp_2);
mini_variable_0 = mini_temp_3;
```

# 5. Effect on language behaviour

**New statements.** `x += e;`, `x -= e;` and `x *= e;` are valid wherever an assignment is, including `for` loop updates. Each is exactly equivalent to its long form.

**Inherited behaviour.** Because the result is an ordinary assignment, an undeclared target gives the normal `unknown variable` error, and type errors come from the existing runtime helpers (for example `left operand of '*' must be number`). The variable is read before the right-hand side is evaluated, following Mini's left-to-right rule. A function call on the right cannot change the target first, because Mini functions cannot reach a caller's local variables.

**No regressions.** Before this change, a `+`, `-` or `*` directly followed by `=` could never appear in a valid program, because `=` cannot start an expression. So no existing program changes meaning. All 14 course checks still pass, with no build warnings.

**Debug output.** `minic tokens` shows the new token names. `minic ast` shows the long form, `(assign a (binary + (variable a) (number 2)))`, because desugaring happens during parsing.

**Still rejected.** `x + = 1` (with a space) and `var x += 1;` are both errors.

# 6. Verification

| Test | Expected | Result |
|---|---|---|
| `x = 10`, then `+= 5`, `-= 3`, `*= 2` | 15, 12, 24 | Pass |
| `x *= 1 + 2` | 72 | Pass |
| `x -= -4` | 76 | Pass |
| `for` loop with `i += 1`, `total += i` | 6 | Pass |
| `y += 1`, `y` undeclared | resolve error | Pass |
| `s *= 2`, `s` a string | runtime error | Pass |
| `a + = 2` | parse error | Pass |
| Course checker (solution mode) | 14/14 | Pass |

# Appendix: Evidence of the feature running

The two test programs are in `w09/`. Each is shown with its output from the compiler before and after the change.

**Accepted:** `w09/w09_compound.mini`

```text
fun main() {
  var score = 10;
  score += 5;
  print score;
  score -= 3;
  print score;
  score *= 1 + 1;
  print score;
  var total = 0;
  for (var i = 1; i < 5; i += 1) { total += i * i; }
  print total;
}
```

```text
$ minic run w09/w09_compound.mini        (before the change)
w09/w09_compound.mini:3:10: parse: expected expression
exit 1

$ minic run w09/w09_compound.mini        (after the change)
15
12
24
30
exit 0
```

**Rejected on purpose:** `w09/w09_compound_undeclared.mini`

```text
fun main() {
  total += 1;
  print total;
}
```

```text
$ minic check w09/w09_compound_undeclared.mini        (before the change)
w09/w09_compound_undeclared.mini:2:10: parse: expected expression
exit 1

$ minic check w09/w09_compound_undeclared.mini        (after the change)
w09/w09_compound_undeclared.mini:2:3: resolve: unknown variable 'total'
exit 1
```

After the change, the error moves from the parser to the resolver and points at the variable name. This shows that the desugared assignment gets the existing resolver check.
