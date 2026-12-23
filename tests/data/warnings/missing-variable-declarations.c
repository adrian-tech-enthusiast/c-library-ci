/**
 * A variable that every program with this library can change.
 */
int call_count = 0;

/**
 * Count a call.
 */
int next_call(void);
int next_call(void) {
  call_count++;
  return call_count;
}
