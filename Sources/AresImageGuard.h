#ifndef ARES_IMAGE_GUARD_H
#define ARES_IMAGE_GUARD_H
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
// Validate the little-endian 64-bit Mach-O header and load commands only.
bool AresReadImageUUID(const uint8_t *bytes,size_t size,uint8_t out[16]);
#endif
