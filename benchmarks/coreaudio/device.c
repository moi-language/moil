// Darwin ABI for the Moi benchmark. Only an output device is used.
// Timestamp records stay in prefaulted user buffers until stop.
#include <CoreAudio/CoreAudio.h>
#include <mach/mach_time.h>
#include <stdatomic.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <stdint.h>
#include <signal.h>

extern int64_t moiProcess(int64_t state, int64_t block);
extern uint64_t moiPeakBytes(void);
enum { total = 675000 };
static unsigned target = total;
static volatile sig_atomic_t interrupted;
static void interrupt(int sig) { interrupted = sig; }
typedef struct {
    uint64_t start, end, scheduled;
    Float64 sample;
} Stamp;
static Stamp stamps[total];
static mach_timebase_info_data_t scale;
static atomic_uint count, overloads, startupOverloads;
static atomic_bool changed;
static atomic_flag active = ATOMIC_FLAG_INIT;
static int64_t state;
static uint32_t stride;
_Static_assert(ATOMIC_INT_LOCK_FREE == 2, "callback needs lock-free counters");

static OSStatus overload(AudioObjectID id, UInt32 n,
                         const AudioObjectPropertyAddress *changes, void *context) {
    for (UInt32 i = 0; i < n; ++i) {
        if (changes[i].mSelector == kAudioDeviceProcessorOverload) {
            if (!atomic_load(&count)) atomic_fetch_add(&startupOverloads,1);
            atomic_fetch_add(&overloads, 1);
        } else atomic_store(&changed, true);
    }
    return noErr;
}

static OSStatus output(AudioDeviceID id, const AudioTimeStamp *now,
                       const AudioBufferList *in, const AudioTimeStamp *inputTime,
                       AudioBufferList *out, const AudioTimeStamp *time, void *context) {
    uint64_t start = mach_absolute_time();
    bool valid = out && out->mNumberBuffers > 0;
    for (UInt32 i = 0; out && i < out->mNumberBuffers; ++i) {
        AudioBuffer *buffer = &out->mBuffers[i];
        if (!buffer->mData || buffer->mDataByteSize != stride * 128) valid = false;
        if (buffer->mData) memset(buffer->mData, 0, buffer->mDataByteSize);
    }
    if (atomic_flag_test_and_set(&active)) {
        atomic_fetch_add(&overloads, 1);
        return noErr;
    }
    unsigned i = atomic_load(&count);
    if (i < target) {
        state = moiProcess(state, i);
        stamps[i].start = start;
        stamps[i].scheduled = valid && (now->mFlags & kAudioTimeStampHostTimeValid)
            ? now->mHostTime : 0;
        stamps[i].sample = valid && (time->mFlags & kAudioTimeStampSampleTimeValid)
            ? time->mSampleTime : -1;
        stamps[i].end = mach_absolute_time();
        atomic_store(&count, i + 1);
    }
    atomic_flag_clear(&active);
    return noErr;
}

static int readProperty(AudioObjectID id, UInt32 key, UInt32 scope, void *dst, UInt32 size) {
    AudioObjectPropertyAddress address = {key, scope, kAudioObjectPropertyElementMain};
    UInt32 actual = size;
    return AudioObjectGetPropertyData(id, &address, 0, NULL, &actual, dst) == noErr
        && actual == size;
}
#define READ(id,key,dst) readProperty(id,key,kAudioObjectPropertyScopeGlobal,&dst,sizeof(dst))

static int probe(AudioDeviceID *device, int display, UInt32 *original) {
    UInt32 transport, frames;
    Float64 rate;
    AudioStreamBasicDescription format;
    if (!READ(kAudioObjectSystemObject,kAudioHardwarePropertyDefaultOutputDevice,*device)
        || !*device || !READ(*device,kAudioDevicePropertyTransportType,transport)
        || !READ(*device,kAudioDevicePropertyBufferFrameSize,frames)
        || !READ(*device,kAudioDevicePropertyNominalSampleRate,rate)
        || !readProperty(*device,kAudioDevicePropertyStreamFormat,kAudioDevicePropertyScopeOutput,
                         &format,sizeof(format))) return 2;
    if (display) printf("output=%u builtIn=%d rate=%.2f frames=%u channels=%u\n",
                        *device,transport == kAudioDeviceTransportTypeBuiltIn,
                        rate,frames,format.mChannelsPerFrame);
    if (transport != kAudioDeviceTransportTypeBuiltIn || !format.mChannelsPerFrame
        || rate != 48000 || format.mSampleRate != 48000 || frames == 0
        || !format.mBytesPerFrame || format.mFormatID != kAudioFormatLinearPCM) return 3;
    stride = format.mBytesPerFrame;
    if (original) *original = frames;
    else if (frames != 128) return 3;
    return 0;
}

static int quantum(AudioDeviceID id, UInt32 frames) {
    AudioObjectPropertyAddress field = {kAudioDevicePropertyBufferFrameSize,
        kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    if (AudioObjectSetPropertyData(id,&field,0,NULL,sizeof(frames),&frames)) return 2;
    for (unsigned i = 0; i < 100; ++i) {
        UInt32 current;
        usleep(20000);
        if (READ(id,kAudioDevicePropertyBufferFrameSize,current) && current == frames) return 0;
    }
    return 2;
}

// The HAL can advertise a new size before the device has finished
// reconfiguring. Require a full second of stable output before starting.
// No IOProc is installed yet. Every callback after start is measured.
static int settled(AudioDeviceID device) {
    AudioDeviceID current;
    for (unsigned i = 0; i < 20; ++i) {
        usleep(50000);
        if (interrupted || probe(&current,0,NULL) || current != device) return 2;
    }
    return 0;
}

static int stream(AudioDeviceID id) {
    AudioDeviceIOProcID proc;
    AudioObjectPropertyAddress watch[] = {
        {kAudioDeviceProcessorOverload,kAudioObjectPropertyScopeGlobal,0},
        {kAudioDevicePropertyNominalSampleRate,kAudioObjectPropertyScopeGlobal,0},
        {kAudioDevicePropertyBufferFrameSize,kAudioObjectPropertyScopeGlobal,0},
        {kAudioDevicePropertyStreamFormat,kAudioDevicePropertyScopeOutput,0}
    };
    int status = 0;
    unsigned installed = 0;
    for (; installed < sizeof(watch)/sizeof(watch[0]); ++installed) {
        if (AudioObjectAddPropertyListener(id,&watch[installed],overload,NULL)) {
            status = 2;
            goto cleanup;
        }
    }
    if (AudioDeviceCreateIOProcID(id,output,NULL,&proc)) {
        status = 2;
        goto cleanup;
    }
    // Bring up the hardware timebase without an IOProc. The overload
    // listener remains armed throughout, including hardware startup.
    if (AudioDeviceStart(id,NULL)) status = 2;
    else {
        usleep(250000);
        AudioTimeStamp start = {.mFlags = kAudioTimeStampHostTimeValid,
            .mHostTime = mach_absolute_time() + 100000000ULL * scale.denom / scale.numer};
        if (interrupted || AudioDeviceGetNearestStartTime(id,&start,0)
            || AudioDeviceStartAtTime(id,proc,&start,0)) status = 2;
        if (!status) {
            for (unsigned tick = 0; tick < target / 375 * 10 + 100 && !interrupted
                    && atomic_load(&count) < target && !atomic_load(&changed); ++tick)
                usleep(100000);
            if (AudioDeviceStop(id,proc)) status = 2;
        }
        if (AudioDeviceStop(id,NULL)) status = 2;
    }
    if (AudioDeviceDestroyIOProcID(id,proc)) status = 2;
cleanup:
    while (installed) {
        if (AudioObjectRemovePropertyListener(id,&watch[--installed],overload,NULL)) status = 2;
    }
    AudioDeviceID after;
    if (status || interrupted || atomic_load(&changed) || probe(&after,0,NULL) || after != id) return 2;
    return 0;
}

static int capture(int negotiate) {
    AudioDeviceID device;
    UInt32 frames = 128;
    int result = probe(&device,1,negotiate ? &frames : NULL);
    if (result) return result;
    if (signal(SIGINT,interrupt) == SIG_ERR || signal(SIGTERM,interrupt) == SIG_ERR
        || signal(SIGHUP,interrupt) == SIG_ERR || signal(SIGPIPE,SIG_IGN) == SIG_ERR) return 2;
    if (frames != 128) result = quantum(device,128);
    if (!result && !settled(device))
        result = stream(device);
    else result = 2;
    if (frames != 128) {
        if (quantum(device,frames)) {
            fprintf(stderr,"Failed restoring output %u to %u frames\n",device,frames);
            return 2;
        }
        printf("restored_frames=%u\n",frames);
    }
    return result;
}

// Convert after the audio thread has stopped. Saturation preserves failure.
static uint32_t nanos(uint64_t ticks) {
    __uint128_t ns = ((__uint128_t)ticks * scale.numer + scale.denom - 1) / scale.denom;
    return ns > INT32_MAX ? INT32_MAX : (uint32_t)ns;
}

int main(int argc, char **argv) {
    AudioDeviceID id;
    if (argc == 2 && !strcmp(argv[1],"probe")) return probe(&id,1,NULL);
    int negotiate = argc == 4 && !strcmp(argv[3],"--negotiate");
    if ((!negotiate && argc != 3) || mach_timebase_info(&scale)) return 2;
    int physical = !strcmp(argv[1],"smoke") ? 2 : !strcmp(argv[1],"physical");
    if (physical == 2) target = 375;
    if (!physical && strcmp(argv[1],"synthetic")) return 2;
    memset(stamps,0xff,sizeof(stamps));
    // Touch the compiled path before the first measured call.
    if (moiProcess(0,0) != 15428) return 2;
    if (physical) {
        int result = capture(negotiate);
        printf("overloads_before_first_completion=%u\n",atomic_load(&startupOverloads));
        if (result) return result;
    } else {
        for (unsigned i = 0; i < total; ++i) {
            stamps[i].scheduled = stamps[i].start = mach_absolute_time();
            state = moiProcess(state,i);
            stamps[i].end = mach_absolute_time();
            stamps[i].sample = i * 128;
        }
        atomic_store(&count,total);
    }
    FILE *file = fopen(argv[2],"wbx");
    if (!file) return 2;
    uint32_t header[] = {215,physical,atomic_load(&count),atomic_load(&overloads),(uint32_t)state,moiPeakBytes() != 0};
    if (fwrite(header,sizeof(header),1,file) != 1) return 2;
    for (unsigned i = 0; i < header[2]; ++i) {
        Stamp s = stamps[i];
        uint32_t record[] = {
            nanos(s.end-s.start),
            !s.scheduled ? INT32_MAX : s.start > s.scheduled ? nanos(s.start-s.scheduled) : 0,
            i ? nanos(s.start-stamps[i-1].start) : 0,
            s.sample < 0 || (i && s.sample - stamps[i-1].sample != 128)
        };
        if (fwrite(record,sizeof(record),1,file) != 1) return 2;
    }
    return fclose(file) ? 2 : 0;
}
