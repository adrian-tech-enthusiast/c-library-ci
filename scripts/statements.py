#!/usr/bin/env python3
"""List the statements of C files that are not written the family's way.

Each line does one thing, and each function can be read in one pass. The
script looks at what a statement does; style.awk looks at how a line is laid
out. It prints each place with its file and line and what to write there, and
ends with 1 when there is one.

Usage:
    statements.py include/*.h src/*.c
"""
import re
import sys
from collections import namedtuple

MAX_BODY_LINES = 50   # The code lines of a function that still fit one screen.
MAX_LEVELS = 3        # The blocks inside one another that a reader can follow.
MAX_TESTS = 3         # The tests one condition can join without a name.

TOKEN = re.compile(r"""
    (?P<comment>//[^\n]*|/\*.*?\*/)
  | (?P<directive>^[ \t]*\#(?:[^\n]*\\\n)*[^\n]*)
  | (?P<string>"(?:\\.|[^"\\\n])*")
  | (?P<character>'(?:\\.|[^'\\\n])*')
  | (?P<space>\n|[^\S\n]+)
  | (?P<number>\.?\d(?:[eEpP][+-]|[\w.])*)
  | (?P<word>[A-Za-z_]\w*)
  | (?P<mark>\.\.\.|<<=|>>=|->|\+\+|--|<<|>>|<=|>=|==|!=|&&|\|\||[-+*/%&|^]=|.)
""", re.S | re.X | re.M)
Token = namedtuple("Token", "kind text line")

STEPS = ("++", "--")
ASSIGNMENTS = ("=", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<=", ">>=")
LOOPS_AND_CONDITIONS = ("if", "for", "while", "switch")
# The words a "(" can follow without being a call.
NOT_CALLS = {
    "if", "for", "while", "switch", "return", "else", "do", "case", "sizeof", "defined", "_Alignof", "_Generic", "_Static_assert", "__attribute__", "typeof",
    "void", "char", "short", "int", "long", "float", "double", "signed", "unsigned", "_Bool", "const", "volatile", "restrict", "static", "extern", "inline",
    "struct", "union", "enum",
}
# UINT64_C(1) writes a number; it does nothing.
NUMBER_MACRO = re.compile(r"U?INT(8|16|32|64|MAX)_C$")
UNWANTED_CALLS = {
    "calloc": "use malloc() and set each value in a loop, not calloc().",
    "gets": "use fgets(), which knows how much fits.",
    "strtok": "strtok() changes its text and keeps it between calls: search with strchr().",
    "gcvt": "use snprintf(), which knows how much fits.",
    "strdup": "C11 has no strdup(): use strlen(), malloc() and memcpy().",
    "strndup": "C11 has no strndup(): use malloc() and memcpy().",
    "random": "C11 has no random(): use rand().",
    "srandom": "C11 has no srandom(): use srand().",
    "access": "C11 has no access(): open the file with fopen().",
}
SYSTEM_MACRO = re.compile(r"\s*#\s*define\s+(_GNU_SOURCE|_DEFAULT_SOURCE|_BSD_SOURCE|_XOPEN_SOURCE)\b")
MACRO_WITH_PARAMETERS = re.compile(r"\s*#\s*define\s+\w+\(")


class Source:
    """The code of one C file: its tokens, and which braces hold a list."""

    def __init__(self, text):
        self.tokens = []       # The code, without comments and directives.
        self.directives = []   # The lines that start with #.
        self.note_lines = set()   # The lines with a comment or a directive.
        line = 1
        for match in TOKEN.finditer(text):
            token = Token(match.lastgroup, match.group(), line)
            line += token.text.count("\n")
            if token.kind in ("comment", "directive"):
                self.note_lines.update(range(token.line, line + 1))
            if token.kind == "directive":
                self.directives.append(token)
            elif token.kind not in ("comment", "space"):
                self.tokens.append(token)
        self.closing = {}      # The index of each bracket's partner.
        self.is_list = {}      # For each {, whether it starts a list of values.
        self.unpaired_line = 0   # The first line with a bracket on its own.
        self._pair_brackets()

    def text(self, index):
        """Return the text of a token, or "" outside the file."""
        return self.tokens[index].text if 0 <= index < len(self.tokens) else ""

    def _pair_brackets(self):
        open_brackets = []
        for index, token in enumerate(self.tokens):
            if token.kind != "mark":
                continue
            if token.text in ("(", "[", "{"):
                if token.text == "{":
                    outer = [k for k in open_brackets if self.text(k) == "{"]
                    self.is_list[index] = self._starts_list(index, outer[-1] if outer else None)
                open_brackets.append(index)
            elif token.text in (")", "]", "}"):
                start = open_brackets.pop() if open_brackets else index
                if self.text(start) + token.text not in ("()", "[]", "{}"):
                    self.unpaired_line = token.line
                    return
                self.closing[start] = index
                self.closing[index] = start
        if open_brackets:
            self.unpaired_line = self.tokens[open_brackets[0]].line

    def _starts_list(self, index, outer):
        """Tell whether the { at index starts a list of values, not a block."""
        before = self.text(index - 1)
        if before == ")":
            # A function or a loop has a word before the (, and a cast doesn't.
            named = self.tokens[self.closing[index - 1] - 1]
            return named.kind != "word" or named.text in ("return", "sizeof")
        if self.text(index - 2) == "enum":
            return True
        return before in ("=", ",", "(", "]") or (before == "{" and outer is not None and self.is_list[outer])

    def statements(self):
        """Yield each statement as its first index and the one after its last."""
        start = 0
        index = 0
        while index < len(self.tokens):
            text = self.text(index)
            if text in ("(", "[") or (text == "{" and self.is_list[index]):
                index = self.closing[index]
            elif text in (";", "{", "}") or (text == ":" and self.text(start) in ("case", "default")):
                if index > start:
                    yield start, index
                start = index + 1
            index += 1

    def functions(self):
        """Yield the name's index and the braces' indexes of each function."""
        index = 0
        while index < len(self.tokens):
            if self.text(index) == "{":
                end = self.closing[index]
                if self.text(index - 1) == ")" and not self.is_list[index]:
                    yield self.closing[index - 1] - 1, index, end
                index = end
            index += 1


def find_split_lines(source):
    """Find the statements, and the values of a list, that take several lines."""
    problems = []

    def check_run(run):
        first, last = source.tokens[run[0]].line, source.tokens[run[-1]].line
        # A note beside a part of the statement keeps the parts apart.
        if first != last and not source.note_lines.intersection(range(first, last)):
            problems.append((first, "write the whole statement on one line."))

    run = []
    depth = 0
    for index, token in enumerate(source.tokens):
        run.append(index)
        if token.kind != "mark":
            continue
        depth += (token.text in ("(", "[")) - (token.text in (")", "]"))
        ends_label = token.text == ":" and source.text(run[0]) in ("case", "default")
        ends_run = token.text == "{" or (depth == 0 and token.text == ";") or ends_label or (token.text == "," and is_value_end(source, index))
        if token.text == "}":
            if len(run) > 1:
                check_run(run[:-1])
            # "};" and "} while (x);" go on after the }; after a block, most don't.
            goes_on = source.is_list[source.closing[index]] or (index + 1 < len(source.tokens) and source.tokens[index + 1].line == token.line)
            run = [index] if goes_on else []
        elif ends_run:
            check_run(run)
            run = []
        if token.text == "{" and source.is_list[index]:
            end = source.closing[index]
            starts_beside = source.tokens[index + 1].line == token.line
            if starts_beside and source.tokens[end].line != token.line:
                problems.append((token.line, "write the list on one line, or each value on a line of its own."))
        elif token.text == "{" and source.text(index + 1) != "}" and source.tokens[index + 1].line == token.line:
            problems.append((token.line, "put the body between { and }, on lines of its own."))
    return problems


def is_value_end(source, index):
    """Tell whether the comma at index ends a value of a list."""
    k = index - 1
    while k >= 0:
        text = source.text(k)
        if text in (")", "]", "}"):
            k = source.closing[k]
        elif text == "{":
            return source.is_list[k]
        elif text in ("(", "[", ";"):
            return False
        k -= 1
    return False


def find_shared_lines(source):
    """Find the lines with more than one statement, and the bodies without { }."""
    problems = []
    last_line = 0
    for start, end in source.statements():
        if source.text(end) == ";":
            line = source.tokens[end].line
            if line == last_line:
                problems.append((line, "write one statement on each line."))
            last_line = line
        for k in range(start, end):
            body = body_start(source, k)
            if body is None or source.text(body) in ("{", "if" if source.text(k) == "else" else "{"):
                continue
            ends_do_loop = source.text(k) == "while" and source.text(k - 1) == "}"
            if source.tokens[body].line > source.tokens[body - 1].line and not ends_do_loop:
                problems.append((source.tokens[k].line, "put the body between { and }, on lines of its own."))
    return problems


def body_start(source, index):
    """Return where the body of the loop or condition at index starts, or None."""
    if source.text(index) in LOOPS_AND_CONDITIONS and source.text(index + 1) == "(":
        body = source.closing[index + 1] + 1
    elif source.text(index) in ("else", "do"):
        body = index + 1
    else:
        return None
    return body if body < len(source.tokens) else None


def split_at(source, start, end, mark):
    """Split the tokens from start to end at each mark outside brackets."""
    parts = []
    first = start
    k = start
    while k < end:
        if source.text(k) in ("(", "[", "{"):
            k = source.closing[k]
        elif source.text(k) == mark:
            parts.append((first, k))
            first = k + 1
        k += 1
    parts.append((first, end))
    return parts


def find_steps(source):
    """Find each ++ or -- that isn't a statement, or the last part of a for."""
    problems = []
    for start, end in source.statements():
        parts = [(start, end)]
        if source.text(start) == "for" and source.text(start + 1) == "(":
            clauses = split_at(source, start + 2, source.closing[start + 1], ";")
            parts = clauses[:2] + split_at(source, *clauses[-1], ",")
        for first, last in parts:
            steps = [k for k in range(first, last) if source.text(k) in STEPS]
            if not steps or is_plain_step(source, first, last, steps):
                continue
            k = steps[0]
            if source.text(k - 2) == "*" or source.text(k - 1) == "*":
                problems.append((source.tokens[k].line, "read the array with [i]; don't walk a pointer."))
            else:
                problems.append((source.tokens[k].line, "put the " + source.text(k) + " on a line of its own."))
    return problems


def is_plain_step(source, first, last, steps):
    """Tell whether the tokens are one variable and its ++ or --, and no more."""
    if len(steps) > 1 or steps[0] not in (first, last - 1) or source.text(first) == "return":
        return False
    k = first
    while k < last:
        token = source.tokens[k]
        if token.text in ("(", "["):
            k = source.closing[k]
        elif token.kind != "word" and token.text not in (".", "->") + STEPS:
            return False
        k += 1
    return True


def find_unclear_conditions(source):
    """Find each assignment in a condition, and each ! before a plain variable."""
    problems = []
    for k, token in enumerate(source.tokens):
        if token.text in ("if", "while") and source.text(k + 1) == "(":
            inside = range(k + 2, source.closing[k + 1])
            if any(source.tokens[i].kind == "mark" and source.text(i) in ASSIGNMENTS for i in inside):
                problems.append((token.line, "set the variable on the line before the condition."))
        if token.text == "!" and k + 1 < len(source.tokens) and source.tokens[k + 1].kind == "word":
            i = k + 2
            while source.text(i) in (".", "->", "["):
                i = source.closing[i] + 1 if source.text(i) == "[" else i + 2
            if source.text(i) != "(":
                problems.append((token.line, "compare with == NULL or == 0, not with a !."))
    return problems


def called_name(source, index):
    """Return the name of the function the ( at index calls, or ""."""
    name = source.tokens[index - 1] if index > 0 else None
    if name is None or name.kind != "word" or name.text in NOT_CALLS or NUMBER_MACRO.match(name.text):
        return ""
    # size_t (*next)(void) declares a pointer to a function.
    if source.text(index + 1) == "*" and source.text(source.closing[index] + 1) == "(":
        return ""
    return name.text


def find_calls(source):
    """Find each call inside another call, and each call of an unwanted function."""
    problems = []
    for index, token in enumerate(source.tokens):
        if token.text != "(":
            continue
        name = called_name(source, index)
        if name in UNWANTED_CALLS:
            problems.append((token.line, UNWANTED_CALLS[name]))
        if name == "realloc" and loses_old_block(source, index):
            problems.append((token.line, "keep the old pointer until realloc() has worked: give the result another name."))
        end = source.closing[index]
        if name == "":
            continue
        for k in range(index + 1, end):
            inner = called_name(source, k) if source.text(k) == "(" else ""
            if inner != "":
                problems.append((source.tokens[k].line, "call " + inner + "() on a line of its own, not inside " + name + "()."))
    return problems


def loses_old_block(source, index):
    """Tell whether realloc()'s result goes where its first argument was."""
    first_argument = split_at(source, index + 1, source.closing[index], ",")[0]
    argument = [source.text(k) for k in range(*first_argument)]
    equals = index - 2
    target = [source.text(k) for k in range(equals - len(argument), equals)]
    return source.text(equals) == "=" and target == argument


def find_long_functions(source):
    """Find what makes a function too much to read in one pass."""
    problems = []
    for name, start, end in source.functions():
        title = source.text(name) + "()"
        first, last = source.tokens[start].line, source.tokens[end].line
        body_lines = {token.line for token in source.tokens[start:end] if first < token.line < last}
        if len(body_lines) > MAX_BODY_LINES:
            problems.append((source.tokens[name].line, f"{title} has {len(body_lines)} lines of code; split it, at most {MAX_BODY_LINES}."))
        level = 0
        for k in range(start + 1, end):
            if source.text(k) == "{" and not source.is_list[k]:
                level += 1
                if level == MAX_LEVELS + 1:
                    problems.append((source.tokens[k].line, f"{title} has more than {MAX_LEVELS} blocks inside one another; move the inner one into a function."))
            elif source.text(k) == "}" and not source.is_list[source.closing[k]]:
                level -= 1
    return problems


def find_crowded_statements(source):
    """Find the statements that join too many tests or choices."""
    problems = []
    bodies = [(start, end) for name, start, end in source.functions()]
    predicates = [body for body in bodies if is_predicate(source, *body)]
    for start, end in source.statements():
        texts = [token.text for token in source.tokens[start:end] if token.kind == "mark"]
        line = source.tokens[start].line
        test_count = 1 + texts.count("&&") + texts.count("||")
        has_name = any(first < start < last for first, last in predicates)
        if test_count > MAX_TESTS and not has_name:
            problems.append((line, f"the statement joins {test_count} tests; move them into a function with a name, at most {MAX_TESTS}."))
        if texts.count("?") > 1:
            problems.append((line, "one ?: stands inside another; give the inner choice a name, or use an if."))
    return problems


def is_predicate(source, start, end):
    """Tell whether a function only gives the answer to a question."""
    texts = [token.text for token in source.tokens[start + 1:end]]
    if {"for", "while", "switch", "else", "do"}.intersection(texts) or not 1 <= texts.count(";") <= 2:
        return False
    return texts.count("return") == texts.count(";")


def find_directives(source):
    """Find the macros that a function or plain C11 makes needless."""
    problems = []
    for token in source.directives:
        if MACRO_WITH_PARAMETERS.match(token.text):
            problems.append((token.line, "write a static function, not a macro with parameters."))
        if SYSTEM_MACRO.match(token.text):
            problems.append((token.line, "leave this macro out: the code is plain C11."))
    for token in source.tokens:
        if token.kind == "word" and token.text == "goto":
            problems.append((token.line, "leave goto out: use a function and return."))
    return problems


def find_messages(source, path):
    """Find the library's messages on stderr that don't start with "Error: "."""
    problems = []
    if not re.search(r"(^|/)(src|include)/", path):
        return problems
    for k in range(len(source.tokens) - 4):
        words = [source.text(i) for i in range(k, k + 4)]
        message = source.text(k + 4)
        # A message made of parts starts with %s, and a list's rows with spaces.
        if words == ["fprintf", "(", "stderr", ","] and message.startswith('"') and not message.startswith(('"Error: ', '"%s', '"  ')):
            problems.append((source.tokens[k].line, 'start the message with "Error: ".'))
    return problems


def check_file(path):
    """Return each problem of a file as its line and what to do."""
    with open(path, encoding="utf-8", errors="replace") as file:
        source = Source(file.read())
    if source.unpaired_line > 0:
        return [(source.unpaired_line, "a bracket has no partner; each branch of an #if must have both.")]
    problems = find_messages(source, path)
    for find in (find_split_lines, find_shared_lines, find_steps, find_unclear_conditions, find_calls, find_long_functions, find_crowded_statements, find_directives):
        problems += find(source)
    return sorted(set(problems))


def main(paths):
    """Print the problems of every file, and return the exit code."""
    exit_code = 0
    for path in paths:
        for line, problem in check_file(path):
            print(f"{path}:{line}: {problem}")
            exit_code = 1
    return exit_code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
