// What macOS says about this app and the microphone. `sound_shim.c` answers for other systems.

#import <AVFoundation/AVFoundation.h>

#include <stdint.h>

// 0 not asked, 1 or 2 denied, 3 allowed. Reading it never shows the question.
int32_t sound_microphone_access(void) {
    return (int32_t)[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
}

// Returns at once. macOS shows its question only if it has not been answered before.
void sound_ask_for_microphone(void) {
    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL granted) {
        (void)granted; // the app reads sound_microphone_access instead
    }];
}
