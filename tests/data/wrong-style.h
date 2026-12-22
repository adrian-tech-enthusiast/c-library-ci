/** Holds one pair. */
#ifndef STYLE_H
#define STYLE_H

struct example_box {
  /**
   * The size of the box.
   *
   * @var int width.
   */
  int size;
};

/**
 * Open a box.
 *
 * @param struct example_box* box
 *   The box.
 * @param int count
 *   How many times.
 *
 * @return int
 *   The box.
 */
struct example_box *example_open(struct example_box *box, size_t count);

/**
 * Close a box.
 *
 * @return int
 *   Nothing.
 */
void example_close(struct example_box *box);

#endif /* STYLE_H */
