// Each function of the list, once. The file is read by calls.sh, and never compiled.
void call_them(void) {
  malloc(0);
  calloc(0);
  realloc(0);
  aligned_alloc(0);
  free(0);
  fopen(0);
  freopen(0);
  fclose(0);
  remove(0);
  rename(0);
  tmpfile(0);
  tmpnam(0);
  fread(0);
  fgets(0);
  fgetc(0);
  getc(0);
  getchar(0);
  ungetc(0);
  fwrite(0);
  fputs(0);
  fputc(0);
  putc(0);
  fseek(0);
  ftell(0);
  rewind(0);
  fgetpos(0);
  fsetpos(0);
  printf(0);
  fprintf(0);
  vprintf(0);
  vfprintf(0);
  puts(0);
  putchar(0);
  perror(0);
  strtod(0);
  strtof(0);
  strtold(0);
  strtol(0);
  strtoll(0);
  strtoul(0);
  strtoull(0);
  strtoimax(0);
  strtoumax(0);
  rand(0);
  srand(0);
  time(0);
  clock(0);
  localtime(0);
  gmtime(0);
  mktime(0);
  timespec_get(0);
  getenv(0);
  setlocale(0);
  gets(0);
  sprintf(0);
  vsprintf(0);
  gcvt(0);
  strcpy(0);
  strcat(0);
  strncpy(0);
  strncat(0);
  strtok(0);
  atoi(0);
  atol(0);
  atoll(0);
  atof(0);
  scanf(0);
  fscanf(0);
  sscanf(0);
  vscanf(0);
  vfscanf(0);
  vsscanf(0);
  asctime(0);
  ctime(0);
  system(0);
  setjmp(0);
  longjmp(0);
  strdup(0);
  strndup(0);
  random(0);
  srandom(0);
  access(0);
  signal(0);
  raise(0);
  alloca(0);
  exit(0);
  abort(0);
  _Exit(0);
  quick_exit(0);
  assert(0);
  _Static_assert(1, "passes");
  static_assert(1, "passes");
}

// Its name ends in _print, so it may write, and nothing else.
void numbers_print(void) {
  printf(0);
  fprintf(0);
  vprintf(0);
  vfprintf(0);
  puts(0);
  putchar(0);
  perror(0);
  fwrite(0);
  fputs(0);
  fputc(0);
  putc(0);
  fgets(0);
  free(0);
}

// The callback has parentheses of its own.
void rows_print(void (*callback)(int number), int count) {
  printf(0);
}

// It may end the program.
int main(void) {
  exit(1);
}

// None of these is a call of the list.
void free(void *block);
struct place {
  void (*remove)(int number);
};
void use_them(struct place *place, struct place other) {
  place->remove(1);
  other.remove(2);
  int size = 3 * (4 + 5);
  my_malloc("free(1)");
  // free(2);
}

// A comment before the parenthesis hides nothing.
void call_after_a_comment(void) {
  free /* the block */ (0);
}

// The functions for folders.
void call_for_folders(void) {
  mkdir(0);
  stat(0);
  opendir(0);
  readdir(0);
}
