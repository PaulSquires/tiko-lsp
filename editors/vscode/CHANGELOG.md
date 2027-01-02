# Changelog

The extension's version is the version of the tiko-lsp server it includes.

## 0.2.5

- Built with tiko 0.2.5, released in step with it.
- **Rename and find-references reach every file that imports the name.** Asked from a declaration,
  both found only the uses in its own file. An overloaded procedure is treated as one name. Rename
  checks up to 100 further files and refuses when there are more; it used to stop at 24 without
  saying so.
- **Rename and find-references accept a name that is also a keyword**, such as a method called
  `Paint` or a field called `Name`. A real `paint` statement is left alone.
- **Completion offers a module's names bare after `using`**: with `using tkTabControl` in force,
  `tkTabControl_` lists the module's public names that the compiler accepts without the prefix.

## 0.2.4

- Built with tiko 0.2.4, released in step with it.
- **Rename, find-references and compiler diagnostics work however a path is spelled.** On Linux and
  macOS the compiler's diagnostics were not shown, and rename and references matched the name only;
  on Windows the same happened to a project opened through a path with `..` in it.
- **Opening a project only looks at it.** With `initializationOptions.compilerPath` set, the compiler
  is run with `--look-only`: it opens no path on another machine, fetches no package and does not
  write `tiko.lock`. A compiler older than 0.2.4 does not have the option and is left out; the
  server then resolves imports by itself, and its log says so.
- **Packages** are read from the files `tiko.lock` names, also when the store holds another copy of
  the same version.

## 0.2.3

- Built with tiko 0.2.3, released in step with it. The server has no changes since 0.2.2.

## 0.2.2

- **Compiler diagnostics as you type**: the server now links tiko's own front end. Each open
  document is checked by the compiler about 300 ms after the last keystroke, with every open
  buffer seen as it stands in the editor, and the compiler's errors and warnings are published
  with their code and range (a note comes as related information). Set
  `initializationOptions.compilerDiagnostics` to `false` to turn this off.
- **References and rename by symbol**: find-references and rename follow the compiler's
  resolved uses, so two members with the same name in different types are told apart. Where the
  compiler has no answer they fall back to matching the name.
- **Formatting is `tiko fmt`**: document formatting gives the same bytes as `tiko fmt`.
- **Sum types** (tiko 0.2.1): variants and their payload fields appear in the outline; hover on
  a sum lists its variants, hover on a variant shows its fields; `case ` under `match s` offers
  the variants of `s`'s type and `else`.
- **Constant values on hover**: a constant or enum member shows its value, computed by the
  compiler -- `const K = Sq( 4 )` shows `16` -- unless the declaration already writes it.
- **async / await** (tiko 0.2.2): `async` before `sub` or `function`, and `await` inside an
  async body, colour as keywords; elsewhere both stay names. Hover on an async procedure says
  a call gives `async.Task( of T )` (the plain `async.Task` for a sub), and completion types the
  call as that Task.
- **Generators** (tiko 0.2.2): `generator` before a procedure word, and `yield` inside a
  generator body, colour as keywords. A call to a generator is typed as
  `containers.Generator( of T )` for hover and completion.
- **Async streams** (tiko 0.2.2): a call to an `async generator function` gives
  `async.AsyncStream( of T )`; `for each await v in s` declares `v`, typed from the stream, so
  `v.` completes and hover shows its type.
- **One type name per number of type arguments** (tiko 0.2.2): `Box`, `Box( of T )` and
  `Box( of K, V )` may be declared side by side; completion, hover and go-to-definition take the
  `Box` of the count written, and out-of-line members attach to the right one.
- **Packages**: module resolution reads `tiko.lock`, so imports of fetched packages resolve to
  the package store.
- The tree-sitter grammar and the VS Code syntax know `async`, `await`, `generator`, `yield`
  and `for each await`.

## 0.2.1

- **`delegate`** (tiko 0.2.1): `as delegate function( ... )` and `delegate sub` colour
  `delegate` as a keyword, in the server's semantic tokens and the tree-sitter highlights. It
  is a keyword only directly before `sub` or `function`; a variable called `delegate` stays a
  name.
- **`discard`** (tiko 0.2.1): `discard f( x )`, a call whose must-use result is dropped on
  purpose, colours `discard` as a keyword when it starts a statement and is followed by a
  name -- `discard = 3`, `discard( 1 )` and `x.discard` stay names. Completion offers it as a
  keyword.
- **`mustuse`** (tiko 0.2.1): the tree-sitter grammar parses `type Reply mustuse` and
  highlights `mustuse` as a keyword on a type's header line.
- **Sum types** (tiko 0.2.1): the tree-sitter grammar parses an `enum` whose members carry
  fields -- `Rect( w as float64, h as float64 )`, several on one line (`A, B( n as int32 )`),
  a generic `enum Optional( of T )` and `declare` lines in its body. Variants highlight as
  enum members, their fields as members.

## 0.2.0

- **`project.toml`** (tiko 0.2.0): a package's manifest may be named `project.toml` as well
  as `tiko.toml`. Module resolution, the workspace's manifest lookup and the reload on a
  changed manifest take either name. (The compiler refuses a folder that holds both.)

## 0.1.9

- **Interpolated strings** (tiko 0.1.9): `$"{n} items, {total:.2f} in all"` and
  `!$"{who}\t{n}"`. A name in a hole is coloured as that name, and find-references and
  rename reach it. A hole the compiler would refuse is reported as you type: a lone `}`, an
  empty hole, one that does not close, a hole that is only a number (a regex's `{3}`), and a
  bad alignment. The VS Code, Sublime and Neovim syntaxes, and the tree-sitter grammar,
  know `!$"` and colour each hole as code.
- **`derive`** (tiko 0.1.9): a `derive equal, order, hash, text` line in a type or
  class body declares no field and reports nothing, and `derive` and its words colour as
  keywords only there -- `derive as int32` is still a field called `derive`, and a variable
  or sub called `derive` stays a name. Completion offers the four words after `derive`,
  leaving out the ones already written. A type that derives `text` gets `ToText( ) as
  ustring`, which no line declares: it completes after `p.`, hovers and has signature help.
  Hovering the type shows its derive line and what it gives (`=` `<>`, `<` `>` `<=` `>=`,
  `hashvalue( )`, `ToText( )`).
- **`hashvalue`, `enumname`, `enumcount` and `enumvalue`** complete, hover and have
  signature help as built-in procedures; a procedure of your own with one of those names
  still takes their place.
- **`derive fields`**: `fields` is a fifth word for the `derive` line. It completes after
  `derive` and colours as a keyword there, like the other four -- a field or variable
  called `fields` stays a name -- and hovering the type names it. It adds no member, so
  nothing new is offered after `p.`.
- **`visitfields` and `visitvalue`** complete, hover and have signature help as built-in
  procedures (`VisitFields(x, v)`, `VisitValue(name, e, v)`); a procedure of your own with
  one of those names still takes their place.

- **`type T nomove`** (tiko 0.1.9): a type that is never relocated keeps its name -- the
  outline, hover and member completion of `std/tasks`' `WaitGroup` work -- and the tree-sitter
  grammar parses `nomove` and `extern "c"` on a type's header line.

## 0.1.8

- No changes to the server or the extension: this version follows tiko 0.1.8.

## 0.1.7

- **`match`**: a match statement (`case` arms) and a match used as a value
  (`pattern => value` arms) open a block closed by `end match`, so their arms are no longer
  "case outside a select" errors, format like `select case`, and `Foo( match x` … `end match )`
  balances. `match` and `starts` colour as keywords only there -- a variable, sub or function
  called `match` stays a name, and `end match` outside a match is still END -- and the names a
  pattern binds (`Point( x, y )`, `c as Circle`, `starts "load " rest`) hover and complete as
  locals. Completion offers `match`.

## 0.1.6

- **Linux on arm64**: a `linux-arm64` extension and server, for tiko's new aarch64 Linux
  toolchain (Ubuntu 22.04 and later).
- **`int128` and `uint128`** complete, colour and hover as built-in types (16 bytes).
- **A `var` takes its initializer's type**: after `var v = GetCustomer( )`, `v.` completes
  `Customer`'s members, and hovering `v` shows the type, also through `new` and `@`.
- **Array slices**: `span( of T )` highlights as a type -- only before
  its `( of`, so a variable called `span` stays a name -- is offered by completion with the
  slice types, and hovers with its element. `v( i ).` completes the element type's members,
  as an array element does.

## 0.1.5

- **The version follows tiko's.** The extension, the server and the tiko toolchain now
  share one version number: this is the server shipped with tiko 0.1.5 (there is no 0.1.4
  of the extension).
- **The extension is `PaulSquires.tiko-lang`**, shown as **tiko-lang**. Commands are under
  **tiko:** in the Command Palette (**tiko: Run**, **tiko: Build**, **tiko: Locate
  Toolchain...**), and the output channel is **tiko Language Server**.
- **Newer tiko syntax understood:** `partial type` and `partial class` (with `partial` as a
  modifier); string slices -- `type X as view` blocks and the `slice`, `uslice` and `wslice`
  types, which highlight as types; interfaces and classes; a property's `set` / `end set`.
- Completion offers the types after a generic's `( of ` and after each comma in its list.
- No parameter-name inlay hints on an out-of-line method's own header
  (`function Task.IsDueOn( ...`).
- The server reads `TIKO_PKG` and `TIKO_INCLUDE`, as tiko does.
- On Linux and macOS the server no longer crashes while it indexes the workspace in the
  background (its index threads now ask for a 1 MiB stack, as Windows gives by default).

## 0.1.3

- **The toolchain is found for you.** The server looks for the `tiko-lang` folder in your
  home folder, in Downloads (also one level down, where Windows' Extract All puts it), at
  `C:\tiko-lang`, `/opt/tiko-lang` or `~/.local/tiko-lang`, and for a `tiko` on the `PATH`.
  `std/` and `windows.bi` names then complete with no setting.
- New setting `tiko.toolchainPath`: the `tiko-lang` folder. The headers, the packages and
  the compiler are all taken from it; `tiko.includePaths`, `tiko.packagePaths` and
  `tiko.compilerPath` still override them one by one.
- New command **Tiko: Locate Toolchain...**: choose the folder, and the extension checks
  it, saves it and restarts the server. When no toolchain is found, the extension offers
  it once per window, with **Don't Ask Again**.
- The output channel shows the toolchain the server used.
- The server uses the toolchain it is installed in: a tiko release carries tiko-lsp
  beside the compiler, for the editors other than VS Code.
- **Build and run.** **Tiko: Run** (`Ctrl+F5`, or the ▶ button on a tiko editor), **Tiko:
  Build** (also under `Ctrl+Shift+B`) and **Tiko: Check (no build)** run `tiko run`,
  `tiko build` and `tiko check` in the terminal. A project is built when a `tiko.toml` is
  at or above the file; otherwise the file itself is built. Compiler errors go to the
  Problems view, through the new `$tiko` problem matcher.
- New task type `tiko` for `.vscode/tasks.json` (`command`, `file`, `args`, `runArgs`),
  and settings `tiko.build.arguments` and `tiko.run.arguments`.
- `tiko-lsp --version` names the tiko compiler it was built with, not FreeBASIC.
- **Built-ins have codetips.** `left(`, `mid(`, `instr(` and about 190 other built-in
  procedures show their parameters while you type a call, show their codetip on hover,
  and are offered by completion as functions. The codetips are tkEdit's own.
- Typing `dim x as` at the end of a file no longer stops the server. It read one token
  past the end of the statement before the type was typed.
- **Completion knows where a type goes.** After `as ` it offers types only -- your own,
  typedefs and the built-in ones. After `->` it offers members, as after `.`.
- **F5 and Ctrl+F5 run the program**, with no `launch.json`: both build and run it
  through `tiko run`, instead of asking for a debugger from the Marketplace.
- **A project with several programs**: when `tiko.toml` names more than one exe target,
  **Tiko: Run** runs the one whose sources hold the file you are in, or asks once and
  remembers. New command **Tiko: Select Run Target...**, and a `target` property for
  `tiko` tasks and launch configurations.
- A type, union or enum named after a reserved word -- `type Point`, `union Color`,
  `enum Line` -- is a symbol: it is in the outline, and hover, completion and go to
  definition find it.
- A typed enum -- `enum Small as uint8` -- is no longer an error.
- `ustring` is coloured as a built-in type, and `select channel` as one statement.

## 0.1.2

- **macOS on Apple silicon** (macOS 13 or later): the server is included, as it is
  for Windows x64 and Linux x64.
- A long editing session stays fast. Opening, editing and closing a file used to get
  slower with every file the session had seen, until each took several hundred
  milliseconds; it now stays flat (about 25-40 ms per file over 1,200 files).
- Files opened after the first eight are no longer lost by the server: their edits,
  closes and diagnostics are tracked again. (The fault was in the tiko toolchain's
  `std/containers` Map, which the server is now built with fixed.)
- An anonymous nested `type` (a bare `type` line inside a `union`) no longer stops the
  server.
- The server's JSON is now cJSON, from the tiko toolchain, in place of yyjson. The
  server is smaller (about 865 KB on Windows) and builds from the toolchain alone.

## 0.1.1

- The extension's icon is the tiko mascot.
- The server reads tiko-lang's newer code without false errors:
  - `select channel` (std/tasks): its `case receive ... from`, `case send ... to`,
    `case timeout` and `case else` arms are inside the SELECT, and format like
    `select case`.
  - Fields named after keywords, as C bindings made by `#cinclude` keep them:
    `next as cJSON ptr`, `function as const zstring ptr`.
  - A `#define` or `#macro` body is not checked until it is used, so a malformed
    number there (SDL3's `_asm ( long 0x03 )`) is no longer an error.
  - `sys/` is reserved for the toolchain, like `std/` and `vendor/`.

## 0.1.0

First Marketplace release.

- The tiko-lsp server is included, for Windows x64 and Linux x64.
- Files: `.tiko`, `.tko`, `.ti`. Legacy `.bas`, `.bi` and `.inc` are opt-in through
  `files.associations`.
- Diagnostics, completion, hover, go to definition, references, rename, signature
  help, semantic tokens, inlay hints, formatting and quick fixes.
- Settings: `tiko.includePaths`, `tiko.packagePaths`, `tiko.compilerPath`,
  `tiko.server.path`, `tiko.server.arguments`, `tiko.trace.server`.
