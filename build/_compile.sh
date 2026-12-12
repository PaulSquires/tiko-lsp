#!/bin/sh
# ============================================================================
#  Build bin/tiko-lsp (Linux x64).
#
#  Requires:
#    tiko         $TIKO_LSP_TIKO or ../tiko-lang/toolchains/tiko-linux/bin/tiko
#
#  JSON is cJSON, tiko's vendor/cJSON package, which the toolchain ships
#  prebuilt; src/json/json.tiko imports it 'link static'.
# ============================================================================
set -e

ROOT=$(cd "$(dirname "$0")/.." && pwd)
TIKO=${TIKO_LSP_TIKO:-"$ROOT/../tiko-lang/toolchains/tiko-linux/bin/tiko"}

[ -x "$TIKO" ] || TIKO=$(command -v tiko || true)
if [ -z "$TIKO" ] || [ ! -x "$TIKO" ]; then
    echo "tiko not found -- set TIKO_LSP_TIKO to the tiko compiler." >&2
    exit 1
fi

# tiko's front end, LINKED IN (src/analysis/frontend.ti): tiko-lang's static parser archive,
# built by THIS tiko -- 'TIKO_SEED=<it> build/build.sh Release --lib' in tiko-lang.
case "$(uname -s)-$(uname -m)" in
    Darwin-*)        TKP_PLAT=macos_arm64 ;;
    *-aarch64)       TKP_PLAT=linux_arm64 ;;
    *)               TKP_PLAT=linux_x86_64 ;;
esac
PARSER=${TIKO_LSP_PARSER:-"$ROOT/../tiko-lang/bin/parser_$TKP_PLAT.a"}
if [ ! -f "$PARSER" ]; then
    echo "parser archive not found: $PARSER -- build it in tiko-lang (build/build.sh Release --lib)" >&2
    echo "or set TIKO_LSP_PARSER." >&2
    exit 1
fi

mkdir -p "$ROOT/bin"

echo "Building tiko-lsp"
"$TIKO" -w all -mt \
    "$ROOT/src/main.tiko" \
    "$ROOT/src/json/json.tiko" \
    "$ROOT/src/rpc/transport.tiko" \
    "$ROOT/src/rpc/jsonrpc.tiko" \
    "$ROOT/src/lsp/protocol.tiko" \
    "$ROOT/src/lsp/dispatcher.tiko" \
    "$ROOT/src/lsp/publish.tiko" \
    "$ROOT/src/handlers/lifecycle.tiko" \
    "$ROOT/src/handlers/text_document.tiko" \
    "$ROOT/src/handlers/document_symbols.tiko" \
    "$ROOT/src/handlers/hover.tiko" \
    "$ROOT/src/handlers/definition.tiko" \
    "$ROOT/src/handlers/completion.tiko" \
    "$ROOT/src/handlers/workspace_symbols.tiko" \
    "$ROOT/src/handlers/references.tiko" \
    "$ROOT/src/handlers/rename.tiko" \
    "$ROOT/src/handlers/signature_help.tiko" \
    "$ROOT/src/handlers/semantic_tokens.tiko" \
    "$ROOT/src/handlers/inlay_hints.tiko" \
    "$ROOT/src/handlers/formatting.tiko" \
    "$ROOT/src/handlers/code_action.tiko" \
    "$ROOT/src/handlers/watched_files.tiko" \
    "$ROOT/src/handlers/tiko_metadata.tiko" \
    "$ROOT/src/document/document.tiko" \
    "$ROOT/src/document/document_manager.tiko" \
    "$ROOT/src/analysis/lexer.tiko" \
    "$ROOT/src/analysis/parser.tiko" \
    "$ROOT/src/analysis/symbols.tiko" \
    "$ROOT/src/analysis/completion.tiko" \
    "$ROOT/src/analysis/intrinsics.tiko" \
    "$ROOT/src/analysis/includes.tiko" \
    "$ROOT/src/analysis/signature.tiko" \
    "$ROOT/src/analysis/semantic.tiko" \
    "$ROOT/src/analysis/format.tiko" \
    "$ROOT/src/analysis/frontend.tiko" \
    "$ROOT/src/analysis/compilerdiag.tiko" \
    "$ROOT/src/analysis/resolvedrefs.tiko" \
    "$ROOT/src/workspace/workspace.tiko" \
    "$ROOT/src/workspace/symbol_index.tiko" \
    "$ROOT/src/workspace/modules.tiko" \
    "$ROOT/src/workspace/index_builder.tiko" \
    "$ROOT/src/workspace/metadata.tiko" \
    "$ROOT/src/workspace/cincludes.tiko" \
    "$ROOT/src/utils/process.tiko" \
    "$ROOT/src/analysis/diagnostics.tiko" \
    "$ROOT/src/utils/logging.tiko" \
    "$ROOT/src/utils/position.tiko" \
    "$ROOT/src/utils/uri.tiko" \
    "$PARSER" \
    -x "$ROOT/bin/tiko-lsp"

echo "Built $ROOT/bin/tiko-lsp"
