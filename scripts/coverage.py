#!/usr/bin/env python3
"""List the lines and branches of a library that its tests never run.

gcov counts how often each line of a compiled source ran, and each way out of
a condition. The script adds up the counts of all the sources, and prints how
much of each file in src/ and include/ ran and each place that didn't. The
library keeps a list of the places it knows, with the reason for each one, and
two badges for its README: its C standard, and the percentage that ran. The
script ends with 1 when a place is missing in the list, or when the list or a
badge is out of date. With "write" it writes them.

Usage:
    coverage.py <library folder> <library name> <C standard> <gcov's counts> [write]
"""
import json
import math
import os
import sys
from collections import defaultdict, namedtuple
from itertools import zip_longest

MEASURED_FOLDERS = ("src/", "include/")   # The library's own code.
LIST_PATH = ".github/coverage.txt"        # The known places, from the library's folder.
FIRST_REASON = "no test yet"              # The reason of a place that "write" adds.
LINE_FORM = "<file> | <function> | <the line's text> | <the reason>"
LIST_HEADER = [
    "# The lines and branches that no test runs; c-library-ci's README explains the check.",
    f"# {LINE_FORM}",
]

COVERAGE_PATH = ".github/coverage.svg"    # The badge with the percentage.
LANGUAGE_PATH = ".github/language.svg"    # The badge with the C standard.
LABEL_WIDTHS = {"coverage": 61, "": 0}    # The left part of a badge, in pixels.
PERCENT_SIGN_WIDTH = 11.8                 # In 11-pixel Verdana, like the next two.
DIGIT_WIDTH = 7
LETTER_WIDTH = 9
BLUE = "#007ec6"
GREEN = "#4c1"
YELLOW = "#dfb317"
ORANGE = "#fe7d37"
YELLOW_PERCENTAGE = 90                    # From here on yellow, and orange below.
BADGE_FORM = """\
<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="20" role="img" aria-label="{title}">
  <title>{title}</title>
  <linearGradient id="shade" x2="0" y2="100%"><stop offset="0" stop-color="#bbb" stop-opacity=".1"/><stop offset="1" stop-opacity=".1"/></linearGradient>
  <clipPath id="round"><rect width="{width}" height="20" rx="3"/></clipPath>
  <g clip-path="url(#round)">{parts}<rect width="{width}" height="20" fill="url(#shade)"/></g>
  <g fill="#fff" text-anchor="middle" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" font-size="11">{texts}</g>
</svg>
"""

# A line of code that never ran, or a condition that only went some of its ways.
Place = namedtuple("Place", "path number function text problem")
# A line of the list. Its text is None when the code has no such line.
Entry = namedtuple("Entry", "number content path function text reason")
# A picture for the README: its file, what it says, how the README shows it, and its SVG.
Badge = namedtuple("Badge", "path value image picture")


class SourceFile:
    """One file of the library, with what the tests ran of it."""

    def __init__(self, path, lines):
        self.path = path
        self.lines = lines
        self.functions = {}   # The name of the function that starts on a line.
        self.runs = {}        # For each line of code, how often it ran.
        self.ways = {}        # For each line of code, how often each way out of it was taken.

    def add(self, counts):
        """Add the counts of one compiled source, which may be one of several with this file."""
        for function in counts["functions"]:
            self.functions[function["start_line"]] = function["name"]
        for line in counts["lines"]:
            number = line["line_number"]
            ways = [branch["count"] for branch in line["branches"]]
            pairs = zip_longest(self.ways.get(number, []), ways, fillvalue=0)
            self.ways[number] = [before + added for before, added in pairs]
            self.runs[number] = self.runs.get(number, 0) + line["count"]

    def text(self, number):
        """Return the text of a line, without the spaces around it."""
        return self.lines[number - 1].strip()

    def function_at(self, number):
        """Return the name of the function that holds a line."""
        # A function never stands inside another one, so it is the last one that started.
        # gcov also gives the line a function ends on, but not a right one every time.
        first_line = max((first for first in self.functions if first <= number), default=0)
        return self.functions.get(first_line, "")

    def texts_in(self, function):
        """Return the texts of a function's lines of code."""
        return {self.text(number) for number in self.runs if self.function_at(number) == function}

    def places(self):
        """Yield each place that didn't run. The ways out of a line that never ran are part of it."""
        for number in sorted(self.runs):
            if self.runs[number] == 0:
                problem = "never run"
            elif 0 in self.ways[number]:
                problem = "one way never taken"
            else:
                continue
            yield Place(self.path, number, self.function_at(number), self.text(number), problem)


def read_lines(path):
    """Return the lines of a text file."""
    # Only a line end ends a line, as for the compiler. splitlines() would also cut at a form feed.
    with open(path, encoding="utf-8", errors="replace", newline="\n") as file:
        return [line.rstrip("\n") for line in file]


def write_text(path, text):
    """Write a text file."""
    with open(path, "w", encoding="utf-8") as file:
        file.write(text)


def read_counts(library_path, counts_path):
    """Return the library's own files, by name, with the counts of all the sources."""
    files = {}
    for record_text in read_lines(counts_path):
        record = json.loads(record_text)
        for counts in record["files"]:
            whole_path = os.path.join(record["current_working_directory"], counts["file"])
            path = os.path.relpath(whole_path, library_path)
            if not path.startswith(MEASURED_FOLDERS):
                continue
            if path not in files:
                files[path] = SourceFile(path, read_lines(whole_path))
            files[path].add(counts)
    return {path: files[path] for path in sorted(files)}


def is_comment(line):
    """Say whether a line of the list is a comment."""
    return line.strip().startswith("#")


def read_list(list_lines, files):
    """Return each line of the list that isn't empty or a comment."""
    entries = []
    for number, line in enumerate(list_lines, 1):
        content = line.strip()
        if content == "" or is_comment(line):
            continue
        path, function, rest = (content.split(" | ", 2) + ["", ""])[:3]
        texts = files[path].texts_in(function) if path in files else set()
        # A text can hold a | too, so the code says where it ends.
        matches = [text for text in texts if rest == text or rest.startswith(text + " |")]
        text = max(matches, key=len, default=None)
        reason = "" if text is None else rest[len(text) + 2:].strip()
        entries.append(Entry(number, content, path, function, text, reason))
    return entries


def match_places(places, entries):
    """Give each place its line of the list, or None. Return the lines that are left too."""
    waiting = defaultdict(list)
    for entry in entries:
        waiting[(entry.path, entry.function, entry.text)].append(entry)
    pairs = []
    for place in places:
        same = waiting[(place.path, place.function, place.text)]
        # Of two equal lines of code, each one takes a line of the list.
        pairs.append((place, same.pop(0) if same else None))
    left = [entry for same in waiting.values() for entry in same]
    return pairs, sorted(left)


def find_list_problems(entries, left):
    """Return what is wrong with each line of the list, in its order."""
    problems = []
    for entry in entries:
        if entry.text is None:
            problems.append((entry, f"the code has no such line. Remove it, or write it as {LINE_FORM}"))
        elif entry in left:
            problems.append((entry, "the tests run this place now. Remove the line"))
        elif entry.reason == "":
            problems.append((entry, "write the reason at the end, after a |"))
    return problems


def count_ran(files):
    """Return the lines and the branches of some files: the word, how many ran, and how many there are."""
    runs = [count for file in files for count in file.runs.values()]
    ways = [count for file in files for counts in file.ways.values() for count in counts]
    return [(word, len(counts) - counts.count(0), len(counts)) for word, counts in (("lines", runs), ("branches", ways))]


def describe_share(name, files):
    """Return how much of some files ran, as one line."""
    shares = []
    for word, ran_count, count in count_ran(files):
        # Rounded down, so that 100.0% means every one.
        shares.append(f"{word} {ran_count * 1000 // count / 10}% of {count}" if count > 0 else f"no {word}")
    return f"{name}: {', '.join(shares)}"


def find_percentage(files):
    """Return the lower percentage of lines and branches, whole and rounded down."""
    percentages = [ran_count * 100 // count for _, ran_count, count in count_ran(files) if count > 0]
    # Without any code, nothing is left out.
    return min(percentages, default=100)


def find_width(sign):
    """Return the width of a letter, a digit or a percent sign, in pixels."""
    if sign == "%":
        return PERCENT_SIGN_WIDTH
    return DIGIT_WIDTH if sign.isdigit() else LETTER_WIDTH


def choose_color(percentage):
    """Return the colour of the badge for a percentage."""
    if percentage == 100:
        return GREEN
    return YELLOW if percentage >= YELLOW_PERCENTAGE else ORANGE


def draw_text(center, text):
    """Return the SVG of a text with its shadow."""
    return f'<text x="{center}" y="15" fill="#010101" fill-opacity=".3">{text}</text><text x="{center}" y="14">{text}</text>'


def draw_badge(label, value, color):
    """Return the SVG of a flat badge: the label on grey, unless it is empty, and the value on a colour."""
    label_width = LABEL_WIDTHS[label]
    value_width = math.ceil(sum(find_width(sign) for sign in value) + 10)
    value_text = draw_text(label_width + value_width / 2, value)
    if label == "":
        parts = f'<rect width="{value_width}" height="20" fill="{color}"/>'
        return BADGE_FORM.format(width=value_width, title=value, parts=parts, texts=value_text)
    parts = f'<rect width="{label_width}" height="20" fill="#555"/>'
    parts += f'<rect x="{label_width}" width="{value_width}" height="20" fill="{color}"/>'
    texts = draw_text(label_width / 2, label) + value_text
    return BADGE_FORM.format(width=label_width + value_width, title=f"{label}: {value}", parts=parts, texts=texts)


def make_badges(files, c_standard):
    """Return the badges that belong to the library as it is now."""
    language = c_standard.upper()
    percentage = find_percentage(files)
    value = f"{percentage}%"
    return [
        Badge(LANGUAGE_PATH, language, f"![{language}]({LANGUAGE_PATH})", draw_badge("", language, BLUE)),
        Badge(COVERAGE_PATH, value, f"![coverage]({COVERAGE_PATH})", draw_badge("coverage", value, choose_color(percentage))),
    ]


def print_places(title, pairs):
    """Print some places under a title, each with its reason if it has one."""
    if not pairs:
        return
    print(title)
    for place, entry in pairs:
        reason = f"   ({entry.reason})" if entry is not None and entry.reason != "" else ""
        print(f"  {place.path}:{place.number}: {place.problem}: {place.text}{reason}")


def check_list(pairs, entries, left):
    """Print the places and the problems of the list, and return the exit code."""
    unknown = [pair for pair in pairs if pair[1] is None]
    problems = find_list_problems(entries, left)
    print_places(f"Known places, from {LIST_PATH}:", [pair for pair in pairs if pair[1] is not None])
    print_places(f"Places that no test runs, and that {LIST_PATH} doesn't name:", unknown)
    for entry, problem in problems:
        print(f"{LIST_PATH}:{entry.number}: {problem}: {entry.content}")
    return 1 if unknown or problems else 0


def check_readme(library_path, badges):
    """Print each badge that the README doesn't show, and return the exit code."""
    readme_path = os.path.join(library_path, "README.md")
    readme_text = "\n".join(read_lines(readme_path)) if os.path.exists(readme_path) else ""
    missing = [badge for badge in badges if badge.image not in readme_text]
    for badge in missing:
        print(f"README.md: show the badge in the table below the title: {badge.image}")
    return 1 if missing else 0


def check_badges(library_path, badges):
    """Print each badge that is out of date, and return the exit code."""
    code = 0
    for badge in badges:
        path = os.path.join(library_path, badge.path)
        if not os.path.exists(path) or read_lines(path) != badge.picture.splitlines():
            print(f"{badge.path}: this isn't the badge for {badge.value}. Draw it with .github/build.sh coverage write")
            code = 1
    return code


def write_list(list_path, list_lines, pairs, left):
    """Write a line for each place. The comments and the reasons that are there stay."""
    for entry in left:
        print(f"Removed from {LIST_PATH}: {entry.content}")
    if not pairs:
        print(f"Every line and branch runs: {LIST_PATH} isn't needed.")
        if os.path.exists(list_path):
            os.remove(list_path)
        return
    lines = [line for line in list_lines if is_comment(line)] or LIST_HEADER
    for place, entry in pairs:
        reason = entry.reason if entry is not None and entry.reason != "" else FIRST_REASON
        lines = lines + [f"{place.path} | {place.function} | {place.text} | {reason}"]
    write_text(list_path, "\n".join(lines) + "\n")
    print(f"{LIST_PATH} has {len(pairs)} place(s) now.")


def main(library_path, library_name, c_standard, counts_path, action=""):
    """Print how much ran, then check the list and the badges, or write them. Return the exit code."""
    files = read_counts(library_path, counts_path)
    for path, file in files.items():
        print(describe_share(path, [file]))
    print(describe_share(library_name, files.values()))

    list_path = os.path.join(library_path, LIST_PATH)
    list_lines = read_lines(list_path) if os.path.exists(list_path) else []
    entries = read_list(list_lines, files)
    places = [place for file in files.values() for place in file.places()]
    pairs, left = match_places(places, entries)
    badges = make_badges(files.values(), c_standard)
    if action == "write":
        write_list(list_path, list_lines, pairs, left)
        for badge in badges:
            write_text(os.path.join(library_path, badge.path), badge.picture)
            print(f"{badge.path} shows {badge.value} now.")
        # The README is written by hand, so this only says what it lacks.
        check_readme(library_path, badges)
        return 0
    codes = [check_list(pairs, entries, left), check_badges(library_path, badges), check_readme(library_path, badges)]
    return max(codes)


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
