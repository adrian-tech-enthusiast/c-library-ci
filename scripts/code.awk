# @file code.awk
# @brief Reads C code without its comments and its texts; names.awk and style.awk use it.
#
# Variables:
#   in_comment  1 when the line before ended inside a comment
#
# @usage
#   awk -f code.awk -f names.awk src/*.c;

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
