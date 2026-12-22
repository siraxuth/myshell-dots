// Capture only the output monitor. Never fall back to the default microphone.
#include <pulse/simple.h>
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>
#include <math.h>
#include <string.h>
struct cava_plan;
#include <cava/cavacore.h>

enum { RATE = 48000, FRAME = 1600, BARS = 64 };

int main(int argc, char **argv) {
    const int test = argc == 2 && !strcmp(argv[1], "--stdin");
    const pa_sample_spec spec = {PA_SAMPLE_S16NE, RATE, 1};
    const pa_buffer_attr attr = {UINT32_MAX, UINT32_MAX, UINT32_MAX, UINT32_MAX, FRAME * 2};
    struct cava_plan *plan = cava_init(BARS, RATE, 1, 1, .7, 45, 15000);
    if (!plan) return 1;
    pa_simple *stream = NULL;
    int16_t pcm[FRAME];
    double in[FRAME], out[BARS];
    int silent = 0;
    for (;;) {
        if (test) {
            if (fread(pcm, sizeof(*pcm), FRAME, stdin) != FRAME) break;
        } else {
            if (!stream)
                stream = pa_simple_new(NULL, "Vela Visualizer", PA_STREAM_RECORD,
                    "@DEFAULT_MONITOR@", "Output spectrum", &spec, NULL, &attr, NULL);
            if (!stream || pa_simple_read(stream, pcm, sizeof(pcm), NULL) < 0) {
                if (stream) pa_simple_free(stream);
                stream = NULL;
                sleep(2);
                continue;
            }
        }
        int sound = 0;
        for (int i = 0; i < FRAME; i++) {
            in[i] = pcm[i];
            sound |= pcm[i];
        }
        if (sound) silent = 0;
        else if (silent > 30) continue;
        else silent++;
        cava_execute(in, FRAME, out, plan);
        for (int i = 0; i < BARS; i++)
            printf("%d%c", silent == 31 ? 0 : (int)fmin(100, fmax(0, out[i]*100)), i == BARS-1 ? '\n' : ';');
        if (fflush(stdout)) break;
    }
    if (stream) pa_simple_free(stream);
    cava_destroy(plan);
    return 0;
}
