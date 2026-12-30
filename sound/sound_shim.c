// Sound devices and recordings through miniaudio. The system calls `on_heard` and `on_play` on its
// own real-time thread, where waiting even a moment is heard as a gap: they only copy samples to or
// from a ring buffer and never lock, allocate or call Blood.

#include <stdatomic.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Private to this file, so another library with its own miniaudio can be in the same program.
#define MA_API static
#define MA_ENABLE_ONLY_SPECIFIC_BACKENDS
#define MA_ENABLE_COREAUDIO
#define MA_ENABLE_WASAPI
#define MA_ENABLE_PULSEAUDIO
#define MA_ENABLE_ALSA
#define MA_ENABLE_NULL
#define MA_NO_ENCODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
#ifdef __APPLE__
#define MA_NO_RUNTIME_LINKING // a signed app may not be allowed to load libraries by name
#endif
#define MINIAUDIO_IMPLEMENTATION
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunused-function"
#include "miniaudio.h"
#pragma clang diagnostic pop

#ifdef _WIN32
#include <windows.h>
#endif

// The sound systems of this computer, the best first.
#if defined(_WIN32)
static const ma_backend SYSTEMS[] = {ma_backend_wasapi};
#elif defined(__APPLE__)
static const ma_backend SYSTEMS[] = {ma_backend_coreaudio};
#else
// PipeWire, which most have by now, answers as PulseAudio.
static const ma_backend SYSTEMS[] = {ma_backend_pulseaudio, ma_backend_alsa};
#endif
static const ma_backend NO_SYSTEM = ma_backend_null;

enum { HEARD_RATE = 16000, PLAYED_RATE = 24000 };
// Long enough for the reader to load a model again without losing a word.
enum { HEARD_ROOM = 30 * HEARD_RATE };
// Far more than the 20 seconds after which a phrase is skipped.
enum { PLAYED_ROOM = 120 * PLAYED_RATE };
// A device that has stopped without saying so is noticed after this long.
enum { SILENT_TOO_LONG_MS = 3000 };
// Steep enough that hiss above 8 kHz does not turn into sound below it.
enum { FILTER_ORDER = 8 };

// How a device is opened. Tests never touch a real one: PRETEND is miniaudio's null device, which
// runs in real time, and BY_HAND is the same but never started, so the test makes every call.
enum { REAL, PRETEND, BY_HAND };

// What a microphone and a loudspeaker share.
typedef struct {
    ma_device device;
    ma_pcm_rb ring;
    ma_timer clock;
    _Atomic uint32_t last_call_ms;
    atomic_bool stopped;
} Line;

typedef struct {
    Line line;
    ma_linear_resampler to_heard_rate;
    uint32_t channel;             // from 0
    atomic_flag moving_oldest;    // held by whoever is moving the oldest end of the ring
} Microphone;

typedef struct {
    Line line;
    atomic_bool muted;
    float loudness;               // 0 to 1, moving towards muted or not
} Loudspeaker;

static void explain(char *error, size_t size, const char *reason) {
    snprintf(error, size, "%s", reason);
}

static uint32_t now_ms(Line *l) {
    return (uint32_t)(ma_timer_get_time_in_seconds(&l->clock) * 1000.0);
}

static void on_notice(const ma_device_notification *notice) {
    Line *l = notice->pDevice->pUserData;
    // miniaudio follows the system default to another device by itself. That suits a loudspeaker,
    // but another microphone has other channels and must be opened again.
    if (notice->type == ma_device_notification_type_stopped ||
        (notice->type == ma_device_notification_type_rerouted &&
         notice->pDevice->type == ma_device_type_capture)) {
        atomic_store(&l->stopped, true);
    }
}

static bool open_line(Line *l, uint32_t how, ma_device_config config, const char *id,
                      uint32_t room, char *error, size_t error_size) {
    if (ma_pcm_rb_init(ma_format_f32, 1, room, NULL, NULL, &l->ring) != MA_SUCCESS) {
        explain(error, error_size, "There is not enough memory.");
        return false;
    }
    ma_timer_init(&l->clock);

    ma_device_id device_id;
    memset(&device_id, 0, sizeof device_id);
    if (*id) {
#ifdef _WIN32
        MultiByteToWideChar(CP_UTF8, 0, id, -1, device_id.wasapi, ma_countof(device_id.wasapi));
#else
        // Everywhere but on Windows an ID is text, whichever system it is from.
        snprintf(device_id.custom.s, sizeof device_id.custom.s, "%s", id);
#endif
        config.capture.pDeviceID = config.playback.pDeviceID = &device_id;
    }
    config.periodSizeInMilliseconds = 20;
    config.noFixedSizedCallback = MA_TRUE;
    config.resampling.linear.lpfOrder = FILTER_ORDER;
    config.notificationCallback = on_notice;
    config.pUserData = l;

    bool real = how == REAL;
    ma_result result = ma_device_init_ex(real ? SYSTEMS : &NO_SYSTEM, real ? ma_countof(SYSTEMS) : 1, NULL, &config, &l->device);
    if (result == MA_SUCCESS) return true;

    ma_pcm_rb_uninit(&l->ring);
    bool gone = result == MA_NO_DEVICE || result == MA_DOES_NOT_EXIST;
#ifdef _WIN32
    // What Windows says to an ID it does not know, and to a device that was just unplugged.
    gone = gone || (*id && (result == MA_INVALID_ARGS || result == MA_UNAVAILABLE));
#endif
    if (gone) {
        explain(error, error_size, "The sound device is not connected.");
#ifdef _WIN32
    } else if (result == MA_ACCESS_DENIED && config.deviceType == ma_device_type_capture) {
        explain(error, error_size, "The microphone is not allowed. Open Settings, Privacy & security, Microphone, and let desktop apps use it.");
#endif
    } else {
        snprintf(error, error_size, "The sound device did not open: %s.", ma_result_description(result));
    }
    return false;
}

static bool start_line(Line *l, uint32_t how, char *error, size_t error_size) {
    if (how == BY_HAND) return true;
    ma_result result = ma_device_start(&l->device);
    if (result == MA_SUCCESS) {
        // Opening may take seconds, as with Bluetooth, and is not the silence of a lost device.
        atomic_store(&l->last_call_ms, now_ms(l));
        return true;
    }
    snprintf(error, error_size, "The sound device did not start: %s.", ma_result_description(result));
    return false;
}

static void close_line(Line *l) {
    ma_device_uninit(&l->device);
    ma_pcm_rb_uninit(&l->ring);
}

bool sound_lost(void *line) {
    Line *l = line;
    // Read before the clock, or a call in between would look like one from the future.
    uint32_t last = atomic_load(&l->last_call_ms);
    return atomic_load(&l->stopped) || now_ms(l) - last > SILENT_TOO_LONG_MS;
}

// Samples in the ring: arrived and not read, or given and not played.
uint64_t sound_waiting(void *line) {
    return ma_pcm_rb_available_read(&((Line *)line)->ring);
}

// Leaves the rest of `out` alone when the ring runs empty.
static void take(ma_pcm_rb *ring, float *out, uint32_t n) {
    uint32_t taken = 0;
    while (taken < n) {
        uint32_t part = n - taken;
        void *from;
        if (ma_pcm_rb_acquire_read(ring, &part, &from) != MA_SUCCESS || part == 0) break;
        memcpy(out + taken, from, part * sizeof *out);
        ma_pcm_rb_commit_read(ring, part);
        taken += part;
    }
}

// Leaves out what does not fit.
static void put(ma_pcm_rb *ring, const float *in, uint32_t n) {
    uint32_t written = 0;
    while (written < n) {
        uint32_t part = n - written;
        void *to;
        if (ma_pcm_rb_acquire_write(ring, &part, &to) != MA_SUCCESS || part == 0) break;
        memcpy(to, in + written, part * sizeof *in);
        ma_pcm_rb_commit_write(ring, part);
        written += part;
    }
}

// --- Microphone

// The newest words matter most, so a full ring loses its oldest samples. If the reader is emptying
// it at this very moment, the few new samples that do not fit are lost instead: never wait here.
static void keep(Microphone *m, const float *heard, uint32_t n) {
    ma_pcm_rb *ring = &m->line.ring;
    uint32_t room = ma_pcm_rb_available_write(ring);
    if (n > room && !atomic_flag_test_and_set_explicit(&m->moving_oldest, memory_order_acquire)) {
        ma_pcm_rb_seek_read(ring, n - room);
        atomic_flag_clear_explicit(&m->moving_oldest, memory_order_release);
    }
    put(ring, heard, n);
}

static void on_heard(ma_device *device, void *unused, const void *input, ma_uint32 frames) {
    (void)unused;
    Microphone *m = device->pUserData;
    const float *in = input;
    uint32_t channels = device->capture.channels;
    atomic_store(&m->line.last_call_ms, now_ms(&m->line));
    while (frames > 0) {
        float one[512], heard[512];
        uint32_t n = ma_min(frames, 512);
        for (uint32_t i = 0; i < n; i++) one[i] = in[i * channels + m->channel];
        for (uint32_t used = 0; used < n;) {
            ma_uint64 taken = n - used, made = 512;
            ma_linear_resampler_process_pcm_frames(&m->to_heard_rate, one + used, &taken, heard, &made);
            keep(m, heard, (uint32_t)made);
            used += (uint32_t)taken;
        }
        in += n * channels;
        frames -= n;
    }
}

void sound_microphone_close(void *handle) {
    Microphone *m = handle;
    close_line(&m->line);
    ma_linear_resampler_uninit(&m->to_heard_rate, NULL);
    free(m);
}

// `channel` counts from 1. `channels` and `rate` describe a pretend device; a real one has its own.
void *sound_microphone_open(uint32_t how, const char *id, uint64_t channel, uint32_t channels,
                            uint32_t rate, char *error, size_t error_size) {
    Microphone *m = calloc(1, sizeof *m);
    if (!m) {
        explain(error, error_size, "There is not enough memory.");
        return NULL;
    }
    ma_device_config config = ma_device_config_init(ma_device_type_capture);
    config.capture.format = ma_format_f32;
    config.capture.channels = channels;
    config.sampleRate = rate;
    config.dataCallback = on_heard;
    if (!open_line(&m->line, how, config, id, HEARD_ROOM, error, error_size)) {
        free(m);
        return NULL;
    }

    uint32_t device_channels = m->line.device.capture.channels;
    uint32_t device_rate = m->line.device.sampleRate;
    ma_linear_resampler_config resampler =
        ma_linear_resampler_config_init(ma_format_f32, 1, device_rate, HEARD_RATE);
    // At equal rates the filter would sit exactly at its limit, where it is unstable.
    resampler.lpfOrder = device_rate == HEARD_RATE ? 0 : FILTER_ORDER;
    if (ma_linear_resampler_init(&resampler, NULL, &m->to_heard_rate) != MA_SUCCESS) {
        explain(error, error_size, "There is not enough memory.");
        close_line(&m->line);
        free(m);
        return NULL;
    }
    if (channel < 1 || channel > device_channels) {
        snprintf(error, error_size, "Channel %llu was chosen, but this device has %u.",
                 (unsigned long long)channel, device_channels);
        sound_microphone_close(m);
        return NULL;
    }
    m->channel = (uint32_t)channel - 1;
    if (!start_line(&m->line, how, error, error_size)) {
        sound_microphone_close(m);
        return NULL;
    }
    return m;
}

// `n` is at most sound_waiting: only this call makes that smaller.
void sound_microphone_read(void *handle, float *out, size_t n) {
    Microphone *m = handle;
    // The other side holds this only while it moves one number.
    while (atomic_flag_test_and_set_explicit(&m->moving_oldest, memory_order_acquire)) {}
    take(&m->line.ring, out, (uint32_t)n);
    atomic_flag_clear_explicit(&m->moving_oldest, memory_order_release);
}

// --- Loudspeaker

static void on_play(ma_device *device, void *output, const void *unused, ma_uint32 frames) {
    (void)unused;
    Loudspeaker *s = device->pUserData;
    float *out = output; // miniaudio has filled it with silence
    atomic_store(&s->line.last_call_ms, now_ms(&s->line));
    take(&s->line.ring, out, frames);
    // Going from full to silent in one step would click, so it takes 20 ms.
    const float step = 1.0f / (0.02f * PLAYED_RATE);
    float goal = atomic_load(&s->muted) ? 0.0f : 1.0f;
    for (uint32_t i = 0; i < frames; i++) {
        s->loudness += ma_clamp(goal - s->loudness, -step, step);
        out[i] *= s->loudness;
    }
}

void sound_loudspeaker_close(void *handle) {
    Loudspeaker *s = handle;
    if (sound_waiting(s) > 0 && !sound_lost(s) && ma_device_is_started(&s->line.device)) {
        atomic_store(&s->muted, true);
        ma_sleep(80); // the fade, and what the device already holds
    }
    close_line(&s->line);
    free(s);
}

void *sound_loudspeaker_open(uint32_t how, const char *id, char *error, size_t error_size) {
    Loudspeaker *s = calloc(1, sizeof *s);
    if (!s) {
        explain(error, error_size, "There is not enough memory.");
        return NULL;
    }
    s->loudness = 1.0f;
    ma_device_config config = ma_device_config_init(ma_device_type_playback);
    config.playback.format = ma_format_f32;
    config.playback.channels = 1; // miniaudio copies one channel to every channel of the device
    config.sampleRate = PLAYED_RATE;
    config.dataCallback = on_play;
    if (!open_line(&s->line, how, config, id, PLAYED_ROOM, error, error_size)) {
        free(s);
        return NULL;
    }
    if (!start_line(&s->line, how, error, error_size)) {
        sound_loudspeaker_close(s);
        return NULL;
    }
    return s;
}

// All of it or nothing: half a phrase is worse than none.
bool sound_loudspeaker_play(void *handle, const float *samples, size_t n) {
    ma_pcm_rb *ring = &((Loudspeaker *)handle)->line.ring;
    if (n > ma_pcm_rb_available_write(ring)) return false;
    put(ring, samples, (uint32_t)n);
    return true;
}

void sound_loudspeaker_mute(void *handle, bool muted) {
    atomic_store(&((Loudspeaker *)handle)->muted, muted);
}

// --- For tests: what the system would do with a BY_HAND device

void sound_test_hear(void *microphone, const float *interleaved, size_t n) {
    ma_device *device = &((Line *)microphone)->device;
    on_heard(device, NULL, interleaved, (uint32_t)(n / device->capture.channels));
}

void sound_test_play(void *loudspeaker, float *silence, size_t n) {
    on_play(&((Line *)loudspeaker)->device, silence, NULL, (uint32_t)n);
}

// --- Devices

typedef struct {
    ma_context context;
    ma_device_info *devices; // belongs to the context
    ma_uint32 count, next;
    ma_device_type type;
} List;

void sound_list_close(void *handle) {
    List *l = handle;
    ma_context_uninit(&l->context);
    free(l);
}

void *sound_list_open(bool inputs) {
    List *l = calloc(1, sizeof *l);
    if (!l) return NULL;
    l->type = inputs ? ma_device_type_capture : ma_device_type_playback;
    if (ma_context_init(SYSTEMS, ma_countof(SYSTEMS), NULL, &l->context) != MA_SUCCESS) {
        free(l);
        return NULL;
    }
    ma_result result = inputs
        ? ma_context_get_devices(&l->context, NULL, NULL, &l->devices, &l->count)
        : ma_context_get_devices(&l->context, &l->devices, &l->count, NULL, NULL);
    if (result != MA_SUCCESS) l->count = 0;
    return l;
}

// Skips a device that vanishes while it is being asked.
bool sound_list_next(void *handle, char *id, size_t id_size, char *name, size_t name_size,
                     uint32_t *channels, bool *is_default) {
    List *l = handle;
    while (l->next < l->count) {
        const ma_device_id *wanted = &l->devices[l->next++].id;
        ma_device_info info;
        if (ma_context_get_device_info(&l->context, l->type, wanted, &info) != MA_SUCCESS) continue;
#ifdef _WIN32
        WideCharToMultiByte(CP_UTF8, 0, info.id.wasapi, -1, id, (int)id_size, NULL, NULL);
#else
        snprintf(id, id_size, "%s", info.id.custom.s);
#endif
        snprintf(name, name_size, "%s", info.name);
        *channels = 0;
        for (uint32_t i = 0; i < info.nativeDataFormatCount; i++) {
            *channels = ma_max(*channels, info.nativeDataFormats[i].channels);
        }
        *is_default = info.isDefault;
        return true;
    }
    return false;
}

// --- Recordings

#ifdef _WIN32
#define OPEN_FILE ma_vfs_or_default_open_w
#define OPEN_DECODER ma_decoder_init_file_w
#else
#define OPEN_FILE ma_vfs_or_default_open
#define OPEN_DECODER ma_decoder_init_file
#endif

// Goes by the first bytes. miniaudio's own guess searches the whole file for something like an
// MP3, and plays noise when it finds it in a video.
static ma_encoding_format format_of(const uint8_t *b) {
    if (!memcmp(b, "RIFF", 4) || !memcmp(b, "RF64", 4)) return ma_encoding_format_wav;
    if (!memcmp(b, "fLaC", 4)) return ma_encoding_format_flac;
    if (!memcmp(b, "ID3", 3) || (b[0] == 0xFF && (b[1] & 0xE6) == 0xE2)) return ma_encoding_format_mp3;
    return ma_encoding_format_unknown;
}

void *sound_recording_open(const char *utf8_path, char *error, size_t error_size) {
#ifdef _WIN32
    wchar_t path[1024] = {0};
    MultiByteToWideChar(CP_UTF8, 0, utf8_path, -1, path, ma_countof(path));
#else
    const char *path = utf8_path;
#endif
    ma_vfs_file file;
    uint8_t first[4] = {0};
    ma_result result = OPEN_FILE(NULL, path, MA_OPEN_MODE_READ, &file);
    if (result != MA_SUCCESS) {
        explain(error, error_size, result == MA_DOES_NOT_EXIST ? "The recording was not found."
                                                               : "The recording cannot be opened.");
        return NULL;
    }
    ma_vfs_or_default_read(NULL, file, first, sizeof first, NULL);
    ma_vfs_or_default_close(NULL, file);

    ma_decoder_config config = ma_decoder_config_init(ma_format_f32, 1, HEARD_RATE);
    config.resampling.linear.lpfOrder = FILTER_ORDER;
    config.encodingFormat = format_of(first);
    if (config.encodingFormat == ma_encoding_format_unknown) {
        explain(error, error_size, "This is not a WAV, MP3 or FLAC recording. Save the sound as one of those first.");
        return NULL;
    }
    ma_decoder *decoder = calloc(1, sizeof *decoder);
    if (!decoder || OPEN_DECODER(path, &config, decoder) != MA_SUCCESS) {
        explain(error, error_size, "The recording is damaged or of a kind that cannot be read.");
        free(decoder);
        return NULL;
    }
    return decoder;
}

// Returns 0 at the end.
uint64_t sound_recording_read(void *decoder, float *out, size_t n) {
    ma_uint64 made = 0;
    ma_decoder_read_pcm_frames(decoder, out, n, &made);
    return made;
}

void sound_recording_close(void *decoder) {
    ma_decoder_uninit(decoder);
    free(decoder);
}

#ifndef __APPLE__
int32_t sound_microphone_access(void) { return 3; }
void sound_ask_for_microphone(void) {}
#endif
