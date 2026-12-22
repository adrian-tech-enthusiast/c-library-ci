# @file names.awk
# @brief Lists the names in C code that are not written the family's way.
#
# Structs, functions, members, variables and files are in snake_case. Macros
# and the values of an enum are in capitals. It reads C files, and the C blocks
# of a README, and prints each wrong name once, where it stands first. It ends
# with 1 when there is one.
#
# What it can't tell: whether a name all in capitals is a macro or a variable,
# when the type before it comes from a typedef.
#
# Variables:
#   allowed_names      the names to leave out, separated by spaces
#   function_prefixes  what a function in include/ starts with, such as
#                      "vector matrix"; empty leaves this check out
#
# @usage
#   awk -v allowed_names='' -v function_prefixes='' -f names.awk src/*.c;

BEGIN {
  allowed_count = split(allowed_names, allowed_list, " ");
  for (i = 1; i <= allowed_count; i++) {
    is_allowed[allowed_list[i]] = 1;
  }
  type_count = split("char short int long float double void signed unsigned size_t", type_list, " ");
  for (i = 1; i <= type_count; i++) {
    is_type[type_list[i]] = 1;
  }
  prefix_pattern = function_prefixes;
  gsub(/ +/, "|", prefix_pattern);
  prefix_pattern = "^(" prefix_pattern ")_";
  wrong_count = 0;
}

# Print a wrong name, the first time only. The names that begin with two
# underscores, or with one and a capital, belong to the compiler.
function report(name, problem) {
  if (name in is_reported || name in is_allowed || name ~ /^_[A-Z_]/) {
    return;
  }
  is_reported[name] = 1;
  wrong_count++;
  printf "%s:%d: %s %s\n", FILENAME, FNR, name, problem;
}

# Return a line without its comments, and with every text and character empty.
function remove_texts(line,    code, mark, text_pattern) {
  code = "";
  while (line != "") {
    if (in_comment) {
      if (!match(line, /\*\//)) {
        return code;
      }
      in_comment = 0;
      line = substr(line, RSTART + RLENGTH);
      continue;
    }
    if (!match(line, /\/\/|\/\*|["']/)) {
      return code line;
    }
    mark = substr(line, RSTART, RLENGTH);
    code = code substr(line, 1, RSTART - 1) " ";
    line = substr(line, RSTART + RLENGTH);
    if (mark == "//") {
      return code;
    }
    if (mark == "/*") {
      in_comment = 1;
      continue;
    }
    text_pattern = mark == "\"" ? "^([^\"\\\\]|\\\\.)*\"" : "^([^'\\\\]|\\\\.)*'";
    if (!match(line, text_pattern)) {
      return code;
    }
    code = code "\"";
    line = substr(line, RSTART + RLENGTH);
  }
  return code;
}

# Forget the code before this token: a file or a block starts.
function start_code() {
  in_comment = 0;
  in_directive = 0;
  enum_step = "";
  braces = 0;
  parentheses = 0;
  previous = "";
  before_previous = "";
}

# Tell whether a token is a type: one of C's own, or "struct <tag>".
function names_type(token) {
  return token in is_type || token ~ / /;
}

# Check a name where it stands: the two tokens before it say what it is.
function check_name(name) {
  is_used[name] = 1;
  if (enum_step == "value") {
    enum_step = "after value";
    if (name ~ /[a-z]/) {
      report(name, "is a value of an enum: write it in capitals.");
    }
    return;
  }
  if (previous ~ /^(struct|union|enum)$/ && name ~ /[A-Z]/) {
    report(name, "is the name of a type, after \"" previous "\": write it in snake_case.");
    return;
  }
  if (name ~ /[a-z]/ && name ~ /[A-Z]/ && name !~ /^(PRI|SCN)[a-zA-Z]/) {
    report(name, "has capitals and small letters: write it in snake_case.");
    return;
  }
  if (name ~ /^[A-Z]/ && (names_type(previous) || (previous == "*" && names_type(before_previous)))) {
    report(name, "is a function or a variable: write it in snake_case.");
  }
}

# Follow the values of an enum, and the depth of the code.
function follow(token) {
  if (token == "enum") {
    enum_step = "name";
    enum_parentheses = parentheses;
  } else if (enum_step == "name" && token == "{") {
    enum_step = "value";
  } else if (enum_step == "name" && token !~ /^[A-Za-z_]/) {
    enum_step = "";
  } else if (enum_step == "after value" && token == "," && parentheses == enum_parentheses) {
    enum_step = "value";
  } else if (token == "}") {
    enum_step = "";
  }
  braces += (token == "{") - (token == "}");
  parentheses += (token == "(") - (token == ")");
}

# Check that a public function starts with one of the library's prefixes. It
# is a name before a parenthesis, after its type, outside every other one.
function check_prefix() {
  if (function_prefixes == "" || FILENAME !~ /^include\// || braces > 0 || parentheses > 0) {
    return;
  }
  if (previous ~ /^[A-Za-z_]/ && before_previous ~ /^([A-Za-z_].*|\*)$/ && previous !~ prefix_pattern) {
    report(previous, "is a public function: start it with a prefix of the library, " function_prefixes ".");
  }
}

FNR == 1 {
  start_code();
  in_block = FILENAME !~ /\.md$/;
  file_name = FILENAME;
  sub(/^.*\//, "", file_name);
  if (in_block && file_name !~ /^[a-z0-9_]+\.[ch]$/) {
    report(file_name, "is a file: write its name in snake_case.");
  }
}

# The lines of a README outside its C blocks are not code.
FILENAME ~ /\.md$/ && /^[ \t]*```/ {
  in_block = !in_block && /^[ \t]*```[cC][ \t]*$/;
  start_code();
  next;
}
!in_block {
  next;
}

{
  code = remove_texts($0);
  starts_directive = !in_directive && code ~ /^[ \t]*#/;
  if (starts_directive && code ~ /^[ \t]*#[ \t]*(include|error|warning|pragma)/) {
    next;
  }
  if (starts_directive && match(code, /^[ \t]*#[ \t]*define[ \t]+/)) {
    code = substr(code, RSTART + RLENGTH);
    match(code, /^[A-Za-z0-9_]+/);
    macro = substr(code, 1, RLENGTH);
    code = substr(code, RLENGTH + 1);
    is_used[macro] = 1;
    if (macro ~ /[a-z]/) {
      report(macro, "is a macro: write it in capitals.");
    }
  }
  is_directive = starts_directive || in_directive;
  in_directive = is_directive && $0 ~ /\\$/;

  # Read the tokens: a name, a number, or one other character.
  while (match(code, /[A-Za-z_][A-Za-z0-9_]*|[0-9][A-Za-z0-9_.]*|[^ \tA-Za-z0-9_]/)) {
    token = substr(code, RSTART, RLENGTH);
    code = substr(code, RSTART + RLENGTH);
    if (token == "(") {
      check_prefix();
    }
    if (token ~ /^[A-Za-z_]/) {
      check_name(token);
    }
    # A macro's text isn't code of the file yet.
    if (!is_directive) {
      follow(token);
      if (previous ~ /^(struct|union|enum)$/ && token ~ /^[A-Za-z_]/) {
        # Keep a struct and its tag as one token, the type.
        previous = previous " " token;
      } else {
        before_previous = previous;
        previous = token;
      }
    }
  }
}

END {
  for (i = 1; i <= allowed_count; i++) {
    if (!(allowed_list[i] in is_used)) {
      printf "library.conf: ALLOWED_NAMES holds %s, which is not in the code.\n", allowed_list[i];
      wrong_count++;
    }
  }
  exit wrong_count > 0;
}
