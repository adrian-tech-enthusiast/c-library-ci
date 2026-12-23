/**
 * Check that a number is written as in Spain and in Afghanistan.
 *
 * @return int
 *   The number of checks that failed.
 */
static int test_languages(void) {
  char text[20] = "";
  const char *language = setlocale(LC_ALL, "es_ES.utf8");
  (void)snprintf(text, sizeof(text), "%.1f", 1.5);
  bool has_comma = language != NULL && strcmp(text, "1,5") == 0;
  int failures = check("a comma in Spanish", has_comma);
  language = setlocale(LC_ALL, "ps_AF.utf8");
  (void)snprintf(text, sizeof(text), "%.1f", 1.5);
  bool has_long_sign = language != NULL && strlen(text) == 4;
  failures += check("a decimal sign of two bytes in Pashto", has_long_sign);
  setlocale(LC_ALL, "C");
  return failures;
}

