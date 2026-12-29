// The few transcribe.cpp calls Slovo needs, behind one opaque handle.
// Every failure leaves a NUL-terminated message in the caller's error buffer.
#include "transcribe.h"
#include "transcribe/vad.h"

#include <limits.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
    struct transcribe_model *vad_model;
    struct transcribe_vad_session *vad;
    struct transcribe_session *speech; // owns its model
    // The last phrase: its words with one space between them, and when each began and ended.
    char text[16384];
    size_t text_len;
    int64_t times[2 * 1024];
    size_t words;
} Listener;

// The engine logs every Metal kernel it compiles; only problems are worth showing.
static void log_problems(transcribe_log_level level, const char *msg, void *userdata) {
    (void)userdata;
    if (level == TRANSCRIBE_LOG_LEVEL_WARN || level == TRANSCRIBE_LOG_LEVEL_ERROR) {
        fputs(msg, stderr);
    }
}

void speech_close(Listener *l) {
    transcribe_vad_session_free(l->vad);
    transcribe_model_free(l->vad_model);
    transcribe_session_free(l->speech);
    free(l);
}

Listener *speech_open(const char *vad_path, const char *speech_path, char *err, size_t err_cap) {
    transcribe_log_set(log_problems, NULL);
    Listener *l = calloc(1, sizeof *l);
    if (!l) {
        snprintf(err, err_cap, "out of memory");
        return NULL;
    }
    const char *path = vad_path;
    transcribe_status st = transcribe_model_load_file(vad_path, NULL, &l->vad_model);
    if (st == TRANSCRIBE_OK) {
        st = transcribe_vad_session_init(l->vad_model, NULL, &l->vad);
    }
    if (st == TRANSCRIBE_OK) {
        path = speech_path;
        st = transcribe_open(speech_path, NULL, NULL, &l->speech);
    }
    if (st == TRANSCRIBE_OK) {
        // The first run after an update builds GPU programs for about two seconds.
        // Spend that here on a second of silence, not on the first live phrase.
        static const float silence[16000];
        st = transcribe_run(l->speech, silence, 16000, NULL);
    }
    if (st != TRANSCRIBE_OK) {
        snprintf(err, err_cap, "%s: %s", transcribe_status_string(st), path);
        speech_close(l);
        return NULL;
    }
    return l;
}

// Returns how many probabilities were written to out, or -1.
int64_t speech_voice(Listener *l, const float *pcm, size_t n, float *out, size_t out_cap, char *err, size_t err_cap) {
    if (n > INT_MAX) {
        snprintf(err, err_cap, "too many samples");
        return -1;
    }
    transcribe_status st = transcribe_vad_stream_feed(l->vad, pcm, (int)n);
    struct transcribe_vad_result result;
    transcribe_vad_result_init(&result);
    if (st == TRANSCRIBE_OK) {
        st = transcribe_vad_get_result(l->vad, &result);
    }
    if (st != TRANSCRIBE_OK) {
        snprintf(err, err_cap, "voice detection: %s", transcribe_status_string(st));
        return -1;
    }
    size_t count = (size_t)result.n_probs;
    if (count > out_cap) {
        snprintf(err, err_cap, "voice detection: more probabilities than expected");
        return -1;
    }
    if (count > 0) {
        memcpy(out, transcribe_vad_probs(l->vad), count * sizeof(float));
    }
    return (int64_t)count;
}

// Builds words from tokens: this model gives times only for those. A token that begins a word
// starts with a space or with the "\u2581" that stands for one.
static bool collect_words(Listener *l) {
    bool new_word = true;
    l->text_len = 0;
    l->words = 0;
    int count = transcribe_n_tokens(l->speech);
    for (int i = 0; i < count; i++) {
        struct transcribe_token token;
        transcribe_token_init(&token);
        if (transcribe_get_token(l->speech, i, &token) != TRANSCRIBE_OK || !token.text) {
            return false;
        }
        const char *part = token.text;
        if (*part == ' ') {
            new_word = true;
            part += 1;
        } else if (strncmp(part, "\xe2\x96\x81", 3) == 0) {
            new_word = true;
            part += 3;
        }
        size_t len = strlen(part);
        if (len == 0) {
            continue;
        }
        if (l->text_len + len + 1 > sizeof l->text || (new_word && l->words == sizeof l->times / sizeof *l->times / 2)) {
            return false;
        }
        if (new_word) {
            if (l->words > 0) {
                l->text[l->text_len++] = ' ';
            }
            l->times[2 * l->words] = token.t0_ms;
            l->times[2 * l->words + 1] = token.t1_ms;
            l->words += 1;
            new_word = false;
        } else if (!strchr(".,?!:;\"", *part)) {
            // A mark is recognized somewhere in the silence after the word, so it does not count.
            l->times[2 * l->words - 1] = token.t1_ms;
        }
        memcpy(l->text + l->text_len, part, len);
        l->text_len += len;
    }
    return true;
}

// Returns the length in bytes of the text that speech_words will copy, or -1.
int64_t speech_transcribe(Listener *l, const float *pcm, size_t n, char *err, size_t err_cap) {
    if (n > INT_MAX) {
        snprintf(err, err_cap, "too many samples");
        return -1;
    }
    transcribe_status st = transcribe_run(l->speech, pcm, (int)n, NULL);
    if (st != TRANSCRIBE_OK) {
        snprintf(err, err_cap, "recognition: %s", transcribe_status_string(st));
        return -1;
    }
    if (!collect_words(l)) {
        snprintf(err, err_cap, "recognition: more words than expected");
        return -1;
    }
    return (int64_t)l->text_len;
}

// Copies the last text and two times per word, and returns the number of words.
int64_t speech_words(Listener *l, char *out, size_t cap, int64_t *times, size_t times_cap) {
    memcpy(out, l->text, cap < l->text_len ? cap : l->text_len);
    memcpy(times, l->times, sizeof *times * (times_cap < 2 * l->words ? times_cap : 2 * l->words));
    return (int64_t)l->words;
}
