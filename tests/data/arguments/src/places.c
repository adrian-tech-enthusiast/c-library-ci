/**
 * @file places.c
 * @brief The functions of places.h. The last two aren't public.
 */

#include "../include/places.h"

void places_join(const char *folder, const char *name) {
  (void)folder;
  (void)name;
}

void places_repeat(char letter, const char *text) {
  (void)letter;
  (void)text;
}

void places_cut(int from, size_t to) {
  (void)from;
  (void)to;
}

void places_copy_all(const double *values, double *copies_out, size_t count, size_t step) {
  copies_out[0] = values[count * step];
}

void places_shared(const char *text) {
  (void)text;
}

void shared(int first, int second) {
  (void)first;
  (void)second;
}

static void places_hidden(int first, int second) {
  (void)first;
  (void)second;
}

void (*hidden_function)(int first, int second) = places_hidden;
