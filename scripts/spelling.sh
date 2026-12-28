#!/bin/bash
#
# @file spelling.sh
# @brief Lists the words that aren't spelled the American way.
#
# The C library says color and initialize, and so do our names and comments. With two
# spellings of one word, a search for it finds only half of its places. Each line of the
# files is read, code and comments alike, and a word is also found inside of a longer name.
#
# The script knows the words that a C library is likely to use, and no others. It prints
# each place with the word to write, and ends with 1 when there is one.
#
# @usage
#   spelling.sh README.md include/*.h src/*.c
#
# Arguments:
#   $@    The files.

# Each byte is a character, and a letter is one of A to Z and a to z.
export LC_ALL=C;

# Words that end in -our in British English, such as the one for color.
OUR_STEMS='behavi|col|endeav|fav|flav|harb|hon|hum|lab|neighb|rig|rum|vap|vig';
# Words that double their last letter there, as the one for labeled does.
DOUBLED_STEMS='cancel|channel|label|level|model|signal|total|travel';
# Verbs that end in -ise there. What can follow keeps the nouns emphasis and optimism out.
ISE_STEMS='capital|categor|custom|emphas|factor|final|general|initial|maxim|memor|minim|normal|optim|organ|parameter|penal|priorit|quant|random|real|recogn|regular|serial|special|standard|summar|synchron|token|util|vector|visual';
# Every other word, with a colon between the two spellings.
OTHER_WORDS=(
  analysed:analyzed analyser:analyzer analysing:analyzing artefact:artifact
  centre:center centring:centering defence:defense grey:gray licence:license
  offence:offense whilst:while
);

# What sed makes of a word: the American one.
REWRITES=(
  -e "s/($OUR_STEMS)our/\1or/g"
  -e "s/($DOUBLED_STEMS)l(ed|er|ing)/\1\2/g"
  -e "s/($ISE_STEMS)is(e|ing|ation)/\1iz\2/g"
  -e 's/analyse$/analyze/'
);
PATTERN="($OUR_STEMS)our|($DOUBLED_STEMS)l(ed|er|ing)|($ISE_STEMS)is(e|ing|ation)|analyse\\b";
for pair in "${OTHER_WORDS[@]}"; do
  REWRITES+=(-e "s/${pair%:*}/${pair#*:}/g");
  PATTERN+="|${pair%:*}";
done;

STATUS=0;
while IFS=: read -r file number word; do
  american_word=$(sed -E "${REWRITES[@]}" <<< "${word,,}");
  echo "$file:$number: write $american_word, not ${word,,}.";
  STATUS=1;
done < <(grep -HnoiE "[A-Za-z]*($PATTERN)[A-Za-z]*" "$@");
exit "$STATUS";
