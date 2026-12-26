# tiko-lsp: development

How the server is built, laid out and tested. For installing and using it, see the
[README](../README.md).

A Language Server Protocol server for **tiko**, written in tiko and built with the tiko compiler.

tiko is a FreeBASIC-compatible language ([tiko-lang](https://github.com/PaulSquires/tiko-lang)),
so the syntax this server reads is FreeBASIC's — which is why its parser could be
developed against fbc's own sources — but the language it serves, and the
language id it expects from a client, is **tiko**.

It speaks LSP 3.17 over stdin/stdout and is a plain standalone executable, so any
LSP-capable editor — Zed, VS Code, Neovim, Helix, Sublime Text — can launch it.
A **Zed extension** lives in [editors/zed](../editors/zed); everything else needs
only a few lines of client configuration.

The server reads tiko with its own lexer and parser and never runs a compiler for
diagnostics. With `compilerPath` set it asks `tiko` two questions only -- `tiko metadata`
and `tiko --print-cincludes` -- see below.

```
        LSP client (Zed / VS Code / Neovim / Helix / ...)
                          |
                          |  JSON-RPC 2.0 over stdin/stdout
                          v
        +-----------------------------------------+
        |  tiko-lsp                               |
        |    transport   Content-Length framing   |
        |    jsonrpc     message model            |
        |    dispatcher  lifecycle state machine  |
        |    handlers    one per LSP method       |
        +-----------------------------------------+
                          |
                          v          (phases 3-7)
        +-----------------------------------------+
        |  compiler frontend API                  |
        |    lexer / parser / AST / symbols /     |
        |    type system / semantic analyser      |
        +-----------------------------------------+
```

## Status: phases 1-13 complete

| Phase | Contents | State |
| --- | --- | --- |
| 1 | transport, JSON-RPC, dispatcher, `initialize` / `initialized` / `shutdown` / `exit`, logging | **done** |
| 2 | documents, `didOpen` / `didChange` / `didSave` / `didClose`, line index, UTF-16 positions | **done** |
| 3 | lexer, parser with error recovery, diagnostics | **done** |
| 4 | symbols, document symbols, hover, go to definition | **done** |
| 5 | completion | **done** |
| 6 | workspace index, workspace symbols, references | **done** |
| 7 | rename, signature help, semantic tokens, inlay hints, code actions, formatting | **done** |
| 8 | the workspace scan off the message loop | **done** |
| 9 | watched files: an index that notices `git checkout`, bursts included | **done** |
| 10 | the include graph: what a file can actually see | **done** |
| 11 | tiko modules: `#import`, `alias.` completion and definition, `tiko.toml` packages, the toolchain `std` | **done** |
| 12 | `#cinclude`: C headers, through the binding the compiler makes ([docs/phase12.md](phase12.md)) | **done** |
| 13 | tiko's front end linked in: compiler diagnostics as you type, references and rename by symbol, `tiko fmt` ([docs/phase13.md](phase13.md)) | **done** |
| 14 | sum types: variants and payload fields as symbols, a sum's hover, match-arm completion, contract v7 ([docs/phase14.md](phase14.md)) | **done** |

The `initialize` response advertises exactly what works: `textDocumentSync`
(incremental), `positionEncoding`, `documentSymbolProvider`, `hoverProvider`,
`definitionProvider`, `completionProvider`, `workspaceSymbolProvider`,
`referencesProvider`, multi-root `workspace.workspaceFolders`,
`renameProvider` **with** `prepareProvider`, `signatureHelpProvider`,
`semanticTokensProvider` (`full` only — no delta, because returning a full set
while claiming deltas is what makes a client show stale colours),
`inlayHintProvider`, `documentFormattingProvider`,
`documentRangeFormattingProvider` and `codeActionProvider` (`quickfix` only).
Nothing else — `typeDefinitionProvider` would need the type system this server
does not have, so it is not claimed. See `LspBuildCapabilities` in
[src/lsp/protocol.tiko](../src/lsp/protocol.tiko). Diagnostics need no capability: they
are pushed, and the server publishes them on open, change and save.

The parser was developed against **435,000 lines of real FreeBASIC-compatible
source** — fbc's own
compiler, the fbc-modern standard library, AfxNova and the fbc test suite — and
produces zero diagnostics on all of it except the files fbc itself expects to
reject. False positives are the failure mode that matters for a language server;
see [docs/phase3.md](phase3.md) for the fourteen that were found and fixed.

Positions are UTF-16 code units, handled in one place
([src/utils/position.tiko](../src/utils/position.tiko)): `中` is one column and three
bytes, `😀` is two columns and four bytes.

## Layout

```
tiko-lsp/
  src/
    main.bas                  argument parsing and the message loop
    json/       json.ti/.tiko         JsonDoc / JsonValue / JsonBuilder over cJSON
    rpc/        transport.bi/.bas     MessageFramer + StdioTransport
                jsonrpc.bi/.bas       RpcMessage / RpcId / RpcError + serialisers
    lsp/        protocol.bi/.bas      method names, capabilities, LSP constants
                dispatcher.bi/.bas    Server, lifecycle rules, handler registry
                publish.bi/.bas       diagnostics -> publishDiagnostics
    document/   document.bi/.bas      TextDocument: text, line index, edits
                document_manager.bi/.bas   every open buffer, keyed by URI
    analysis/   lexer.bi/.bas         tiko tokens, 247 reserved words
                parser.bi/.bas        block structure and symbols, with recovery
                symbols.bi/.bas       the symbol table, scope resolution, hover text
                completion.bi/.bas    what could be typed here
                includes.bi/.bas      the #include and #import directives in a file
                diagnostics.bi/.bas   the problem model, in byte offsets
                signature.bi/.bas     calls, and the parameters being filled in
                semantic.bi/.bas      semantic tokens and their encoding
                format.bi/.bas        re-indentation, and what it refuses
    workspace/  workspace.bi/.bas     finding the source files
                symbol_index.bi/.bas  every symbol in the workspace
                index_builder.bi/.bas the scan, on a worker thread
    handlers/   lifecycle.bi/.bas     initialize / initialized / shutdown / exit
                text_document.bi/.bas didOpen / didChange / didSave / didClose
                document_symbols.bi/.bas   the outline
                hover.bi/.bas         hover, and the shared resolution step
                definition.bi/.bas    go to definition
                completion.bi/.bas    completion
                workspace_symbols.bi/.bas  workspace/symbol, and the index build
                references.bi/.bas    find all references
                watched_files.bi/.bas files changed outside the editor
                rename.bi/.bas        prepareRename and rename
                signature_help.bi/.bas     the signature popup
                semantic_tokens.bi/.bas    semanticTokens/full
                inlay_hints.bi/.bas   parameter names at call sites
                formatting.bi/.bas    formatting and rangeFormatting
                code_action.bi/.bas   the three quick fixes
    utils/      logging.bi/.bas       stderr and optional log file, never stdout
                position.bi/.bas      line index, UTF-16 <-> byte offsets
                uri.bi/.bas           file: URI <-> filesystem path
  tests/        assert.bi, test_framing.bas, test_json.bas, test_position.bas,
                test_document.bas, test_analysis.bas, test_symbols.bas,
                test_completion.bas, test_workspace.bas, session_tool.bas,
                fixtures/workspace/   a two-file workspace the cross-file
                                      assertions are made against
  build/        _compile.bat/.sh, _run_tests.bat/.sh
  docs/         architecture.md, phase1.md .. phase10.md, grammar.md
  editors/zed/  a Zed extension: the language, and where to find the server
  editors/vscode/  the VS Code extension: the same, plus a TextMate grammar
  editors/sublime/ LSP-tiko, for Sublime Text's LSP package: the same, plus a sublime-syntax
  editors/neovim/  tiko.nvim: the filetype, the client, :TikoInfo/:TikoRestart, a Vim syntax
  grammar/      tiko-tree-sitter: a tree-sitter grammar for the same language,
                for editors that colour and fold without a server
```

Every directory in the sketch now has something real in it.

## Building

The standard library is tiko's `std` modules (`std/containers`, `std/strings`, `std/fs`).
tiko takes `#import` only before any code in the compiled file, so every `.bas` imports
what it needs at its top, and the `.bi` headers use `containers.Array` / `containers.Map`
without importing anything themselves. A new `.bas` must start with
`#import "std/containers"`.

### tiko's front end: the parser archive

The server links tiko-lang's front end statically: `parser_<os>_<arch>.a`, which
tiko-lang's `build/package.sh` builds with the compiler it packages. From a source tree,
build it with **the same tiko that builds the server**, because the std modules must be
one copy:

```bash
cd ../tiko-lang
TIKO_SEED=$PWD/toolchains/tiko-windows/tiko.exe bash build/build.sh Release --lib
```

The build scripts look for it at `../tiko-lang/bin/parser_<os>_<arch>.a`. Set
`TIKO_LSP_PARSER` to use a different one. On Windows the archive brings in its system
libraries (`secur32`, `crypt32`, `ncrypt`, `iphlpapi`, `ws2_32`) through `#inclib` in
`src/analysis/frontend.tiko`.

### Windows

Needs the tiko toolchain (`tiko-lang/toolchains/tiko-windows`) and the parser archive above.
JSON is cJSON, tiko's `vendor/cJSON` package, which the toolchain ships prebuilt and the
server links statically.

```bash
build\_compile.bat
```

Override the compiler with `TIKO_LSP_TIKO` if your checkout lives elsewhere. The
executable needs nothing beside it.

### Linux

Needs the tiko toolchain (`tiko-lang/toolchains/tiko-linux`), and again nothing else:

```bash
sh build/_compile.sh
```

### macOS (Apple silicon)

Needs the tiko toolchain for macOS (`tiko-lang/toolchains/tiko-macos`); the same script:

```bash
TIKO_LSP_TIKO=../tiko-lang/toolchains/tiko-macos/bin/tiko sh build/_compile.sh
```

The result links only macOS's own `libSystem` and `libncurses`, and runs on macOS 13 or
later. `release/build-macos.sh` is the release build.

Platform code is `#ifdef __FB_WIN32__` / `#else` throughout: the `#else` side is POSIX and
serves Linux and macOS alike. It declares the few C functions it needs itself rather than
through `crt/unistd.bi`, which has no macOS section.

## Running

The server is normally started by the editor, not by hand:

```bash
tiko-lsp --stdio
```

| Option | Meaning |
| --- | --- |
| `--stdio` | accepted and ignored; stdio is the only transport |
| `--log-level <level>` | `off`, `error` (default), `warn`, `info`, `debug`, `trace` |
| `--log-file <path>` | append diagnostics to a file as well as stderr |
| `--version`, `--help` | printed to **stderr**, then exit |

`TIKO_LSP_LOG_LEVEL` and `TIKO_LSP_LOG_FILE` do the same and are overridden by the
flags. At `trace` every message is logged in both directions.

**Diagnostics never go to stdout.** stdout carries the protocol, and one stray byte
desynchronises the framing.

### Editor configuration

tiko source files are `.tiko` (and the earlier `.tko`) and headers are `.ti`; the legacy
`.bas`, `.bi` and `.inc` are still tiko source. The workspace scan indexes all six,
case-insensitively, and the server asks the client to watch the same set. Map all six to
the language in your editor.

Zed (`~/.config/zed/settings.json` — via a language-server extension entry):

```json
{
  "lsp": {
    "tiko-lsp": {
      "binary": { "path": "C:/dev/tiko-lsp/bin/tiko-lsp.exe", "arguments": ["--stdio"] }
    }
  }
}
```

VS Code: install the extension in [editors/vscode](../editors/vscode) (`npm install`,
`npm run package`, `code --install-extension tiko-lang.vsix`), then set
`tiko.server.path` and `tiko.includePaths` -- see its README.

Sublime Text: install the LSP package, then link [editors/sublime](../editors/sublime)
into Sublime's `Packages` as `LSP-tiko` -- see its README.

Neovim: use the plugin in [editors/neovim](../editors/neovim) --
`require('tiko').setup({ include_paths = { ... } })` -- see its README. Or by hand:

```lua
vim.filetype.add( { extension = { tiko = 'tiko', tko = 'tiko', ti = 'tiko', bas = 'tiko', bi = 'tiko', inc = 'tiko' } } )

vim.lsp.config.tiko_lsp = {
  cmd = { 'C:/dev/tiko-lsp/bin/tiko-lsp.exe', '--stdio' },
  filetypes = { 'tiko' },
  root_markers = { '.git' },
}
vim.lsp.enable('tiko_lsp')
```

Helix (`languages.toml`):

```toml
[language-server.tiko-lsp]
command = "C:/dev/tiko-lsp/bin/tiko-lsp.exe"
args = ["--stdio"]
```

Nothing in the server depends on its own path, so any location works.

### The toolchain as one folder -- `toolchainPath`

```json
"initializationOptions": { "toolchainPath": "C:/tiko-lang" }
```

The folder a user unpacked: `inc`, `pkg` and the compiler (`tiko.exe` at the top on
Windows, `bin/tiko` on Linux and macOS). The root itself, its `bin` or the compiler may
be named (`ToolchainRootFrom`). It fills whichever of `includePaths`, `packagePaths` and
`compilerPath` the client left unset.

Without it, and with no headers found through `includePaths`, `TIKO_INCLUDE` or a `tiko`
on PATH, the server looks where tiko-lang.net's instructions leave one
(`DetectToolchainRoot`): `<home>/tiko-lang`, `<home>/Downloads/tiko-lang`,
`<home>/Downloads/tiko-*/tiko-lang` (Windows' Extract All), then `C:\tiko-lang`, or
`/opt/tiko-lang` and `~/.local/tiko-lang`. A `compilerPath` nobody named is the first
`tiko` on PATH. An explicit `"toolchainPath": ""` or `"compilerPath": ""` turns the
matching search off -- the test sessions' compiler-less controls depend on it.

What was found goes back in `initialize`, as
`capabilities.experimental.tiko.toolchain` =
`{ root, source ("toolchainPath" | "detected" | ""), includeDirs[], packageDir, compiler }`.
The VS Code extension offers **Locate Toolchain...** when `includeDirs` and `packageDir`
are both empty.

### Built-ins -- codetips

`left`, `mid`, `instr` and the other built-in procedures are declared in no header, and
most lex as keywords. Their signature help, hover and completion detail come from
`src/analysis/codetips.txt` (`NAME=Label(params)`, square brackets for the optional
parts), embedded with `#embed` and read once at start-up (`analysis/intrinsics.ti`). It
is a copy of tkEdit's `keywords/codetips.txt`; keep the two in step. A declaration of the
same name always wins over a codetip.

### Toolchain headers -- Win32, AfxNova, the runtime

`#include once "windows.bi"` names a file in the TOOLCHAIN's `inc`, which no workspace
folder holds. Tell the server where it is and the full workspace build reads every header
the workspace's includes reach -- transitively, in the background -- so Win32, AfxNova
and runtime names complete, hover, jump to their declaration and show their signature:

```json
"initializationOptions": { "includePaths": ["C:/dev/tiko-editor-tiko/toolchains/tiko-windows/inc"] }
```

Without it the server falls back to `TIKO_INCLUDE`, then to `inc` beside a `tiko` on PATH.
Directories are searched in order, after the includer's own directory and the workspace
folders -- the order the compiler uses.

**Packages** (`#import "std/strings"`) are found in the toolchain's `pkg`: by default the
`pkg` beside a configured include directory -- a packaged toolchain is `<dir>/inc` and
`<dir>/pkg`, so `includePaths` alone is enough. `initializationOptions.packagePaths` names
it explicitly; without either, `TIKO_PKG`, then `pkg` beside a `tiko` on PATH. After
`strings.`, completion offers the module's exports, hover shows what an export names
(`FB.PadLeft`), and `strings.PadLeft(` shows its signature.

Toolchain headers are read-only to the server: never renamed into, never searched for
references, and kept out of `workspace/symbol`. Measured on tracks (122 files): 248
headers, 192,697 symbols, a 2.0 s full build on the worker thread; completion then costs
~57 ms a keystroke instead of ~6.

### Asking the compiler -- `compilerPath`

```json
"initializationOptions": { "compilerPath": "C:/dev/tiko-editor-tiko/toolchains/tiko-windows/tiko.exe" }
```

With a compiler named, the server runs `tiko metadata --look-only --manifest . --format json` in the
directory of each workspace folder's `tiko.toml` (the one at or above the folder) before
every full workspace build -- the first, and the one a changed `tiko.toml` starts. What it
says comes FIRST in resolution: the directory the compiler resolved each module chain to,
the `-i` roots a target's options add (ahead of the workspace folders that otherwise stand
in for them), its `pkg`, and each root's include directories when `includePaths` is not
set. The server's own resolver stays behind it as the fallback -- no compiler, a compiler
that fails, a module no target reaches. It is **never run for diagnostics**, and its output
never reaches stdout: both of its streams are pipes the server reads.

`--look-only` keeps the compiler from opening a path on another machine, fetching a package
or writing `tiko.lock`. **A tiko that has no such option is not run**: the log says so once,
and the server resolves imports by itself, as it does with no compiler. A package that has
not been fetched yet resolves after the first build.

The request `tiko/metadata` (`{"textDocument":{"uri":...}}`, or no document for the first
package) answers `{"manifest": <tiko.toml URI>, "metadata": <tiko metadata's object>}` --
targets, each one's `main`, roots and defines, profiles and outputs, with paths relative to
the manifest's directory -- or `null`. A task runner or build menu reads it instead of
parsing `tiko.toml`.

Not handled: `#if` is not evaluated, so `MessageBoxA` and `MessageBoxW` are both
offered, and `MessageBox` -- a `#define` -- gets no signature. A header a buffer starts
including is read at the next full build, not as it is typed.

### C headers -- `#cinclude`

`#cinclude "raylib.h"` imports a C header, which this server cannot read. With
`compilerPath` set it asks the compiler instead: `tiko --look-only --print-cincludes <file>`, on the
worker, for each file that holds a `#cinclude`, run in the package's directory. tiko imports
each header exactly as a build does -- the same cache, so a project that has been built
answers at once -- and says where the FreeBASIC binding is; the server indexes it as an
external header. raylib's functions, types and enum values then complete, hover, show their
signatures and jump to their declaration in the binding, and go to definition on the
header path opens the binding. Without a compiler a `#cinclude` resolves to nothing.

Not handled: `#define` macros are not offered -- raylib's colours among them; this server
indexes no object-like macro anywhere. A `#cinclude` typed into a buffer resolves when the
file is saved. See [docs/phase12.md](phase12.md).

## Tests

```bash
build\_run_tests.bat
```

(or `sh build/_run_tests.sh`). Thirteen suites, plus the piped sessions:

- **framing** — 43 assertions over `MessageFramer`: torn messages fed one byte at a
  time, several messages per read, CRLF and bare LF, unknown headers, UTF-8 byte
  counts, a payload containing a blank line, every malformed-header case, and 5000
  messages through one framer to prove the buffer is compacted.
- **json + jsonrpc** — 121 assertions over the JSON facade and the message model,
  including deep-copy ownership and every rejection path. Serialiser output is
  checked by parsing it back, never by string comparison.
- **position** — 64 assertions over the line index and UTF-16 conversion: every
  terminator form, CJK and astral characters, mid-surrogate rounding, clamping in
  both directions, malformed UTF-8, and an offset round trip over every character
  boundary in a mixed-script document.
- **uri + document** — 88 assertions over URI/path conversion, incremental edits
  (including thirteen single-character insertions, edits that join and split
  lines, and edits placed by UTF-16 column over multi-byte text), reversed and
  out-of-range ranges, and the document manager.
- **analysis** — 157 assertions over the lexer and the parser: comments that
  nest, all three string spellings, malformed numbers, every block form, the
  recovery rule (one missing `end if` is one diagnostic, pointing at the `if`),
  half-typed text, and every false positive found in the corpora. The suite also
  analyses **this project's own source** and requires zero diagnostics from it.
- **symbols** — 111 assertions over symbol extraction, the two ranges every
  symbol carries, scope resolution (a parameter shadows a global of the same
  name), member resolution, the token-under-the-cursor rules, hover markdown,
  the hover for tiko-lang's fixed-width type names (`int32` and the rest) and
  its predeclared `nullptr`, and half-typed code — an unclosed `type` must
  still produce an outline.
- **completion** — 98 assertions over context detection (including inside a
  string and inside a comment, where the answer is nothing), member completion
  through a declared type, a pointer, `this.`, an enum and a namespace, the
  scope list with its group ordering, the fixed-width type names and `nullptr`
  (and a file's own `float32` or `nullptr` replacing tiko's), and
  case-insensitive de-duplication.
- **workspace** — 182 assertions over discovery rules, the include graph
  (a chain, a cycle, an edge to nowhere, a wrong-case forward-slash path, and
  two files declaring one name where only one is visible, and a `.tko` that
  includes a `.ti` and a legacy `.bi`), indexing and
  re-indexing, the one-file-one-entry rule (a path through `build/..` is the
  same file), buffer-beats-disk, query scoring, and identifier scanning —
  including the strings and comments a reference search must NOT match — and
  modules: `alias.` members, and a facade's `#export`ed macros (tiko-lang RFC-0009)
  resolved to the header declaration they name, never offered bare.
- **signature** — 53 assertions over splitting a recorded signature (a comma
  inside a default value does not split it; a function-pointer parameter counts
  as one), finding which call the caret is in (the INNER one, when they nest),
  and the argument sites inlay hints are built from.
- **semantic tokens** — 45 assertions, mostly about the encoding, because that
  is what fails silently: a four-line block comment must be four tokens, the
  deltas must rebuild the absolute positions, and lengths are UTF-16 units. A
  fixed-width name such as `int32` is a type unless the file declares it, and
  `nullptr` a readonly variable on the same terms.
- **formatting** — 33 assertions written as "this text formats to that text",
  including everything it must leave alone: an already-tidy file (zero edits),
  broken structure (zero edits, and a reason), comment art inside a block
  comment, a `#macro` body, a `#if` body, and a wrapped line's alignment.
- **frontend** — 16 assertions at the linked-in compiler's boundary: the report's
  `dim x as long = "not a number"` is TKO0653 at 3:5, an error, LSP character 4; two
  fields called `Count` on two types bind each use to its own field (writes flagged);
  `tiko fmt` over a buffer, and its refusal of an unclosed block at the line that says so.
- **piped session** — 201 assertions against a **real `tiko-lsp` process** driven
  over a pipe: `session_tool --write` emits a byte-exact scripted session, the
  server runs it, and `session_tool --check` reframes and validates the reply
  stream — including that two edits in one `didChange` applied in order against
  the evolving text, that a syntax error becomes a `publishDiagnostics` with the
  right range and code, that fixing it publishes an **empty** list, that an
  outline, a hover, a go-to-definition and a completion list come back with the
  right kinds — the definition landing on the declaration's name, the completion
  sorting a declaration above a keyword — that the notifications which must be
  swallowed produced no output, and that the process exited 0. It also runs
  against a **real two-file workspace**: a type used in one file and declared in
  another resolves across files, references span both, and the workspace picker
  returns the exact match first. The phase-7 half drives the whole editing path:
  a signature with the right active parameter before and after the comma, two
  inlay hints, a semantic-token array, a quick fix that inserts one quote, a
  local rename producing three edits in one file, and the refusal for a name a
  local elsewhere shares. It also drives the one request the server SENDS --
  `client/registerCapability`, asking the client to watch the workspace — and
  the file events that come back: a deleted file leaves the workspace picker,
  a created one returns to it, and a change reported for a file the editor has
  open is ignored, because the buffer is the truth. A **burst** of 121 changes
  goes to the worker instead of the message loop, and the files it could not
  read keep the symbols the index already had. And the **include graph**: a
  click on an `#include` path opens that file, the completion list carries what
  the included header declares, and `w.` offers the fields of a type declared in
  another file. And **modules** (tiko-lang ADR 0017): `#import` lines and their
  `as` aliases are read, `public` is recorded on declarations, an import resolves
  to its module's files -- a two-file module, a module under another name, a
  `tiko.toml` package's own module and its path dependency, and `std` from a
  toolchain `pkg/` no workspace folder holds, indexed on demand -- and `http.`
  offers the module's public names and not its private ones.

## Licence

MIT, (c) 2026 Paul Squires -- see [LICENSE](../LICENSE).

The server links [cJSON](https://github.com/DaveGamble/cJSON) statically, which is
MIT, (c) Dave Gamble and cJSON contributors. It comes with the tiko toolchain as
the `vendor/cJSON` package, licence included (`pkg/vendor/cJSON/LICENSE`); a
release carries it in `THIRD-PARTY-NOTICES.txt` (`release/pack.py`).
