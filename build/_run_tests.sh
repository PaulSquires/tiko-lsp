#!/bin/sh
# ============================================================================
#  Build and run the whole test suite (Linux x64).
#  Mirrors build/_run_tests.bat exactly, including the piped session.
# ============================================================================
set -e

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TIKO=${TIKO_LSP_TIKO:-"$ROOT/../tiko-lang/toolchains/tiko-linux/bin/tiko"}

[ -x "$TIKO" ] || TIKO=$(command -v tiko)
FAILED=0

mkdir -p "$ROOT/bin"

echo "[1/14] building the server"
sh "$ROOT/build/_compile.sh"
case "$(uname -s)-$(uname -m)" in
    Darwin-*)        TKP_PLAT=macos_arm64 ;;
    *-aarch64)       TKP_PLAT=linux_arm64 ;;
    *)               TKP_PLAT=linux_x86_64 ;;
esac
PARSER=${TIKO_LSP_PARSER:-"$ROOT/../tiko-lang/bin/parser_$TKP_PLAT.a"}

echo "[2/14] framing tests"
"$TIKO" -w all -mt "$ROOT/tests/test_framing.tiko" \
    "$ROOT/src/rpc/transport.tiko" "$ROOT/src/utils/logging.tiko" \
    -x "$ROOT/bin/test_framing"
"$ROOT/bin/test_framing" || FAILED=1

echo "[3/14] json and json-rpc tests"
"$TIKO" -w all -mt "$ROOT/tests/test_json.tiko" \
    "$ROOT/src/json/json.tiko" "$ROOT/src/rpc/jsonrpc.tiko" "$ROOT/src/utils/logging.tiko" \
    -x "$ROOT/bin/test_json"
"$ROOT/bin/test_json" || FAILED=1

echo "[4/14] position tests"
"$TIKO" -w all -mt "$ROOT/tests/test_position.tiko" \
    "$ROOT/src/utils/position.tiko" \
    -x "$ROOT/bin/test_position"
"$ROOT/bin/test_position" || FAILED=1

echo "[5/14] uri and document tests"
"$TIKO" -w all -mt "$ROOT/tests/test_document.tiko" \
    "$ROOT/src/document/document.tiko" "$ROOT/src/document/document_manager.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/completion.tiko" "$ROOT/src/analysis/intrinsics.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" \
    "$ROOT/src/utils/position.tiko" "$ROOT/src/utils/uri.tiko" "$ROOT/src/utils/logging.tiko" \
    -x "$ROOT/bin/test_document"
"$ROOT/bin/test_document" || FAILED=1

echo "[6/14] lexer and parser tests"
"$TIKO" -w all -mt "$ROOT/tests/test_analysis.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/completion.tiko" "$ROOT/src/analysis/intrinsics.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" \
    -x "$ROOT/bin/test_analysis"
# The project root is passed so the suite can analyse this project's OWN
# source and require zero diagnostics from it.
"$ROOT/bin/test_analysis" "$ROOT" || FAILED=1

echo "[7/14] symbol tests"
"$TIKO" -w all -mt "$ROOT/tests/test_symbols.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/completion.tiko" "$ROOT/src/analysis/intrinsics.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" \
    -x "$ROOT/bin/test_symbols"
"$ROOT/bin/test_symbols" || FAILED=1

echo "[8/14] completion tests"
"$TIKO" -w all -mt "$ROOT/tests/test_completion.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/completion.tiko" "$ROOT/src/analysis/intrinsics.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" \
    -x "$ROOT/bin/test_completion"
"$ROOT/bin/test_completion" || FAILED=1

echo "[9/14] workspace tests"
# tests/fake_tiko stands in for `tiko metadata`.
"$TIKO" -w all "$ROOT/tests/fake_tiko.tiko" -x "$ROOT/bin/fake_tiko"
# ...and, by that name, for a compiler from before --look-only.
cp "$ROOT/bin/fake_tiko" "$ROOT/bin/fake_tiko_old"
"$TIKO" -w all -mt "$ROOT/tests/test_workspace.tiko" \
    "$ROOT/src/workspace/workspace.tiko" "$ROOT/src/workspace/symbol_index.tiko" "$ROOT/src/workspace/modules.tiko" "$ROOT/src/analysis/includes.tiko" \
    "$ROOT/src/workspace/index_builder.tiko" "$ROOT/src/workspace/metadata.tiko" "$ROOT/src/workspace/cincludes.tiko" \
    "$ROOT/src/utils/process.tiko" "$ROOT/src/json/json.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/diagnostics.tiko" \
    "$ROOT/src/utils/position.tiko" "$ROOT/src/utils/uri.tiko" "$ROOT/src/utils/logging.tiko" \
    -x "$ROOT/bin/test_workspace"
"$ROOT/bin/test_workspace" "$ROOT" || FAILED=1

echo "[10/14] signature tests"
"$TIKO" -w all -mt "$ROOT/tests/test_signature.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/signature.tiko" "$ROOT/src/analysis/intrinsics.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" "$ROOT/src/utils/position.tiko" \
    -x "$ROOT/bin/test_signature"
"$ROOT/bin/test_signature" || FAILED=1

echo "[11/14] semantic token tests"
"$TIKO" -w all -mt "$ROOT/tests/test_semantic.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/semantic.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" "$ROOT/src/utils/position.tiko" \
    -x "$ROOT/bin/test_semantic"
"$ROOT/bin/test_semantic" || FAILED=1

echo "[12/14] formatting tests"
"$TIKO" -w all -mt "$ROOT/tests/test_format.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/format.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" "$ROOT/src/utils/position.tiko" \
    -x "$ROOT/bin/test_format"
"$ROOT/bin/test_format" || FAILED=1

echo "[13/14] front-end tests: the linked-in compiler"
"$TIKO" -w all -mt "$ROOT/tests/test_frontend.tiko" "$ROOT/src/analysis/frontend.tiko" "$PARSER" \
    -x "$ROOT/bin/test_frontend" || exit 1
"$ROOT/bin/test_frontend" || FAILED=1

echo "[14/14] piped session against the real server"
"$TIKO" -w all -mt "$ROOT/tests/session_tool.tiko" \
    "$ROOT/src/json/json.tiko" "$ROOT/src/rpc/transport.tiko" "$ROOT/src/rpc/jsonrpc.tiko" \
    "$ROOT/src/lsp/protocol.tiko" "$ROOT/src/analysis/semantic.tiko" \
    "$ROOT/src/analysis/lexer.tiko" "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" "$ROOT/src/analysis/diagnostics.tiko" \
    "$ROOT/src/utils/position.tiko" "$ROOT/src/utils/logging.tiko" \
    "$ROOT/src/utils/uri.tiko" \
    -x "$ROOT/bin/session_tool"

"$ROOT/bin/session_tool" --write "$ROOT/bin/session.bin" "$ROOT/tests/fixtures/workspace"

# stderr is redirected only to keep the transcript readable; the server writes
# diagnostics there, never to stdout.
set +e
"$ROOT/bin/tiko-lsp" --log-level info \
    < "$ROOT/bin/session.bin" > "$ROOT/bin/captured.bin" 2> "$ROOT/bin/server.log"
SERVER_EXIT=$?
set -e

if [ "$SERVER_EXIT" -ne 0 ]; then
    echo "   FAIL  the server exited with $SERVER_EXIT, expected 0 after shutdown+exit"
    FAILED=1
else
    echo "   ok    the server exited 0 after shutdown+exit"
fi

"$ROOT/bin/session_tool" --check "$ROOT/bin/captured.bin" || FAILED=1

# Rename and references across modules, from the declaration: tests/fixtures/rename.
"$ROOT/bin/session_tool" --write-ren "$ROOT/bin/session-ren.bin" "$ROOT/tests/fixtures/rename"
"$ROOT/bin/tiko-lsp" --log-level debug \
    < "$ROOT/bin/session-ren.bin" > "$ROOT/bin/captured-ren.bin" 2> "$ROOT/bin/server-ren.log" || FAILED=1
"$ROOT/bin/session_tool" --check-ren "$ROOT/bin/captured-ren.bin" "$ROOT/tests/fixtures/rename" || FAILED=1

echo
if [ "$FAILED" -eq 0 ]; then
    echo "ALL SUITES PASSED"
    exit 0
fi
echo "SUITE FAILURES -- see above"
exit 1
