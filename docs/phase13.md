# Phase 13 — tiko's front end, linked in

REPORT-0.2.1 C3 (Critical) found three gaps. The editor drew no type error until the user ran
**Tiko: Check**. References and rename matched by name. Formatting only re-indented. All three
needed the compiler. The server now links the compiler's front end and asks it directly.

## Delivered

| | Where |
| --- | --- |
| the contract, mirrored; one mutex; UTF-16 conversions | `src/analysis/frontend.tiko` |
| compiler diagnostics as you type | `src/analysis/compilerdiag.tiko`, `handlers/text_document.tiko` |
| references and rename by symbol | `src/analysis/resolvedrefs.tiko`, `handlers/references.tiko`, `handlers/rename.tiko` |
| formatting through `tiko fmt` | `handlers/formatting.tiko` |
| serialised writes from two threads | `Server.SendRaw`, `src/lsp/dispatcher.tiko` |
| the compiler's side: the scan runs Sem, contract v6, `tiko fmt` | tiko-lang `feat/c3-editor` `e9fc03082`, `68b23bd72` |

## Diagnostics

A worker thread scans the document 300 ms after its last change. The scan includes every other
open buffer as an overlay, plus the toolchain's include and package directories. Only the latest
version of each document is scanned. A result for a version the editor has already left is dropped.

A header is not compiled alone. The worker scans a file that includes it, found in the include
graph, preferring a workspace file, and keeps the diagnostics that land in the header. A header
that no file includes gets the structural diagnostics only, so it never shows false "undeclared"
errors.

What is published:
- every compiler diagnostic, with severity, range, code, source `tiko`, and its note as
  `relatedInformation`;
- plus the structural diagnostics, but only on lines the compiler did not flag.

Between scans the last compiler set stays up, so a squiggle does not flicker while you type.

To turn it off, set `initializationOptions.compilerDiagnostics: false`. Without the archive, or
with an archive whose contract is not v6, the server behaves as in phase 12 and says so in the log.

## References and rename

A scan with `TKP_FLAG_REFS` returns every resolved use. The use or declaration under the cursor
gives the symbol's identity: the file, line, column and name of its declaration. Every site with
that identity is a match, so `a.Count` and `b.Count` are different symbols. Other root files that
mention the name (up to 24) are scanned as well. A site is kept only if the text at that position
really is the name.

The library reports resolved, upper-cased paths on every OS. `FrontEndScan` puts them back to
their real case off Windows, and `FePathKey` collapses `.` and `..`, so a document is recognised
however its URI is spelled. A use in a file that cannot be read falls back to the name match.

Rename refuses only when a use falls outside the workspace or in a toolchain header. When the cursor is on a name the
compiler did not resolve, such as one inside a macro body, both features fall back to the name
match and log it.

## Formatting

`TIKOPARSER_FORMAT` produces the same bytes as `tiko fmt`, using the client's tab size and
spaces-or-tabs and lower-case keywords. The result becomes per-line edits. A range request keeps
only the edits inside the range, and uses the re-indenter when the formatter changed the line
count.

When `tiko fmt` refuses a file, the server returns no edits and logs the reason. The phase-7
re-indenter is used only when the library is missing.

## Measured (2026-12-12, Windows)

| Case | Scan time |
| --- | --- |
| small file | 2 ms |
| `src/analysis/parser.tiko` (2356 lines) | 160 ms |
| a file importing `std/strings` and `std/containers` | 607 ms |
| `src/main.tiko` | 693 ms |

From `didOpen` to publish takes 0.5–1.1 s, including the 300 ms debounce. Full record:
`docs/tiko-comparison/C3-0.2.1.md` in claude-docs.

## Not done

- `textDocument/documentHighlight` (never implemented). It would sit on `ResolveOccurrences`.
- A cache of imported module interfaces. Every scan re-reads them, about 0.6 s with large std
  imports.
- On Windows the archive brings in inbox system DLLs (`secur32`, `crypt32`, `ncrypt`,
  `iphlpapi`, `ws2_32`, `user32`). Every compiled unit references the init of std/http,
  std/net and std/tls, which part of the driver imports. The author widened
  `release/build-windows.sh`'s import gate to allow them (2026-12-12), rather than building
  the archive without the package client.
  The exe also exports the archive's six `TIKOPARSER_*` entry points, which keep the dllexport
  they have in `parser.dll`. The export gate allows those six and nothing else.
