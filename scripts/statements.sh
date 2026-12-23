#!/bin/bash
#
# @file statements.sh
# @brief Lists the statements of C files that are not written the family's way.
#
# Each line does one thing, and each function can be read in one pass. The
# script looks at what a statement does; style.awk looks at how a line is laid
# out. It prints each place with its file and line and what to write there, and
# ends with 1 when there is one.
#
# Each rule is a function, find_...(), which goes over the tokens of one file
# and reports what it finds. A helper gives its result in a variable, so that no
# rule starts a process. The text of a token is only ever compared.
#
# @usage
#   statements.sh include/*.h src/*.c

# Each byte is a character. So a letter such as é, outside a text and a comment,
# is two marks and no part of a name, and a space from outside ASCII is no space.
export LC_ALL=C;

MAX_BODY_LINES=50;   # The code lines of a function that still fit one screen.
MAX_LEVELS=3;        # The blocks inside one another that a reader can follow.
MAX_TESTS=3;         # The tests one condition can join without a name.

# The words a "(" can follow without being a call.
declare -A NOT_CALLS=(
  [if]=1 [for]=1 [while]=1 [switch]=1 [return]=1 [else]=1 [do]=1 [case]=1
  [sizeof]=1 [defined]=1 [_Alignof]=1 [_Generic]=1 [_Static_assert]=1
  [__attribute__]=1 [typeof]=1 [void]=1 [char]=1 [short]=1 [int]=1 [long]=1
  [float]=1 [double]=1 [signed]=1 [unsigned]=1 [_Bool]=1 [const]=1
  [volatile]=1 [restrict]=1 [static]=1 [extern]=1 [inline]=1 [struct]=1
  [union]=1 [enum]=1
);
# The functions that the rules leave out, and what to write instead.
declare -A UNWANTED_CALLS=(
  [calloc]='use malloc() and set each value in a loop, not calloc().'
  [gets]='use fgets(), which knows how much fits.'
  [strtok]='strtok() changes its text and keeps it between calls: search with strchr().'
  [gcvt]='use snprintf(), which knows how much fits.'
  [strdup]='C11 has no strdup(): use strlen(), malloc() and memcpy().'
  [strndup]='C11 has no strndup(): use malloc() and memcpy().'
  [random]='C11 has no random(): use rand().'
  [srandom]='C11 has no srandom(): use srand().'
  [access]='C11 has no access(): open the file with fopen().'
);
# UINT64_C(1) writes a number; it does nothing.
NUMBER_MACRO_PATTERN='^U?INT(8|16|32|64|MAX)_C$';
SYSTEM_MACRO_PATTERN='^[[:space:]]*#[[:space:]]*define[[:space:]]+(_GNU_SOURCE|_DEFAULT_SOURCE|_BSD_SOURCE|_XOPEN_SOURCE)([^A-Za-z0-9_]|$)';
MACRO_WITH_PARAMETERS_PATTERN='^[[:space:]]*#[[:space:]]*define[[:space:]]+[A-Za-z0-9_]+\(';
LIBRARY_PATH_PATTERN='(^|/)(src|include)/';

# Where the code starts in the CODE_ arrays. Two empty tokens stand before it,
# because a rule looks up to two tokens back.
CODE_START=2;

script_path=$(readlink -f "$0");
scripts_path=$(dirname "$script_path");
source "$scripts_path/tokens.sh" || exit 1;

# Function to end the script with a message.
#
# Arguments:
#   $1 - What failed.
#
# Usage:
#   fail "cannot create a folder.";
fail() {
  local message=$1;
  echo "Error: $message" >&2;
  exit 1;
}

# Function to keep a problem of the file.
#
# Arguments:
#   $1 - The line.
#   $2 - What to write there.
#
# Usage:
#   report 12 'write one statement on each line.';
report() {
  local line=$1;
  local problem=$2;
  PROBLEMS+=("$line"$'\t'"$problem");
}

# Function to keep the tokens that are code apart from the notes: the comments
# and the lines that start with #.
#
# It fills CODE_KINDS, CODE_TEXTS and CODE_LINES, sets CODE_END to the index
# after the last token, fills DIRECTIVE_TEXTS and DIRECTIVE_LINES, and sets
# NOTE_LINES[line] for each line with a note.
#
# Usage:
#   select_code;
select_code() {
  local index=0;
  local kind='';
  local text='';
  local line=0;
  CODE_KINDS=('' '');
  CODE_TEXTS=('' '');
  CODE_LINES=(0 0);
  DIRECTIVE_TEXTS=();
  DIRECTIVE_LINES=();
  NOTE_LINES=();
  for index in "${!TOKEN_KINDS[@]}"; do
    kind=${TOKEN_KINDS[index]};
    text=${TOKEN_TEXTS[index]};
    line=${TOKEN_LINES[index]};
    if [[ "$kind" != 'comment' && "$kind" != 'directive' ]]; then
      CODE_KINDS+=("$kind");
      CODE_TEXTS+=("$text");
      CODE_LINES+=("$line");
      continue;
    fi;
    if [ "$kind" = 'directive' ]; then
      DIRECTIVE_TEXTS+=("$text");
      DIRECTIVE_LINES+=("$line");
    fi;

    # A note can take several lines.
    NOTE_LINES[line]=1;
    while [[ "$text" == *$'\n'* ]]; do
      text=${text#*$'\n'};
      line=$((line + 1));
      NOTE_LINES[line]=1;
    done;
  done;
  CODE_END=${#CODE_TEXTS[@]};
}

# Function to tell whether a { starts a list of values, not a block. It sets
# IS_LIST[index] to 1 or 0.
#
# Arguments:
#   $1 - The index of the {. What stands before it has its partners.
#
# Usage:
#   classify_brace 17;
classify_brace() {
  local index=$1;
  local before=${CODE_TEXTS[index - 1]};
  local named=0;
  IS_LIST[index]=0;
  if [ "$before" = ')' ]; then
    # A function or a loop has a word before the (, and a cast doesn't.
    named=$((PARTNERS[index - 1] - 1));
    if [[ "${CODE_KINDS[named]}" != 'word' || "${CODE_TEXTS[named]}" == 'return' || "${CODE_TEXTS[named]}" == 'sizeof' ]]; then
      IS_LIST[index]=1;
    fi;
    return;
  fi;
  if [ "${CODE_TEXTS[index - 2]}" = 'enum' ]; then
    IS_LIST[index]=1;
    return;
  fi;
  case "$before" in
    '=' | ',' | '(' | ']') IS_LIST[index]=1 ;;
    '{') IS_LIST[index]=${IS_LIST[index - 1]} ;;
  esac;
}

# Function to find the partner of each bracket.
#
# It sets PARTNERS[index] for each bracket and IS_LIST[index] for each {, and
# UNPAIRED_LINE to the first line with a bracket on its own, or to 0.
#
# Usage:
#   pair_brackets;
pair_brackets() {
  local index=0;
  local start=0;
  local open_brackets=();
  PARTNERS=();
  IS_LIST=();
  UNPAIRED_LINE=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[')
        open_brackets+=("$index");
        ;;
      '{')
        classify_brace "$index";
        open_brackets+=("$index");
        ;;
      ')' | ']' | '}')
        # Without an open bracket, it is its own partner, and doesn't fit.
        start=$index;
        if [ "${#open_brackets[@]}" -gt 0 ]; then
          start=${open_brackets[-1]};
          unset 'open_brackets[-1]';
        fi;
        case "${CODE_TEXTS[start]}${CODE_TEXTS[index]}" in
          '()' | '[]' | '{}') ;;
          *)
            UNPAIRED_LINE=${CODE_LINES[index]};
            return;
            ;;
        esac;
        PARTNERS[start]=$index;
        PARTNERS[index]=$start;
        ;;
    esac;
  done;
  if [ "${#open_brackets[@]}" -gt 0 ]; then
    UNPAIRED_LINE=${CODE_LINES[open_brackets[0]]};
  fi;
}

# Function to find where each statement starts, and the mark that ends it.
#
# It fills STATEMENT_STARTS and STATEMENT_ENDS.
#
# Usage:
#   find_statements;
find_statements() {
  local index=0;
  local start=$CODE_START;
  STATEMENT_STARTS=();
  STATEMENT_ENDS=();
  for ((index = CODE_START; index < CODE_END; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[')
        index=${PARTNERS[index]};
        continue;
        ;;
      '{')
        if [ "${IS_LIST[index]}" -eq 1 ]; then
          index=${PARTNERS[index]};
          continue;
        fi;
        ;;
      ':')
        if [[ "${CODE_TEXTS[start]}" != 'case' && "${CODE_TEXTS[start]}" != 'default' ]]; then
          continue;
        fi;
        ;;
      ';' | '}') ;;
      *) continue ;;
    esac;

    # One of these marks alone is no statement.
    if [ "$index" -gt "$start" ]; then
      STATEMENT_STARTS+=("$start");
      STATEMENT_ENDS+=("$index");
    fi;
    start=$((index + 1));
  done;
}

# Function to find the name of each function that has a body, and its braces.
#
# It fills FUNCTION_NAMES, FUNCTION_STARTS and FUNCTION_ENDS with indexes.
#
# Usage:
#   find_functions;
find_functions() {
  local index=0;
  local end=0;
  FUNCTION_NAMES=();
  FUNCTION_STARTS=();
  FUNCTION_ENDS=();
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_TEXTS[index]}" != '{' ]; then
      continue;
    fi;
    end=${PARTNERS[index]};
    if [[ "${CODE_TEXTS[index - 1]}" == ')' && "${IS_LIST[index]}" -eq 0 ]]; then
      FUNCTION_NAMES+=("$((PARTNERS[index - 1] - 1))");
      FUNCTION_STARTS+=("$index");
      FUNCTION_ENDS+=("$end");
    fi;
    index=$end;
  done;
}

# Function to split tokens at each mark that is outside brackets.
#
# It fills PART_STARTS and PART_ENDS; an end is the index after the last token.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#   $3 - The mark.
#
# Usage:
#   split_at 12 20 ',';
split_at() {
  local start=$1;
  local end=$2;
  local mark=$3;
  local index=0;
  PART_STARTS=("$start");
  PART_ENDS=();
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[' | '{') index=${PARTNERS[index]} ;;
      "$mark")
        PART_ENDS+=("$index");
        PART_STARTS+=("$((index + 1))");
        ;;
    esac;
  done;
  PART_ENDS+=("$end");
}

# Function to report a run of tokens that takes several lines.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index of the last one.
#
# Usage:
#   check_run 12 20;
check_run() {
  local first_line=${CODE_LINES[$1]};
  local last_line=${CODE_LINES[$2]};
  local line=0;
  # A note beside a part of the statement keeps the parts apart.
  for ((line = first_line; line < last_line; line++)); do
    if [ -n "${NOTE_LINES[line]:-}" ]; then
      return;
    fi;
  done;
  if [ "$first_line" -ne "$last_line" ]; then
    report "$first_line" 'write the whole statement on one line.';
  fi;
}

# Function to report a { with something beside it that belongs on a line of its
# own.
#
# Arguments:
#   $1 - The index of the {.
#
# Usage:
#   check_brace 17;
check_brace() {
  local index=$1;
  local line=${CODE_LINES[index]};
  local end=${PARTNERS[index]};
  if [ "${CODE_LINES[index + 1]}" -ne "$line" ]; then
    return;
  fi;
  if [[ "${IS_LIST[index]}" -eq 1 && "${CODE_LINES[end]}" -ne "$line" ]]; then
    report "$line" 'write the list on one line, or each value on a line of its own.';
  elif [[ "${IS_LIST[index]}" -eq 0 && "${CODE_TEXTS[index + 1]}" != '}' ]]; then
    report "$line" 'put the body between { and }, on lines of its own.';
  fi;
}

# Function to find the statements, and the values of a list, that take several
# lines.
#
# A run is what has to stand on one line: a statement, the head of a block, or
# a value of a list.
#
# Usage:
#   find_split_lines;
find_split_lines() {
  local index=0;
  local text='';
  local start=$CODE_START;
  local ends_run=0;
  local depth=0;               # The ( and [ that are open.
  local level=0;               # All brackets that are open.
  local splits_values=(0);     # For each level, whether a comma ends a value of a list.
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_KINDS[index]}" != 'mark' ]; then
      continue;
    fi;
    text=${CODE_TEXTS[index]};
    ends_run=0;
    case "$text" in
      '(' | '[')
        depth=$((depth + 1));
        level=$((level + 1));
        splits_values[level]=0;
        ;;
      ')' | ']')
        depth=$((depth - 1));
        level=$((level - 1));
        ;;
      '{')
        level=$((level + 1));
        splits_values[level]=${IS_LIST[index]};
        ends_run=1;
        ;;
      '}') level=$((level - 1)) ;;
      ',') ends_run=${splits_values[level]} ;;
      ';')
        splits_values[level]=0;
        if [ "$depth" -eq 0 ]; then
          ends_run=1;
        fi;
        ;;
      ':')
        if [[ "${CODE_TEXTS[start]}" == 'case' || "${CODE_TEXTS[start]}" == 'default' ]]; then
          ends_run=1;
        fi;
        ;;
    esac;
    if [ "$ends_run" -eq 1 ]; then
      check_run "$start" "$index";
      start=$((index + 1));
    fi;
    if [ "$text" = '{' ]; then
      check_brace "$index";
    fi;
    if [ "$text" = '}' ]; then
      if [ "$index" -gt "$start" ]; then
        check_run "$start" "$((index - 1))";
      fi;
      # What follows on the same line belongs to the }, such as "} while (x);"
      # and "} default:". After a list the statement goes on in any case.
      start=$((index + 1));
      if [[ "${IS_LIST[PARTNERS[index]]}" -eq 1 || "${CODE_LINES[index + 1]:-0}" -eq "${CODE_LINES[index]}" ]]; then
        start=$index;
      fi;
    fi;
  done;
}

# Function to find where the body of a loop or a condition starts. It sets
# BODY_START to the index, or to 0 when the token starts neither.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   find_body_start 17;
find_body_start() {
  local index=$1;
  BODY_START=0;
  case "${CODE_TEXTS[index]}" in
    'if' | 'for' | 'while' | 'switch')
      if [ "${CODE_TEXTS[index + 1]}" = '(' ]; then
        BODY_START=$((PARTNERS[index + 1] + 1));
      fi;
      ;;
    'else' | 'do') BODY_START=$((index + 1)) ;;
  esac;
}

# Function to report a loop or a condition whose body has no { and stands on the
# next line.
#
# Arguments:
#   $1 - The index of a token.
#
# Usage:
#   check_body 17;
check_body() {
  local index=$1;
  local word=${CODE_TEXTS[index]};
  local first_text='';
  find_body_start "$index";
  if [ "$BODY_START" -eq 0 ]; then
    return;
  fi;
  first_text=${CODE_TEXTS[BODY_START]};
  if [[ "$first_text" == '{' || ("$word" == 'else' && "$first_text" == 'if') ]]; then
    return;
  fi;
  # The while of a do has no body.
  if [[ "$word" == 'while' && "${CODE_TEXTS[index - 1]}" == '}' ]]; then
    return;
  fi;
  if [ "${CODE_LINES[BODY_START]}" -gt "${CODE_LINES[BODY_START - 1]}" ]; then
    report "${CODE_LINES[index]}" 'put the body between { and }, on lines of its own.';
  fi;
}

# Function to find the lines with more than one statement, and the bodies
# without { }.
#
# Usage:
#   find_shared_lines;
find_shared_lines() {
  local number=0;
  local index=0;
  local end=0;
  local last_line=0;
  for number in "${!STATEMENT_STARTS[@]}"; do
    end=${STATEMENT_ENDS[number]};
    if [ "${CODE_TEXTS[end]}" = ';' ]; then
      if [ "${CODE_LINES[end]}" -eq "$last_line" ]; then
        report "$last_line" 'write one statement on each line.';
      fi;
      last_line=${CODE_LINES[end]};
    fi;
    for ((index = STATEMENT_STARTS[number]; index < end; index++)); do
      if [ "${CODE_KINDS[index]}" = 'word' ]; then
        check_body "$index";
      fi;
    done;
  done;
}

# Function to tell whether tokens are one variable and its ++ or --, and no more.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#   $3 - The index of the ++ or --, the only one.
#
# Usage:
#   if is_plain_step 12 14 13; then
is_plain_step() {
  local start=$1;
  local end=$2;
  local step=$3;
  local index=0;
  if [[ ("$step" -ne "$start" && "$step" -ne "$((end - 1))") || "${CODE_TEXTS[start]}" == 'return' ]]; then
    return 1;
  fi;
  for ((index = start; index < end; index++)); do
    case "${CODE_TEXTS[index]}" in
      '(' | '[') index=${PARTNERS[index]} ;;
      '.' | '->' | '++' | '--') ;;
      *)
        if [ "${CODE_KINDS[index]}" != 'word' ]; then
          return 1;
        fi;
        ;;
    esac;
  done;
}

# Function to report the first ++ or -- of some tokens, unless it is all they do.
#
# Arguments:
#   $1 - The index of the first token.
#   $2 - The index after the last one.
#
# Usage:
#   check_steps 12 20;
check_steps() {
  local start=$1;
  local end=$2;
  local index=0;
  local first_step=0;
  local step_count=0;
  for ((index = start; index < end; index++)); do
    if [[ "${CODE_TEXTS[index]}" == '++' || "${CODE_TEXTS[index]}" == '--' ]]; then
      step_count=$((step_count + 1));
      if [ "$step_count" -eq 1 ]; then
        first_step=$index;
      fi;
    fi;
  done;
  if [ "$step_count" -eq 0 ]; then
    return;
  fi;
  if [ "$step_count" -eq 1 ] && is_plain_step "$start" "$end" "$first_step"; then
    return;
  fi;
  if [[ "${CODE_TEXTS[first_step - 2]}" == '*' || "${CODE_TEXTS[first_step - 1]}" == '*' ]]; then
    report "${CODE_LINES[first_step]}" 'read the array with [i]; don'\''t walk a pointer.';
  else
    report "${CODE_LINES[first_step]}" "put the ${CODE_TEXTS[first_step]} on a line of its own.";
  fi;
}

# Function to find each ++ or -- that isn't a statement, or the last part of a
# for.
#
# Usage:
#   find_steps;
find_steps() {
  local number=0;
  local start=0;
  local clause_starts=();
  local clause_ends=();
  local clause=0;
  local part=0;
  for number in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[number]};
    if [[ "${CODE_TEXTS[start]}" != 'for' || "${CODE_TEXTS[start + 1]}" != '(' ]]; then
      check_steps "$start" "${STATEMENT_ENDS[number]}";
      continue;
    fi;

    # The first two clauses are read whole, and the last one part by part.
    split_at "$((start + 2))" "${PARTNERS[start + 1]}" ';';
    clause_starts=("${PART_STARTS[@]}");
    clause_ends=("${PART_ENDS[@]}");
    for ((clause = 0; clause < 2 && clause < ${#clause_starts[@]}; clause++)); do
      check_steps "${clause_starts[clause]}" "${clause_ends[clause]}";
    done;
    split_at "${clause_starts[-1]}" "${clause_ends[-1]}" ',';
    for part in "${!PART_STARTS[@]}"; do
      check_steps "${PART_STARTS[part]}" "${PART_ENDS[part]}";
    done;
  done;
}

# Function to report an if or a while that sets a variable in its condition.
#
# Arguments:
#   $1 - The index of the if or while.
#
# Usage:
#   check_assignment 17;
check_assignment() {
  local condition=$1;
  local index=0;
  if [ "${CODE_TEXTS[condition + 1]}" != '(' ]; then
    return;
  fi;
  for ((index = condition + 2; index < PARTNERS[condition + 1]; index++)); do
    case "${CODE_TEXTS[index]}" in
      '=' | '+=' | '-=' | '*=' | '/=' | '%=' | '&=' | '|=' | '^=' | '<<=' | '>>=')
        report "${CODE_LINES[condition]}" 'set the variable on the line before the condition.';
        return;
        ;;
    esac;
  done;
}

# Function to report a ! before a variable that is not a call.
#
# Arguments:
#   $1 - The index of the !.
#
# Usage:
#   check_negation 17;
check_negation() {
  local negation=$1;
  local index=$((negation + 2));
  if [ "${CODE_KINDS[negation + 1]:-}" != 'word' ]; then
    return;
  fi;

  # Go to the end of list->items[2].name.
  while [[ "${CODE_TEXTS[index]}" == '.' || "${CODE_TEXTS[index]}" == '->' || "${CODE_TEXTS[index]}" == '[' ]]; do
    if [ "${CODE_TEXTS[index]}" = '[' ]; then
      index=$((PARTNERS[index] + 1));
    else
      index=$((index + 2));
    fi;
  done;
  if [ "${CODE_TEXTS[index]}" != '(' ]; then
    report "${CODE_LINES[negation]}" 'compare with == NULL or == 0, not with a !.';
  fi;
}

# Function to find each assignment in a condition, and each ! before a plain
# variable.
#
# Usage:
#   find_unclear_conditions;
find_unclear_conditions() {
  local index=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    case "${CODE_TEXTS[index]}" in
      'if' | 'while') check_assignment "$index" ;;
      '!') check_negation "$index" ;;
    esac;
  done;
}

# Function to find the calls. It sets CALL_NAMES[index] to the function's name
# for each ( that calls one.
#
# Usage:
#   find_call_names;
find_call_names() {
  local index=0;
  local name='';
  CALL_NAMES=();
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" != '(' || "${CODE_KINDS[index - 1]}" != 'word' ]]; then
      continue;
    fi;
    name=${CODE_TEXTS[index - 1]};
    if [[ -n "${NOT_CALLS[$name]:-}" || "$name" =~ $NUMBER_MACRO_PATTERN ]]; then
      continue;
    fi;
    # size_t (*next)(void) declares a pointer to a function.
    if [[ "${CODE_TEXTS[index + 1]}" == '*' && "${CODE_TEXTS[PARTNERS[index] + 1]}" == '(' ]]; then
      continue;
    fi;
    CALL_NAMES[index]=$name;
  done;
}

# Function to tell whether the result of realloc() goes where its first argument
# was.
#
# Arguments:
#   $1 - The index of the ( of the call.
#
# Usage:
#   if loses_old_block 17; then
loses_old_block() {
  local index=$1;
  local equals=$((index - 2));
  local length=0;
  local offset=0;
  split_at "$((index + 1))" "${PARTNERS[index]}" ',';
  length=$((PART_ENDS[0] - PART_STARTS[0]));
  if [[ "${CODE_TEXTS[equals]}" != '=' || "$((equals - length))" -lt "$CODE_START" ]]; then
    return 1;
  fi;
  for ((offset = 0; offset < length; offset++)); do
    if [ "${CODE_TEXTS[equals - length + offset]}" != "${CODE_TEXTS[PART_STARTS[0] + offset]}" ]; then
      return 1;
    fi;
  done;
}

# Function to find each call inside another call, and each call of a function
# that the rules leave out.
#
# Usage:
#   find_calls;
find_calls() {
  local calls=();
  local number=0;
  local inner=0;
  local index=0;
  local name='';
  find_call_names;
  calls=("${!CALL_NAMES[@]}");
  for number in "${!calls[@]}"; do
    index=${calls[number]};
    name=${CALL_NAMES[index]};
    if [ -n "${UNWANTED_CALLS[$name]:-}" ]; then
      report "${CODE_LINES[index]}" "${UNWANTED_CALLS[$name]}";
    fi;
    if [ "$name" = 'realloc' ] && loses_old_block "$index"; then
      report "${CODE_LINES[index]}" 'keep the old pointer until realloc() has worked: give the result another name.';
    fi;

    # The calls that start before this one ends are inside it.
    for ((inner = number + 1; inner < ${#calls[@]} && calls[inner] < PARTNERS[index]; inner++)); do
      report "${CODE_LINES[calls[inner]]}" "call ${CALL_NAMES[calls[inner]]}() on a line of its own, not inside $name().";
    done;
  done;
}

# Function to report a function with too many lines, or with too many blocks
# inside one another.
#
# Arguments:
#   $1 - The index of its name.
#   $2 - The index of its {.
#   $3 - The index of its }.
#
# Usage:
#   check_function 12 17 90;
check_function() {
  local name=$1;
  local start=$2;
  local end=$3;
  local title="${CODE_TEXTS[name]}()";
  local last_line=${CODE_LINES[start]};
  local line_count=0;
  local level=0;
  local index=0;
  for ((index = start + 1; index < end; index++)); do
    # Count each line with code between the lines of the braces.
    if [[ "${CODE_LINES[index]}" -ne "$last_line" && "${CODE_LINES[index]}" -ne "${CODE_LINES[end]}" ]]; then
      line_count=$((line_count + 1));
      last_line=${CODE_LINES[index]};
    fi;
    if [[ "${CODE_TEXTS[index]}" == '{' && "${IS_LIST[index]}" -eq 0 ]]; then
      level=$((level + 1));
      if [ "$level" -eq "$((MAX_LEVELS + 1))" ]; then
        report "${CODE_LINES[index]}" "$title has more than $MAX_LEVELS blocks inside one another; move the inner one into a function.";
      fi;
    elif [[ "${CODE_TEXTS[index]}" == '}' && "${IS_LIST[PARTNERS[index]]}" -eq 0 ]]; then
      level=$((level - 1));
    fi;
  done;
  if [ "$line_count" -gt "$MAX_BODY_LINES" ]; then
    report "${CODE_LINES[name]}" "$title has $line_count lines of code; split it, at most $MAX_BODY_LINES.";
  fi;
}

# Function to find what makes a function too much to read in one pass.
#
# Usage:
#   find_long_functions;
find_long_functions() {
  local number=0;
  for number in "${!FUNCTION_NAMES[@]}"; do
    check_function "${FUNCTION_NAMES[number]}" "${FUNCTION_STARTS[number]}" "${FUNCTION_ENDS[number]}";
  done;
}

# Function to tell whether a token is in a function that only gives the answer to
# a question: one or two statements, and each returns.
#
# Arguments:
#   $1 - The index of the token.
#
# Usage:
#   if is_in_predicate 17; then
is_in_predicate() {
  local place=$1;
  local number=0;
  local index=0;
  local return_count=0;
  local end_count=0;
  for number in "${!FUNCTION_STARTS[@]}"; do
    if [[ "${FUNCTION_STARTS[number]}" -ge "$place" || "${FUNCTION_ENDS[number]}" -le "$place" ]]; then
      continue;
    fi;
    for ((index = FUNCTION_STARTS[number] + 1; index < FUNCTION_ENDS[number]; index++)); do
      case "${CODE_TEXTS[index]}" in
        'for' | 'while' | 'switch' | 'else' | 'do') return 1 ;;
        'return') return_count=$((return_count + 1)) ;;
        ';') end_count=$((end_count + 1)) ;;
      esac;
    done;
  done;
  [[ "$end_count" -ge 1 && "$end_count" -le 2 && "$return_count" -eq "$end_count" ]];
}

# Function to find the statements that join too many tests or choices.
#
# Usage:
#   find_crowded_statements;
find_crowded_statements() {
  local number=0;
  local index=0;
  local start=0;
  local test_count=0;
  local choice_count=0;
  for number in "${!STATEMENT_STARTS[@]}"; do
    start=${STATEMENT_STARTS[number]};
    test_count=1;
    choice_count=0;
    for ((index = start; index < STATEMENT_ENDS[number]; index++)); do
      case "${CODE_TEXTS[index]}" in
        '&&' | '||') test_count=$((test_count + 1)) ;;
        '?') choice_count=$((choice_count + 1)) ;;
      esac;
    done;
    if [ "$test_count" -gt "$MAX_TESTS" ] && ! is_in_predicate "$start"; then
      report "${CODE_LINES[start]}" "the statement joins $test_count tests; move them into a function with a name, at most $MAX_TESTS.";
    fi;
    if [ "$choice_count" -gt 1 ]; then
      report "${CODE_LINES[start]}" 'one ?: stands inside another; give the inner choice a name, or use an if.';
    fi;
  done;
}

# Function to find the macros that a function or plain C11 makes needless.
#
# Usage:
#   find_directives;
find_directives() {
  local index=0;
  local text='';
  for index in "${!DIRECTIVE_TEXTS[@]}"; do
    text=${DIRECTIVE_TEXTS[index]};
    if [[ "$text" =~ $MACRO_WITH_PARAMETERS_PATTERN ]]; then
      report "${DIRECTIVE_LINES[index]}" 'write a static function, not a macro with parameters.';
    fi;
    if [[ "$text" =~ $SYSTEM_MACRO_PATTERN ]]; then
      report "${DIRECTIVE_LINES[index]}" 'leave this macro out: the code is plain C11.';
    fi;
  done;
}

# Function to find each goto.
#
# Usage:
#   find_gotos;
find_gotos() {
  local index=0;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [ "${CODE_TEXTS[index]}" = 'goto' ]; then
      report "${CODE_LINES[index]}" 'leave goto out: use a function and return.';
    fi;
  done;
}

# Function to find the library's messages on stderr that don't start with
# "Error: ". Tests and examples may write what they want.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   find_messages src/csv.c;
find_messages() {
  local file=$1;
  local index=0;
  local message='';
  if [[ ! "$file" =~ $LIBRARY_PATH_PATTERN ]]; then
    return;
  fi;
  for ((index = CODE_START; index < CODE_END; index++)); do
    if [[ "${CODE_TEXTS[index]}" != 'fprintf' || "${CODE_TEXTS[*]:index + 1:3}" != '( stderr ,' ]]; then
      continue;
    fi;
    # A message made of parts starts with %s, and a list's rows with spaces.
    message=${CODE_TEXTS[index + 4]};
    if [[ "$message" == '"'* && "$message" != '"Error: '* && "$message" != '"%s'* && "$message" != '"  '* ]]; then
      report "${CODE_LINES[index]}" 'start the message with "Error: ".';
    fi;
  done;
}

# Function to print the problems of a file by line, each one once.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   print_problems src/csv.c;
print_problems() {
  local file=$1;
  local sorted_problems='';
  local line='';
  local problem='';
  if [ "${#PROBLEMS[@]}" -eq 0 ]; then
    return 0;
  fi;
  sorted_problems=$(printf '%s\n' "${PROBLEMS[@]}" | sort -u -t $'\t' -k 1,1n -k 2);
  if [ $? -ne 0 ]; then
    echo "Error: cannot sort the problems of $file." >&2;
    return 1;
  fi;
  while IFS=$'\t' read -r line problem; do
    printf '%s:%s: %s\n' "$file" "$line" "$problem";
  done <<< "$sorted_problems";
}

# Function to check one file, and to print its problems.
#
# Arguments:
#   $1 - The file.
#
# Usage:
#   check_file src/csv.c;
check_file() {
  local file=$1;
  PROBLEMS=();
  read_tokens "$file" || return 1;
  select_code;
  pair_brackets;
  if [ "$UNPAIRED_LINE" -gt 0 ]; then
    report "$UNPAIRED_LINE" 'a bracket has no partner; each branch of an #if must have both.';
    print_problems "$file";
    return;
  fi;
  find_statements;
  find_functions;
  find_messages "$file";
  find_split_lines;
  find_shared_lines;
  find_steps;
  find_unclear_conditions;
  find_calls;
  find_long_functions;
  find_crowded_statements;
  find_directives;
  find_gotos;
  print_problems "$file";
}

# Make a folder for what is found in each file.
work_path=$(mktemp -d);
if [ $? -ne 0 ]; then
  fail "cannot create a folder for the results.";
fi;
trap 'rm -rf "$work_path"' EXIT;

# Check the files side by side, one on each core.
files=("$@");
failed_files=0;
running_files=0;
core_count=$(nproc);
for number in "${!files[@]}"; do
  if [ "$running_files" -ge "$core_count" ]; then
    wait -n || failed_files=$((failed_files + 1));
    running_files=$((running_files - 1));
  fi;
  check_file "${files[number]}" > "$work_path/$number.txt" &
  running_files=$((running_files + 1));
done;
while [ "$running_files" -gt 0 ]; do
  wait -n || failed_files=$((failed_files + 1));
  running_files=$((running_files - 1));
done;
if [ "$failed_files" -gt 0 ]; then
  fail "$failed_files file(s) could not be checked.";
fi;

# Print what was found in the order of the files.
exit_code=0;
for number in "${!files[@]}"; do
  if [ -s "$work_path/$number.txt" ]; then
    cat "$work_path/$number.txt";
    exit_code=1;
  fi;
done;
exit "$exit_code";
