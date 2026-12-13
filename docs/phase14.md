# Phase 14 — sum types in the editor

tiko-lang REPORT-0.2.1 H3 completed sum types: an `enum` whose members carry fields. Until now
the editor saw such an enum as one member per line, with the parenthesised fields as its detail
text. Its fields weren't symbols, and the compiler's scan put the variants' constructors at the
`enum` line. This phase is the server's side. The compiler's side, contract v7, is in tiko-lang
(`7add6ad77`).

## Delivered

| | Where |
| --- | --- |
| several members to a line (`Empty, Disk( r as float64 )`); a variant's fields as field symbols under it; the enum flagged as a sum | `AddEnumMembers_`, `src/analysis/parser.tiko` |
| a sum's hover lists its variants, payloads included (`*sum type*`); a variant's hover shows its fields (`*variant*`) | `SymbolHoverMarkdown`, `src/analysis/symbols.tiko` |
| `case ` under `match s` offers the variants of `s`'s type, and `else`; a `select case` arm is unchanged | `MatchArm_`, `KeepVariants`, `src/analysis/completion.tiko`, `handlers/completion.tiko` |
| contract v7: the linked-in archive must speak it; kinds 14 (sum) and 15 (variant) | `src/analysis/frontend.tiko` |

Go to definition was already right. A use such as `Disk( 2.5 )` resolves to the variant's member
symbol. The compiler now places the generated constructor there too (the `__tko_at` marker in
tiko-lang's `sumdecl.tiko`), so references and rename land on the variant as well.

A line of a sum that declares no member is skipped. Such a line starts with a keyword that isn't
followed by `(` or `=`, as in `implements IShape` or `declare function Area( ) as float64`. A
variant named by a keyword, such as `Circle( r as float64 )`, is still a member.

## Tests

- `tests/test_symbols.tiko`: extraction, the sum flag, both hovers, a use resolving to the
  variant.
- `tests/test_completion.tiko`: a match arm against a select arm.
- `tests/test_frontend.tiko`: v7 kinds and locations from the linked-in scan.

## Not done

- Match-arm completion reads a subject that is a name or a dotted chain of names. A call
  (`match Find( 3 )`) gets the ordinary list.
- A pattern's bindings (`case Disk( r )`) are locals as before. Their type, the field's, isn't
  shown.
- tree-sitter's grammar (`grammar/`) still reads one member per line.
