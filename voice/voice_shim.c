// Collects Phonon's audio callbacks into one buffer, so Blood copies finished samples out and
// never hands a closure to C. Every failure leaves a plain NUL-terminated reason in `error`.

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ptts.h"

typedef struct {
    PttsHandle *phonon;
    float *samples;
    size_t len, capacity;
    bool out_of_memory;
} Speaker;

static void explain(char *error, size_t size, const char *reason) {
    snprintf(error, size, "%s", reason ? reason : "Phonon gave no reason");
}

static bool collect(const float *pcm, size_t n, void *user) {
    Speaker *s = user;
    if (s->len + n > s->capacity) {
        size_t capacity = (s->len + n) * 2;
        float *grown = realloc(s->samples, capacity * sizeof *grown);
        if (!grown) {
            s->out_of_memory = true;
            return false;
        }
        s->samples = grown;
        s->capacity = capacity;
    }
    memcpy(s->samples + s->len, pcm, n * sizeof *pcm);
    s->len += n;
    return true;
}

void sermon_voice_close(void *handle) {
    Speaker *s = handle;
    ptts_free(s->phonon);
    free(s->samples);
    free(s);
}

void *sermon_voice_open(const char *dir, const char *voice, char *error, size_t error_size) {
#ifdef __APPLE__
    uint32_t unit = PTTS_UNIT_ANE;
#else
    uint32_t unit = PTTS_UNIT_CPU;
#endif
    Speaker *s = calloc(1, sizeof *s);
    if (!s) {
        explain(error, error_size, "out of memory");
        return NULL;
    }
    s->phonon = ptts_new(dir, unit, "en");
    if (!s->phonon) {
        explain(error, error_size, ptts_last_error(NULL));
        free(s);
        return NULL;
    }
    if (!ptts_set_voice(s->phonon, voice)) {
        explain(error, error_size, ptts_last_error(s->phonon));
        sermon_voice_close(s);
        return NULL;
    }
    return s;
}

// Returns how many samples are ready for sermon_voice_take, or -1.
int64_t sermon_voice_speak(void *handle, const char *text, double *first_audio_ms, double *total_ms,
                           char *error, size_t error_size) {
    Speaker *s = handle;
    PttsResult result;
    s->len = 0;
    s->out_of_memory = false;
    if (!ptts_speak(s->phonon, text, collect, s, &result)) {
        explain(error, error_size, ptts_last_error(s->phonon));
        return -1;
    }
    if (s->out_of_memory) {
        explain(error, error_size, "out of memory");
        return -1;
    }
    *first_audio_ms = result.ttfa_ms;
    *total_ms = result.total_ms;
    return (int64_t)s->len;
}

void sermon_voice_take(void *handle, float *out, size_t n) {
    Speaker *s = handle;
    memcpy(out, s->samples, n * sizeof *out);
}
