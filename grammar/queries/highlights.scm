; tiko-tree-sitter -- highlights
;
; TWO SOURCES OF COLOUR, and the split is deliberate.
;
;   * The grammar knows the STRUCTURAL words -- `sub`, `end sub`, `if`, `for`,
;     `namespace` -- because they delimit blocks, so they are matched here as
;     ordinary anonymous nodes.
;
;   * Every other reserved word -- `print`, `mod`, `sizeof`, `andalso`, the
;     two hundred of them -- is an `identifier` to the grammar and is coloured
;     by the `#match?` list at the bottom of this file. tiko is
;     CASE-INSENSITIVE, so the pattern carries both cases of every letter
;     class; `#match?` is a regex match, not a set lookup, which is why the
;     list is written as one alternation rather than two hundred patterns.
;
; Rules later in the file win, so the specific captures (a call, a type, a
; declaration name) come AFTER the blanket keyword match.

; --------------------------------------------------------------- literals

(comment) @comment
(string) @string
(number) @number
(operator) @operator

; An interpolated string's holes are code: the braces stand out, the spec is text.
(interpolation "{" @punctuation.special "}" @punctuation.special)
(format_spec) @string.special

[ "(" ")" "[" "]" "{" "}" ] @punctuation.bracket
[ "," "." ":" ] @punctuation.delimiter
"..." @punctuation.special

; ------------------------------------------------------- structural words

[
  "sub" "function" "property" "constructor" "destructor" "operator"
  "declare"
  "type" "union" "enum" "namespace" "extern" "scope" "with" "asm"
  "if" "then" "else" "elseif" "endif"
  "select" "case" "is" "match"
  "for" "next" "while" "wend" "do" "loop" "until"
  "exit" "continue" "end"
  "as" "of" "extends" "field" "nomove" "mustuse" "explicit" "once"
  "channel" "link"
  "class" "interface" "inherits" "implements" "partial" "derive"
  "async" "generator" "each" "await"
] @keyword

[
  "end sub" "end function" "end property" "end constructor"
  "end destructor" "end operator"
  "end type" "end union" "end enum" "end namespace" "end extern"
  "end scope" "end with" "end select" "end asm" "end if" "end while"
  "end class" "end interface" "end match"
] @keyword

; MATCH (tiko-lang RFC-0001-match). `match` and `end match` are tokens of their
; own, made only where the word opens a match (src/scanner.c). `starts` is a
; name to the grammar -- it is not reserved -- so it is coloured only inside an
; arm: before a string in a `case` arm, anywhere in a `=>` arm. The `=>` arm
; takes no anchor because one there costs ~3s of query analysis.
"=>" @operator
(case_clause
  (identifier) @keyword . (string)
  (#match? @keyword "^[sS][tT][aA][rR][tT][sS]$"))
(match_arm
  (identifier) @keyword
  (#match? @keyword "^[sS][tT][aA][rR][tT][sS]$"))

(end_statement) @keyword

; tiko's view-kind type, `type Lexer as view`: one token, `as view`.
(view_kind) @keyword

; A PROPERTY'S SECTIONS, `get` ... `end get` and `set` ... `end set`, need no
; grammar rule: the opener alone on its line is a bare identifier straight under
; the property, and the closer is `end <value>`. Neither word is reserved --
; `set` names std's containers.Set -- so only those two places are coloured. As
; parser nodes they cost +1.4 MB of parser.c (their tokens reach every body).
(procedure_definition
  kind: "property"
  (identifier) @keyword
  (#match? @keyword "^[sS][eE][tT]$"))
(end_with_value
  (identifier) @keyword
  (#match? @keyword "^[gGsS][eE][tT]$"))
(exit_statement) @keyword.control

[
  "private" "public" "protected" "static" "shared"
  "const" "virtual" "abstract" "byref" "byval"
] @keyword.modifier

(modifier) @keyword.modifier
(access_specifier) @keyword.modifier

; ------------------------------------------------------------ preprocessor

(preproc_directive) @keyword.directive
[ "#include" "#module" "#import" "#export" "#define" "#macro" "#endmacro" ] @keyword.directive
(preproc_include path: (string) @string.special.path)
(preproc_import path: (string) @string.special.path)
(preproc_import alias: (identifier) @module)
(preproc_module name: (string) @module)
(preproc_export name: (identifier) @constant.macro)
(preproc_define name: (identifier) @constant.macro)
(preproc_macro name: (identifier) @function.macro)
(macro_text) @none
(asm_text) @none
(open_text) @none

; ------------------------------------------------------------ declarations

(procedure_definition
  name: (qualified_name (identifier) @function))
(declare_statement
  name: (qualified_name (identifier) @function))

(type_definition name: (identifier) @type)
; A field or keyword inside `union_definition` costs ~50s of query analysis
; against this grammar (5,497 parse states); the named-child form takes 0.3s.
(union_definition (identifier) @type)
(enum_definition name: (identifier) @type)
(type_alias name: (identifier) @type)
; CLASS AND INTERFACE are matched through the named child, as union and enum
; are: no field or keyword inside either definition. A class's `extends` base
; is a direct identifier too, and is a type as well.
(class_definition (identifier) @type)
(interface_definition (identifier) @type)
(interface_method (qualified_name (identifier) @function))
(inherits_clause (qualified_name (identifier) @type))
(implements_clause (qualified_name (identifier) @type))
(derive_clause word: (identifier) @keyword)
(namespace_definition name: (qualified_name (identifier) @module))
(generic_parameters (identifier) @type.parameter)

(enum_member name: (identifier) @constant)
(variant_field name: (identifier) @variable.member)
(keyword_field name: (identifier) @variable.member)
(parameter name: (identifier) @variable.parameter)
(label name: (identifier) @label)
(for_statement variable: (identifier) @variable)

; ------------------------------------------------------------------- uses

; `Foo( ... )` -- a call, an array index or a cast. The grammar does not know
; which, and neither does any editor colour scheme; all three read as a call.
((identifier) @function.call . "(")

; ------------------------------------------------------- the word list
;
; Everything the grammar leaves as an identifier but the language reserves.
; Kept in the same order as the server's own table so the two can be diffed.

((identifier) @keyword
  (#match? @keyword
   "^(?i)(abs|abstract|access|acos|alias|and|andalso|any|append|as|asc|asin|atan2|atn|base|binary|boolean|byte|call|cast|cbool|cbyte|cdbl|cdecl|chr|cint|circle|class|clng|clngint|close|color|common|cos|cptr|cshort|csign|csng|cubyte|cuint|culng|culngint|cunsg|cushort|cva_arg|cva_copy|cva_end|cva_start|cvd|cvi|cvl|cvlongint|cvs|cvshort|data|defbyte|defdbl|defined|defint|deflng|deflongint|defshort|defsng|defstr|defubyte|defuint|defulng|defulongint|defushort|delete|dim|double|draw|dynamic|encoding|eqv|erase|err|error|exp|export|fix|frac|get|gosub|goto|iif|imagecreate|imp|implements|import|include|input|instr|instrrev|int|integer|lbound|lcase|len|let|lib|line|local|lock|log|long|longint|lprint|lset|ltrim|mid|mkd|mki|mkl|mklongint|mks|mkshort|mod|name|new|not|on|open|option|or|orelse|output|overload|paint|palette|pascal|peek|point|pointer|poke|preserve|preset|print|procptr|pset|ptr|put|random|read|redim|rem|restore|resume|return|rset|rtrim|sadd|screen|seek|sgn|shl|short|shr|sin|single|sizeof|spc|sqr|stdcall|step|str|string|strptr|swap|tab|tan|then|threadcall|to|trim|typeof|ubound|ubyte|ucase|uinteger|ulong|ulongint|unlock|unsigned|ushort|using|ustring|var|varptr|va_first|view|virtual|wchr|width|window|winput|write|wstr|wstring|xor|zstring|__fastcall|__thiscall)$"))

; The built-in TYPE names, coloured as types rather than as plain keywords.
((identifier) @type.builtin
  (#match? @type.builtin
   "^(?i)(any|boolean|byte|double|integer|long|longint|short|single|string|ustring|ubyte|uinteger|ulong|ulongint|ushort|wstring|zstring|ptr|pointer|int8|uint8|int16|uint16|int32|uint32|int64|uint64|int128|uint128|float32|float64|slice|uslice|wslice)$"))

; tiko-lang's array slice, span( of T ): a type only where its `( of` list follows
; it -- in a declaration the list is a generic_parameters node, in an expression
; (`span( of long )( p, n )`) the word `of` is the next name. A variable called
; span stays a name, which is why the word is not in the list above.
(_ (identifier) @type.builtin . (generic_parameters)
  (#match? @type.builtin "^(?i)span$"))
(_ (identifier) @type.builtin . (identifier) @_of
  (#match? @type.builtin "^(?i)span$")
  (#match? @_of "^(?i)of$"))

; tiko-lang's delegate type, `as delegate function( ... )` and `as delegate sub( ... )`: a
; keyword only directly before `sub` or `function` -- `dim as int32 delegate` is still a name.
(_ (identifier) @keyword . ["sub" "function"]
  (#match? @keyword "^(?i)delegate$"))

; tiko-lang's `discard f( x )`, a call whose must-use result is dropped on purpose: a keyword
; only directly before a name -- `discard = 3` and `x = discard( 1 )` are still names.
; tiko-lang's `await` (design 0022) the same way: `await F( )`, `await async.Delay( ms )`.
; The compiler takes it as the keyword only inside an async body, and there it always has
; an operand; outside one `await x` is no statement, so a name after it is enough here.
; `yield` (design 0022 P2) likewise, inside a generator body: `yield i`, `yield this.n + i`.
(_ (identifier) @keyword . (identifier)
  (#match? @keyword "^(?i)(discard|await|yield)$"))

; ...and directly in an async body, whatever follows -- `await ( t )`. A pattern cannot
; reach into nested blocks; the one above covers those.
(procedure_definition (modifier "async") (identifier) @keyword
  (#match? @keyword "^(?i)await$"))
(lambda "async" (identifier) @keyword
  (#match? @keyword "^(?i)await$"))
(procedure_definition (modifier "generator") (identifier) @keyword
  (#match? @keyword "^(?i)yield$"))
(lambda "generator" (identifier) @keyword
  (#match? @keyword "^(?i)yield$"))

; tiko-lang's predeclared constant, `const nullptr as any ptr = 0`. Not a
; keyword -- a program may declare its own, which the grammar cannot see --
; so it is matched here as the fixed-width type names above are.
((identifier) @constant.builtin
  (#match? @constant.builtin "^(?i)(nullptr)$"))
