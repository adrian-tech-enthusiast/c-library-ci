# c-library-ci

The build, the checks and the release that the C libraries share. A library keeps a few
small files; everything they do is here, at a version the library chooses.

## What every library gets

| Job | What it does |
|---|---|
| `unit-tests` | builds the library and its tests into `bin/`, runs the tests, checks the names and the style of the code, that a function does the same [for double, float and long double](#the-functions-for-three-types-githubtypestxt), that the README says [how the library is built](#how-the-library-is-built) and names its [sources](#the-standards-and-papers), that the headers and the README [tell a program](#what-the-headers-and-the-readme-tell-a-program) what it has to know, that each header compiles on its own, that a program [sees](#the-calls-inside-a-library) nothing but the public functions, that each file under Apache-2.0 [names its author](#the-license), and that the README names [what a program needs too](#libraries-it-needs-githubdepstxt), runs the tests [twice at the same time](#the-tests), and compiles and runs [the examples](#the-readmes-examples) of the library's README, which have to print what it shows |
| `sanitizers` | runs the tests under gcc's address, leak and undefined-behavior sanitizers. Each new block is filled with a byte that isn't 0, so that a forgotten value shows. Options in `ASAN_OPTIONS` come on top, and win. Then it runs the tests with [clang's check](#the-check-of-clang) for undefined behavior |
| `thread-sanitizer` | runs the tests under gcc's thread sanitizer, when the library [has threads](#two-threads-at-the-same-memory): it finds two threads that use the same memory at once without a lock |
| `valgrind` | runs the tests under Valgrind's Memcheck |
| `analyzer` | compiles the library and its tests with gcc's static analyzer, at `-O0` and at `-O3`: each level sees mistakes that the other misses. Where it gives up on a function, the log says so |
| `linters` | looks at the library and its tests with clang-query, clang-tidy and cppcheck, for [the mistakes](#what-the-linters-look-for) that gcc and the other jobs don't see, and for [headers without a use, or out of their order](#the-headers-that-a-file-includes) |
| `coverage` | measures which lines and branches of the library the tests run, and fails for one that they leave out |

The first four compile with the same strict warnings, and a warning is an error. In `src/`, that
includes a function that takes more than 8,192 bytes of the stack. CI runs all
seven on every pull request. When a release is published, its workflow builds
`lib<name>.so.<main version>` and `lib<name>.a` for `x86-64-v2`, a CPU type that nearly every 64-bit
PC has, and attaches them. For a header-only library, one without `src/`, it attaches the headers.
`LICENSE` and `NOTICE` are attached too.

### The hardening

The files in `bin/`, and so those of a release, are built with four protections against the
mistakes that attackers use:

| Flag | What it does |
|---|---|
| `-D_FORTIFY_SOURCE=3` | a `memcpy()` or a `snprintf()` that writes past a block whose size gcc knows ends the program |
| `-fstack-protector-strong` | so does a function that has written past its own array |
| `-fstack-clash-protection` | a large array can't jump over the end of the stack |
| `-Wl,-z,relro -Wl,-z,now` | the addresses of the other libraries' functions are found when the program starts, and nothing can change them afterwards |

Ubuntu's gcc adds the first three by itself. The flags stand here so that every gcc does the
same. They cost no more than the noise of a measurement
([#29](https://github.com/adrian-tech-enthusiast/c-library-ci/issues/29)). `unit-tests` fails
when `LINK` undoes the last one.

### The name of the shared library

A shared library has its main version in its name, the first number of its version: `libjson.so.5`
for 5.3.0. The file holds that name inside, so a program asks for `libjson.so.5` when it starts.
Beside the file stands a link without the version, `libjson.so`, which the build of a program takes.

- **A program that was built with version 4 doesn't start with version 5 alone.** The system names
  the file that is missing: `libjson.so.4: cannot open shared object file`. Without the number it
  started, and called functions that had changed.
- **Two main versions can stand side by side** in one folder. The link leads to the one that was
  installed last.
- **A program that was built before the files had a number has to be built again.** It asks for the
  plain name, which is the link now, and so it starts with whatever main version was installed
  last.
- **The version comes from `CITATION.cff`,** which names the next release. A pin has it in its tag,
  and a pin on the branch `next` in its own `CITATION.cff`. Without a version that the scripts can
  read, the name has no number. So the `linters` job refuses such a library, also one under another
  license, which needs no other line of the file. A library that has only headers makes no such
  file.
- **`.github/build.sh install` copies the file and makes the link.** A release holds the file only,
  because it can hold no link.

So the installation steps in the README of a library download the file with its number, and make the
link:

```bash
sudo curl -fL https://github.com/<owner>/libjson/releases/download/$VERSION/libjson.so.5 -o /usr/local/lib/libjson.so.5
sudo ln -sf libjson.so.5 /usr/local/lib/libjson.so
```

No compiler reads these steps, and a release without the file shows it only when somebody installs
it. So the `linters` job compares the names, and so does the job that attaches the files of a
release:

- **A `lib<name>.so.<number>` in the README** has the main version of the next release, in a command
  and in a text.
- **A README with the section `## Installation`** names each file that a release gets:
  `libjson.so.5`, `libjson.a`, and the same two of a
  [library for tests](#a-second-library-for-tests). A file that the README doesn't name isn't
  attached.
- **The first part of `UPGRADING.md`** is about the newest main version, under a heading such as
  `## From version 4 to version 5`. The number of each file in this part is the new one. The parts
  behind it are about older versions, and stay as they are.

In a library under Apache-2.0, the unit tests job reads these lines. It refuses a download of
`libjson.so` without the number, a number that isn't the first one of the line `VERSION=v5.3.0`
above them, and steps without the link. The line of the link ends with the plain name of the same
library.

### The calls inside a library

A library is split into files so that a reader sees its parts. These flags make sure that a call
from file to file costs nothing more. The shared library gets them, and so do its pins:

| Flag | What it does |
|---|---|
| `-fno-semantic-interposition` | a call inside of a file goes straight to the function, and gcc can put its code in place |
| `-Wl,-Bsymbolic-functions` | so does a call from one file to another |
| `-Wl,--version-script` with [exports.txt](scripts/exports.txt) | a function with `_internal_` in its name isn't exported, so a program can't call it |

Without them, each call of a function that isn't `static` goes through a table, because a program
could replace the function with one of its own. A message that nobody wants took liblogger 11 ns
that way, and takes it 5 ns now
([#62](https://github.com/adrian-tech-enthusiast/c-library-ci/issues/62)). Two things are different
for a program:

- **It can't replace a function of the library inside of the library,** as with `LD_PRELOAD`. It can
  still replace `malloc()`, `fopen()` and every other function that isn't the library's own.
- **With `-no-pie`, the address of a public function can differ** from the one that the library
  sees. So a library never compares the address of a function that a program gives with one of its
  own.

**A program sees only what a header of `include/` declares.** After the build, `unit-tests` compares
the names that `nm -D` shows with the headers, and each other name fails the job. A program can have
the same name for something of its own. When it is a variable, the library then uses the one of the
program, and the linker says nothing: a parser whose table is replaced like this refuses right
texts. So a function or a table that one file uses is `static`, and one that several files share has
`_internal_` in its name.

## Use it in a library

A library has its headers in `include/`, its sources in `src/` and its tests in `tests/`,
where `main.c` returns 0 when every test passes. [example/](example/) is a complete one.

1. Copy [example/.github/](example/.github/) into the library.
2. Replace the commit, forty zeros, in the two files in `workflows/` by the commit of the
   [release](https://github.com/adrian-tech-enthusiast/c-library-ci/releases) to use, and
   `v0.0.0` beside it by the release's name:

   ```bash
   sed -i 's/0000000000000000000000000000000000000000/<commit>/; s/v0\.0\.0/v1.0.0/' .github/workflows/*.yml
   ```

3. Write the library's settings in `library.conf`, and the libraries it needs in `deps.txt`.
4. Run `.github/build.sh`.
5. Run `.github/build.sh coverage write`, and show the [badges](#the-badges) in `README.md`.

A rule that protects `main` can wait for the check `Run Unit Testing`, which passes only
when all seven jobs do.

### Settings: `.github/library.conf`

Lines of the form `SETTING="value"`. Only `NAME` is required.

| Setting | What it holds |
|---|---|
| `NAME` | the library's name, such as `libjson` |
| `LINK` | what the library and its tests link, such as `-lstr -lm` |
| `TEST_LINK` | what only the tests link, such as `-lprng` |
| `TEST_LIBRARY="json_counter*.h json_counter*.c"` | the files of `include/` and `src/` that only tests need. They make [a second library](#a-second-library-for-tests), `libjson_test` |
| `TEST_WRAPS` | the functions the tests replace, such as `malloc`: a call to `malloc()` then reaches the tests' `__wrap_malloc()` |
| `TEST_DEFINES` | the macros the tests are built with |
| `TEST_LANGUAGES` | the languages the tests set: `"es_ES de_DE"` for `setlocale(LC_ALL, "es_ES.utf8")` and the German one. Each job that runs the tests builds them first, so no machine needs to have them. The tests then find these and `C`, and none of the machine's own. It takes `localedef` and the files of the package `locales` |
| `OUTPUT_TESTS` | the test programs whose output is compared with a file: for `print`, the output of `tests/print_main.c` with `tests/expected/print.txt` |
| `THREADS` | `"yes"` when the library or its tests start threads, which turns on the job [`thread-sanitizer`](#two-threads-at-the-same-memory) |
| `FAILING_EXAMPLES` | the README's examples that end with an error, by number: `"2"` for the second one, when it reads a file that the user has to bring |
| `SPECIAL_EXAMPLES` | the README's examples that [read a file](#the-readmes-examples), or that print something else than the README shows, each with the reason: `"1 reads cities.csv: the reader brings the table; 2 differs: each line has the time"` |
| `FUNCTION_PREFIXES` | what every public name starts with: `"vector matrix"` for `vector_create()`, `struct matrix_view` and `MATRIX_LIMIT`. Without it, the name of the library without its `lib`: `json` for libjson |
| `ALLOWED_NAMES` | the names that can't follow the rule below, such as one that another library asks for |
| `RULE_EXCEPTIONS` | the functions that break a rule on purpose: `"word_log_text"`. They stand in a header of their own; see [A rule that is broken on purpose](#a-rule-that-is-broken-on-purpose) |
| `LONGEST_FUNCTION` | the most lines of code that a function in `src/` and `include/` may have, from `"1"` to `"50"`, which it is without the setting. A library whose longest function has 18 lines sets `"18"`, so a longer one needs a decision. A [function that is only a list](#the-statements) doesn't count for it. When one function needs more than the others, a comment above the setting names it, with the reason |
| `STATUS_HEADER` | the header of `include/` that holds [the enums of the statuses](#the-statements). Without the setting it is the library's name with `_status_codes.h`: `csv_status_codes.h` for libcsv. A library whose name has no `_` between its words sets `"state_machine_status_codes.h"` |
| `STATUS_WITHOUT_OK` | the statuses whose answers are all good ones, each with the reason: `"csv_record_status: a record and the end are both good answers; file_find_status: found and not found are both answers"`. Such an enum has no `_OK` |
| `COMPATIBLE_CHANGES` | what is gone or changed in `include/` since the last release and breaks no program, each name with the reason: `"word_count: only a const is new, and every call compiles"`. See [What a new version promises](#what-a-new-version-promises) |
| `HEADER_WITHOUT_THREADS` | why the main header says nothing about threads: `"it has no function, and each name in it is a number"`. See [What the headers and the README tell a program](#what-the-headers-and-the-readme-tell-a-program) |
| `INT_RESULTS` | the functions of `include/` that return an `int`, each with the reason, and the pointers to such functions: `"console_run: gives the exit code for main(); row_compare_function: is what qsort() calls"`. A parameter stands with its function, as in the next line. A name that needs no reason any more fails the job |
| `INT_COUNTS` | the same for what counts in an `int`: a parameter with its function, a field alone. `"console_write.length: is what printf() takes; width: belongs to a struct of another library"` |
| `MEMORY_CALLS` and eight more | why the library may call [risky functions](#the-risky-functions) of this kind |

Six more are for a library that can't follow a rule, or isn't ready for it. Put a comment above each
with the reason, or with the issue that removes it:

| Setting | What it changes |
|---|---|
| `STRICT_WARNINGS="no"` | keeps only `-Wall` and `-pedantic-errors` |
| `C_STANDARD="gnu17"` | compiles with another standard than C11 |
| `ANALYZER_LEVEL="-O0"` | runs the analyzer at one optimization level, or at others than `"-O0 -O3"`: a level can hide a fault or report one that isn't there |
| `SKIPPED_CHECKS="valgrind"` | leaves out the jobs it names, and says so in the log |
| `CHECKS_OFF="misc-no-recursion"` | turns off single checks of the `linters` job, by the names in [the table](#what-the-linters-look-for), and says so in the log. A parser whose depth has a limit may call itself, for example |
| `REPEATED_TEST_LINES="12"` | how many lines of the tests' output [are there more than once](#the-tests). It has to be the exact number, so it only goes down, and the setting goes with the last one |

### Libraries it needs: `.github/deps.txt`

One line for each library, with its tag and whether its repository is public or private. A
library comes after the ones it needs itself:

```text
libstr v2.1.0 public
libfile v1.1.0 public
```

Each job builds them from source with its own flags, so that the sanitizers and Valgrind
see inside them too. They are compiled as plain C11 as well, or with the library's own
`C_STANDARD`. When a release needs more than that, the job fails and names it: pin a newer
one. Nothing is installed on the machine. To use libraries that are built already, set
`DEV_PREFIX` to the folder that has them in `lib/` and `include/`.

GitHub can refuse a clone when many jobs start together. So a job tries again after 5, 20 and 60
seconds, and the log says when the next try comes. `build.sh` fetches these scripts in the same way.

**The README names what a program needs too,** each library with the version of `deps.txt`: whoever
installs an older one has other libraries than the tests had. One line has a link to the library and
its version, and no other version:

```markdown
| [libstr](https://github.com/adrian-tech-enthusiast/libstr#installation) | 2.1.0 or later | copies the texts |
```

The unit tests job looks at the built library for this. A program needs each library that the shared
one loads (`readelf -d`), and that those load. It also needs a library whose header a public header
includes, such as one that has only headers. One that is only compiled into this library, or that
only the tests use, is no requirement. With `DEV_PREFIX`, the job can't look at the headers. When it
can't read one of the files, or the folder of the built libraries is missing, the job fails and
names it.

**A link to a release names one version.** Its text and its address each have one, and a new release
changes two places. So the job looks at every link of the README to `…/releases/tag/v…`:

```markdown
| [libnum](https://github.com/adrian-tech-enthusiast/libnum#installation) | [2.2.0](https://github.com/adrian-tech-enthusiast/libnum/releases/tag/v2.2.0) or later | only the build needs it |
```

- **A version in the text is the one of the address.** This holds for every repository. A text
  without a version, such as `the first release`, has nothing to compare.
- **A library of `deps.txt` has the version of `deps.txt`,** also when a program doesn't need it,
  because only the build or the tests do. With the branch `next` as its tag, any version will do.

**The pins of a pin are checked.** A pin has a `deps.txt` of its own, and was tested with the
releases that stand there. So each of them has to stand in this `deps.txt` too, with that release or
a later one of the same main version. Otherwise the job stops before it builds anything, and names
both libraries:

```text
Error: deps.txt: liballocator v3.3.1 needs libnum v1.10.0 or later, and this library pins libnum v1.9.0.
```

- **A library that is missing** is named in the same way: `this library pins no libnum`.
- **Another main version** is refused too, also a later one: `needs libnum v1.10.0 or a later
  release of version 1`.
- **A line that the pin has for its `tests`** doesn't count. The pin needs that library for its own
  tests only.
- **The branch `next`** has no version, so it is compared with nothing: as the tag of the pin, in
  the pin's file, and in this one. The same holds for any tag that isn't of the form `v1.2.3`.

**The branch `next` of a library** may stand in the place of a tag, while a new major version of
both is prepared:

```text
liballocator next public
```

- **Nothing of it reaches `main` or a release.** Every job fails and names the line when a pull
  request goes into `main`, when the run is one of `main`, and when it is one of a tag. On your own
  machine and in a pull request into another branch, it works.
- **It means the newest commit of that branch.** A branch moves, so the log names the commit:
  `==> pin liballocator next (1234abcd)`. The next run asks for the newest one again, and builds the
  library again when it is another one.
- **The README can't name a version that doesn't exist yet.** Its line needs the link and any
  version.

No other branch works, because nothing would say that it moves.

**A library whose headers have all that is used,** in functions that are `static inline`, stands in
`deps.txt`, and `LINK` doesn't name it. Then nothing loads it.

**A library that only the tests use** has the word `tests` at the end of its line, and its flags are
in `TEST_LINK`:

```text
libprng v2.0.0 public tests
```

Only the test programs are compiled and linked with it. An `#include` of its header in `src/` or
`include/` fails the job, and a program that uses the library never needs it. It can use the
libraries without the word `tests`, but they can't use it. With `DEV_PREFIX`, it belongs in the
folder `tests/` there, in `lib/` and `include/`; beside the others, the job doesn't notice that
`src/` includes it.

**A library can bring a second one for tests,** such as a counter of blocks. Its name ends in
`_test`. It isn't built until `TEST_LINK` names it, and then it is treated like a library with the
word `tests`: only the test programs find its headers.

```text
TEST_LINK="-lallocator_test"
```

**The analyzer** knows C's own functions, such as `malloc()` and `fopen()`, by their names. It
sees no leak behind a function of another library. So a library can bring an analyzer header:
`word_analyzer.h` has the functions of `word.h` again, as `static inline` ones that call C's own.
In the `analyzer` job, and only there, `#include <word.h>` then gets that header, and the log
names it.

A library with several headers has a better way, because `word_pair.h` includes `"word.h"` from its
own folder, and never gets the other one. It brings `word_analyzer_functions.h`. The job then sets
the macro `WORD_FOR_ANALYZER`, and `word.h` includes that header in place of its own declarations.
The log names the macro. When no `#if` or `#ifdef` of the library asks for it, the job fails.

What to know:

- `word_analyzer.h` includes `"word.h"` for everything else. So `word.h` has to leave the
  declarations of those functions out then, with an `#ifndef` for a macro that `word_analyzer.h`
  defines.
- It needs `word.h` beside it. Without one, the job fails.
- A file that declares a function itself, without `#include <word.h>`, is compiled as before, and
  a leak in it isn't seen.
- `DEV_PREFIX` must not be a folder of the system, such as `/usr/local`. gcc takes the headers there
  for its own, and the analyzer says less about them.

**An installed library finds the ones it needs in its own folder,** because its shared file has the
path `$ORIGIN`. So a program names only the library that it calls, such as
`gcc -Wl,-rpath,/opt/family/lib -L/opt/family/lib main.c -lexample`.

For a private library, set `GH_TOKEN` to a token that can read it. In CI, save the token as
the secret `GH_TOKEN` and add `secrets: inherit` below the `uses:` line of both workflows.

### A second library for tests

Some libraries have parts that help to test a program, and that no finished program needs. The
setting `TEST_LIBRARY` names their files, and `*` stands for any letters:

```text
TEST_LIBRARY="json_counter*.h json_counter*.c"
```

`build.sh` then makes `libjson` without them, and `libjson_test` of them, which uses `libjson`. A
program that never names `libjson_test` gets nothing of it. `install` copies both, and a release has
both. The tests run with all files, as before. What fails the unit tests job:

- **a file of `libjson` that includes one of `libjson_test`:** each program would need both then;
- **a hidden function of `libjson`** that `libjson_test` calls, with `_internal_` in its name: the
  second library can only use what the headers of the first one declare;
- **a library that only `libjson_test` loads, and the README doesn't name;**
- **a function whose header belongs to the other library;**
- **a name in `TEST_LIBRARY` that fits no file.**

A header of `libjson_test` may include one of a library that has the word `tests` in `deps.txt`. Its
sources may not, so `libjson_test` itself doesn't need that library.

### The names

Names are written one way, in every C file and in the README's C code:

| In snake_case | In capitals |
|---|---|
| structs, unions, enums, functions, members, variables and files: `struct json_node` | macros and the values of an enum: `JSON_ARRAY` |

C keeps some names for itself, and a later version of its library may have a function with one of
them:

- **`is`, `to`, `str`, `mem` or `wcs` and a small letter,** such as `isready()`: write `is_ready()`.
- **An underscore at the start.** Only a function that the tests replace has two: `__wrap_malloc()`
  and `__real_malloc()` are the linker's names.

Two endings say what a name stands for:

- **The type of a function ends in `_function`,** also the type of a pointer to one:
  `csv_visit_function`.
- **A function that several files of the library share has `_internal_` behind the prefix:**
  `csv_internal_read_cell()`. A header in `src/` declares it. A public function and a `static` one
  leave the word out. A library without `src/` can't hide a function, so there the headers in
  `include/` may have the word: it tells a caller to leave the function alone.

**A `static` function in a `.c` file begins without the prefix of the library:** `read_cell()`, and
not `csv_read_cell()`. So a reader of a call sees which function a program can call too, which one
the files of `src/` share, and which one stands in the same file.

**Each public name starts with a prefix of the library.** A program that includes a header gets
every name in it, and C has one place for the names of all headers. Two libraries with a `struct
pair` or a `MAX_LENGTH` can't be used together. So the prefix stands before a function, a struct, a
union, an enum, the name that a `typedef` makes, a macro and each value of an enum. It is the
library's name without `lib`, or what `FUNCTION_PREFIXES` says. Some names are left alone:

- **A type that is the prefix itself:** `struct json` in libjson.
- **A name that a header only uses,** such as `FILE` or a struct of another library.
- **What stands in the braces of a function:** nobody outside sees it.
- **The guard of a header, and the macro that `word_analyzer.h` sets for `word.h`:** both have the
  name of the file.

A name that has to stay, because the users of the library call it, goes into `ALLOWED_NAMES`.

The log lists every wrong name with its file and line. One thing it can't tell: a name all in
capitals after a type from a `typedef` may be a macro, so it isn't listed.

**A word has one spelling, the American one:** `color`, `neighbor`, `initialize`, `canceled`. The C
library writes its names that way, and a search for a word finds all of its places. The check reads
the code and the comments of each C file, and `README.md`. It knows the words that a library is
likely to use. The byte at the end of a text has one name too, "zero byte": its other names look
like the pointer `NULL`.

### The code style

The unit tests job also refuses code that is written in more than one way:

| What | How it is written |
|---|---|
| Indentation | 2 spaces for each level, no tabs, nothing at the end of a line |
| The `*` of a result | at its type: `char* name(void)`, `const char* const* names(void)`, `FILE* (*open_function)(const char *path)`. So a reader sees what the function gives back |
| Every other pointer, casts, blocks | `char *name`, `(int)value`, `if (ready) {`, `} else {`, and `malloc()` without a cast. The `{` stands at the end of a line, except under a `#pragma omp` |
| The start of a file | each `.c` and `.h` file, also in `tests/`, starts with a block that has `@file` with the file's name and `@brief` with a sentence about what stands in it. In a header, the include guard may come first. Only [the box of the license](#the-license) stands above. Whoever opens the file knows at once whether it is the right one. An empty line follows, and the file ends without one |
| Headers | one include guard with the file's name, `JSON_H` for `json.h`, and `#endif // JSON_H` at the end |
| Includes | quotes for the library's own headers, and `<word.h>` for every other one |
| Structs, unions and enums | each has a name |
| Comments | outside a function `/** ... */`, with `/**` and ` */` on lines of their own; inside one, and at the end of a line, `//`. Such a note stands one space behind the code. Never `/* ... */`, except for the box of the license. In a doc comment, an empty line stands above the first `@param`, above `@return` and above `@var`. No doc comment stands right in front of another one: the first would describe nothing. An introduction to a group of functions has an empty line under it |
| Empty lines | one above a comment that starts a new step of a function, as between two paragraphs, and one above the first field of a struct with its doc comment. A comment at the start of a block or in a list needs none. None beside another brace, and never two in a row |
| Functions | each has a doc comment above it, or `/** {@inheritdoc} */` when a header has it. In a header, its declaration has one. The block starts with what the function does, as an order: "Count the values", not "Counts the values", "The number of values" or "Whether a value is there" |
| Types, macros, and variables outside a function | each has a doc comment. Macros and variables without an empty line between them can share the one above the first |
| Values of an enum | in a header, each stands on a line of its own, with a doc comment above it or a `//` note beside it |
| Fields of a struct | each has a doc comment with `@var` |
| Doc comments | `@param`, `@return` and `@var` say the same type and name as the code, also for a pointer to a function, which can go on in the next line |
| A yes or no in a doc comment | the text about a `bool` says "true when it waits; otherwise false", and not "1 to wait; 0 to go on", "otherwise 0" or "1 or 0". A number that is a number stays, as in "true when the count is 0" or "from 0 to 1" |
| Arrays as parameters | `char text_out[static SIZE]` only in a function that returns nothing. gcc and clang then name a caller whose array is too short, and they take the function's own `if (text_out == NULL)` away. So a function with an answer writes `char text_out[SIZE]`, and refuses `NULL` |
| Lists | `{1, 2}`, without spaces inside |
| Text of a comment | a space before it, no bold text between two `**` and no backquotes, because nothing renders them there, at most 100 characters in a line, and no path cut in two at its end. A line with one long word, such as an address, may be longer, and so may the code with a note behind it. A `TODO` names its issue, such as `TODO #12`, and no comment holds code that was taken out |
| Letters | ASCII only. A text with another letter has its bytes: `"\xC3\xA9"` for an e with an accent. Only the author's name keeps its accents, in [the box of the license](#the-license) |
| Internal functions | `static`, or [`_internal_`](#the-names) in the name and a header in `src/`; never an underscore at the start |

The check knows an order by its first word: a capital and small letters, not one `s` at the end, and
none of the words in [`style.sh`](scripts/style.sh), such as "The" or "Whether". Another noun, such
as "Sum of the values", passes, so the review reads the first line too.

### The statements

Each line does one thing, and each function can be read in one pass. The unit tests job refuses
code that is written another way:

| What | How it is written |
|---|---|
| A statement | whole, on one line, and one on each line; the body of an `if` or a loop between `{` and `}`, on lines of its own |
| A list | on one line, or each row on a line of its own |
| A call inside another call | its result gets a name on the line before |
| `++` and `--` | a statement of their own, or the last part of a `for` |
| A condition | no assignment inside; at most 3 tests, and more in a function with a name |
| A choice, `?:` | never inside another one |
| A function | at most 50 lines of code, or what `LONGEST_FUNCTION` says for `src/` and `include/`, and at most 3 blocks inside one another. A function that is only a list may have 50 lines there too: its body is one `switch`, and each case has nothing but one `return` with a text or a constant, as the sentences of the statuses have. With a call or an `if` in a case, it counts as any other function |
| A status of the library | an enum of `include/` whose name ends in `_status` stands in the header of the statuses, `STATUS_HEADER`, so a caller finds every answer of the library in one place. Its first value says that it worked, and has its number: `CSV_OK = 0`. So the 0 of a status is a failure in no library. A status without such a value is named in `STATUS_WITHOUT_OK` |
| A function that ends the life of an object | a function of `include/` whose name ends in `_destroy` takes the address of the caller's pointer first: `void matrix_destroy(struct matrix **matrix)`. [Below](#a-function-that-ends-the-life-of-an-object) is why, and how a library changes its calls |
| `realloc()`, `reallocarray()`, `allocator_resize()`, `allocator_make_room()` | the result goes into another variable, so that the old block isn't lost when the call fails |
| An error message of the library | starts with `Error: ` |
| A parameter | keeps the value of the caller; a new value gets a name of its own |
| The counter of a `for` | changes only in the head |
| A variable inside a function of the library | isn't `static`, unless it is `const` |
| A number inside a function, and a number that is a parameter | has no `const`, and neither has an enum: the word tells the reader nothing. A pointer whose target is only read keeps it, and so do a table and a constant of the file |
| A `static` function | stands above the ones that call it, so no prototype stands above it. Only two functions that call each other need one |
| A function that answers yes or no | changes nothing: in `src/` and `include/`, what its pointers point to is `const`. A pointer whose name ends in `_out` may take something back, such as the place of what it found: `list_has_word(list, word, &place)`. A `FILE *` may stay, because C has no function that takes a `const` one |
| The type of a pointer to a function | has a name when it stands in two places. A function is one place, with its declaration, and so is a field or a variable: `int (*compare)(const void *, const void *)` can stand once |
| A header | declares: no variable, and no body of a function that isn't `inline`. Each parameter has a name |
| `#include` | above the code. What a header declares needs no `extern` in a source |
| Left out | `goto`, macros with parameters, and a pointer that walks (`*p++`) |

Many things can be written in more than one way. The unit tests job refuses the form that hides what
the code does:

| Refused | Write this |
|---|---|
| `*(p + i)` | `p[i]` |
| `ready && start();` and `ready ? start() : stop();` | an `if` |
| `first(), second();`, and a comma in the head of a `for` | two statements |
| `a = b = 0;`, `return a = 3;` and `first(a = 3);` | one variable in each statement |
| `int a = 1, b = 2;` | one variable in each declaration |
| `for (;;)` and `while (1)` | the condition in the head of the loop, where a reader looks for its end. When the body needs several steps to know it, they are a function that answers yes or no |
| `struct size size = {3, 4};` in `include/`, `src/` and the README's examples | `{.width = 3, .height = 4}`. Two values that change places, or a new field between them, stay unseen without the names. `{0}` stays, and so do the rows of a table |
| `is_open == 1`, `is_open != 0`, `more == true` | `is_open`, `!is_open`, `more`: a yes or no is a `bool` of `<stdbool.h>`, and a `bool` stands alone |
| `_Bool` | `bool`, the name that `<stdbool.h>` gives it |
| `(void)fclose(file);` in `src/` and `include/`, without a comment | the reason, on the same line or above it. For a function of the library itself, no reason is enough: see `own-answer` in [What the linters look for](#what-the-linters-look-for). One comment is enough for the lines under it, and for the other calls of this function in the same body |
| a `long double` with 19 to 35 digits | 36 digits or more, because it was cut off. One like `0.5L` is short on purpose |
| `if (0)`, and every other condition that is only a number | the code that runs, without the condition |
| `isnan(value) != 0`, `is_ready(list) == 1` | `isnan(value)`, `!is_ready(list)`: a function that answers yes or no stands alone, so the same question has one form |
| `count += isdigit(c);`, `isnan(a) == isnan(b)` | `count += isdigit(c) ? 1 : 0;`: most questions of `<ctype.h>` and `<math.h>` answer yes with any number but 0, and `isdigit('7')` is 2048 with glibc. `isgreater()` and the other comparisons answer it with 1 |
| `(first > 0) && ready` | `first > 0 && ready`: `&&` and `||` come after a comparison anyway. Parentheses around an `&&`, an `\|\|`, a `?:` or a bit operation stay |
| `if`, `else if`, and no `else` at the end | the `else`, with a comment in it when nothing is left to do |
| `sizeof *name` | `sizeof(*name)`, as in `sizeof(name)` and `sizeof(int)`: a type needs the brackets, so everything has them |
| `is_full = count == limit;`, and `is_full == 0 ? 1 : 2` | `is_full = (count == limit);`, and `(is_full == 0) ? 1 : 2`: an `=` and an `==` beside each other are easy to mix up |
| `return (count == limit);` | `return count == limit;`: a `return` isn't a function |
| a list over several lines that ends without a comma | `LAST_KIND,` and `{3, 4},` on the last line too. So a new line changes no other one |
| `010` | `10`. C reads `010` as 8. Only the mode of `mkdir()` may start with a 0 |
| `3ul`, `0.5f` | `3UL`, `0.5F` |
| `volatile`, `restrict`, `register`, `union`, `#undef` | leave it out |
| `char ***list` | at most two `*`: a struct gives the inner pointer a name |
| `typedef char *text;` | leave out the `typedef`, so that everybody sees the pointer. The type of a pointer to a function may have a name |
| `int values[];` as a field | a pointer to a block of its own |
| `unsigned flag : 1;` | a whole field |
| `int print(const char *format, ...)` | a function whose parameters gcc can check, or one of `RULE_EXCEPTIONS` |
| `__attribute__`, `__typeof__`, `__asm__`, `__builtin_...()` and the like | plain C11 |

The log lists every place with its file and line, and what to write there. A question is a function
of `<math.h>` or `<ctype.h>` that answers yes or no, or one of the library's own with the word `is`,
`are`, `has`, `have` or `can` in its name. The check can't see another one, such as
`reader_goes_on()`.

#### A function that ends the life of an object

When such a function takes the object, the caller's variable still holds the address afterwards. A
second call, or a use of the object, then works on memory that is gone. So a public function whose
name ends in `_destroy` takes the address of the caller's pointer. It frees the object, and sets the
pointer to NULL:

```c
void matrix_destroy(struct matrix **matrix);

matrix_destroy(&matrix); // matrix is NULL afterwards
matrix_destroy(&matrix); // does nothing
```

A NULL, and a pointer that is NULL already, are no mistakes: the function does nothing. The check
looks at the declaration only, and leaves a function of another name alone, such as
`allocator_free(block)`.

To change the calls of a library, this line does the plain case, a call with a variable or with a
field of a struct:

```bash
sed -i -E 's/\b([a-z0-9_]+_destroy)\(([A-Za-z_][A-Za-z0-9_]*((->|\.)[A-Za-z_][A-Za-z0-9_]*)*)\)/\1(\&\2)/g; s/_destroy\(&NULL\)/_destroy(NULL)/g' src/*.c tests/*.c README.md
```

The other calls change by hand: a call with an index or with another call inside, and each line
of the function itself, where the object is `*matrix` now. The compiler names every call that was
forgotten, because a `struct matrix *` is no `struct matrix **`.

#### A rule that is broken on purpose

A function for messages is safer with a `...` than without one, when the compiler compares each
value with the format. C11 can't ask it to. So libword may have such a function, in the header
`include/word_rule_exceptions.h` and nowhere else:

```text
__attribute__((format(printf, 2, 3))) void word_log_text(const char *source, const char *format, ...);
```

`RULE_EXCEPTIONS="word_log_text"` in `library.conf` names it. One search finds all exceptions, and a
program that wants plain C11 doesn't include the header. Nothing else is allowed there: no other
attribute, and no `...` of a function that the setting doesn't name. The source in `src/` that
defines the function has the `...` too.

The list can't grow in silence. The unit tests job fails for:

- **a function in this header that isn't named,** and a named one that the header doesn't declare
- **a named function in another header**
- **a named function without a `...`:** it breaks no rule any more

### The functions for three types: `.github/types.txt`

A header can have a function three times: `num_sum()` for `double`, `num_sumf()` for `float` and
`num_suml()` for `long double`. C has no better way without a macro. But a change in one of them
belongs into the two others, and nothing else asks for it. So the unit tests job writes the function
for `double` as it should stand for the other type, and names each line that differs. The three may
stand in one header, or each in a header of its own, such as `num_float.h`:

```text
include/num.h:753: num_sumf | double sum = 0.0; | float sum = 0.0F;
```

First comes what the function has, and then what it should have. `nothing` stands for a line that
only one of them has. This is written in another way for each type:

| For `double` | For `float` | For `long double` |
|---|---|---|
| `double`, also in a comment | `float` | `long double` |
| `exp(x)`, and each other function of `<math.h>` with three forms | `expf(x)` | `expl(x)` |
| `num_sum(values, 3)`, when the function is there for the other type too | `num_sumf(values, 3)` | `num_suml(values, 3)` |
| `0.5`, `1e-3` | `0.5F`, `1e-3F` | `0.5L`, `1e-3L` |
| `DBL_MAX`, `HUGE_VAL` | `FLT_MAX`, `HUGE_VALF` | `LDBL_MAX`, `HUGE_VALL` |

- **In a comment, each sentence counts as a line,** so the lines may break at other places. A
  formula may keep `exp(x)`.
- **When only two of the three are there,** the third one is a difference too.
- **Only a function whose code is in `include/`** is compared.

Some differences are meant, such as a sum of floats that is a `double`. The file
`.github/types.txt` names them, each with the header of the function that differs, and with the
reason at the end:

```text
include/num.h | num_sumf | double sum = 0.0; | float sum = 0.0F; | a float would lose too much
```

It holds both sides, so a later change in one of them shows too. Two equal differences in one
function need two lines in the list. A line that starts with `#` is a comment. The job fails for a
difference that isn't in the list, for a line of the list that fits none, and for one without a
reason.

### How the library is built

A reader wants to know after one minute which parts a library has, and how a call goes through them.
So the unit tests job asks the library's README for the section `## How it is built`, when the
library has a `src/`. The section names each `.c` file there, and none that is gone:

```markdown
| File | What it does |
|---|---|
| `reader.c` | reads one record from a stream |
| `parser.c` | splits a record into its cells |
```

The way of one call through the parts belongs there too, but nobody can check that.

The job looks at five more things. A line of the README has at most 100 characters, but for a table,
a block of code and a link that is longer on its own. Each block of code names its language behind
the ` ``` `, and an output is `text`: so an example and what it prints look different. A library
under the GPL or Apache-2.0 has a section `## Contributing`, because both licenses say something
about a contribution. And a README that names `.github/build.sh install` tells both steps, because
in a fresh clone nothing is built yet, and the second step alone ends with an error. The sentence is
the same in every library, with any line breaks:

> To build the library yourself, clone the repository, run `.github/build.sh`, and then
> `sudo .github/build.sh install`, which writes to `/usr/local`, or to the folder in `PREFIX`.

Two blocks of code in one section say it too, when `.github/build.sh` stands on a line of its own
before the second step.

The fifth thing is the download of the headers. A README that downloads one from
`raw.githubusercontent.com` downloads each one of `include/`, and no other. A library with one or
two writes each address out, and one with more has a loop:

```bash
for header in json json_reader json_status_codes; do
  sudo curl -fL https://raw.githubusercontent.com/<owner>/libjson/$VERSION/include/$header.h -o /usr/local/include/$header.h
done
```

A header that the steps leave out stops each program that includes it, also through another header.
A name without a file ends the download with an error. Each header keeps its own name. The names of
a loop can go on in the next line behind a `\`.

### What the headers and the README tell a program

Somebody who writes a program with a library reads its headers and its README, and not `src/`. The
unit tests job looks there for three things.

**The context of a callback is its last parameter.** A callback is a function that the program gives
to the library. It gets what it needs in a `void *context`, which stands at its end in every type
of a pointer to a function in `include/`: in a `typedef`, a field of a struct and a parameter. So
somebody who writes many callbacks never has to look it up:

```text
typedef bool (*word_visit_function)(const char *word, size_t position, void *context);
```

A type without a context is right too. The job knows the context by its name. So whether a
`void *data` is one is for the review.

**The main header says what two threads may do at the same time.** Nobody can see that in the code,
and a program that guesses wrong fails only now and then. The sentence stands in the comment with
`@file`, and the job looks for the word "thread" or "threads" in it. The main header is the one with
the name of the library, `json.h` for libjson. In a library without one, any header can say it. When
there is nothing to say, `HEADER_WITHOUT_THREADS` in `library.conf` holds the reason.

**The README names each function of `include/` in full,** at any place. Somebody who searches there
for `num_sumf()` doesn't find it in "the same with the suffix `f`". Only steps that no program calls
can stand together: `` `file_analyzer_` `` names each function that starts this way. What every name
of the library starts with, such as `` `file_` ``, names none. A function with
[`_internal_`](#the-names) in its name is left out.

The log names each place:

```text
include/word.h:31: write context as the last parameter of word_visit_function: it stands there in every callback.
include/word.h:16: say in this comment what two threads may do at the same time, such as "Several threads can call every function at the same time.": nobody can see it in the code.
include/word.h:52: name word_count() in README.md, in full: nobody who searches there finds it.
```

### The license

Apache-2.0 lets everybody use, change and pass on a library. In return, its notices have to stay. So
the unit tests job looks at a library whose `LICENSE` is the Apache License, and asks for all of
this. A library with another license is left as it is.

| Where | What it holds |
|---|---|
| `LICENSE` | the text of <https://www.apache.org/licenses/LICENSE-2.0.txt>, byte for byte |
| `NOTICE` | four lines: the library's name, the copyright, the author's page and the library's page. Everybody who passes the library on carries this file, so it holds nothing else |
| each `.c` and `.h` file, each script and each workflow | the box below, in its first lines, with the copyright and the author's page of `NOTICE`. A single file can be copied too, and it still says whose it is |
| `README.md` | in `## Contributing`, that a contribution comes under Apache-2.0 too. In `## License`, what somebody may do, what has to stay, that a changed file says so, and how to credit the library, with links to `LICENSE`, `NOTICE` and `CITATION.cff` |
| `CITATION.cff` | the same for a program that writes a list of references, in the [Citation File Format](https://citation-file-format.github.io) 1.2.0, with the version that the README installs, in its line `VERSION=v1.2.0`. GitHub shows it under "Cite this repository" |

[The example](example/) has all of them. A C file starts with this box, as the sources of PHP do. An
empty line stands under it, and then the comment with `@file`:

```text
/*
  +----------------------------------------------------------------------+
  | Copyright 2026 Ada Lovelace                                          |
  +----------------------------------------------------------------------+
  | This source file is subject to the Apache License 2.0 that is        |
  | bundled with this package in the file LICENSE, and is available      |
  | through the World Wide Web at                                        |
  | <https://www.apache.org/licenses/LICENSE-2.0>.                       |
  |                                                                      |
  | SPDX-License-Identifier: Apache-2.0                                  |
  +----------------------------------------------------------------------+
  | Author: Ada Lovelace <https://example.org/ada>                       |
  +----------------------------------------------------------------------+
*/
```

In a script or a workflow, `# ` stands in front of each line instead, without the `/*` and the `*/`.
A script keeps `#!/bin/bash` as its first line, with a `#` alone under it. The job compares every
line of the box, and the log says how the first wrong one has to be.

A release gets its files only when the version in `CITATION.cff` is the one of its tag. `LICENSE`
and `NOTICE` are attached beside the library, and `.github/build.sh install` copies them to
`share/doc/<name>/`: whoever passes the built library on has to pass them on too.

### The tests

After the tests have passed in the library's folder, the unit tests job runs them twice at the same
time, in a folder that has nothing but an empty `build/`. So a test makes each file that it reads,
and two runs share no file and no lock, on a machine where somebody else works too.

A line that starts with `[Passed]`, as [libtest](https://github.com/adrian-tech-enthusiast/libtest)
writes it, is there once: when two checks say the same, nobody knows which of them failed. A library
that isn't ready for this names the number of such lines in `REPEATED_TEST_LINES`.

### Two threads at the same memory

Two threads that use the same memory at once, when one of them writes, need a lock or an atomic
type. Without one, a test finds the mistake only by luck, and the other jobs don't look for it. The
job `thread-sanitizer` does. It runs the tests, notices each place where nothing orders the two
threads, and names both with their lines, also when the result was right this time.

`THREADS="yes"` in `library.conf` turns it on. Without the setting, a library fails when a file
includes `<threads.h>`, or calls one of the two functions that start threads for others:
`unit_test_run_threads()` of libtest and `parallel_run()` of libparallel. So nobody forgets it. The
check knows these two and no others: set it too when another library starts the threads. In a
library without threads, the job ends at once.

**Why the job brings functions of its own.** The sanitizer knows `pthread_create()` and its like,
but not the functions of `<threads.h>`: with gcc 15.2, a program that calls `thrd_create()` stops at
once with a wrong address. So this job alone links [thread_functions.c](scripts/thread_functions.c)
into the tests. It has `thrd_create()`, `thrd_join()`, `mtx_init()`, `mtx_lock()`, `mtx_unlock()`
and `mtx_destroy()`, which call the POSIX functions, and the three for the lock of a stream, such as
`flockfile()`, which tell the sanitizer about it. The library stays plain C11, and the other jobs
run it with the C library's threads. When a program or a pin calls another function for threads,
such as `cnd_wait()`, the job fails with its name: it belongs into that file first.

Options in `TSAN_OPTIONS` come on top, and win. The job can't run below a `ulimit -v`, because the
sanitizer reserves far more addresses than it uses.

### The risky functions

A function that allocates, opens a file, prints or reads a number is called in one place. There it
is checked once, and can be replaced once. The unit tests job refuses these functions in `src/` and
`include/`, unless `library.conf` names their job. The value of the setting is the reason:

```text
MEMORY_CALLS="It is the one place for memory."
```

The functions behind the semicolon are not in C11, but in POSIX or in Linux:

| Setting | The functions | What to do without them |
|---|---|---|
| `MEMORY_CALLS` | `malloc()`, `calloc()`, `realloc()`, `aligned_alloc()`, `free()`; `posix_memalign()`, `reallocarray()`, `mmap()`, `munmap()` | take [liballocator](https://github.com/adrian-tech-enthusiast/liballocator) |
| `FILE_CALLS` | `fopen()`, `freopen()`, `fclose()`, `remove()`, `rename()`, `tmpfile()`, `tmpnam()`, `mkdir()`, `stat()`, `opendir()`, `readdir()`; `open()`, `openat()`, `creat()`, `close()`, `fdopen()`, `fileno()`, `unlink()`, `rmdir()`, `link()`, `symlink()`, `readlink()`, `realpath()`, `lstat()`, `fstat()`, `chmod()`, `truncate()`, `ftruncate()`, `fsync()`, `fdatasync()`, `flock()`, `lockf()`, `fcntl()`, `mkstemp()`, `mkdtemp()`, `closedir()`, `scandir()` | take [libfile](https://github.com/adrian-tech-enthusiast/libfile) |
| `STREAM_CALLS` | `fread()`, `fgets()`, `fgetc()`, `getc()`, `getchar()`, `ungetc()`, `fwrite()`, `fputs()`, `fputc()`, `putc()`, `fseek()`, `ftell()`, `fgetpos()`, `fsetpos()`; `read()`, `write()`, `pread()`, `pwrite()`, `lseek()`, `getline()`, `getdelim()`, `fseeko()`, `ftello()` | the same |
| `MESSAGE_CALLS` | `printf()`, `fprintf()`, `vprintf()`, `vfprintf()`, `puts()`, `putchar()`, `perror()`; `dprintf()`, `vdprintf()` | return the error, or take [liblogger](https://github.com/adrian-tech-enthusiast/liblogger) |
| `NUMBER_CALLS` | `strtod()`, `strtol()` and their relatives | take [libstr](https://github.com/adrian-tech-enthusiast/libstr) |
| `RANDOM_CALLS` | `rand()`, `srand()`; `rand_r()`, `drand48()`, `lrand48()`, `getrandom()`, `getentropy()` | take [libprng](https://github.com/adrian-tech-enthusiast/libprng) |
| `CLOCK_CALLS` | `time()`, `clock()`, `localtime()`, `gmtime()`, `mktime()`, `timespec_get()`; `clock_gettime()`, `clock_getres()`, `gettimeofday()`, `localtime_r()`, `gmtime_r()` | take [libdatetime](https://github.com/adrian-tech-enthusiast/libdatetime), or let the program give the time |
| `SURROUNDINGS_CALLS` | `getenv()`, `setlocale()`; `setenv()`, `unsetenv()`, `putenv()`, `localeconv()`, `newlocale()`, `uselocale()`, `sysconf()`, `getcwd()`, `chdir()`, `umask()`, `getpid()`, `gethostname()`, `uname()`, `isatty()`, `getrlimit()`, `setrlimit()`, `sigaction()`, `sigprocmask()`, `dup()`, `dup2()`, `pipe()`, `fork()`, `execv()`, `execve()`, `execvp()`, `execl()`, `execlp()`, `popen()`, `pclose()`, `waitpid()`, `kill()` | leave that to the program, or let it give the value |
| `THREAD_CALLS` | `thrd_create()`, `thrd_join()`, `thrd_detach()`; `pthread_create()`, `pthread_join()`, `pthread_detach()` | take [libparallel](https://github.com/adrian-tech-enthusiast/libparallel) |

- **A function whose name ends in `_print`** writes for the user. It may call the ones that write.
- **A test** may call all of these.
- **Left out everywhere, also in the tests:** `gets()`, `sprintf()`, `strcpy()`, `strcat()`,
  `strtok()`, `atoi()`, `scanf()`, `asctime()`, `system()`, `setjmp()` and their relatives,
  `rewind()`, `signal()`, `raise()`, and what C11 doesn't have, such as `strdup()` and `alloca()`.
  The log says why, and what to do instead.
- **`exit()`, `abort()` and `assert()`** belong to `main()`.
- **The check looks twice:** in the source, and in the compiled files. So it also finds a function
  behind a macro or a pointer.

### The standards and papers

A reader should see at once whose rules a library follows. So the unit tests job looks for the
sources that the code in `include/` and `src/` names, and each one has to stand in the library's
README, in the section `## Standards and papers`, with a link beside it: in the same row, list item
or paragraph.

| Source | How the code writes it |
|---|---|
| a standard of the IETF, NIST or ISO | `RFC 5424` or `https://www.rfc-editor.org/rfc/rfc5424`, `FIPS 180-4`, `ISO 8601` |
| a paper | `https://arxiv.org/abs/1412.6980` or `https://arxiv.org/pdf/1412.6980`, `https://doi.org/10.1000/182` |

- **Other sources,** such as POSIX or a page without a DOI, belong into the section too, but nobody
  asks for them.
- **The code may say less:** `ISO 8601` is there when the README has `ISO 8601-1`, but not the other
  way round.
- **ISO/IEC 9899 is C itself,** so it needs no place. A source that only a test names needs none
  either.
- **No link is opened,** because a check that needs somebody else's page fails on a bad day. Open
  each one yourself when you write it.

### What the linters look for

clang-tidy and cppcheck have hundreds of checks, and most of them say too much. The `linters` job
has the ones that find a mistake which no other job sees. The log shows the file, the line and the
name of the check:

| Check | What it finds, and what to do |
|---|---|
| `bugprone-integer-division` | a division of two integers whose result becomes a `double`: the digits after the point are gone. Convert one of them first |
| `bugprone-suspicious-memory-comparison` | `memcmp()` of structs or of floating-point values: the bytes between two members can differ, and 0.0 and -0.0 do. Compare the members |
| `bugprone-suspicious-string-compare` | `if (strcmp(a, b))`, which reads as "equal" and means the opposite. Compare with 0 |
| `bugprone-too-small-loop-variable` | a counter whose type is smaller than the one of its end, so that the loop may never end. Use `size_t` |
| `bugprone-unused-return-value` | a result that nobody looks at, of the library's own functions and of `remove()`, `rename()`, `fclose()`, `fseek()`, `setvbuf()` and `snprintf()`. Check it, or write `(void)` before the call and the reason above it. In `tests/`, only for functions with a `_` in their name, so those of C such as `fclose()` pass there |
| `clang-analyzer-core.NullDereference` | a way through the code on which a pointer is `NULL` when it is used, such as the one that `getenv()` gives. Check it first |
| `clang-analyzer-deadcode.DeadStores` | a value that is stored and never read. Remove it, or use it |
| `clang-analyzer-security.FloatLoopCounter` | a loop that counts with a `double`: the steps add up to another number of rounds. Count with an integer |
| `clang-analyzer-unix.StdCLibraryFunctions` | a C function that gets what it doesn't allow, such as an `fread()` of more bytes than the block has. Without this check, the one above doesn't know what `getenv()` can give |
| `misc-no-recursion` | a function that calls itself, also through others: the input decides how much of the stack it takes. Write a loop, or limit the depth and turn the check off |
| `performance-no-int-to-ptr` | a pointer made from a number |
| `readability-avoid-unconditional-preprocessor-if` | `#if 0` and `#if 1`. Remove the code, git keeps it |
| `readability-function-size` | a function with more than six parameters. Put those that belong together into a struct |
| `bitwiseOnBoolean` | `&` between two tests, where `&&` is meant |
| `comparePointers` | `<` between pointers into two different arrays |
| `constParameterPointer` | a parameter whose target the function only reads. Write `const` before its type, so that a caller sees it. When the function writes through another pointer to the same place, write through this one |
| `constVariablePointer` | the same for a variable |
| `duplicateBreak` | code after a `return`, a `break` or a `goto`, which never runs |

The others need the type of a name, and neither tool has them. clang-query asks for them:

| Check | What it finds, and what to do |
|---|---|
| `public-int` | a function of `include/` that returns an `int`, and a pointer to such a function. Nobody sees whether its 0 is good, a no or a number. Return an enum of the library's answers, a `bool` or a `size_t`. When it has to be an `int`, name it in `INT_RESULTS` |
| `count-int` | an `int` of `include/` that counts, by the last word of its name: `length`, `row_count`, `max_size_out`. It can be below 0, and a caller has to convert a `size_t`. Make it a `size_t`, or name it in `INT_COUNTS` |
| `enum-alone` | `if (status)` with an enum: its 0 may be the good answer. Compare it with the name of a value |
| `pointer-alone` | `if (node)` and `!node` with a pointer. Compare it with `NULL`: only a `bool` stands alone |
| `number-alone` | `if (count)`, `!count`, `count && ready` and `flags & FLAG` with a number. Compare it with 0. The functions of `<ctype.h>` and `<math.h>` that answer yes or no pass, and so does a comparison |
| `answer-compared` | `more == true`, `is_open() != 0` and `more == status` with a `bool`. Write `more` and `is_open()`. Two answers may be compared with each other |
| `flag-int` | an `int` that says yes or no, by its name: `is_open`, `has_rows`, `use_decay`. Make it a `bool`. It looks at functions, parameters, fields and variables |
| `question-enum` | `enum json_status json_is_open(...)`: the name asks for a yes or no, and the answer is a status, whose 0 is the good one. Make it a `bool`, or name it after what it does. It looks at functions, parameters, fields and variables |
| `bool-from-value` | `bool done = save();` with a status, a count or a pointer. Every value but 0 becomes `true`, so a good answer that is 0 says no, and no compiler warns. Compare it: `save() == JSON_OK` |
| `bool-from-number` | `bool more = 1;`. Write `true` or `false` |
| `enum-from-bool` | `status = is_open;`, and `return true;` in a function that returns an enum. A `true` becomes the value 1 of the enum. Choose the value: `is_open ? JSON_OK : JSON_CLOSED` |
| `enum-from-int` | `return count;` and `return strcmp(a, b);` in a function that returns an enum, and `status \|= save();`. The number may be none of the enum's values, or a wrong one. Choose a value by its name |
| `enum-from-number` | `return 1;` and `status == 0` with an enum. Write the name of the value. `{0}` for a whole struct may stay, and so may a cast that is written out, as in a test with a wrong value |
| `int-from-enum` | `int status = save();`, `return JSON_OK;` in a function that returns an `int`, and an `int` parameter that gets an enum. Nobody sees any more which values there are. Keep the enum's type, or write the cast, as for `printf()`. The name of a value may become a `size_t`, because a state or an event is an index for a library that can't know the program's enum. Only a name of an enum that ends in `_status` may not: `return JSON_BAD;` in a function that counts is a mistake. The name of a value is fine in a loop over all values and in a list, and an enum without a name only names numbers |
| `own-answer` | `(void)save(file);` with a function of the library itself, also with a reason beside it. The cast says that the call can fail and that nobody looks. Look at the answer, or write a function that gives none: one for the work, and another one around it that tells how it went. In `tests/`, it looks at the functions of the tests only: a test may call one of the library for what it does |
| `size-of-type` | `values = malloc(count * sizeof(double));`, and the same for the functions of liballocator. When `values` gets another type, the block has the wrong size, and nobody sees it. Write `sizeof(*values)`, or take the function for this type, such as `allocator_allocate_double(count)`. A `sizeof` with a type stays where no variable takes the result |

- **The versions count:** another one knows other checks. The job asks for clang-query 21.1,
  clang-tidy 21.1 and cppcheck 2.19, the ones of Ubuntu 26.04 (`clang-tools-21`, `clang-tidy-21` and
  `cppcheck`), and stops when it finds others.
- **A file that one of the tools can't read** fails the job, because it could hide a mistake.
- [`linters.txt`](scripts/linters.txt) and [`queries.txt`](scripts/queries.txt) are the lists that
  the job reads.

### Arguments that can change places

`copy(from, to)` and `copy(to, from)` both compile when the two have types that C takes for each
other: two texts, an `int` and a `size_t`, or a pointer and the same one with a `const`. The
`linters` job ends with a list of these places in the public functions, and passes with them:

```text
src/paths.c:73: file_join_path(): folder ... name
```

That is no mistake in itself. The list says where a wrong call is silent, so it has one question for
each line: who would find it? It can be a refusal, such as the one for two blocks that share memory,
or the order that all functions of a library have. When a wrong call gives a wrong result that looks
right, a struct with a name for each value is the better form.

### What a new version promises

Two versions with the same main version are a promise: a program that was built with the first one
goes on with the second, also when nobody builds it again. So the `linters` job fetches the last
release that isn't later than the version in `CITATION.cff`, and compares what the headers in
`include/` say: functions, structs, enums and their numbers, types and macros. Comments, the names
of parameters and the inside of a `static inline` function don't count.

On GitHub, a library whose releases can't be read fails the job, because nobody would notice that
nothing was compared. The workflow reads them with its own token, so a private library needs nothing
more. On your machine the log has a warning in its place, and `GH_TOKEN` is the token for a private
library there.

```text
==> what is different for a program since v2.0.0:
changed: word_count(): it was "size_t (const char *)", and it is "size_t (const char *, size_t)"
gone: WORD_OLD_LIMIT
new: word_join()
```

With the same main version, the job fails when something is gone or changed. Some changes break no
program, and only a person can say so. Name them with the reason:

```bash
COMPATIBLE_CHANGES="word_count: only a const is new, and every call compiles"
```

With a new main version the list is what `UPGRADING.md` has to explain, and the job passes. While
the version is still that of the release, it shows the list and passes too: the work for the next
one has begun, and its number isn't chosen yet.

### The headers that a file includes

A line `#include` that a file doesn't need tells a reader about a dependency that isn't there, and
no compiler warns about it. The `linters` job names such a line, in `src/`, `tests/` and `include/`:

```text
src/csv.c:7: remove this line: the file uses no name of <stdio.h>, and compiles without it
```

Both have to hold. No name that the header declares stands in the file, comments and texts left out.
And the file compiles without the line, with gcc and with clang. These lines may stay:

- **A public header passes on the headers of this library and of others** to its callers. It needs a
  use only for the headers of the system.
- **A header in `src/` or `tests/` passes a name on:** some source compiles only with the line.
- **`size_t` and `NULL` need one line, and not two.** Most system headers have both names. For one
  other than `<stddef.h>` they are a use only when no other line of the file has them.

**A file includes a header once.** The job names the second line. The branches of an `#if` can each
have a line for the same header, because only one of them is read.

The lines have one order in all files: the headers of the system first, then those of other
libraries, in `<>`, and then the ones of this library, in `""`. So a reader sees at once what a file
needs from outside. The job names each line that stands too far down.

**A file includes the standard header of each name that it uses,** also when another header brings
it along: that one may leave it out one day, and the file wouldn't compile any more. The job names
the first place of each missing header. [`includes.sh`](scripts/includes.sh) knows the names that a
library is likely to use. For `size_t` and `NULL` every header does that has them, and
`<inttypes.h>` stands for `<stdint.h>`.

A line `#include` in a comment is no line of the file, and nobody looks for its header.

The job looks at the [examples of the README](#the-readmes-examples) in the same way.

A header's names are its macros, types, functions and variables, and the constants of its enums. A
field of a struct and a parameter are none. The check may still miss a line without a use, because a
word of the file can be a name of the header by accident. It stops with the reason when a header
can't be read, or when a file doesn't compile as it is.

### The coverage: `.github/coverage.txt`

The coverage is the share of lines and branches in `src/` and `include/` that the tests ran at
least once. A branch is one way out of a condition, so `a && b` has four. The log shows the share of
each file, and each place that didn't run:

```text
src/example.c: lines 95.8% of 24, branches 93.7% of 16
libexample: lines 95.8% of 24, branches 93.7% of 16
Places that no test runs, and that .github/coverage.txt doesn't name:
  src/example.c:22: one way never taken: if (result == NULL) {
  src/example.c:23: never run: return NULL;
```

Write a test for it. When no test can get there, add a line to `.github/coverage.txt` that says why:

```text
src/example.c | example_repeat | return NULL; | the reason
```

It holds the file, the function, the text of the line and the reason. The text stands there and
not the line's number, so a change above it doesn't move it. Two equal lines of code in one
function need two lines in the list. A line that starts with `#` is a comment.

The job fails for a place that isn't in the list, for a line of the list whose place runs now or
is gone, and for one without a reason. So the list only gets shorter. Without the file, every place
that didn't run is an error. A header that no test includes counts as not run. Code that an `#if`
leaves out is not compiled, so the check can't see it.

A change of the line itself, such as another name for a variable, leaves an entry behind that names
nothing. The `unit-tests` job asks that first, from the text alone: it needs no build and no test.
The log names the entry, and says whether the file, the function or the line is gone:

```text
.github/coverage.txt:3: example_repeat() has no line with this text. Write the line as it is now, or remove the entry: src/example.c | example_repeat | return NULL; | the reason
```

A library that starts to use the check writes its list with `.github/build.sh coverage write`. Each
place gets the reason `no test yet`, and the library is done when no line has that reason any more.
Written again, the list keeps its comments and the reasons that are there.

### The badges

A library shows two badges in a table below the title of its README, the C standard of
`library.conf` and the coverage:

```markdown
| **Language** | **Coverage** |
|---|---|
| ![C11](.github/language.svg) | [![coverage](.github/coverage.svg)](https://github.com/<owner>/<repository>/actions/workflows/unit-tests.yml) |
```

The coverage is one number, the lower one of lines and branches, whole and rounded down: 99.9% is
shown as 99%, and 100% means all. A place in `.github/coverage.txt` still counts as not run, so its
reason never raises the number. The badge is green for 100%, yellow from 90% and orange below.

`.github/build.sh coverage write` draws both pictures. The job fails when one of them isn't the
badge for what it has just measured, or when the README doesn't show it.

### The README's examples

Every C block of the library's `README.md` that has an `int main` is an example. It is compiled
as a user would, with `-Wall -Wextra -pedantic` and the library's C standard, linked with the built
library, and run in an empty folder for 60 seconds at most (`EXAMPLE_SECONDS` changes that). A
warning, a crash or an exit code other than 0 fails the job. The other C blocks are fragments:
the log says how many there are, so that you notice an example that isn't checked. It also says when
no example can run.

**An example prints what the README shows.** This stands behind the example, before the next heading
and the next C block, in one of three forms:

- **A sentence** on the first line, for a short output: ``It prints `The sum is 5.` `` and then the
  rest of the line.
- **A block,** mostly with the language `text`. The first block that isn't `bash` counts.
- **A block with the language `console`,** for a program that takes arguments. Each line such as
  `$ ./photos resize sea.jpg` is a run of the example with these words, without a shell, and what it
  prints stands below. An empty line stands between two runs, and a block without a run is refused.

What goes to `stderr` counts too, in the order that a terminal shows. An example that prints
something, and whose output the README doesn't show, fails the job as well.

`SPECIAL_EXAMPLES` in `library.conf` names an example that needs more, with the reason:

```bash
SPECIAL_EXAMPLES="1 reads cities.csv: the reader brings it; 2 differs: each line has the time"
```

- **`reads`** is for a program that needs a file. The first block behind the example is this file,
  and the next one is the output. The program finds it by its name in its folder, and also on its
  standard input, as with `./my_program < cities.csv`.
- **`differs`** is for an output that changes, or that goes into a file. The log shows the reason.
  When the two are equal after all, the entry has to go.

An example in `FAILING_EXAMPLES` is compared when the README has all that it needs: the file of
`reads`, or a `console` block. Any other one isn't, because it ends with an error only here, and the
log says so. An example may print 10 MB, and write no larger file.

In both, the installed headers are included with angle brackets: `#include <json.h>`.

An example is the first code of a library that most people read, and often the only one. So the C
blocks have the same [layout](#the-code-style), statements and forms as the files, and the log names
the line of the README. They need no doc comments, because the text around them says what they show.
One sentence is enough. But a comment that has a `@param` or a `@return` has all of them, as in the
files.

**An example says why it ends with a failure.** Who copies it gets its ways out too, and the job
runs only the good one. So the log names each `return` of `main()` with a failure, and each
`exit()`, when nothing says the reason before:

```text
README.md:189: print the reason before "return EXIT_FAILURE;": the program ends with a failure here, and nothing says why. stats_status_text() gives a status its text.
```

| What counts as the reason | An example |
|---|---|
| the block of the way out prints something | `if (status != WORD_OK) { fprintf(stderr, …); return EXIT_FAILURE; }` |
| the same answer was looked at before, and its bad values were printed | an `if` or an `else` with `fprintf()`, and then `return (status == WORD_OK) ? EXIT_SUCCESS : EXIT_FAILURE;` |
| the answer comes from a function of the example that writes to `stderr` | `if (!read_word(&word)) { return EXIT_FAILURE; }` |
| tests have printed their failures | `failures += unit_test_int(…);`, and then `return (failures == 0) ? EXIT_SUCCESS : EXIT_FAILURE;` |

A function that hands its status to the caller ends nothing, so `main()` has to say the reason. The
job can't see whether the sentence is the right one, and whether a function that writes to `stderr`
does it for each of its failures.

The job links an example with everything in `LINK`, and a user has only what the README says. So
when the README has commands such as `gcc my_program.c -ljson` or `gcc my_program.c libjson.a -lm`,
one of them has to link the example too, and each command has to link one of the examples.

### The check of clang

gcc's check for undefined behavior doesn't see an address that is made from `NULL`, such as
`&items[count]` when `items` is `NULL` and `count` is 3. The program goes on, until another compiler
or another flag counts on it that this can't happen. clang's check sees it. So the job `sanitizers`
builds the tests a second time, with clang, and runs them once more.

This check ends the program at the mistake without a word. The job then shows the last line that the
tests printed, and the mistake is in what comes after it. `gdb` shows the line of the code:

```bash
gdb -ex run -ex backtrace build/sanitizers/clang/lib<name>.app
```

A library with [pins](#libraries-it-needs-githubdepstxt) needs their folder in front of it:
`LD_LIBRARY_PATH=build/deps/clang/lib:build/deps/clang/tests/lib`.

### Commands

```bash
.github/build.sh                 # the unit tests; the library is in bin/ afterwards
.github/build.sh sanitizers      # or thread-sanitizer, valgrind, analyzer, linters or coverage
.github/build.sh coverage write  # writes the list of the places that no test runs, and the badges
.github/build.sh run <script>    # runs a script of the library, as below
.github/build.sh install         # copies the library, its headers and its license into /usr/local, or into $PREFIX
gdb bin/lib<name>.app            # debugs the tests
```

The unit tests build for the machine's own CPU, and the other checks for `x86-64-v2`, which
every tool knows. `MARCH` sets another one for either; CI sets `x86-64-v2` for all.

**Valgrind computes a `long double` with a `double`'s precision.** A test that needs all its digits
asks for them, and leaves the check out where they are missing. The number comes from a text, so
that the compiler can't answer the question itself:

```c
long double one = strtold("1", NULL);
int has_all_digits = (one + LDBL_EPSILON > one);
```

So the test needs no variable that says which program runs it, and it finds every machine that
computes like this.

Each program of the tests, and each example of the README, gets 12 GB of memory at most, in every
job: one that never stops asking for more would otherwise take the whole machine's.
`MEMORY_LIMIT=20` makes it 20. A lower limit of your own stays, and so does a `hard_rss_limit_mb` in
`ASAN_OPTIONS`, which is the limit of gcc's part of the `sanitizers` job, and in `TSAN_OPTIONS` for
`thread-sanitizer`.

Each program of the tests has 10 minutes. One that never ends would otherwise hold the job until
GitHub stops it after 30, and nobody would learn which one it was. The job stops it, with everything
that it started, and names it and the last line that it printed. `TEST_SECONDS=1200` makes it 20
minutes. The programs get no input, and the job shows what they printed when they have ended: first
the output, then the messages.

When a check of the tests fails, the job shows the lines of the failed checks first, and then the
last 100 lines of the output. It also names the file that has all of it, in your `build/` folder.

The scripts that read the code and the README run one after the other, also when one of them finds
something. So one run of `unit-tests` shows the mistakes in the names, the layout, the statements,
the spelling and the calls together, each with its rule. Nothing is compiled until they are gone.

Every job but the last step of `unit-tests` runs the tests in the library's folder.

### A script of the library

Some libraries have a check of their own, such as programs with a mistake that a tool has to find.
Its script stands in `.github/checks/`, and one command runs it on your machine and on GitHub:

```bash
.github/build.sh run .github/checks/planted_mistakes.sh
```

The script begins in the library's folder, and has what the shared jobs have. So it needs no lines
of its own to find the library, the compiler and the pins:

| Name | What it is |
|---|---|
| `COMPILER` | gcc, or the compiler in `CC` |
| `COMPILE_FLAGS`, `LINK_FLAGS` | the arrays with the flags of the unit tests, with the folders of the pins |
| `TEST_COMPILE_FLAGS`, `TEST_LINK_FLAGS` | what a program gets on top when it uses a pin that only the tests need |
| `PINS_PATH`, `TEST_PINS_PATH` | the folders of the pins, each with `include/` and `lib/` |
| `BUILD_PATH` | an empty folder in `build/`, for the files of the script |
| `fail "<what failed>"` | ends the job with the message. So does a last command that fails |

The library itself is in `bin/` after `.github/build.sh`. Run that one first when the script links
it.

### Move to a new version

Replace the commit in the two files in `.github/workflows/`, and the version beside it. `build.sh`
reads it there, and stops when the two name different commits. The one of a library from before
v2.1.0 names the commit too: copy the new [build.sh](example/.github/build.sh) in its place.

**From v2.4.0 to v2.5.0,** the `unit-tests` job looks for three things that
[a program has to know](#what-the-headers-and-the-readme-tell-a-program). The log names each place:

| What | Where |
|---|---|
| a word about threads in the comment with `@file` of the main header, or `HEADER_WITHOUT_THREADS` | `include/`, or `library.conf` |
| the whole name of each function | `README.md` |
| the `void *context` of a callback as its last parameter; a program sees this change, so the library gets a new main version | `include/` |

**From v2.3.1 to v2.4.0,** an [example of the README](#the-readmes-examples) has to say why it ends
with a failure. The log names each place that says nothing. An entry of
[coverage.txt](#the-coverage-githubcoveragetxt) whose line has changed is named by the `unit-tests`
job already.

**From v2.3.0 to v2.3.1,** nothing changes for a library. When its dependencies lie in a folder
outside of its own, as with `DEV_PREFIX`, the log of the `linters` job has no line "bad array
subscript" any more.

**From v2.2.0 to v2.3.0,** nothing changes that a program sees. The jobs find more, and the log
names each place:

| What | Where |
|---|---|
| [a link to a release](#libraries-it-needs-githubdepstxt) has the same version in its text and its address, and a library of `deps.txt` has the version that stands there | `README.md` |
| [a yes or no in a doc comment](#the-code-style) is "true" or "false", and no 1 or 0 | `include/`, `src/`, `tests/` and the examples of `README.md` |
| the type of a pointer to a function in its `@var` is the one of the field | `include/`, `src/` and `tests/` |
| [a name that asks for a yes or no](#what-the-linters-look-for) has no status as its answer: `question-enum` | `include/`, `src/` and `tests/` |

**From v2.1.0 to v2.2.0,** nothing changes that a program sees. The `linters` job finds more, and
the log names each place:

| What | Where |
|---|---|
| [a version for the name of the shared library](#the-name-of-the-shared-library), also in a library under another license | `CITATION.cff` |
| the names of the files that a release gets | `README.md` and the first part of `UPGRADING.md` |
| [nothing of `include/` is gone or changed](#what-a-new-version-promises) in a private library too, whose releases no job could read before | `CITATION.cff`, or `COMPATIBLE_CHANGES` in `library.conf` |

**From v2.0.0 to v2.1.0,** nothing changes that a program sees. The jobs find more, and the log
names each place:

| What | Where |
|---|---|
| [build.sh](example/.github/build.sh) is a new file, which reads the version from the workflow | `.github/` |
| the answer of a function of the library is looked at, and not thrown away with a `(void)`: `own-answer` | `include/`, `src/` and `tests/`, where a public function may be called so |
| the size of a block names the variable, as in `sizeof(*values)`, and no type: `size-of-type` | `include/` and `src/` |
| no `true` or `false` becomes a status: `enum-from-bool` | `include/`, `src/` and `tests/` |
| what `realloc()` gives goes into another variable first | `include/` and `src/` |
| [the risky functions](#the-risky-functions) are also those of POSIX and Linux, and those that start threads, with `THREAD_CALLS` for the reason | `library.conf` |
| [an `#include` without a use](#the-headers-that-a-file-includes), also when a field or a variable of the file has the same name as something in the header | `include/`, `src/` and `tests/` |
| [nothing of `include/` is gone or changed](#what-a-new-version-promises) in a version with the same main version | `CITATION.cff`, or `COMPATIBLE_CHANGES` in `library.conf` |

These are new, and a library without them changes nothing:

- **`.github/build.sh run <script>`:** [a check of the library itself](#a-script-of-the-library)
  gets the compiler, the flags and the pins from here
- **A list of arguments** [that can change places](#arguments-that-can-change-places), and of what
  is different for a program since the last release, at the end of the `linters` job
- **All mistakes at once:** the scripts of `unit-tests` run to the end, also when one finds
  something, and the failed checks of the tests stand above the log

**From v1.33.0 to v2.0.0,** a library gets a new main version itself, because most of these change
what its programs see. The log names each place:

| What | Where |
|---|---|
| a yes or no is a `bool` and stands alone, as in `if (is_open)`. A number and a pointer are compared | `include/`, `src/` and `tests/` |
| a function gives a `bool`, a count as a `size_t`, or an enum. What stays an `int` has its reason in `INT_RESULTS` or `INT_COUNTS` | `include/` and `library.conf` |
| no status becomes an `int` or a `bool`, and no number stands in the place of an enum | `include/`, `src/` and `tests/` |
| [the statuses](#the-statements) stand in a header of their own, and each begins with its `_OK = 0`, or has an entry in `STATUS_WITHOUT_OK` | `include/` |
| [a function that ends the life of an object](#a-function-that-ends-the-life-of-an-object) takes the address of the pointer | `include/`, and each call |
| [each public name](#the-names) has the prefix of the library, also a struct, an enum, a macro and a type | `include/` |
| `[static N]` only for a parameter of a function that gives nothing | `include/` and `src/` |
| no bold text and no backquotes in a comment | `include/`, `src/` and `tests/` |
| the installation steps download [`lib<name>.so.<main version>`](#the-name-of-the-shared-library), make the link to it, and name every header | `README.md` |
| the version of the next release, whose first number stands in the name of the shared library | `CITATION.cff` |
| versions that fit each other: what a pin needs is pinned with the same main version, and not with an older release | `deps.txt` |
| a function for `float` or `long double` in another header than the one for `double` is compared too. Its line names the header in which it stands | `types.txt` |

The job `linters` needs `clang-query` on your own machine too, from the package `clang-tools-21`.

These are new, and a library without them changes nothing:

- **A pin on the branch `next`** of another library, to prepare two
  [new main versions](#libraries-it-needs-githubdepstxt) together
- **`TEST_LIBRARY`:** [a second library](#a-second-library-for-tests) that only helps to test a
  program
- **`RULE_EXCEPTIONS`:** [a function that breaks a rule](#a-rule-that-is-broken-on-purpose) on
  purpose, in a header of its own
- **An installed library finds the ones it needs** in its own folder, so a program names only the
  library that it calls
- **`<NAME>_FOR_ANALYZER`:** the analyzer sees the functions behind every header of a library

**From v1.32.0 to v1.33.0,** nothing changes for a library that keeps its license. Under Apache-2.0,
each file starts with [the box of the license](#the-license), and the two lines at the end of its
first comment go.

**From v1.31.0 to v1.32.0,** nothing changes for a library that keeps its license. One that moves to
Apache-2.0 needs [these files and lines](#the-license) in the same pull request, and the log names
each one that is missing. From then on, the version stands in `CITATION.cff` too, and the pull
request that raises it in the README raises it there.

**From v1.28.0 to v1.29.0,** each example of the README has to print
[what the README shows](#the-readmes-examples). The log names each one that doesn't:

| What | Where |
|---|---|
| the output of an example, behind it | `README.md` |
| `SPECIAL_EXAMPLES`, for an example that reads a file, or whose output changes. With its file, it leaves `FAILING_EXAMPLES`, unless the README shows the error | `library.conf` |

The job `sanitizers` needs `clang` on your own machine too. GitHub's has it.

**From v1.27.0 to v1.28.0,** the parts of a doc comment stand apart: an empty line of the comment
above the first `@param`, above `@return` and above `@var`. The log names each place.

A library that has a function for `double`, `float` and `long double` lists
[what differs on purpose](#the-functions-for-three-types-githubtypestxt) in `.github/types.txt`. The
log names each place, with both texts for the line in the list.

It also takes the step that fetches the shared scripts as it stands in
[the example](example/.github/build.sh). The old one went on when it could not make a folder for
them, and then checked them out into the repository around it, which is the library's own.

The comments need two more changes, and the log names each place:

| What | Where |
|---|---|
| at most 100 characters in [a line of a comment](#the-code-style) | the files in `include/`, `src/` and `tests/`, and `README.md` |
| each `@param` and the `@return`, when the comment of [an example](#the-readmes-examples) has one of them | `README.md` |

**From v1.26.0 to v1.27.0,** a library needs these changes in the same pull request. The log names
each place:

| What | Where |
|---|---|
| the layout, the statements and the forms of the code also in [the examples](#the-readmes-examples), without doc comments | `README.md` |
| the headers that each example uses, in their order | `README.md` |
| the name of each field where an example gives a struct its values | `README.md` |
| the language of each block, behind its ` ``` `; an output is `text` | `README.md` |
| `THREADS="yes"`, when a file includes `<threads.h>`, or calls `unit_test_run_threads()` or `parallel_run()`: then the job `thread-sanitizer` runs | `library.conf` |

**From v1.25.0 to v1.26.0,** a library needs these changes in the same pull request. The log names
each place, and none of them changes the compiled code:

| What | Where |
|---|---|
| one space in front of a note behind the code, an empty line under the block that says what a file is, and none at the end of the file | the files in `include/`, `src/` and `tests/` |
| [parentheses](#the-code-style) around a comparison beside an `=` and around the condition of a `?:`, and none around the whole value of a `return` | the same files |
| a comma at the end of the last line of a list, and `0.5F` with a capital | the same files |

**From v1.24.0 to v1.25.0,** it needs these, which change no compiled code either:

| What | Where |
|---|---|
| the [empty lines](#the-code-style): above a comment that starts a new step, and above the first field of a struct; brackets behind each `sizeof` | the files in `include/`, `src/` and `tests/` |
| "zero byte" for the byte at the end of a text, and none of its other names | every C file and `README.md` |
| the standard header of [each name that a file uses](#the-headers-that-a-file-includes) | the files in `include/`, `src/` and `tests/` |

**From v1.23.0 to v1.24.0,** it needs this one:

| What | Where |
|---|---|
| the lines `#include` in [their order](#the-headers-that-a-file-includes): the system, other libraries, this library; the log names each line that stands too far down | the files in `include/`, `src/` and `tests/` |

**From v1.22.0 to v1.23.0,** it needs these:

| What | Where |
|---|---|
| the name of each field where a struct gets its values; the log names each place | the files in `include/` and `src/` |
| the American spelling, such as `color` and `initialize`; the log names each place with the word to write | every C file and `README.md` |

**From v1.21.0 to v1.22.0,** it needs this one:

| What | Where |
|---|---|
| no prefix of the library in the name of a `static` function; the log names each one | the `.c` files in `src/` and `tests/` |

**From v1.20.0 to v1.21.0,** it needs these:

| What | Where |
|---|---|
| the sentence about the two steps that build the library, as [above](#how-the-library-is-built) | `README.md` |
| no line `#include` that the file [doesn't need](#the-headers-that-a-file-includes), and none that stands too far down; the log names each one | `src/`, `tests/`, `include/` |

**From v1.19.0 to v1.20.0,** it needs this one:

| What | Where |
|---|---|
| the longer pauses: `FETCH_PAUSES` and its loop, as in [the example](example/.github/build.sh) | `.github/build.sh` |

**From v1.18.0 to v1.19.0,** it needs these:

| What | Where |
|---|---|
| `static`, or `_internal_` in the name, for each function and each variable that the shared library shows and no public header declares | `src/` |
| the versions of `deps.txt` for the libraries that a program needs too | `README.md` |
| in a library without `src/`, no names with `_internal_` in `ALLOWED_NAMES`: they are allowed now | `library.conf` |
| in a test that reads `UNDER_VALGRIND`, which nobody sets any more: the question about the digits of a `long double` that stands above | `tests/` |

**From v1.17.0 to v1.18.0,** it needs these. The log names each place, and most of them change
nothing in the compiled code:

| What | Where |
|---|---|
| the `*` of a result at its type, and `const` for a pointer whose target is only read | `src/`, `include/` and `tests/` |
| the new names: `_function` for the type of a function, `_internal_` for what the files of `src/` share | a public type changes for the user too, so the library gets a new major version |
| a loop with its condition in the head, a `bool` for each yes or no, a comparison for each number and each pointer, 36 digits for a `long double` | `src/`, `include/` and `tests/` |
| the reason beside a `(void)`, and `const` for what a yes-or-no function gets | `src/` and `include/` |
| six parameters at most, where it was nine, and no prototype of a `static` function | `src/`, `include/` and `tests/` |
| the section `## How it is built`, lines of 100 characters, and commands that link each example | `README.md` |
| tests that run in an empty folder and twice at the same time, with a line of its own for each check | `tests/`, or `REPEATED_TEST_LINES` for the lines |
| a copy that asks for its length first, where gcc reports a `snprintf()` that cuts | `src/` and `tests/`, see below |

**gcc looks into more functions now,** because a program can't replace them any more. So a library
can get a warning that it didn't have before, such as `-Werror=format-truncation` for a `snprintf()`
into a text that has no room left. Don't cast the result away. Take the smaller one of the length
and the room, and copy that many bytes with `memcpy()`: then a reader sees where the text is cut.

## The newest releases together

A library is tested with the releases that its `deps.txt` names. A program often takes later ones,
because two libraries need a third one and the newer of its two releases has to do for both. Each
night, the workflow [Nightly](.github/workflows/nightly.yml) looks whether that works:
[family.sh](scripts/family.sh) takes each library of [libraries.txt](.github/libraries.txt) at its
newest release, raises its pins to the newest releases of the same main version, and runs its tests.

```text
- libword v2.3.0: passes, also with libnum v2.1.0.
- libtext v1.4.0: FAILS with libword v2.3.0, and passes with v2.1.0.
- libpage v3.0.0: passes. It can take a new main version: libword v3.0.0.
```

A line that fails names the pin that doesn't fit. Then libword broke the promise of its main
version, and its next release repairs that. The third line is no failure: libpage takes libword 3
with a version of its own.

On your own machine, name the libraries that you want to look at:

```bash
scripts/family.sh .github/libraries.txt libjson libcsv
```

GitHub turns a nightly workflow off when nothing happened in the repository for 60 days. Its page
under "Actions" has the button that turns it on again.

## What the checks find

The self-test holds 284 small files with one mistake in each, such as a block that is freed twice or
a name in capitals. The checks find 251 of 284 planted mistakes. Found means that a message is about
this mistake. [`mistakes.txt`](tests/data/mistakes/mistakes.txt) names the check for each of them,
and for each of the others the reason why no check sees it. So a library that passes still needs a
reader.

## Contributing

Bug reports and pull requests are welcome.

1. Fork the repository, and create a branch for your change.
2. Make the change with a case for it in `tests/self-test.sh`, and run `.github/build.sh`.
3. Open a pull request that says what you changed and why.

What you send in comes under Apache-2.0 too, as section 5 of the license says.

`.github/build.sh` runs the self-test: it plants one fault at a time in a copy of the example
and checks that the right jobs fail. `tests/mistakes.sh messages` prints everything that is said
about these mistakes. To try a change on a library before it is released:

```bash
C_LIBRARY_CI_PATH=/path/to/c-library-ci .github/build.sh
```

## License

[Apache License 2.0](LICENSE), from v1.32.0 on. You may use, change and pass on these scripts, also
in a project that is closed or sold. The license, the copyright lines and [NOTICE](NOTICE) have to
stay with them, and a file that you change has to say so. The versions before stay under the GNU
General Public License v3.0.

To credit the scripts, name them with their author and their address:

> c-library-ci by Adrián Morelos,
> https://github.com/adrian-tech-enthusiast/c-library-ci

[CITATION.cff](CITATION.cff) has the same for a program that writes a list of references.
