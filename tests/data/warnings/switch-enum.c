enum color { COLOR_RED, COLOR_GREEN };

/**
 * Forget the green one: "default" hides it from the usual warning.
 */
int color_number(enum color color);
int color_number(enum color color) {
  switch (color) {
    case COLOR_RED:
      return 1;
    default:
      return 0;
  }
}
