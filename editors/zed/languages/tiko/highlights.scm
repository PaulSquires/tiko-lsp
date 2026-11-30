; Tiko -- highlights, for Zed.
;
; The same queries as the grammar's own, with the captures mapped onto the set
; Zed's themes actually colour: no `keyword.modifier`, no `type.parameter`, no
; `module` -- a capture a theme does not know is simply not painted, which is
; indistinguishable from a broken query.
;
; TWO SOURCES OF COLOUR. The grammar knows the STRUCTURAL words, because they
; delimit blocks. Every other reserved word -- `print`, `mod`, `sizeof`, the
; two hundred of them -- is an `identifier` to the parser and is coloured by
; the `#match?` list at the bottom of this file. Rules later in the file win,
; so the specific captures come after the blanket one.

(comment) @comment
(string) @string
(number) @number
(operator) @operator

[ "(" ")" "[" "]" "{" "}" ] @punctuation.bracket
[ "," "." ":" ] @punctuation.delimiter
"..." @punctuation.special

[
  "sub" "function" "property" "constructor" "destructor" "operator"
  "declare"
  "type" "union" "enum" "namespace" "extern" "scope" "with" "asm"
  "if" "then" "else" "elseif" "endif"
  "select" "case" "is" "match"
  "for" "next" "while" "wend" "do" "loop" "until"
  "exit" "continue" "end"
  "as" "of" "extends" "field" "nomove" "explicit" "once"
  "channel" "link"
  "class" "interface" "inherits" "implements" "partial" "derive"
  "private" "public" "protected" "static" "shared"
  "const" "virtual" "abstract" "byref" "byval"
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
(exit_statement) @keyword
(modifier) @keyword
(access_specifier) @keyword

(preproc_directive) @preproc
[ "#include" "#module" "#import" "#export" "#define" "#macro" "#endmacro" ] @preproc
(preproc_include path: (string) @string.special)
(preproc_import path: (string) @string.special)
(preproc_import alias: (identifier) @namespace)
(preproc_module name: (string) @namespace)
(preproc_export name: (identifier) @constant)
(preproc_define name: (identifier) @constant)
(preproc_macro name: (identifier) @function)

(procedure_definition name: (qualified_name (identifier) @function))
(declare_statement    name: (qualified_name (identifier) @function))
(lambda kind: _ @keyword)

(type_definition  name: (identifier) @type)
; UNION, TOO: a field or keyword inside `union_definition` costs ~50s of
; query analysis against this grammar (5,497 parse states), and Zed starts
; the language server only after every query has compiled. Match the name
; through the named child; it compiles in 0.3s.
(union_definition (identifier) @type)
; ZED WILL NOT TAKE A FIELD OR A KEYWORD INSIDE `enum_definition`, and it
; says nothing when it refuses: the language never attaches, so the file
; loses its highlighting AND its language server together, with no line in
; the log. A NAMED child is accepted, and an enum's members are
; `enum_member` nodes, so this matches the name and nothing else.
(enum_definition (identifier) @type)
(type_alias       name: (identifier) @type)
; CLASS AND INTERFACE are matched through the named child, as union and enum
; are: no field or keyword inside either definition. A class's `extends` base
; is a direct identifier too, and is a type as well.
(class_definition (identifier) @type)
(interface_definition (identifier) @type)
(interface_method (qualified_name (identifier) @function))
(inherits_clause (qualified_name (identifier) @type))
(implements_clause (qualified_name (identifier) @type))
(derive_clause word: (identifier) @keyword)
(namespace_definition name: (qualified_name (identifier) @type))
(generic_parameters (identifier) @type)

(enum_member name: (identifier) @constant)
(bitfield    name: (identifier) @property)
(keyword_field name: (identifier) @property)
(parameter   name: (identifier) @variable)
(label       name: (identifier) @label)
(for_statement variable: (identifier) @variable)
(member_access (identifier) @property)

; `Foo( ... )` -- a call, an array index or a cast. The grammar does not know
; which, and neither does any colour scheme; all three read as a call.
((identifier) @function . "(")

; Everything the grammar leaves as an identifier but the language reserves.
((identifier) @keyword
  (#match? @keyword
   "^(?i)(abs|abstract|access|acos|alias|and|andalso|any|append|as|asc|asin|atan2|atn|base|binary|boolean|byte|call|cast|cbool|cbyte|cdbl|cdecl|chr|cint|circle|class|clng|clngint|close|color|common|cos|cptr|cshort|csign|csng|cubyte|cuint|culng|culngint|cunsg|cushort|cva_arg|cva_copy|cva_end|cva_start|cvd|cvi|cvl|cvlongint|cvs|cvshort|data|defbyte|defdbl|defined|defint|deflng|deflongint|defshort|defsng|defstr|defubyte|defuint|defulng|defulongint|defushort|delete|dim|double|draw|dynamic|encoding|eqv|erase|err|error|exp|export|fix|frac|get|gosub|goto|iif|imagecreate|imp|implements|import|include|input|instr|instrrev|int|integer|lbound|lcase|len|let|lib|line|local|lock|log|long|longint|lprint|lset|ltrim|mid|mkd|mki|mkl|mklongint|mks|mkshort|mod|name|new|not|on|open|option|or|orelse|output|overload|paint|palette|pascal|peek|point|pointer|poke|preserve|preset|print|procptr|pset|ptr|put|random|read|redim|rem|restore|resume|return|rset|rtrim|sadd|screen|seek|sgn|shl|short|shr|sin|single|sizeof|spc|sqr|stdcall|step|str|string|strptr|swap|tab|tan|then|threadcall|to|trim|typeof|ubound|ubyte|ucase|uinteger|ulong|ulongint|unlock|unsigned|ushort|using|ustring|var|varptr|va_first|view|virtual|wchr|width|window|winput|write|wstr|wstring|xor|zstring|__fastcall|__thiscall)$"))

; The built-in TYPE names, coloured as types rather than as plain keywords.
((identifier) @type
  (#match? @type
   "^(?i)(any|boolean|byte|double|integer|long|longint|short|single|string|ustring|ubyte|uinteger|ulong|ulongint|ushort|wstring|zstring|ptr|pointer|int8|uint8|int16|uint16|int32|uint32|int64|uint64|int128|uint128|float32|float64|slice|uslice|wslice)$"))

; tiko-lang's array slice, span( of T ): a type only where its `( of` list follows
; it -- in a declaration the list is a generic_parameters node, in an expression
; (`span( of long )( p, n )`) the word `of` is the next name. A variable called
; span stays a name, which is why the word is not in the list above.
(_ (identifier) @type . (generic_parameters)
  (#match? @type "^(?i)span$"))
(_ (identifier) @type . (identifier) @_of
  (#match? @type "^(?i)span$")
  (#match? @_of "^(?i)of$"))
; tiko-lang's predeclared constant, `const nullptr as any ptr = 0`: a
; constant, as an enum member is. Not a keyword, so matched here like the
; type names above.
((identifier) @constant
  (#match? @constant "^(?i)(nullptr)$"))
