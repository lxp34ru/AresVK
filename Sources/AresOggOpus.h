#ifndef ARES_OGG_OPUS_H
#define ARES_OGG_OPUS_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
// Narrow, complete, single-stream Ogg Opus structural validation, not decoding.
typedef bool (*AresOggReadAt)(void *,uint64_t,unsigned char *,size_t);
bool AresOggOpusAllowed(uint64_t size,AresOggReadAt readAt,void *context);
#endif
