# @file style.awk
# @brief Lists the places in C files that are not written the family's way.
#
# It checks the layout of a line, the include guard of a header, the form of
# each comment, and that each doc comment says what the code under it says: the
# type and name of every parameter and field, and the type of the result. It
# prints each place with its file and line, and ends with 1 when there is one.
#
# Outside a function every comment is a doc comment, /** ... */; inside one, a
# // comment stands above each step. A note at the end of a line is a // too.
#
# A function, its parameters and its opening brace stand on one line, so one
# line holds all that a doc comment has to match.
#
# @usage
#   awk -f code.awk -f style.awk include/*.h src/*.c;

BEGIN {
  types = "(const )?(unsigned |signed )?(void|char|short|int|long|long long|long int|long double|float|double|size_t|FILE|unsigned|u?int[0-9]+_t|(struct|enum|union) [a-z_0-9]+)";
  function_line = "^[A-Za-z_][A-Za-z_0-9 *]*[ *][A-Za-z_0-9]+\\(.*\\) ?[;{]$";
  wrong_count = 0;
}

# Print a problem of the current line.
function report(problem) {
  wrong_count++;
  printf "%s:%d: %s\n", FILENAME, FNR, problem;
}

# Tell whether a file can be read.
function file_exists(path,    line, status) {
  status = (getline line < path);
  close(path);
  return status >= 0;
}

# Return the name a header's include guard has: JSON_H for json.h.
function guard_name(path,    name) {
  name = path;
  sub(/^.*\//, "", name);
  gsub(/[^A-Za-z0-9]/, "_", name);
  return toupper(name);
}

# Split the parameters of a function into the list "parameter", and return
# how many there are. A comma inside parentheses belongs to a parameter.
function split_parameters(text,    count, depth, i, letter, current) {
  count = 0;
  depth = 0;
  current = "";
  for (i = 1; i <= length(text) + 1; i++) {
    letter = i <= length(text) ? substr(text, i, 1) : ",";
    if (letter == "," && depth == 0) {
      gsub(/^ +| +$/, "", current);
      if (current != "" && current != "void") {
        parameter[++count] = current;
      }
      current = "";
      continue;
    }
    depth += (letter == "(" || letter == "[") - (letter == ")" || letter == "]");
    current = current letter;
  }
  return count;
}

# Check the doc comment above a function against the function's own line.
function check_function(line,    open_at, start, result, text, count, i) {
  open_at = index(line, "(");
  start = substr(line, 1, open_at - 1);
  text = substr(line, open_at + 1);
  sub(/\) ?[;{]$/, "", text);
  if (comment_kind == "line" && line ~ /\{$/) {
    return;
  }
  if (comment_kind == "" && line ~ /\{$/) {
    report("the function has no doc comment.");
    return;
  }
  if (comment_kind != "doc" || doc_is_inherited) {
    return;
  }
  count = split_parameters(text);
  if (count != doc_parameter_count) {
    report("the doc comment has " doc_parameter_count " @param, and the function " count " parameters.");
  } else {
    for (i = 1; i <= count; i++) {
      if (parameter[i] != doc_parameter[i]) {
        report("the doc comment says \"@param " doc_parameter[i] "\": write \"@param " parameter[i] "\".");
      }
    }
  }
  result = start;
  sub(/[A-Za-z_0-9]+$/, "", result);
  gsub(/(^|[ ])(static|inline|extern) /, " ", result);
  gsub(/(^|[ ])(static|inline|extern) /, " ", result);
  gsub(/^ +| +$/, "", result);
  sub(/ +\*/, "*", result);
  if (result == "void" && doc_has_return) {
    report("the doc comment has a @return, and the function returns nothing.");
  }
  if (result != "void" && doc_return != result) {
    report("the doc comment says \"@return " doc_return "\": write \"@return " result "\".");
  }
}

# Check the doc comment of a field: @var, its type and its name.
function check_field(code,    field) {
  field = code;
  gsub(/^ +|;.*$/, "", field);
  if (comment_kind != "doc") {
    report("the field has no doc comment.");
    return;
  }
  if (doc_field != field "." && field !~ /,/) {
    report("the doc comment of the field says \"@var " doc_field "\": write \"@var " field ".\".");
  }
}

# Check the form of a comment: which marks it has, and where they stand.
function check_comment_form(line,    is_doc_start) {
  is_doc_start = !starts_in_comment && line ~ /^ *\/\*\*/;
  if (!starts_in_comment && line ~ /^ *\/\// && !in_function) {
    report("write a comment outside a function as a doc comment, /** ... */.");
  }
  if (!starts_in_comment && has_plain_comment(line)) {
    report("write // for a step or a note, and /** ... */ for the rest; never /* ... */.");
  }
  if (is_doc_start && in_function) {
    report("write the comment of a step with //.");
  }
  if (line ~ /\{@inheritdoc\}/) {
    return;
  }
  if (is_doc_start && line !~ /^ *\/\*\*$/) {
    report("write /** on a line of its own, and the text under it.");
  }
  if (starts_in_comment && !in_comment && line !~ /^ *\*\/$/) {
    report("write */ on a line of its own.");
  }
}

# Return a line without its // comment, and with a 0 for every text.
function without_texts(line,    text) {
  text = line;
  gsub(/"([^"\\]|\\.)*"|'([^'\\]|\\.)*'/, "0", text);
  sub(/ *\/\/.*$/, "", text);
  return text;
}

# Tell whether a line starts a comment with /* and not with /**, or puts a
# /** after code.
function has_plain_comment(line,    text) {
  text = without_texts(line);
  return text ~ /\/\*/ && text !~ /^ *\/\*\*/;
}

# Forget the comment before this line.
function forget_comment() {
  comment_kind = "";
  doc_is_inherited = 0;
  doc_parameter_count = 0;
  doc_has_return = 0;
  doc_return = "";
  doc_field = "";
}

# Read one line of a doc comment.
function read_comment(line,    text) {
  text = line;
  sub(/^ *(\/\*\*|\*\/|\*)? ?/, "", text);
  if (line ~ /^ *\/\*\*/) {
    forget_comment();
    comment_kind = "doc";
  }
  if (line ~ /\{@inheritdoc\}/) {
    doc_is_inherited = 1;
    if (line !~ /^ *\/\*\* \{@inheritdoc\} \*\/$/ && !is_file_comment) {
      report("write /** {@inheritdoc} */ on one line.");
    }
  }
  if (text ~ /^@file /) {
    is_file_comment = 1;
  }
  if (sub(/^@param /, "", text)) {
    doc_parameter[++doc_parameter_count] = text;
  } else if (sub(/^@return ?/, "", text)) {
    doc_has_return = 1;
    doc_return = text;
  } else if (sub(/^@var ?/, "", text)) {
    doc_field = text;
  }
}

# Check the layout of a line of code.
function check_layout(code, line,    indent) {
  match(line, /^ */);
  indent = RLENGTH;
  if (indent % 2 == 1 && !starts_in_comment) {
    report("indent with 2 spaces for each level.");
  }
  if (code ~ ("(^|[^A-Za-z_0-9])" types "\\*+ *[A-Za-z_]") || code ~ ("(^|[^A-Za-z_0-9])" types " \\*+ [A-Za-z_]")) {
    report("write the * next to the name: char *name.");
  }
  if (code ~ ("(^|[^A-Za-z_0-9) ]) ?\\(" types "( ?\\*+)?\\) [A-Za-z_0-9(&*~-]") && code !~ /sizeof ?\(/) {
    report("write a cast without a space: (int)value.");
  }
  if (code ~ /\*\) ?(malloc|calloc|realloc)\(/) {
    report("leave out the cast of malloc, calloc and realloc.");
  }
  if (code ~ /(^|[^A-Za-z_0-9])(if|for|while|switch)\(|\)\{|(^|[^A-Za-z_0-9])(else|do)\{|\}(else|while)/) {
    if (code !~ /\(struct [a-z_0-9]+(\[\])?\)\{/) {
      report("put a space before the ( and the {.");
    }
  }
  if (code ~ /^ *else([^A-Za-z_0-9]|$)/) {
    report("put else on the line of the } before it.");
  }
  # A block of OpenMP starts on its own line, under the #pragma.
  if (code ~ /^ *\{$/ && previous_code !~ /^ *#/ && previous_code ~ /[)=A-Za-z_0-9]$/) {
    report("put the { at the end of the line before it.");
  }
  if (code ~ /^ *(\} else )?(if|for|while) \(.*\).*;$/ && code !~ /\{$/) {
    report("put the body between { and }, on lines of its own.");
  }
  if (without_texts(line) ~ /\{ +[^ ]|[^ ] +\}/ && code !~ /\{[^}]*;/) {
    report("write a list without spaces inside: {1, 2}.");
  }
  if (code ~ /(^|[^A-Za-z_0-9])(struct|union|enum) *\{/) {
    report("give the struct, union or enum a name.");
  }
}

# Check the include guard and the includes.
function check_directive(line, code,    name, path) {
  if (match(line, /^#include "[^"]+"/)) {
    name = substr(line, 11, RLENGTH - 11);
    path = FILENAME;
    sub(/[^\/]*$/, "", path);
    if (!file_exists(path name)) {
      report("write #include <" name ">: quotes are for the library's own headers.");
    }
  }
  if (FILENAME !~ /\.h$/) {
    return;
  }
  directive_count++;
  if (directive_count == 1 && code !~ ("^#ifndef " guard_name(FILENAME) "$")) {
    report("start the header with #ifndef " guard_name(FILENAME) ".");
  } else if (directive_count == 1 && has_code) {
    report("put the include guard above all the code.");
  }
  if (directive_count == 2 && code !~ ("^#define " guard_name(FILENAME) "$")) {
    report("write #define " guard_name(FILENAME) " under the #ifndef.");
  }
  if (directive_count > 2 && code ~ /^#ifndef [A-Z0-9_]+_H_*$/) {
    report("one header has one include guard.");
  }
}

FNR == 1 {
  if (last_header != "" && last_line != "#endif // " guard_name(last_header)) {
    wrong_count++;
    printf "%s: end the header with #endif // %s.\n", last_header, guard_name(last_header);
  }
  last_header = FILENAME ~ /\.h$/ ? FILENAME : "";
  in_comment = 0;
  is_file_comment = 0;
  directive_count = 0;
  has_code = 0;
  in_struct = 0;
  in_function = 0;
  previous_code = "";
  forget_comment();
}

{
  last_line = $0;
  if ($0 ~ /\t/) {
    report("indent with spaces, not with a tab.");
  }
  if ($0 ~ /[ \r]$/) {
    report("remove the spaces at the end of the line.");
  }
  if ($0 ~ /^ *(\/\/|\*).*[A-Za-z0-9]\/[^ ]*-$/) {
    report("write the path whole, on the next line.");
  }
  if ((in_comment && $0 ~ /^ *\*[^ \/*]/) || $0 ~ /^ *\/\/[^ \/]/) {
    report("put a space before the text of the comment.");
  }
  starts_in_comment = in_comment;
  code = remove_texts($0);
  sub(/ +$/, "", code);
  check_comment_form($0);

  # A comment: keep what it says for the code under it.
  if (starts_in_comment || $0 ~ /^ *\/\*/) {
    read_comment($0);
    if (code ~ /^ *$/) {
      if (!in_comment && is_file_comment) {
        is_file_comment = 0;
        forget_comment();
      }
      next;
    }
  }
  if ($0 ~ /^\/\//) {
    if (comment_kind != "line") {
      forget_comment();
    }
    comment_kind = "line";
    next;
  }
  if (code ~ /^ *$/) {
    # An empty line parts a comment from the code under it.
    forget_comment();
    next;
  }

  if (code ~ /^#/) {
    check_directive($0, code);
    forget_comment();
    next;
  }
  has_code = 1;
  check_layout(code, $0);
  if (code ~ function_line && code !~ /^(return|else|typedef) /) {
    check_function(code);
  } else if (in_struct && code ~ /^ +[^{}]*;$/) {
    check_field(code);
  }
  if (code ~ /^(static |const )*(struct|union) [a-z_0-9]+ \{$/) {
    in_struct = 1;
  } else if (code ~ /^\}/) {
    in_struct = 0;
    in_function = 0;
  } else if (code == "{" || (code ~ function_line && code ~ /\{$/ && code !~ /^ /)) {
    in_function = 1;
  }
  previous_code = code;
  forget_comment();
}

END {
  if (last_header != "" && last_line != "#endif // " guard_name(last_header)) {
    wrong_count++;
    printf "%s: end the header with #endif // %s.\n", last_header, guard_name(last_header);
  }
  exit wrong_count > 0;
}
