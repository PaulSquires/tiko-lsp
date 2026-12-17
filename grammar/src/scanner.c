#include "tree_sitter/parser.h"

// Four things the grammar cannot express.
//
// END OF FILE ENDS A LINE.
//
// A statement in tiko ends at a newline or a colon, and neither exists after
// the last line of a buffer that has no trailing newline -- which is every
// buffer being typed into. Without this the last statement parses as an error
// while it is being written, and the editor colours it as broken.
//
// The token is ZERO WIDTH, so it must only ever be reachable as the tail of a
// rule that has already consumed text; the grammar uses it through `_line_end`
// alone, never in a bare repetition.
//
// `interface` AND `inherits` ARE CONTEXTUAL WORDS.
//
// Neither is reserved -- fbc takes both as names, winddk.bi uses `interface`
// as a type, a field and a parameter, and tiko-lang's interface-as-name test
// keeps every such use. As a keyword token either one lexes as the keyword
// wherever a name is valid too (the `link`/`channel` trap), so `print
// interface` and `dim as long inherits = 2` break. Here each is a keyword
// only where the parser can take one (`valid_symbols`) AND a name follows on
// the line: `interface IAnimal`, `inherits Animal` -- not `inherits as long`,
// a field, nor `interface = 3`. Anything else is left to the lexer, which
// reads the word as an identifier.
//
// `derive` (tiko-lang RFC 0019) is the same kind of word: the head of a TYPE or
// CLASS body line, `derive equal, hash`, only where the parser can take it and a
// name follows -- `derive as int32` is a field named derive.
//
// `async` (tiko-lang design 0022) is contextual as `partial` is: the keyword only where the
// parser can take it AND `sub` or `function` follows -- `async function F( )`, `private
// async sub`, `declare async function`, `async function[ k ]( )` (a lambda). `dim as integer
// async`, `async = 1` and `async.Run( t )` keep it a name. `await` needs no token: it is a
// keyword only inside an async body, which highlights.scm answers.
//
// `generator` (design 0022 P2) the same way: the keyword only directly before a procedure
// word -- `generator function F( )`, `declare generator function`, `generator function[ k ](
// )`, and `generator sub`, which the compiler parses to refuse (TKO1403). `async generator
// function` (an async stream, P7) makes `async` the keyword too. `dim as int32 generator = 1`
// keeps it a name; `yield`, like `await`, is highlights.scm's.
//
// `for each await v in s` (design 0022 P7) is two tokens here, `each` and then `await`, right
// after `for` and only when what follows makes it the walk: `(` (a name list, refused
// TKO1412) or a name other than `in` (`byref` too, TKO1411). That is the compiler's rule outside
// an async body -- `for each await in xs` walks a variable named await -- and the scanner
// cannot see the body, so it is the rule everywhere.
//
// `as view` ENDS AT A WORD BOUNDARY.
//
// tiko's view-kind type, `type Lexer as view`, is a block where `type X as Y`
// is an alias. As one lexer token `as view` would also match the front of
// `type V as viewport`, and tree-sitter's regexes have no lookahead -- so the
// boundary after `view` is checked here, only where the parser can take it.

//
// `match` IS CONTEXTUAL (tiko-lang RFC-0001-match 5.2).
//
// It is a name everywhere fbc takes one -- `dim as long match`, `match = 3`,
// `sub match`, `match( 21 )`, the paren-less call `match 10`, and `end match`
// as END with an exit code. It is the keyword only where the parser can take
// one AND
//   * something follows it on its line (the subject), not `=`, `.` or `:`;
//   * the next non-blank line begins with `case` (the statement form) or holds
//     a `=>` outside brackets and strings (the value form); and
//   * an `end match` begins a later line before an unmatched `end select` --
//     which keeps `match 10` a call inside a SELECT arm followed by `case 2`.
// The two forms are two tokens, so the parser never has to guess which block
// it is in: the next line has already said.

enum TokenType {
    EOF_LINE_END,
    INTERFACE_KW,
    INHERITS_KW,
    AS_VIEW_KW,
    PARTIAL_KW,
    MATCH_KW,
    MATCH_VALUE_KW,
    DERIVE_KW,
    INTERP_TEXT,
    INTERP_TEXT_ESCAPED,
    ASYNC_KW,
    GENERATOR_KW,
    EACH_KW,
    FOR_AWAIT_KW,
};

// AN INTERPOLATED STRING'S TEXT, up to a hole, the closing quote or the line's end.
// '""' is a quote and '{{' / '}}' a brace, all text; a lone '"', '{' or '}' ends it
// (the '}' is then the parser's to refuse). In !$"..." a backslash protects the next
// byte -- never a brace, the compiler's rule (tiko-lang src/lexer/interp.tiko).
static bool scan_interp_text(TSLexer *lexer, bool escaped) {
    bool any = false;
    for (;;) {
        int32_t c = lexer->lookahead;
        if (lexer->eof(lexer) || c == '\n' || c == '\r') break;
        if (c == '"' || c == '{' || c == '}') {
            lexer->advance(lexer, false);
            if (lexer->lookahead != c) break;      // ends before it: mark_end is behind
            lexer->advance(lexer, false);
        } else if (escaped && c == '\\') {
            lexer->advance(lexer, false);
            int32_t d = lexer->lookahead;
            if (!lexer->eof(lexer) && d != '\n' && d != '\r' && d != '{' && d != '}') {
                lexer->advance(lexer, false);
            }
        } else {
            lexer->advance(lexer, false);
        }
        lexer->mark_end(lexer);
        any = true;
    }
    return any;
}

void *tree_sitter_tiko_external_scanner_create(void) { return NULL; }
void tree_sitter_tiko_external_scanner_destroy(void *payload) { }

unsigned tree_sitter_tiko_external_scanner_serialize(void *payload, char *buffer) { return 0; }
void tree_sitter_tiko_external_scanner_deserialize(void *payload, const char *buffer, unsigned length) { }

static bool is_ident_start(int32_t c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_';
}

static bool is_ident_char(int32_t c) {
    return is_ident_start(c) || (c >= '0' && c <= '9');
}

static bool same(const char *a, const char *b, int n) {
    for (int i = 0; i < n; i++) if (a[i] != b[i]) return false;
    return true;
}

static int32_t lower(int32_t c) {
    return (c >= 'A' && c <= 'Z') ? c + ('a' - 'A') : c;
}

// After the keyword: blanks, then a name that is not `as`.
static bool name_follows(TSLexer *lexer) {
    if (lexer->lookahead != ' ' && lexer->lookahead != '\t') return false;
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t') lexer->advance(lexer, false);
    if (!is_ident_start(lexer->lookahead)) return false;

    int32_t a = lower(lexer->lookahead);
    lexer->advance(lexer, false);
    if (a != 'a' || lower(lexer->lookahead) != 's') return true;
    lexer->advance(lexer, false);
    return is_ident_char(lexer->lookahead);     // `asset` is a name, `as` is not
}

// After a modifier: blanks, then a whole word, which is matched against `words` (lower case,
// NULL-ended). Its index there, or -1.
static int word_follows(TSLexer *lexer, const char *const *words) {
    if (lexer->lookahead != ' ' && lexer->lookahead != '\t') return -1;
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t') lexer->advance(lexer, false);
    char w[12];
    int n = 0;
    while (is_ident_char(lexer->lookahead)) {
        if (n == 11) return -1;
        w[n++] = (char)lower(lexer->lookahead);
        lexer->advance(lexer, false);
    }
    for (int i = 0; words[i]; i++) {
        int k = 0;
        while (words[i][k] && k < n && words[i][k] == w[k]) k++;
        if (k == n && !words[i][k]) return i;
    }
    return -1;
}

static const char *const PROC_WORDS[] = {
    "sub", "function", "property", "constructor", "destructor", "operator", NULL,
};
static const char *const ASYNC_NEXT[] = { "sub", "function", "generator", NULL };

// After `each` (in `for each`): blanks, `await`, then `(` or a name that is not `in`.
static bool each_await_follows(TSLexer *lexer) {
    static const char *const AWAIT[] = { "await", NULL };
    if (word_follows(lexer, AWAIT) < 0) return false;
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t') lexer->advance(lexer, false);
    if (lexer->lookahead == '(') return true;
    if (!is_ident_start(lexer->lookahead)) return false;
    if (lower(lexer->lookahead) != 'i') return true;
    lexer->advance(lexer, false);
    if (lower(lexer->lookahead) != 'n') return true;
    lexer->advance(lexer, false);
    return is_ident_char(lexer->lookahead);     // `index` is a name, `in` is not
}

// After `generator`: one of the six procedure words.
static bool proc_follows(TSLexer *lexer) {
    return word_follows(lexer, PROC_WORDS) >= 0;
}

// After `async`: `sub` or `function`, or `generator` and then a procedure word.
static bool async_follows(TSLexer *lexer) {
    int i = word_follows(lexer, ASYNC_NEXT);
    if (i < 0) return false;
    return i < 2 || proc_follows(lexer);
}

// After `partial`: blanks, then `type` or `class` with no name character after it. Only that
// makes it the keyword; `partial` is an ordinary name anywhere else.
static bool type_follows(TSLexer *lexer) {
    if (lexer->lookahead != ' ' && lexer->lookahead != '\t') return false;
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t') lexer->advance(lexer, false);
    const char *word = lower(lexer->lookahead) == 'c' ? "class" : "type";
    for (int i = 0; word[i]; i++) {
        if (lower(lexer->lookahead) != word[i]) return false;
        lexer->advance(lexer, false);
    }
    return !is_ident_char(lexer->lookahead);
}

// `as`, blanks, `view`, and no name character after it.
static bool scan_as_view(TSLexer *lexer) {
    if (lower(lexer->lookahead) != 'a') return false;
    lexer->advance(lexer, false);
    if (lower(lexer->lookahead) != 's') return false;
    lexer->advance(lexer, false);
    if (lexer->lookahead != ' ' && lexer->lookahead != '\t') return false;
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t') lexer->advance(lexer, false);
    const char *view = "view";
    for (int i = 0; i < 4; i++) {
        if (lower(lexer->lookahead) != view[i]) return false;
        lexer->advance(lexer, false);
    }
    if (is_ident_char(lexer->lookahead)) return false;     // `viewport` is a name
    lexer->mark_end(lexer);
    lexer->result_symbol = AS_VIEW_KW;
    return true;
}

// ---- `match`: everything below reads ahead and never consumes (mark_end is
// already behind the word).

static bool at_eof(TSLexer *lexer) { return lexer->eof(lexer); }

static void skip_blanks(TSLexer *lexer) {
    while (lexer->lookahead == ' ' || lexer->lookahead == '\t' || lexer->lookahead == '\r') {
        lexer->advance(lexer, false);
    }
}

// A word, lower-cased into `buf` (NUL-terminated); returns its length, or
// max + 1 when it is longer than `max`.
static int read_word(TSLexer *lexer, char *buf, int max) {
    int n = 0;
    while (is_ident_char(lexer->lookahead)) {
        if (n < max) buf[n] = (char)lower(lexer->lookahead);
        n++;
        lexer->advance(lexer, false);
    }
    if (n > max) n = max + 1;
    buf[n <= max ? n : max] = 0;
    return n;
}

// To just past the end of the LOGICAL line: a `_` ending a line (before any
// comment) carries it on. Strings and comments are stepped over. False at EOF.
static bool skip_line(TSLexer *lexer) {
    bool last_underscore = false;   // the last significant thing was a lone `_`
    int32_t prev = ' ';
    for (;;) {
        if (at_eof(lexer)) return false;
        int32_t c = lexer->lookahead;
        if (c == '\n') {
            lexer->advance(lexer, false);
            if (!last_underscore) return true;
            last_underscore = false;
            prev = ' ';
            continue;
        }
        if (c == '\'') {                                    // a comment to the line's end
            while (!at_eof(lexer) && lexer->lookahead != '\n') lexer->advance(lexer, false);
            continue;
        }
        if (c == '"') {
            lexer->advance(lexer, false);
            while (!at_eof(lexer) && lexer->lookahead != '"' && lexer->lookahead != '\n') {
                lexer->advance(lexer, false);
            }
            if (lexer->lookahead == '"') lexer->advance(lexer, false);
            last_underscore = false;
            prev = '"';
            continue;
        }
        if (c == ' ' || c == '\t' || c == '\r') {
            lexer->advance(lexer, false);
            prev = ' ';
            continue;
        }
        lexer->advance(lexer, false);
        last_underscore = c == '_' && !is_ident_char(prev) && !is_ident_char(lexer->lookahead);
        prev = c;
    }
}

// Does the rest of this line hold `=>` outside brackets and strings?
static bool line_has_arrow(TSLexer *lexer) {
    int depth = 0;
    while (!at_eof(lexer) && lexer->lookahead != '\n') {
        int32_t c = lexer->lookahead;
        if (c == '\'') return false;
        lexer->advance(lexer, false);
        if (c == '"') {
            while (!at_eof(lexer) && lexer->lookahead != '"' && lexer->lookahead != '\n') {
                lexer->advance(lexer, false);
            }
            if (lexer->lookahead == '"') lexer->advance(lexer, false);
        } else if (c == '(' || c == '[' || c == '{') {
            depth++;
        } else if (c == ')' || c == ']' || c == '}') {
            if (depth > 0) depth--;
        } else if (c == '=' && depth == 0 && lexer->lookahead == '>') {
            return true;
        }
    }
    return false;
}

// Does a line beginning with `end match` come before an unmatched `end select`?
// The lexer stands at the start of a line.
static bool end_match_follows(TSLexer *lexer) {
    int selects = 0;
    char word[8];
    for (;;) {
        skip_blanks(lexer);
        if (at_eof(lexer)) return false;
        int n = read_word(lexer, word, 6);
        if (n == 3 && same(word, "end", 3)) {
            if (lexer->lookahead == ' ' || lexer->lookahead == '\t') {
                skip_blanks(lexer);
                n = read_word(lexer, word, 6);
                if (n == 5 && same(word, "match", 5)) return true;
                if (n == 6 && same(word, "select", 6)) {
                    if (selects == 0) return false;
                    selects--;
                }
            }
        } else if (n == 6 && same(word, "select", 6)) {
            selects++;
        }
        if (!skip_line(lexer)) return false;
    }
}

// After the word `match` (mark_end already set): which form, if either?
static bool scan_match(TSLexer *lexer, bool want_stmt, bool want_value) {
    // A subject on the line. Not `match = 3`, `match.x`, `match:`, `match`,
    // nor a suffixed name, `match$`.
    int32_t c = lexer->lookahead;
    if (c == '$' || c == '%' || c == '&' || c == '!' || c == '#') return false;
    skip_blanks(lexer);
    c = lexer->lookahead;
    if (at_eof(lexer) || c == '\n' || c == '\'' || c == ':' || c == '=' || c == '.' ||
        c == ',' || c == ')' || c == ']' || c == '}' || c == ';') {
        return false;
    }
    if (c == '-') {
        lexer->advance(lexer, false);
        if (lexer->lookahead == '>') return false;          // `match->x`
    }
    if (!skip_line(lexer)) return false;

    // The next non-blank line, past comment-only ones.
    for (;;) {
        skip_blanks(lexer);
        if (at_eof(lexer)) return false;
        if (lexer->lookahead == '\n') { lexer->advance(lexer, false); continue; }
        if (lexer->lookahead == '\'') {
            if (!skip_line(lexer)) return false;
            continue;
        }
        break;
    }

    char word[8];
    int n = read_word(lexer, word, 4);
    enum TokenType found;
    if (n == 4 && same(word, "case", 4)) {
        if (!want_stmt) return false;
        found = MATCH_KW;
    } else {
        if (!want_value || !line_has_arrow(lexer)) return false;
        found = MATCH_VALUE_KW;
    }
    if (!skip_line(lexer)) return false;
    if (!end_match_follows(lexer)) return false;
    lexer->result_symbol = found;
    return true;
}

bool tree_sitter_tiko_external_scanner_scan(void *payload, TSLexer *lexer,
                                            const bool *valid_symbols) {
    if (valid_symbols[EOF_LINE_END] && lexer->eof(lexer)) {
        lexer->result_symbol = EOF_LINE_END;
        return true;
    }

    // Error recovery offers every token at once; a keyword guessed there
    // would only make the recovery worse.
    bool want_interface = valid_symbols[INTERFACE_KW];
    bool want_inherits = valid_symbols[INHERITS_KW];
    bool want_as_view = valid_symbols[AS_VIEW_KW];
    bool want_partial = valid_symbols[PARTIAL_KW];
    bool want_match = valid_symbols[MATCH_KW];
    bool want_match_value = valid_symbols[MATCH_VALUE_KW];
    bool want_derive = valid_symbols[DERIVE_KW];
    bool want_async = valid_symbols[ASYNC_KW];
    bool want_generator = valid_symbols[GENERATOR_KW];
    bool want_each = valid_symbols[EACH_KW];
    bool want_for_await = valid_symbols[FOR_AWAIT_KW];
    if (want_interface && want_inherits && valid_symbols[EOF_LINE_END]) return false;

    // Inside an interpolated string, and nowhere else: no blanks are skipped, they are text.
    if (valid_symbols[INTERP_TEXT] != valid_symbols[INTERP_TEXT_ESCAPED]) {
        bool escaped = valid_symbols[INTERP_TEXT_ESCAPED];
        if (!scan_interp_text(lexer, escaped)) return false;
        lexer->result_symbol = escaped ? INTERP_TEXT_ESCAPED : INTERP_TEXT;
        return true;
    }
    if (want_as_view && (want_interface || want_inherits)) return false;

    if (want_as_view) {
        while (lexer->lookahead == ' ' || lexer->lookahead == '\t' || lexer->lookahead == '\r') {
            lexer->advance(lexer, true);
        }
        return scan_as_view(lexer);
    }
    if (!want_interface && !want_inherits && !want_partial && !want_match && !want_match_value &&
        !want_derive && !want_async && !want_generator && !want_each && !want_for_await) {
        return false;
    }

    while (lexer->lookahead == ' ' || lexer->lookahead == '\t' || lexer->lookahead == '\r') {
        lexer->advance(lexer, true);
    }

    char word[10];
    int n = 0;
    while (is_ident_char(lexer->lookahead)) {
        if (n == 9) return false;
        word[n++] = (char)lower(lexer->lookahead);
        lexer->advance(lexer, false);
    }
    word[n] = 0;

    enum TokenType found;
    if (want_interface && n == 9 && same(word, "interface", 9)) {
        found = INTERFACE_KW;
    } else if (want_inherits && n == 8 && same(word, "inherits", 8)) {
        found = INHERITS_KW;
    } else if (want_derive && n == 6 && same(word, "derive", 6)) {
        found = DERIVE_KW;
    } else if (want_partial && n == 7 && same(word, "partial", 7)) {
        lexer->mark_end(lexer);
        if (!type_follows(lexer)) return false;
        lexer->result_symbol = PARTIAL_KW;
        return true;
    } else if (want_async && n == 5 && same(word, "async", 5)) {
        lexer->mark_end(lexer);
        if (!async_follows(lexer)) return false;
        lexer->result_symbol = ASYNC_KW;
        return true;
    } else if (want_each && n == 4 && same(word, "each", 4)) {
        lexer->mark_end(lexer);
        if (!each_await_follows(lexer)) return false;
        lexer->result_symbol = EACH_KW;
        return true;
    } else if (want_for_await && n == 5 && same(word, "await", 5)) {
        lexer->mark_end(lexer);
        lexer->result_symbol = FOR_AWAIT_KW;
        return true;
    } else if (want_generator && n == 9 && same(word, "generator", 9)) {
        lexer->mark_end(lexer);
        if (!proc_follows(lexer)) return false;
        lexer->result_symbol = GENERATOR_KW;
        return true;
    } else if ((want_match || want_match_value) && n == 5 && same(word, "match", 5)) {
        lexer->mark_end(lexer);
        return scan_match(lexer, want_match, want_match_value);
    } else {
        return false;
    }

    lexer->mark_end(lexer);
    if (!name_follows(lexer)) return false;
    lexer->result_symbol = found;
    return true;
}
