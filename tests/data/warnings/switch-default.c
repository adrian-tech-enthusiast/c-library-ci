/**
 * Say nothing about a third kind.
 */
int kind_number(int kind);
int kind_number(int kind) {
  int number = 0;
  switch (kind) {
    case 1:
      number = 5;
      break;
    case 2:
      number = 7;
      break;
  }
  return number;
}
