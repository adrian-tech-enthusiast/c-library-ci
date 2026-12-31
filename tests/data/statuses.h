#ifndef EXAMPLE_STATUS_CODES_H
#define EXAMPLE_STATUS_CODES_H

/**
 * What a function of the example can answer.
 */
enum example_status {

  /**
   * It worked.
   */
  EXAMPLE_OK = 0,

  /**
   * The call is wrong.
   */
  EXAMPLE_BAD_ARGUMENT = 1,
};

/**
 * What a search can answer. Both are good answers.
 */
enum example_find_status {

  /**
   * There is none.
   */
  EXAMPLE_NOT_FOUND = 0,

  /**
   * There is one.
   */
  EXAMPLE_FOUND = 1,
};

/**
 * No status, because of its name: it may stand in every header, and start with any value. It
 * holds what enum example_gone_status had.
 */
enum example_status_kind {

  /**
   * The first kind.
   */
  EXAMPLE_FIRST_KIND = 1,
};

#endif // EXAMPLE_STATUS_CODES_H
