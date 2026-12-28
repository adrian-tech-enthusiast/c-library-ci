/** {@inheritdoc} */
size_t count_bytes(const struct example *example) {
  size_t size = sizeof(int) + sizeof(size) + sizeof(*example) + sizeof("text");
  size += sizeof *example;
  size += sizeof size;
  return size + sizeof "sizeof size";
}
