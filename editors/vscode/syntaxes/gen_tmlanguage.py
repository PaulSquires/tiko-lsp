"""Generates tiko.tmLanguage.json beside this file:  python gen_tmlanguage.py

The word lists are read from the Zed highlights query, so the two editors
colour the same words: the `#match?` keyword list and the built-in type list.
Re-run it whenever that list changes.
"""
import io
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
HL = os.path.join(HERE, '..', '..', 'zed', 'languages', 'tiko', 'highlights.scm')
OUT = os.path.join(HERE, 'tiko.tmLanguage.json')

hl = io.open(HL, encoding='utf-8').read()
lists = re.findall(r'"\^\(\?i\)\(([^"]*)\)\$"', hl)
assert len(lists) == 3, len(lists)
reserved = lists[0].split('|')
builtin_types = lists[1].split('|')
# The predeclared constants -- `nullptr` -- the third list, coloured as a language constant.
constants = lists[2].split('|')

# Structural words: the ones the grammar knows because they open or close blocks.
structural = ('sub function property constructor destructor operator declare type union enum '
              'namespace extern scope with asm if then else elseif endif select case is for to '
              'step next while wend do loop until exit continue end as of extends field explicit '
              'once private public protected static shared const virtual abstract byref byval '
              'return goto gosub class interface inherits implements partial').split()

control = set('if then else elseif endif select case for to step next while wend do loop until '
              'exit continue end return goto gosub'.split())
modifiers = set('private public protected static shared const virtual abstract byref byval '
                'explicit extends'.split())

def alt(words):
    # longest first, so `andalso` is tried before `and`
    return '|'.join(sorted(set(words), key=lambda w: (-len(w), w)))

# `match` (tiko-lang, RFC-0001-match) is contextual, not reserved: it opens a match only when
# a subject follows it -- not `match = 3`, `match += 1`, `match( 21 )`, `match:`, `dim match as
# long`, `dim as long match`. MATCH_SUBJ is "whitespace, then a subject": anything but an
# assignment, `as`, a comment, a separator or the end of the line.
MATCH_SUBJ = r"(?=\s+(?![-+*/\\^&]?=|as(?![\w$%&!#])|[',):])\S)"
# Where a value-form match may start: after `=`, `(`, `,` or `return` / `print` / `then`.
# One fixed-width lookbehind per word, so the pattern stays portable (Oniguruma and Python).
MATCH_VALUE_AT = (r'(?:(?<=[=(,])|(?<=(?<![\w.])return)|(?<=(?<![\w.])print)'
                  r'|(?<=(?<![\w.])then))\s*')

# `derive equal, order, hash, text, fields` (tiko-lang RFC 0019; `fields` RFC 0020), a TYPE or
# CLASS body line: `derive` is no reserved word -- `derive as int32` is a field -- so it and
# its words are keywords only at a line's start with one of the five words after it.
# Up to five, each its own capture.
DERIVE_WORD = r'(equal|order|hash|text|fields)(?![\w$%&!#])'
DERIVE_LINE = r'(?i)^\s*(derive)\s+' + DERIVE_WORD + (r'(?:\s*,\s*' + DERIVE_WORD + ')?') * 4

# tiko-lang's async/await (design 0022). `async` is a keyword only directly before `sub` or
# `function` -- `private async sub`, `declare async function`, `= async function[ k ]( )` --
# and a name everywhere else: `dim as integer async`, `async.Run( t )`, `async = 1`.
# tiko-lang's generators (design 0022 P2): `generator` is a keyword only directly before a
# procedure word -- `generator function`, `declare generator function`, `= generator function[
# k ]( )`, and `generator sub`, which the compiler parses to refuse (TKO1403). `async generator
# function` (refused, TKO1409) keeps `async` a keyword too.
PROC_WORD = r'(?:sub|function|property|constructor|destructor|operator)(?![\w$%&!#])'
GENERATOR_KW = r'(?i)(?<![\w.])(generator)(?=\s+' + PROC_WORD + ')'
ASYNC_KW = (r'(?i)(?<![\w.])(async)(?=\s+(?:(?:sub|function)(?![\w$%&!#])|generator\s+'
            + PROC_WORD + '))')
# `await` is a keyword only inside an async body, which a line-by-line grammar cannot see.
# There it always has an operand, and outside one `await x` is no statement, so a NAME after
# it decides, as `match` and the tree-sitter query do: `await F( )`, `await async.Delay( 9 )`
# -- not `await = 1`, `dim await as long`, `x = await + 1`, `x = await mod 2`.
# `in` too: `for each await in xs` walks a variable named await (design 0022 P7).
AWAIT_KW = (r'(?i)(?<![\w.])(await)(?=\s+(?!(?:as|is|in|mod|and|or|xor|not|shl|shr|andalso'
            r'|orelse|eqv|imp)(?![\w$%&!#]))[A-Za-z_])')
# `for each await v in s` (design 0022 P7): `each` and `await` before `(` (a name list, refused
# TKO1412) or a name other than `in`. A plain `for each v in xs` is left as it was.
EACH_AWAIT = (r'(?i)(?<![\w.])(for)\s+(each)\s+(await)(?=\s*\(|\s+(?!in(?![\w$%&!#]))[A-Za-z_])')
# `yield` the same, inside a generator body; its operand may also be a literal -- `yield "a"`,
# `yield 3` -- which outside one is no statement either.
YIELD_KW = (r'(?i)(?<![\w.])(yield)(?=\s+(?:(?!(?:as|is|mod|and|or|xor|not|shl|shr|andalso'
            r'|orelse|eqv|imp)(?![\w$%&!#]))[A-Za-z_]|["0-9]))')

kw_control = alt(w for w in structural if w in control)
kw_modifier = alt(modifiers)
kw_decl = alt(w for w in structural if w not in control and w not in modifiers)
other = alt(w for w in reserved if w not in set(structural) and w not in set(builtin_types))
types = alt(builtin_types)

g = {
    "$schema": "https://raw.githubusercontent.com/martinring/tmlanguage/master/tmlanguage.json",
    "name": "tiko",
    "scopeName": "source.tiko",
    "comment": "Generated by gen_tmlanguage.py from the Zed highlights query. tiko is "
               "case-insensitive, so every word pattern is (?i). The server's semantic "
               "tokens refine this once it is running.",
    "patterns": [
        {"include": "#comments"},
        {"include": "#preprocessor"},
        {"include": "#strings"},
        {"include": "#numbers"},
        {"include": "#declarations"},
        {"include": "#keywords"},
        {"include": "#calls"},
        {"include": "#operators"},
    ],
    "repository": {
        "comments": {
            "patterns": [
                {"name": "comment.block.tiko", "begin": "/'", "end": "'/",
                 "patterns": [{"include": "#comments"}]},
                {"name": "comment.line.apostrophe.tiko", "match": "'.*$"},
                {"name": "comment.line.rem.tiko", "match": r"(?i)(?<![\w.])rem(?=\s|$).*$"},
            ]
        },
        "preprocessor": {
            "patterns": [
                {"match": r'(?i)^\s*(#\s*(?:include|import))\b(\s+once\b)?\s*("[^"]*")?',
                 "captures": {"1": {"name": "keyword.control.directive.tiko"},
                              "2": {"name": "keyword.control.directive.tiko"},
                              "3": {"name": "string.quoted.double.include.tiko"}}},
                {"match": r'(?i)^\s*(#\s*(?:define|macro))\s+([A-Za-z_][A-Za-z0-9_]*)',
                 "captures": {"1": {"name": "keyword.control.directive.tiko"},
                              "2": {"name": "entity.name.function.preprocessor.tiko"}}},
                {"name": "keyword.control.directive.tiko",
                 "match": r'(?i)^\s*#\s*[A-Za-z_]+'},
            ]
        },
        "strings": {
            "patterns": [
                # tiko-lang's interpolated strings (RFC-0002-interpolation): $"..." and
                # !$"...", each {...} a hole whose expression is code; {{ and }} are braces.
                {"name": "string.quoted.double.interpolated.tiko", "begin": '!\\$"', "end": '"(?!")',
                 "patterns": [{"name": "constant.character.escape.tiko", "match": r'\{\{|\}\}|\\[^{}]|""'},
                              {"include": "#interpolation"}]},
                {"name": "string.quoted.double.interpolated.tiko", "begin": '\\$"', "end": '"(?!")',
                 "patterns": [{"name": "constant.character.escape.tiko", "match": r'\{\{|\}\}|""'},
                              {"include": "#interpolation"}]},
                {"name": "string.quoted.double.escaped.tiko", "begin": '!"', "end": '"(?!")',
                 "patterns": [{"name": "constant.character.escape.tiko", "match": r'\\.|""'}]},
                {"name": "string.quoted.double.tiko", "begin": '"', "end": '"(?!")',
                 "patterns": [{"name": "constant.character.escape.tiko", "match": '""'}]},
            ]
        },
        "interpolation": {
            "name": "meta.interpolation.tiko", "contentName": "source.tiko",
            "begin": r'\{', "end": r'\}',
            "beginCaptures": {"0": {"name": "punctuation.section.interpolation.begin.tiko"}},
            "endCaptures": {"0": {"name": "punctuation.section.interpolation.end.tiko"}},
            "patterns": [{"include": "#interpolation"}, {"include": "#numbers"}, {"include": "#keywords"},
                         {"include": "#calls"}, {"include": "#operators"}]
        },
        "numbers": {
            "patterns": [
                {"name": "constant.numeric.hex.tiko", "match": r'(?i)&h[0-9a-f]+[ul]*'},
                {"name": "constant.numeric.binary.tiko", "match": r'(?i)&b[01]+[ul]*'},
                {"name": "constant.numeric.octal.tiko", "match": r'(?i)&o?[0-7]+[ul]*'},
                {"name": "constant.numeric.decimal.tiko",
                 "match": r'(?i)(?<![\w.])\d+(\.\d*)?(e[+-]?\d+)?[!#%&ful]*\b'},
                {"name": "constant.language.boolean.tiko", "match": r'(?i)\b(true|false)\b'},
                {"name": "constant.language.null.tiko",
                 "match": r'(?i)(?<![\w.])(' + alt(constants) + r')(?![\w$%&!#])'},
            ]
        },
        "declarations": {
            "patterns": [
                {"match": r'(?i)\b(sub|function|property|constructor|destructor|operator)\s+([A-Za-z_][A-Za-z0-9_]*(?:\.[A-Za-z_][A-Za-z0-9_]*)*)',
                 "captures": {"1": {"name": "storage.type.function.tiko"},
                              "2": {"name": "entity.name.function.tiko"}}},
                {"match": r'(?i)^\s*(type|union|enum|class|interface)\s+([A-Za-z_][A-Za-z0-9_]*)',
                 "captures": {"1": {"name": "storage.type.tiko"},
                              "2": {"name": "entity.name.type.tiko"}}},
                {"match": r'(?i)\b(namespace)\s+([A-Za-z_][A-Za-z0-9_.]*)',
                 "captures": {"1": {"name": "storage.type.namespace.tiko"},
                              "2": {"name": "entity.name.namespace.tiko"}}},
            ]
        },
        "keywords": {
            "patterns": [
                # `select channel` (std/tasks): `channel` is no keyword elsewhere -- `ch as
                # Channel( of T )` -- so it is coloured only as the select's second word.
                {"match": r'(?i)(?<![\w.])(select)\s+(channel)(?![\w$%&!#])',
                 "captures": {"1": {"name": "keyword.control.tiko"},
                              "2": {"name": "keyword.control.tiko"}}},
                # `match` (RFC-0001-match), contextual: only where it opens a match -- at a
                # statement's start or where a value goes, with a subject after it -- and
                # `end match` as one closer. MATCH_SUBJ above says what a subject is.
                {"match": r'(?i)^\s*(match)' + MATCH_SUBJ,
                 "captures": {"1": {"name": "keyword.control.tiko"}}},
                {"match": r'(?i)' + MATCH_VALUE_AT + r'(match)' + MATCH_SUBJ,
                 "captures": {"1": {"name": "keyword.control.tiko"}}},
                {"match": r'(?i)(?<![\w.])(end)\s+(match)(?![\w$%&!#])',
                 "captures": {"1": {"name": "keyword.control.tiko"},
                              "2": {"name": "keyword.control.tiko"}}},
                # `starts "pre" rest`, a match pattern: after `case`, or at the start of a
                # value arm (a line with `=>` in it). Elsewhere `starts` is a name.
                {"match": r"(?i)(?<![\w.])(case)\s+(starts)(?=\s+[^\s=,:'<>])",
                 "captures": {"1": {"name": "keyword.control.tiko"},
                              "2": {"name": "keyword.control.tiko"}}},
                {"match": r"(?i)^\s*(starts)(?=\s+[^\s=,:'<>].*=>)",
                 "captures": {"1": {"name": "keyword.control.tiko"}}},
                # `async` and `await` (design 0022): ASYNC_KW and AWAIT_KW above say when.
                {"match": ASYNC_KW, "captures": {"1": {"name": "storage.modifier.tiko"}}},
                {"match": EACH_AWAIT, "captures": {str(n): {"name": "keyword.control.tiko"} for n in (1, 2, 3)}},
                {"match": AWAIT_KW, "captures": {"1": {"name": "keyword.control.tiko"}}},
                # `generator` and `yield` (design 0022 P2): GENERATOR_KW and YIELD_KW say when.
                {"match": GENERATOR_KW, "captures": {"1": {"name": "storage.modifier.tiko"}}},
                {"match": YIELD_KW, "captures": {"1": {"name": "keyword.control.tiko"}}},
                # `derive equal, hash` (RFC 0019): DERIVE_LINE above says when.
                {"match": DERIVE_LINE,
                 "captures": {str(n): {"name": "keyword.other.tiko"} for n in range(1, 7)}},
                # A property's sections, `get` / `set` alone on their line and `end get` /
                # `end set`: neither word is reserved -- `set` names containers.Set -- so
                # only there.
                {"match": r"(?i)^\s*(get|set)\s*(?=$|')",
                 "captures": {"1": {"name": "keyword.other.tiko"}}},
                {"match": r'(?i)(?<![\w.])(end)\s+(get|set)(?![\w$%&!#])',
                 "captures": {"1": {"name": "keyword.control.tiko"},
                              "2": {"name": "keyword.other.tiko"}}},
                {"name": "keyword.control.tiko", "match": r'(?i)(?<![\w.])(' + kw_control + r')(?![\w$%&!#])'},
                {"name": "storage.modifier.tiko", "match": r'(?i)(?<![\w.])(' + kw_modifier + r')(?![\w$%&!#])'},
                # tiko-lang's array slice, span( of T ): a type only before its `( of` list, so a
                # variable called span stays a name (docs/tiko-slices RFC-0003).
                {"name": "storage.type.tiko", "match": r'(?i)(?<![\w.])span(?=\s*\(\s*of(?![\w$%&!#]))'},
                {"name": "storage.type.tiko", "match": r'(?i)(?<![\w.])(' + types + r')(?![\w$%&!#])'},
                {"name": "keyword.other.tiko", "match": r'(?i)(?<![\w.])(' + kw_decl + r')(?![\w$%&!#])'},
                {"name": "support.function.builtin.tiko", "match": r'(?i)(?<![\w.])(' + other + r')(?![\w$%&!#])'},
            ]
        },
        "calls": {
            "patterns": [
                {"match": r'([A-Za-z_][A-Za-z0-9_]*)\s*(?=\()',
                 "captures": {"1": {"name": "entity.name.function.call.tiko"}}},
            ]
        },
        "operators": {
            "patterns": [
                {"name": "keyword.operator.tiko", "match": r'(?i)->|[-+*/\\^&=<>@]|\b(mod|and|or|xor|not|shl|shr|andalso|orelse|eqv|imp)\b'},
            ]
        },
    },
}

# The contextual words, checked here with Python's re (the patterns use nothing Oniguruma
# reads differently): each line's keyword spans, as (start, word).
def spans(pattern, line):
    return [(m.start(1), m.group(1)) for m in re.finditer(pattern, line)]
for pat, line, want in [
    (ASYNC_KW, 'async function Fetch( ) as long', [(0, 'async')]),
    (ASYNC_KW, '    private async sub Tick( )', [(12, 'async')]),
    (ASYNC_KW, '    declare async function M( ) as long', [(12, 'async')]),
    (ASYNC_KW, 'var f = async function[ byval k ]( ) as long', [(8, 'async')]),
    (ASYNC_KW, 'ASYNC SUB Go( )', [(0, 'ASYNC')]),
    (ASYNC_KW, 'dim as integer async = 1', []),
    (ASYNC_KW, 'async.Run( Main( ) ) : async = async + 1', []),
    (ASYNC_KW, 'async subtotal', []),
    (AWAIT_KW, '    dim as int32 n = await Count( ) + await async.Yield( )', [(21, 'await'), (38, 'await')]),
    (AWAIT_KW, '    await async.Delay( 100 )', [(4, 'await')]),
    (AWAIT_KW, 'dim as long await = 2 : await = await * 2', []),
    (AWAIT_KW, 'dim await as long, x = await mod 2', []),
    (AWAIT_KW, 'x.await F', []),
    (ASYNC_KW, 'async generator function S( ) as long', [(0, 'async')]),
    (ASYNC_KW, 'async generatorx function S( )', []),
    (GENERATOR_KW, 'generator function Count( byval n as int32 ) as int32', [(0, 'generator')]),
    (GENERATOR_KW, 'private generator function Words( ) as ustring', [(8, 'generator')]),
    (GENERATOR_KW, '    declare generator function Items( ) as int32', [(12, 'generator')]),
    (GENERATOR_KW, '    var g = generator function[ byval n ]( byval k as int32 ) as int32', [(12, 'generator')]),
    (GENERATOR_KW, 'async generator function S( ) : GENERATOR SUB T( )', [(6, 'generator'), (32, 'GENERATOR')]),
    (GENERATOR_KW, '    declare generator constructor( )', [(12, 'generator')]),
    (GENERATOR_KW, 'dim as integer generator = 2 : generator = generator + 1', []),
    (GENERATOR_KW, 'x.generator function, generator functions', []),
    (YIELD_KW, '        yield this.n + i', [(8, 'yield')]),
    (YIELD_KW, '    yield "a" : yield 3 : yield k', [(4, 'yield'), (16, 'yield'), (26, 'yield')]),
    (YIELD_KW, 'dim as int32 yield = 2 : yield = yield * 2', []),
    (YIELD_KW, 'dim yield as long, x = yield mod 2, y = x.yield z', []),
    (EACH_AWAIT, '    for each await t as int32 in Ticks( 3 )', [(4, 'for')]),
    (EACH_AWAIT, 'FOR EACH AWAIT ( a, b ) in pairs : for each await(x) in s', [(0, 'FOR'), (35, 'for')]),
    (EACH_AWAIT, 'for each await in xs : for each d in items : for each await index in s', [(45, 'for')]),
    (AWAIT_KW, 'for each await in xs', []),
]:
    got = spans(pat, line)
    assert got == want, (line, got, want)

io.open(OUT, 'w', encoding='utf-8', newline='\n').write(json.dumps(g, indent=2) + '\n')
print('wrote', OUT, '-', len(reserved), 'reserved words,', len(builtin_types), 'built-in types')
