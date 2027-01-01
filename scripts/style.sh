#!/bin/bash
#
# +----------------------------------------------------------------------+
# | Copyright 2026 Adrián Morelos                                        |
# +----------------------------------------------------------------------+
# | This source file is subject to the Apache License 2.0 that is        |
# | bundled with this package in the file LICENSE, and is available      |
# | through the World Wide Web at                                        |
# | <https://www.apache.org/licenses/LICENSE-2.0>.                       |
# |                                                                      |
# | SPDX-License-Identifier: Apache-2.0                                  |
# +----------------------------------------------------------------------+
# | Author: Adrián Morelos <https://github.com/adrian-tech-enthusiast>   |
# +----------------------------------------------------------------------+

# @file style.sh
# @brief Lists the places in C files that are not written the family's way.
#
# It checks the layout of a line, the include guard of a header, the block that
# says what the file is, the form of each comment, and that each doc comment says
# what the code under it says: the type and name of every parameter and field, and
# the type of the result. What it says about a bool is true or false, and not 1 or 0.
# It prints each place with its file and line, and ends with 1 when there is one.
#
# Outside a function every comment is a doc comment, /** ... */, and everything that
# stands there has one. Macros and variables on lines without an empty one between
# them share the one above the first. Inside a function, a // comment stands above
# each step. A note at the end of a line is a // too, one space behind the code. Behind a
# step, a comment has an empty line above it, so the steps stand apart like the
# paragraphs of a text.
#
# A function, its parameters and its opening brace stand on one line, so one
# line holds all that a doc comment has to match.
#
# The examples of a README have the same layout. They are short, and the text around them
# explains them, so their functions need no doc comments. One that names a parameter or the
# result names all of them.
#
# A line of a comment has at most 100 characters, as a line of text in the README. A comment
# behind code isn't meant, and one long word, such as an address, can't be split.
#
# The script reads each file line by line. For each line it has three texts:
#   LINE        the line as it stands in the file
#   CODE        without its comments, with a " for each text and character, and
#               without the spaces at its end
#   PLAIN_LINE  without a // comment, and with a 0 for each text and character
#
# @usage
#   style.sh include/*.h src/*.c README.md

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

# The first words of a function's comment that are no order, such as "Count". A word
# that ends in one s is none either: "Counts" tells, and no order ends that way.
declare -A IS_NO_ORDER=(
  [A]=1 [An]=1 [The]=1 [This]=1 [It]=1 [One]=1
  [Whether]=1 [If]=1 [When]=1 [How]=1 [What]=1 [Which]=1
  [Main]=1 [Unit]=1 [Matrix]=1 [Vector]=1 [Accessor]=1
  ['Forward pass']=1 ['Backward pass']=1
);

TYPES='(const )?(unsigned |signed )?(void|char|short|int|long|long long|long int|long double|float|double|size_t|FILE|unsigned|u?int[0-9]+_t|(struct|enum|union) [a-z_0-9]+)';
FUNCTION_PATTERN='^[A-Za-z_][A-Za-z_0-9 *]*[ *][A-Za-z_0-9]+\(.*\) ?[;{]$';
NO_FUNCTION_PATTERN='^(return|else|typedef) ';
FIELD_PATTERN='^ +[^{}]*;$';
STRUCT_PATTERN='^(static |const )*(struct|union) [a-z_0-9]+ \{$';
# A parameter such as char text_out[static 8]. A const may stand before or behind the word.
STATIC_ARRAY_PATTERN='\[([^]]*[^]A-Za-z0-9_])?static[^A-Za-z0-9_]';
ENUM_PATTERN='^(typedef )?enum [a-z_0-9]+ \{';
SHORT_ENUM_PATTERN='^(typedef )?enum [a-z_0-9]+ \{.+\}';
TYPE_PATTERN='^(typedef |(struct|union|enum) [A-Za-z_0-9]+( \{|;))';
VALUE_PATTERN='^ +[A-Za-z_]';
NO_DECLARATION_PATTERN='^([^A-Za-z_]|_Static_assert|extern +" *\{)';

# A line with nothing but a // comment, inside a function.
NOTE_LINE_PATTERN='^ +//';
# The end of a step: a statement, or a block.
STEP_END_PATTERN='^ +.*[;}]$';

# The start of a list of fields or values.
FIELDS_PATTERN='^ *((typedef|static|const) )*(struct|union|enum)( [A-Za-z_0-9]+)? \{$';

# What a line of code must not hold.
POINTER_PATTERN="(^|[^A-Za-z_0-9])$TYPES\\*+ *[A-Za-z_]";
SPACED_POINTER_PATTERN="(^|[^A-Za-z_0-9])$TYPES \\*+ [A-Za-z_]";
# The start of a function's line, up to its name. The * of its result stands at the
# type, and so does the one of a pointer to a function, such as char* (*name)(int).
HEAD_PATTERN='^([A-Za-z_][A-Za-z_0-9 *]*[ *][A-Za-z_0-9]+)\(';
LOOSE_STAR_PATTERN=' \*|\*[A-Za-z_]';
LOOSE_FUNCTION_STAR_PATTERN="(^|[^A-Za-z_0-9])$TYPES( \\*+ ?|\\*+)\\(\\*[^()]*\\)\\(";
CAST_PATTERN="(^|[^A-Za-z_0-9) ]) ?\\($TYPES( ?\\*+)?\\) [A-Za-z_0-9(&*~-]";
SIZEOF_PATTERN='sizeof ?\(';
ALLOCATION_CAST_PATTERN='\*\) ?(malloc|calloc|realloc)\(';
TIGHT_PATTERN='(^|[^A-Za-z_0-9])(if|for|while|switch)\(|\)\{|(^|[^A-Za-z_0-9])(else|do)\{|\}(else|while)';
STRUCT_LITERAL_PATTERN='\(struct [a-z_0-9]+(\[\])?\)\{';
LONELY_ELSE_PATTERN='^ *else([^A-Za-z_0-9]|$)';
LONELY_BRACE_PATTERN='^ *\{$';
OPEN_END_PATTERN='[)=A-Za-z_0-9]$';
BESIDE_BODY_PATTERN='^ *(\} else )?(if|for|while) \(.*\).*;$';
SPACED_LIST_PATTERN='\{ +[^ ]|[^ ] +\}';
STATEMENT_IN_BRACES_PATTERN='\{[^}]*;';
NAMELESS_TYPE_PATTERN='(^|[^A-Za-z_0-9])(struct|union|enum) *\{';

MAX_COMMENT_LENGTH=100;

# What a comment looks like.
# A line that holds nothing but a comment. Inside of /** ... */ every line does.
COMMENT_LINE_PATTERN='^ */[/*]';
# A line with one word, such as an address, or with a tag and one word.
LONELY_WORD_PATTERN='^ *(//|/\*\*|\*)? *(@[a-z]+ +)?[^ ]+$';
SPLIT_PATH_PATTERN='^ *(//|\*).*[A-Za-z0-9]/[^ ]*-$';
TIGHT_STAR_PATTERN='^ *\*[^ /*]';
TIGHT_SLASHES_PATTERN='^ *//[^ /]';
DOC_START_PATTERN='^ */\*\*';
LONELY_DOC_START_PATTERN='^ */\*\*$';
LONELY_COMMENT_END_PATTERN='^ *\*/$';
COMMENT_START_PATTERN='^ */\*';
# A part of a doc comment, and what can stand above it: an empty line, or above a @param
# the text of another one.
DOC_PART_PATTERN='^ *\* @(param|return|var)( |$)';
DOC_PART_END_PATTERN='^ *(/\*)?\*$';
PARAMETER_TEXT_PATTERN='^ *\*   ';
INHERITED_PATTERN='^ */\*\* \{@inheritdoc\} \*/$';
ONE_SPACE_PATTERN='[^ ] $';
TODO_PATTERN='(^|[^A-Za-z_])TODO([^A-Za-z_]|$)';
ISSUE_PATTERN='#[0-9]';
# A note that is a statement: a call, a return, or a variable that is set.
CODE_NOTE_PATTERN='^//+ *([a-z_][A-Za-z_0-9]*\([^;]*\)|return( [^;]*)?|((const|static|unsigned|struct) )*([A-Za-z_][A-Za-z_0-9]* )?\**[A-Za-z_][]A-Za-z_0-9.>[-]* *([-+*/%&|^]|<<|>>)?= [^;]*);$';
COMMENT_MARK_PATTERN='^ *(/\*\*|\*/|\*)? ?';
# The start of a bold text, such as "**Only once.**", and a type in front of the two stars of a
# pointer to a pointer, such as "char **names".
BOLD_PATTERN='(^|[^A-Za-z0-9_*])\*\*[A-Za-z0-9_(`]';
DOUBLE_POINTER_PATTERN='^(.*[^A-Za-z0-9_]|)((struct|enum|union) [A-Za-z0-9_]+|[a-z0-9_]+_t|void|char|bool|int|short|long|unsigned|float|double|FILE|const) \*\*(.*)$';
ORDER_PATTERN='^([A-Z][a-z]+(-[a-z]+)?)([,.:;]|$| ([a-z]*))';
TELLING_PATTERN='[^s]s$';
# What stands behind @param, @return or @var for a yes or no, such as "const bool is_open".
YES_NO_TYPE_PATTERN='^((const|_Atomic) )*(atomic_)?bool';
# A 1 or a 0 that stands for an answer: "1 when it is", "otherwise 0", "0 otherwise", "1 or 0", and a
# number alone. In "true when the count is 0" and "from 0 to 1" it is a number.
ANSWER_NUMBER_PATTERN='(^|[.,:;] )-?[01] (when|for|if|to|as|with|without|while|unless|means) [a-z]|otherwise,? -?[01]([.,:;]?$|[.,:;]? )|(^|[.,:;] |and )-?[01] otherwise|(^|[.,:;] )1 or 0([.,:;]?$|[.,:;]? )|^-?[01][.]?$';
# The innermost parentheses of a field, such as those around the parameters of a function.
INNER_PARENTHESES_PATTERN='\([^()]*\)';

INCLUDE_PATTERN='^#include "([^"]+)"';
DEFINE_PATTERN='^# *define ';
GUARD_DEFINE_PATTERN='^#define [A-Z0-9_]+_H_*$';
SECOND_GUARD_PATTERN='^#ifndef [A-Z0-9_]+_H_*$';

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/side_by_side.sh" || exit 1;
source "$scripts_path/tokens.sh" || exit 1;

# Function to print a problem of the current line.
#
# Arguments:
#   $1 - The problem.
#
# Usage:
#   report 'indent with spaces, not with a tab.';
report() {
  local problem=$1;
  echo "$FILE:$((NUMBER + LINES_ABOVE)): $problem";
}

# Function to remove the spaces at both ends of a text. It gives the result in
# TRIMMED.
#
# Arguments:
#   $1 - The text.
#
# Usage:
#   trim ' int count ';
trim() {
  local text=$1;
  text=${text#"${text%%[! ]*}"};
  TRIMMED=${text%"${text##*[! ]}"};
}

# Function to write the line down that place_token() has read to its end.
#
# Usage:
#   end_line;
end_line() {
  CODE_TEXTS[OPEN_LINE]="$OPEN_CODE$OPEN_REST";
  PLAIN_TEXTS[OPEN_LINE]="$OPEN_PLAIN$OPEN_REST";
}

# Function to take a comment, a text or a character out of its lines.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   place_token 12;
place_token() {
  local index=$1;
  local kind=${TOKEN_KINDS[index]};
  local text=${TOKEN_TEXTS[index]};
  local first_text=${text%%$'\n'*};
  local before='';
  local last_line=0;
  if [ "${TOKEN_LINES[index]}" -ne "$OPEN_LINE" ]; then
    end_line;
    OPEN_LINE=${TOKEN_LINES[index]};
    OPEN_REST=${FILE_LINES[OPEN_LINE - 1]};
    OPEN_CODE='';
    OPEN_PLAIN='';
  fi;
  before=${OPEN_REST%%"$first_text"*};
  OPEN_REST=${OPEN_REST:${#before}+${#first_text}};
  OPEN_CODE+="$before ";
  OPEN_PLAIN+=$before;
  if [ "$kind" != 'comment' ]; then
    OPEN_CODE+='"';
    OPEN_PLAIN+='0';
  else
    COMMENT_TEXTS[OPEN_LINE]=$text;
    if [[ "$text" == '/*'* ]]; then
      OPEN_PLAIN+=$first_text;
      HAS_PLAIN_COMMENT[OPEN_LINE]=1;
    fi;
  fi;
  if [ "$text" = "$first_text" ]; then
    return;
  fi;

  # It goes on over more lines. Those between hold no code.
  end_line;
  last_line=$OPEN_LINE;
  text=${text#*$'\n'};
  while [[ "$text" == *$'\n'* ]]; do
    last_line=$((last_line + 1));
    CODE_TEXTS[last_line]='';
    text=${text#*$'\n'};
  done;
  last_line=$((last_line + 1));
  if [ "$kind" = 'comment' ]; then
    for ((index = OPEN_LINE + 1; index <= last_line; index++)); do
      STARTS_IN_COMMENT[index]=1;
    done;
  fi;
  OPEN_LINE=$last_line;
  OPEN_REST=${FILE_LINES[OPEN_LINE - 1]:${#text}};
  OPEN_CODE='';
  OPEN_PLAIN=$text;
}

# Function to give each line its three texts. Only the comments, the texts and the
# characters differ from the line as it stands in the file.
#
# Usage:
#   read_texts;
read_texts() {
  local index=0;
  CODE_TEXTS=('' "${FILE_LINES[@]}");
  PLAIN_TEXTS=('' "${FILE_LINES[@]}");
  COMMENT_TEXTS=();
  HAS_PLAIN_COMMENT=();
  STARTS_IN_COMMENT=();
  OPEN_LINE=0;
  OPEN_CODE='';
  OPEN_PLAIN='';
  OPEN_REST='';
  for index in "${!TOKEN_KINDS[@]}"; do
    case "${TOKEN_KINDS[index]}" in
      'comment' | 'string' | 'character') place_token "$index" ;;
    esac;
  done;
  end_line;
}

# Function to forget the comment before this line.
#
# Usage:
#   forget_comment;
forget_comment() {
  COMMENT_KIND='';
  IS_INHERITED=0;
  DOC_SENTENCE='';
  DOC_SENTENCE_LINE=0;
  DOC_PARAMETERS=();
  HAS_RETURN=0;
  DOC_RETURN='';
  DOC_FIELD='';
  DOC_TAGS=();
  DOC_TAG_LINES=();
  DOC_TEXTS=('');
}

# Function to check the form of a comment: which marks it has, and where they
# stand.
#
# Usage:
#   check_comment_form;
check_comment_form() {
  local is_doc_start=0;
  if [ "$IS_IN_COMMENT" -eq 0 ]; then
    if [[ "$LINE" =~ ^\ *// && "$IS_IN_FUNCTION" -eq 0 && "$IS_EXAMPLE" -eq 0 ]]; then
      report 'write a comment outside a function as a doc comment, /** ... */.';
    fi;
    if [[ "$LINE" =~ $DOC_START_PATTERN ]]; then
      is_doc_start=1;
    elif [ -n "${HAS_PLAIN_COMMENT[NUMBER]:-}" ]; then
      report 'write // for a step or a note, and /** ... */ for the rest; never /* ... */.';
    fi;
  fi;
  if [[ "$is_doc_start" -eq 1 && "$IS_IN_FUNCTION" -eq 1 ]]; then
    report 'write the comment of a step with //.';
  fi;
  if [[ "$LINE" == *'{@inheritdoc}'* || "$IS_EXAMPLE" -eq 1 ]]; then
    return;
  fi;
  if [[ "$is_doc_start" -eq 1 && ! "$LINE" =~ $LONELY_DOC_START_PATTERN ]]; then
    report 'write /** on a line of its own, and the text under it.';
  fi;
  if [[ "$IS_IN_COMMENT" -eq 1 && "$GOES_ON" -eq 0 && ! "$LINE" =~ $LONELY_COMMENT_END_PATTERN ]]; then
    report 'write */ on a line of its own.';
  fi;
}

# Function to check that a line of a comment isn't too long.
#
# Usage:
#   check_comment_length;
check_comment_length() {
  if [[ "${#LINE}" -le "$MAX_COMMENT_LENGTH" || "$LINE" =~ $LONELY_WORD_PATTERN ]]; then
    return;
  fi;
  if [[ "$IS_IN_COMMENT" -eq 1 || "$LINE" =~ $COMMENT_LINE_PATTERN ]]; then
    report "split this line of the comment: it has ${#LINE} characters, and $MAX_COMMENT_LENGTH are the limit.";
  fi;
}

# Function to check the name in the @file of a file.
#
# Arguments:
#   $1 - The name.
#
# Usage:
#   check_file_name csv.h;
check_file_name() {
  local name=$1;
  HAS_FILE_NAME=1;
  if [ "$name" != "${FILE##*/}" ]; then
    report "the block says \"@file $name\": write \"@file ${FILE##*/}\".";
  fi;
}

# Function to check, at the first line of code, that a block above it says what the
# file is. The include guard of a header may stand above the block.
#
# Usage:
#   check_file_block;
check_file_block() {
  if [[ -n "$GUARD" && ("$CODE" == "#ifndef $GUARD" || "$CODE" == "#define $GUARD") ]]; then
    return;
  fi;
  HAS_FILE_BLOCK=1;
  if [ "$IS_EXAMPLE" -eq 1 ]; then
    return;
  fi;
  if [[ "$HAS_FILE_NAME" -eq 0 || "$HAS_BRIEF" -eq 0 ]]; then
    echo "$FILE:1: start the file with a block that has @file, its name, and @brief, a sentence about what stands in it.";
  fi;
}

# Function to check that the parts of a doc comment stand apart: an empty line above the
# first @param, above @return and above @var.
#
# Usage:
#   check_doc_part;
check_doc_part() {
  local line_above=${FILE_LINES[NUMBER - 2]:-};
  if [[ ! "$LINE" =~ $DOC_PART_PATTERN || "$line_above" =~ $DOC_PART_END_PATTERN ]]; then
    return;
  fi;
  if [[ "$LINE" == *'* @param '* && "$line_above" =~ $PARAMETER_TEXT_PATTERN ]]; then
    return;
  fi;
  report 'put an empty line of the comment above this one: a new part starts here.';
}

# Function to keep one line of a doc comment for check_answers(): a tag in DOC_TAGS, and any other
# text in DOC_TEXTS, which has one text for what stands above the tags, and one for each tag.
#
# Arguments:
#   $1 - The line without the marks of a comment.
#
# Usage:
#   keep_text '@param bool is_slow';
keep_text() {
  local text=$1;
  case "$text" in
    '@param '* | '@return'* | '@var'*)
      DOC_TAGS+=("$text");
      DOC_TAG_LINES+=("$NUMBER");
      DOC_TEXTS+=('');
      ;;
    ?*)
      trim "$text";
      DOC_TEXTS[-1]+="${DOC_TEXTS[-1]:+ }$TRIMMED";
      ;;
  esac;
}

# Function to check, at the end of a doc comment, that what it says about a bool has no 1 or 0 for a
# yes or no. The sentence about a field stands above its @var.
#
# Usage:
#   check_answers;
check_answers() {
  local index=0;
  local tag='';
  local text='';
  for index in "${!DOC_TAGS[@]}"; do
    tag=${DOC_TAGS[index]};
    if [[ ! "${tag#* }" =~ $YES_NO_TYPE_PATTERN ]]; then
      continue;
    fi;
    text=${DOC_TEXTS[index + 1]};
    if [[ "$tag" == '@var'* ]]; then
      text="${DOC_TEXTS[0]} $text";
    fi;
    trim "${text,,}";
    if [[ "$TRIMMED" =~ $ANSWER_NUMBER_PATTERN ]]; then
      echo "$FILE:$((DOC_TAG_LINES[index] + LINES_ABOVE)): the text about \"$tag\" has a 1 or a 0 for a yes or no: write \"true when ...; otherwise false\".";
    fi;
  done;
}

# Function to read one line of a doc comment.
#
# Usage:
#   read_comment;
read_comment() {
  local text='';
  if [[ "$LINE" =~ $DOC_START_PATTERN ]]; then
    forget_comment;
    COMMENT_KIND='doc';
  fi;
  if [[ "$LINE" == *'{@inheritdoc}'* ]]; then
    IS_INHERITED=1;
    if [[ ! "$LINE" =~ $INHERITED_PATTERN && "$IS_FILE_COMMENT" -eq 0 ]]; then
      report 'write /** {@inheritdoc} */ on one line.';
    fi;
  fi;
  [[ "$LINE" =~ $COMMENT_MARK_PATTERN ]];
  text=${LINE:${#BASH_REMATCH[0]}};
  keep_text "$text";
  if [[ "$GOES_ON" -eq 0 && "${#DOC_TAGS[@]}" -gt 0 ]]; then
    check_answers;
  fi;
  if [[ -n "$DOC_SENTENCE" && "$LINE" != *'@'* ]]; then
    return;
  fi;
  check_doc_part;
  if [ -z "$DOC_SENTENCE" ]; then
    DOC_SENTENCE=$text;
    DOC_SENTENCE_LINE=$NUMBER;
  fi;
  case "$text" in
    '@file '*)
      IS_FILE_COMMENT=1;
      check_file_name "${text#@file }";
      ;;
    '@brief '?*) HAS_BRIEF=1 ;;
    '@param '*) DOC_PARAMETERS+=("${text#@param }") ;;
    '@return'*)
      HAS_RETURN=1;
      text=${text#@return};
      DOC_RETURN=${text# };
      ;;
    '@var'*)
      text=${text#@var};
      DOC_FIELD=${text# };
      ;;
  esac;
}

# Function to split the parameters of a function into PARAMETERS. A comma inside
# parentheses belongs to a parameter.
#
# Arguments:
#   $1 - What stands between the parentheses.
#
# Usage:
#   split_parameters 'const char *text, int (*compare)(int, int)';
split_parameters() {
  local rest="$1,";
  local current='';
  local open_marks='';
  local close_marks='';
  PARAMETERS=();
  while [ -n "$rest" ]; do
    current+=${rest%%,*};
    rest=${rest#*,};
    open_marks=${current//[!\(\[]/};
    close_marks=${current//[!\)\]]/};
    if [ "${#open_marks}" -ne "${#close_marks}" ]; then
      current+=',';
      continue;
    fi;
    trim "$current";
    current='';
    if [[ -n "$TRIMMED" && "$TRIMMED" != 'void' ]]; then
      PARAMETERS+=("$TRIMMED");
    fi;
  done;
}

# Function to read the type of a function's result into RESULT.
#
# Arguments:
#   $1 - What stands before the parameters.
#
# Usage:
#   read_result 'static const char *csv_name';
read_result() {
  local text=$1;
  local word='';
  text=" ${text%"${text##*[!A-Za-z_0-9]}"}";
  for word in static inline extern; do
    text=${text//" $word "/ };
  done;
  trim "$text";
  RESULT=$TRIMMED;
  # Each * stands at what is before it: const char* const*.
  while [[ "$RESULT" =~ \ +\* ]]; do
    RESULT=${RESULT/"${BASH_REMATCH[0]}"/*};
  done;
  while [[ "$RESULT" =~ \*([A-Za-z_]) ]]; do
    RESULT=${RESULT/"${BASH_REMATCH[0]}"/"* ${BASH_REMATCH[1]}"};
  done;
}

# Function to check the parameters of a doc comment against those in PARAMETERS.
#
# Usage:
#   check_parameters;
check_parameters() {
  local index=0;
  if [ "${#PARAMETERS[@]}" -ne "${#DOC_PARAMETERS[@]}" ]; then
    report "the doc comment has ${#DOC_PARAMETERS[@]} @param, and the function ${#PARAMETERS[@]} parameters.";
    return;
  fi;
  for index in "${!PARAMETERS[@]}"; do
    if [ "${PARAMETERS[index]}" != "${DOC_PARAMETERS[index]}" ]; then
      report "the doc comment says \"@param ${DOC_PARAMETERS[index]}\": write \"@param ${PARAMETERS[index]}\".";
    fi;
  done;
}

# Function to check that the doc comment of a function starts with an order.
#
# Usage:
#   check_order;
check_order() {
  local first_word='';
  local both_words='';
  if [[ "$DOC_SENTENCE" =~ $ORDER_PATTERN ]]; then
    first_word=${BASH_REMATCH[1]};
    both_words="$first_word ${BASH_REMATCH[4]}";
    if [[ ! "$first_word" =~ $TELLING_PATTERN && -z "${IS_NO_ORDER[$first_word]:-}${IS_NO_ORDER[$both_words]:-}" ]]; then
      return;
    fi;
  fi;
  echo "$FILE:$DOC_SENTENCE_LINE: start with what the function does, as an order: \"Count the values\", not \"Counts\".";
}

# Function to check the doc comment above a function against the function's own
# line. In an example of a README, a comment that is only a sentence is enough.
#
# Usage:
#   check_function;
check_function() {
  local parameters=${CODE#*'('};
  if [[ "$IS_EXAMPLE" -eq 1 && "${#DOC_PARAMETERS[@]}" -eq 0 && "$HAS_RETURN" -eq 0 ]]; then
    return;
  fi;
  if [[ -z "$COMMENT_KIND" && "$CODE" == *'{' ]]; then
    report 'the function has no doc comment.';
  fi;
  if [[ "$COMMENT_KIND" != 'doc' || "$IS_INHERITED" -eq 1 ]]; then
    return;
  fi;
  if [ "$IS_EXAMPLE" -eq 0 ]; then
    check_order;
  fi;
  parameters=${parameters%[;\{]};
  parameters=${parameters% };
  split_parameters "${parameters%)}";
  check_parameters;
  read_result "${CODE%%(*}";
  # With [static N], both compilers take the function's own check for NULL away. A function with an
  # answer can refuse NULL, so it has to keep that check.
  if [[ "$RESULT" != 'void' && "${PARAMETERS[*]}" =~ $STATIC_ARRAY_PATTERN ]]; then
    report 'write [N] in place of [static N]: with it, the compiler leaves out a check for NULL, and this function has an answer for that.';
  fi;
  if [[ "$RESULT" == 'void' && "$HAS_RETURN" -eq 1 ]]; then
    report 'the doc comment has a @return, and the function returns nothing.';
  fi;
  if [[ "$RESULT" != 'void' && "$DOC_RETURN" != "$RESULT" ]]; then
    report "the doc comment says \"@return $DOC_RETURN\": write \"@return $RESULT\".";
  fi;
}

# Function to check that a macro or a variable has a doc comment, or stands under
# another one that has.
#
# Arguments:
#   $1 - What it is.
#
# Usage:
#   check_group macro;
check_group() {
  local subject=$1;
  if [ "$IS_IN_GROUP" -eq 0 ]; then
    check_doc_comment "$subject";
  fi;
  if [[ "$IS_IN_GROUP" -eq 1 || "$COMMENT_KIND" == 'doc' ]]; then
    STARTS_GROUP=1;
  fi;
}

# Function to check that something outside every function has a doc comment.
#
# Arguments:
#   $1 - What it is.
#
# Usage:
#   check_doc_comment macro;
check_doc_comment() {
  local subject=$1;
  if [[ "$COMMENT_KIND" != 'doc' && "$IS_EXAMPLE" -eq 0 ]]; then
    report "the $subject has no doc comment.";
  fi;
}

# Function to check that a type, a variable, and a function of a header have a doc
# comment. A static function has it above its body, which may stand further down.
#
# Arguments:
#   $1 - 1 when the line declares a function or starts one; otherwise 0.
#
# Usage:
#   check_declaration 0;
check_declaration() {
  local is_function=$1;
  if [[ "$CODE" =~ $NO_DECLARATION_PATTERN || ("$is_function" -eq 1 && "$CODE" == *'{') ]]; then
    return;
  fi;
  if [[ "$CODE" =~ $TYPE_PATTERN ]]; then
    check_doc_comment type;
  elif [ "$is_function" -eq 0 ]; then
    check_group variable;
  elif [ -n "$GUARD" ]; then
    check_doc_comment function;
  fi;
}

# Function to check the doc comment of a field: @var, its type and its name. A long pointer to a
# function can go on in the next lines of the comment. Of two fields on one line, such as
# "int first, last;", nothing is asked.
#
# Usage:
#   check_field;
check_field() {
  local field=${CODE%%;*};
  local names='';
  field=${field#"${field%%[! ]*}"};
  if [ "$IS_EXAMPLE" -eq 1 ]; then
    return;
  fi;
  if [ "$COMMENT_KIND" != 'doc' ]; then
    report 'the field has no doc comment.';
    return;
  fi;
  names=$field;
  while [[ "$names" =~ $INNER_PARENTHESES_PATTERN ]]; do
    names=${names/"${BASH_REMATCH[0]}"/};
  done;
  if [[ -n "$DOC_FIELD" && "$DOC_FIELD" != *'.' ]]; then
    DOC_FIELD+="${DOC_TEXTS[-1]:+ ${DOC_TEXTS[-1]}}";
  fi;
  if [[ "$DOC_FIELD" != "$field." && "$names" != *','* ]]; then
    report "the doc comment of the field says \"@var $DOC_FIELD\": write \"@var $field.\".";
  fi;
}

# Function to check on which side each * of a pointer stands: at the type of a
# function's result, and at the name of everything else.
#
# Usage:
#   check_pointers;
check_pointers() {
  local head='';
  local rest=$CODE;
  if [[ "$CODE" != *'*'* ]]; then
    return;
  fi;
  if [[ "$IS_IN_FUNCTION" -eq 0 && "$CODE" =~ $HEAD_PATTERN ]]; then
    head=${BASH_REMATCH[1]};
    rest=${CODE:${#head}};
  fi;
  if [[ "$head" =~ $LOOSE_STAR_PATTERN || "$rest" =~ $LOOSE_FUNCTION_STAR_PATTERN ]]; then
    report 'write the * of a result next to its type: char* name(...).';
  fi;
  if [[ "$rest" =~ $POINTER_PATTERN || "$rest" =~ $SPACED_POINTER_PATTERN ]]; then
    report 'write the * next to the name: char *name.';
  fi;
}

# Function to check the spaces of a line of code.
#
# Usage:
#   check_spaces;
check_spaces() {
  local indent=${LINE%%[! ]*};
  if [[ "$((${#indent} % 2))" -eq 1 && "$IS_IN_COMMENT" -eq 0 ]]; then
    report 'indent with 2 spaces for each level.';
  fi;
  check_pointers;
  if [[ "$CODE" == *') '* && "$CODE" =~ $CAST_PATTERN && ! "$CODE" =~ $SIZEOF_PATTERN ]]; then
    report 'write a cast without a space: (int)value.';
  fi;
  if [[ "$CODE" == *'*)'* && "$CODE" =~ $ALLOCATION_CAST_PATTERN ]]; then
    report 'leave out the cast of malloc, calloc and realloc.';
  fi;
  if [[ "$CODE" =~ $TIGHT_PATTERN && ! "$CODE" =~ $STRUCT_LITERAL_PATTERN ]]; then
    report 'put a space before the ( and the {.';
  fi;
}

# Function to check where a line of code has its braces.
#
# Usage:
#   check_braces;
check_braces() {
  if [[ "$CODE" =~ $LONELY_ELSE_PATTERN ]]; then
    report 'put else on the line of the } before it.';
  fi;

  # A block of OpenMP starts on its own line, under the #pragma.
  if [[ "$CODE" =~ $LONELY_BRACE_PATTERN && ! "$PREVIOUS_CODE" =~ ^\ *# && "$PREVIOUS_CODE" =~ $OPEN_END_PATTERN ]]; then
    report 'put the { at the end of the line before it.';
  fi;
  if [[ "$CODE" == *';' && "$CODE" =~ $BESIDE_BODY_PATTERN ]]; then
    report 'put the body between { and }, on lines of its own.';
  fi;
  if [[ "$PLAIN_LINE" == *[\{\}]* && "$PLAIN_LINE" =~ $SPACED_LIST_PATTERN && ! "$CODE" =~ $STATEMENT_IN_BRACES_PATTERN ]]; then
    report 'write a list without spaces inside: {1, 2}.';
  fi;
  if [[ "$CODE" == *'{'* && "$CODE" =~ $NAMELESS_TYPE_PATTERN ]]; then
    report 'give the struct, union or enum a name.';
  fi;
}

# Function to check the include guard and the includes.
#
# Usage:
#   check_directive;
check_directive() {
  local folder=${FILE%"${FILE##*/}"};
  # An example can have a header of its reader's program too, which nobody finds here.
  if [[ "$IS_EXAMPLE" -eq 0 && "$LINE" =~ $INCLUDE_PATTERN && ! -r "$folder${BASH_REMATCH[1]}" ]]; then
    report "write #include <${BASH_REMATCH[1]}>: quotes are for the library's own headers.";
  fi;
  if [[ "$CODE" =~ $DEFINE_PATTERN && "$IS_IN_FUNCTION" -eq 0 && ! "$CODE" =~ $GUARD_DEFINE_PATTERN ]]; then
    check_group macro;
  fi;
  if [ -z "$GUARD" ]; then
    return;
  fi;
  DIRECTIVE_COUNT=$((DIRECTIVE_COUNT + 1));
  if [[ "$DIRECTIVE_COUNT" -eq 1 && "$CODE" != "#ifndef $GUARD" ]]; then
    report "start the header with #ifndef $GUARD.";
  elif [[ "$DIRECTIVE_COUNT" -eq 1 && "$HAS_CODE" -eq 1 ]]; then
    report 'put the include guard above all the code.';
  fi;
  if [[ "$DIRECTIVE_COUNT" -eq 2 && "$CODE" != "#define $GUARD" ]]; then
    report "write #define $GUARD under the #ifndef.";
  fi;
  if [[ "$DIRECTIVE_COUNT" -gt 2 && "$CODE" =~ $SECOND_GUARD_PATTERN ]]; then
    report 'one header has one include guard.';
  fi;
}

# Function to check that a note at the end of a line of code stands one space behind it.
#
# Arguments:
#   $1 - The comment, which starts on the current line.
#
# Usage:
#   check_note_place '// It fits.';
check_note_place() {
  local text=$1;
  local before=${LINE%"$text"};
  if [[ "$text" == '//'* && -n "$CODE" && ! "$before" =~ $ONE_SPACE_PATTERN ]]; then
    report 'write one space between the code and its note.';
  fi;
}

# Function to check the text of a comment: a TODO has an issue, and a // is no code.
#
# Arguments:
#   $1 - The comment, which starts on the current line.
#
# Usage:
#   check_comment_text '// Go on.';
check_comment_text() {
  local text=$1;
  if [[ "$text" =~ $TODO_PATTERN && ! "$text" =~ $ISSUE_PATTERN ]]; then
    report 'name the issue of the TODO, such as TODO #12.';
  fi;
  if [[ "$text" =~ $CODE_NOTE_PATTERN ]]; then
    report 'remove the code in the comment: git has the old version.';
  fi;
}

# Function to check that the current line of a comment has no marks for a text that is shown in
# another way, bold or as code.
#
# Arguments:
#   $1 - The part of the line that belongs to the comment.
#
# Usage:
#   check_comment_marks ' * Go on.';
check_comment_marks() {
  local text=$1;
  if [[ "$text" == *'`'* ]]; then
    report 'leave out the ` in the comment: nobody sees it as code there. Write the name alone, and a function with its brackets, such as save().';
  fi;
  [[ "$text" =~ $COMMENT_MARK_PATTERN ]];
  text=${text:${#BASH_REMATCH[0]}};
  while [[ "$text" =~ $DOUBLE_POINTER_PATTERN ]]; do
    text=${BASH_REMATCH[1]}${BASH_REMATCH[4]};
  done;
  if [[ "$text" =~ $BOLD_PATTERN ]]; then
    report 'leave out the ** in the comment: nobody sees the text in bold there, and two stars look like a pointer to a pointer.';
  fi;
}

# Function to check what every line can have, code or comment.
#
# Usage:
#   check_line_end;
check_line_end() {
  local rest='';
  local byte='';
  if [[ "$LINE" == *[![:ascii:]]* ]]; then
    rest=${LINE#"${LINE%%[![:ascii:]]*}"};
    printf -v byte '%02X' "'${rest:0:1}";
    report "write only ASCII: the line holds the byte 0x${byte: -2}.";
  fi;
  if [[ "$LINE" == *$'\t'* ]]; then
    report 'indent with spaces, not with a tab.';
  fi;
  if [[ "$LINE" == *[$' \r'] ]]; then
    report 'remove the spaces at the end of the line.';
  fi;
  if [[ "$LINE" == *- && "$LINE" =~ $SPLIT_PATH_PATTERN ]]; then
    report 'write the path whole, on the next line.';
  fi;
  if [[ "$IS_IN_COMMENT" -eq 1 && "$LINE" =~ $TIGHT_STAR_PATTERN || "$LINE" =~ $TIGHT_SLASHES_PATTERN ]]; then
    report 'put a space before the text of the comment.';
  fi;
}

# Function to check the empty lines: one above a comment that stands behind a step of a
# function, one above the first field of a struct when it has a doc comment, none beside
# another brace, and never two in a row. A comment at the start of a block needs none.
#
# Usage:
#   check_empty_lines;
check_empty_lines() {
  local line_above='';
  if [ "$NUMBER" -eq 1 ]; then
    return;
  fi;
  line_above=${FILE_LINES[NUMBER - 2]};
  if [[ -z "$LINE" && -z "$line_above" ]]; then
    report 'leave one empty line here, and not two.';
  fi;
  if [[ "$line_above" =~ $FIELDS_PATTERN ]]; then
    if [[ "$LINE" =~ $DOC_START_PATTERN ]]; then
      report 'put an empty line above this comment, as between two fields.';
    fi;
  elif [[ -z "$LINE" && "$line_above" == *'{' ]]; then
    report 'remove this empty line: a block starts with its first step.';
  fi;
  if [[ -z "$line_above" && "$LINE" =~ ^\ *\} ]]; then
    report 'remove the empty line above this }.';
  fi;
  if [[ "$LINE" =~ $NOTE_LINE_PATTERN && "$CODE_ABOVE" =~ $STEP_END_PATTERN ]]; then
    report 'put an empty line above this comment: a new step starts here.';
  fi;
}

# Function to check a line of code, and to follow where structs and functions
# start and end.
#
# Usage:
#   check_code_line;
check_code_line() {
  local is_function=0;
  HAS_CODE=1;
  check_spaces;
  check_braces;
  if [[ "$CODE" =~ $FUNCTION_PATTERN ]]; then
    is_function=1;
  fi;
  if [[ "$is_function" -eq 1 && ! "$CODE" =~ $NO_FUNCTION_PATTERN ]]; then
    check_function;
  elif [[ "$IS_IN_STRUCT" -eq 1 && "$CODE" =~ $FIELD_PATTERN ]]; then
    check_field;
  elif [[ -n "$GUARD" && "$IS_IN_ENUM" -eq 1 && "$CODE" =~ $VALUE_PATTERN && "$LINE" != *'//'* ]]; then
    # In a source, the name of a value may say enough.
    check_doc_comment 'value of the enum';
  elif [[ -n "$GUARD" && "$CODE" =~ $SHORT_ENUM_PATTERN ]]; then
    report 'write each value of the enum on a line of its own, with a doc comment.';
  fi;
  if [ "$IS_IN_FUNCTION" -eq 0 ]; then
    check_declaration "$is_function";
  fi;
  if [[ "$CODE" =~ $STRUCT_PATTERN ]]; then
    IS_IN_STRUCT=1;
  elif [[ "$CODE" =~ $ENUM_PATTERN && "$CODE" != *'}'* ]]; then
    IS_IN_ENUM=1;
  elif [[ "$CODE" == '}'* ]]; then
    IS_IN_STRUCT=0;
    IS_IN_ENUM=0;
    IS_IN_FUNCTION=0;
  elif [[ "$CODE" == '{' || ("$is_function" -eq 1 && "$CODE" == *'{') ]]; then
    IS_IN_FUNCTION=1;
  fi;
  PREVIOUS_CODE=$CODE;
}

# Function to check one line. A comment is kept for the code under it.
#
# Usage:
#   check_line;
check_line() {
  check_line_end;
  check_empty_lines;
  check_comment_length;
  check_comment_form;
  if [[ "$IS_IN_COMMENT" -eq 1 || "$LINE" =~ $COMMENT_START_PATTERN ]]; then
    read_comment;
    if [ -z "$CODE" ]; then
      if [[ "$GOES_ON" -eq 0 && "$IS_FILE_COMMENT" -eq 1 ]]; then
        if [ -n "${FILE_LINES[NUMBER]:-}" ]; then
          report 'put an empty line under the block that says what the file is.';
        fi;
        IS_FILE_COMMENT=0;
        forget_comment;
      elif [[ "$GOES_ON" -eq 0 && "$COMMENT_KIND" == 'doc' && "${FILE_LINES[NUMBER]:-}" =~ $DOC_START_PATTERN ]]; then
        # An introduction to a group of functions has an empty line under it.
        report 'this comment describes nothing, because another one follows it: delete it, or put it back above its function.';
      fi;
      return;
    fi;
  fi;
  if [[ "$LINE" == '//'* ]]; then
    COMMENT_KIND='line';
    return;
  fi;

  if [[ "$HAS_FILE_BLOCK" -eq 0 && -n "$CODE" ]]; then
    check_file_block;
  fi;

  # An empty line parts a comment from the code under it.
  if [[ "$CODE" == '#'* ]]; then
    check_directive;
  elif [ -n "$CODE" ]; then
    check_code_line;
  fi;
  forget_comment;
  IS_IN_GROUP=$STARTS_GROUP;
  STARTS_GROUP=0;
}

# Function to find the box of the license in the first lines of a file, and to keep its last line.
# license.sh compares its text, so nothing else is asked of it here: it may have the accents of
# the author's name.
#
# Usage:
#   find_box;
find_box() {
  local index=0;
  BOX_END=0;
  if [[ "${FILE_LINES[0]:-}" != '/*' || "${FILE_LINES[1]:-}" != '  +-'* ]]; then
    return;
  fi;
  for ((index = 1; index < ${#FILE_LINES[@]}; index++)); do
    if [ "${FILE_LINES[index]}" = '*/' ]; then
      BOX_END=$((index + 1));
      return;
    fi;
    if [[ "${FILE_LINES[index]}" != '  '[+\|]* ]]; then
      return;
    fi;
  done;
}

# Function to check the code in FILE_LINES, and to print its problems.
#
# Usage:
#   check_code;
check_code() {
  split_lines;
  read_texts;
  find_box;
  GUARD='';
  if [[ "$FILE" == *.h ]]; then
    GUARD=${FILE##*/};
    GUARD=${GUARD//[!A-Za-z0-9]/_};
    GUARD=${GUARD^^};
  fi;
  IS_FILE_COMMENT=0;
  HAS_FILE_NAME=0;
  HAS_BRIEF=0;
  HAS_FILE_BLOCK=0;
  DIRECTIVE_COUNT=0;
  HAS_CODE=0;
  IS_IN_STRUCT=0;
  IS_IN_ENUM=0;
  IS_IN_FUNCTION=0;
  IS_IN_GROUP=0;
  STARTS_GROUP=0;
  PREVIOUS_CODE='';
  CODE='';
  forget_comment;
  for ((NUMBER = BOX_END + 1; NUMBER <= ${#FILE_LINES[@]}; NUMBER++)); do
    LINE=${FILE_LINES[NUMBER - 1]};
    CODE_ABOVE=$CODE;
    CODE=${CODE_TEXTS[NUMBER]};
    CODE=${CODE%"${CODE##*[! ]}"};
    PLAIN_LINE=${PLAIN_TEXTS[NUMBER]};
    IS_IN_COMMENT=${STARTS_IN_COMMENT[NUMBER]:-0};
    GOES_ON=${STARTS_IN_COMMENT[NUMBER + 1]:-0};
    if [ -n "${COMMENT_TEXTS[NUMBER]:-}" ]; then
      check_note_place "${COMMENT_TEXTS[NUMBER]}";
      check_comment_text "${COMMENT_TEXTS[NUMBER]}";
      check_comment_marks "${COMMENT_TEXTS[NUMBER]%%$'\n'*}";
    elif [ "$IS_IN_COMMENT" -eq 1 ]; then
      check_comment_marks "$LINE";
    fi;
    check_line;
  done;
  if [[ "${#FILE_LINES[@]}" -gt 0 && -z "$LINE" ]]; then
    echo "$FILE:$((${#FILE_LINES[@]} + LINES_ABOVE)): remove the empty line at the end of the file.";
  fi;
  if [[ -n "$GUARD" && "${#FILE_LINES[@]}" -gt 0 && "$LINE" != "#endif // $GUARD" ]]; then
    echo "$FILE: end the header with #endif // $GUARD.";
  fi;
}

# Function to check one file, and to print its problems.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/csv.c;
check_file() {
  FILE=$1;
  read_plain_lines "$FILE" || return 1;
  IS_EXAMPLE=0;
  if [[ "$FILE" == *.md ]]; then
    IS_EXAMPLE=1;
  fi;
  check_each_block "$FILE" check_code;
}

# The texts and comments of a directive are needed too.
SPLITS_DIRECTIVES=1;
check_side_by_side check_file "$@";
print_results;
