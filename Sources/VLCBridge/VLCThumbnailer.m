#import "VLCBridge.h"
#import <vlc/vlc.h>
#import <pthread.h>

typedef struct {
    pthread_mutex_t mutex;
    pthread_cond_t condition;
    uint8_t *pixels;
    size_t byteCount;
    unsigned width;
    unsigned height;
    unsigned pitch;
    BOOL frameReady;
} BLThumbnailFrame;

static void *BLLockVideo(void *opaque, void **planes) {
    BLThumbnailFrame *frame = opaque;
    pthread_mutex_lock(&frame->mutex);
    *planes = frame->pixels;
    return NULL;
}

static void BLUnlockVideo(void *opaque, void *picture, void *const *planes) {
    (void)picture;
    (void)planes;
    BLThumbnailFrame *frame = opaque;
    pthread_mutex_unlock(&frame->mutex);
}

static void BLDisplayVideo(void *opaque, void *picture) {
    (void)picture;
    BLThumbnailFrame *frame = opaque;
    pthread_mutex_lock(&frame->mutex);
    frame->frameReady = YES;
    pthread_cond_signal(&frame->condition);
    pthread_mutex_unlock(&frame->mutex);
}

static BOOL BLWaitForFrame(BLThumbnailFrame *frame, NSTimeInterval timeout) {
    struct timespec deadline;
    clock_gettime(CLOCK_REALTIME, &deadline);
    long nanoseconds = deadline.tv_nsec + (long)((timeout - floor(timeout)) * NSEC_PER_SEC);
    deadline.tv_sec += (time_t)floor(timeout) + nanoseconds / NSEC_PER_SEC;
    deadline.tv_nsec = nanoseconds % NSEC_PER_SEC;

    pthread_mutex_lock(&frame->mutex);
    while (!frame->frameReady) {
        if (pthread_cond_timedwait(&frame->condition, &frame->mutex, &deadline) == ETIMEDOUT) {
            pthread_mutex_unlock(&frame->mutex);
            return NO;
        }
    }
    pthread_mutex_unlock(&frame->mutex);
    return YES;
}

static NSImage *BLImageFromFrame(BLThumbnailFrame *frame) {
    pthread_mutex_lock(&frame->mutex);
    void *copy = malloc(frame->byteCount);
    if (copy) memcpy(copy, frame->pixels, frame->byteCount);
    pthread_mutex_unlock(&frame->mutex);
    if (!copy) return nil;

    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(copy,
                                                 frame->width,
                                                 frame->height,
                                                 8,
                                                 frame->pitch,
                                                 colorSpace,
                                                 kCGBitmapByteOrder32Little | kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(colorSpace);
    if (!context) {
        free(copy);
        return nil;
    }
    CGImageRef cgImage = CGBitmapContextCreateImage(context);
    CGContextRelease(context);
    free(copy);
    if (!cgImage) return nil;
    NSImage *image = [[NSImage alloc] initWithCGImage:cgImage
                                                size:NSMakeSize(frame->width, frame->height)];
    CGImageRelease(cgImage);
    return image;
}

static NSError *BLThumbnailError(NSInteger code, NSString *message) {
    return [NSError errorWithDomain:@"BuyukListe.Thumbnail"
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

@implementation BLVLCThumbnailer

+ (void)thumbnailForURL:(NSURL *)url maxSize:(CGSize)maxSize completion:(BLThumbnailCompletion)completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        unsigned width = (unsigned)MAX(32, MIN(1920, round(maxSize.width)));
        unsigned height = (unsigned)MAX(32, MIN(1080, round(maxSize.height)));
        BLThumbnailFrame frame = {0};
        frame.width = width;
        frame.height = height;
        frame.pitch = width * 4;
        frame.byteCount = (size_t)frame.pitch * height;
        frame.pixels = calloc(1, frame.byteCount);
        pthread_mutex_init(&frame.mutex, NULL);
        pthread_cond_init(&frame.condition, NULL);

        NSString *pluginPath = BLVLCPluginPath();
        if (pluginPath) setenv("VLC_PLUGIN_PATH", pluginPath.fileSystemRepresentation, 1);
        const char *arguments[] = {"--no-audio", "--no-video-title-show", "--no-stats", "--quiet"};
        libvlc_instance_t *instance = frame.pixels ? libvlc_new(4, arguments) : NULL;
        libvlc_media_player_t *player = instance ? libvlc_media_player_new(instance) : NULL;
        libvlc_media_t *media = player ? libvlc_media_new_path(instance, url.fileSystemRepresentation) : NULL;

        NSImage *image = nil;
        NSError *error = nil;
        if (!frame.pixels || !instance || !player || !media) {
            error = BLThumbnailError(1, @"Video küçük resim motoru başlatılamadı.");
        } else {
            libvlc_media_player_set_media(player, media);
            libvlc_video_set_callbacks(player, BLLockVideo, BLUnlockVideo, BLDisplayVideo, &frame);
            libvlc_video_set_format(player, "RV32", width, height, frame.pitch);
            if (libvlc_media_player_play(player) != 0 || !BLWaitForFrame(&frame, 4.0)) {
                error = BLThumbnailError(2, @"Video karesi zaman aşımına uğradı.");
            } else {
                // İlk kapak karesini kullanmak yerine videonun yaklaşık %10'una ilerle.
                pthread_mutex_lock(&frame.mutex);
                frame.frameReady = NO;
                pthread_mutex_unlock(&frame.mutex);
                libvlc_media_player_set_position(player, 0.10f);
                BLWaitForFrame(&frame, 2.0);
                image = BLImageFromFrame(&frame);
                if (!image) error = BLThumbnailError(3, @"Video karesi dönüştürülemedi.");
            }
        }

        // Quick Look yanıtını VLC'nin ağır olabilen durdurma/boşaltma
        // işleminden önce teslim et; bozuk dosyalar genel simgeye hemen dönebilsin.
        completion(image, error);

        if (player) {
            libvlc_media_player_stop(player);
            libvlc_media_player_release(player);
        }
        if (media) libvlc_media_release(media);
        if (instance) libvlc_release(instance);
        pthread_cond_destroy(&frame.condition);
        pthread_mutex_destroy(&frame.mutex);
        free(frame.pixels);
    });
}

@end
