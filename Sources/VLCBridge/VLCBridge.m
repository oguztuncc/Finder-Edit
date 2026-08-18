#import "VLCBridge.h"
#import <vlc/vlc.h>

static NSString *BLFindPluginPath(void) {
    NSBundle *bundle = NSBundle.mainBundle;
    NSURL *candidate = [bundle.resourceURL URLByAppendingPathComponent:@"vlc/plugins"];
    if ([[NSFileManager defaultManager] fileExistsAtPath:candidate.path]) {
        return candidate.path;
    }

    NSURL *url = bundle.bundleURL;
    while (url.path.length > 1) {
        if ([url.pathExtension isEqualToString:@"app"]) {
            candidate = [[url URLByAppendingPathComponent:@"Contents/Resources"] URLByAppendingPathComponent:@"vlc/plugins"];
            if ([[NSFileManager defaultManager] fileExistsAtPath:candidate.path]) {
                return candidate.path;
            }
        }
        url = [url URLByDeletingLastPathComponent];
    }
    return nil;
}

NSString *BLVLCPluginPath(void) {
    return BLFindPluginPath();
}

static libvlc_instance_t *BLCreateVLC(void) {
    NSArray<NSString *> *arguments = @[@"--no-video-title-show", @"--no-stats", @"--quiet"];
    NSString *pluginPath = BLFindPluginPath();
    if (pluginPath) {
        setenv("VLC_PLUGIN_PATH", pluginPath.fileSystemRepresentation, 1);
    }
    int count = (int)arguments.count;
    const char **argv = calloc((size_t)count, sizeof(char *));
    for (int index = 0; index < count; index++) {
        argv[index] = arguments[(NSUInteger)index].UTF8String;
    }
    libvlc_instance_t *instance = libvlc_new(count, argv);
    free(argv);
    return instance;
}

@interface BLVLCPlayer () {
    libvlc_instance_t *_instance;
    libvlc_media_player_t *_player;
    __weak NSView *_videoView;
}
@end

@implementation BLVLCPlayer

- (instancetype)initWithVideoView:(NSView *)videoView {
    self = [super init];
    if (self) {
        _videoView = videoView;
        _instance = BLCreateVLC();
        if (_instance) {
            _player = libvlc_media_player_new(_instance);
            libvlc_media_player_set_nsobject(_player, (__bridge void *)videoView);
        }
    }
    return self;
}

- (BOOL)openURL:(NSURL *)url error:(NSError **)error {
    if (!_instance || !_player || !url.isFileURL) {
        if (error) {
            *error = [NSError errorWithDomain:@"BuyukListe.VLC" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Video motoru başlatılamadı."}];
        }
        return NO;
    }
    libvlc_media_t *media = libvlc_media_new_path(_instance, url.fileSystemRepresentation);
    if (!media) {
        if (error) {
            *error = [NSError errorWithDomain:@"BuyukListe.VLC" code:2 userInfo:@{NSLocalizedDescriptionKey: @"Video dosyası açılamadı."}];
        }
        return NO;
    }
    libvlc_media_player_set_media(_player, media);
    libvlc_media_release(media);
    return YES;
}

- (void)play { if (_player) libvlc_media_player_play(_player); }
- (void)pause { if (_player) libvlc_media_player_set_pause(_player, 1); }
- (void)stop { if (_player) libvlc_media_player_stop(_player); }
- (BOOL)saveSnapshotToURL:(NSURL *)url width:(unsigned int)width height:(unsigned int)height {
    if (!_player || !url.isFileURL) return NO;
    return libvlc_video_take_snapshot(_player, 0, url.fileSystemRepresentation, width, height) == 0;
}
- (BOOL)isPlaying { return _player ? libvlc_media_player_is_playing(_player) != 0 : NO; }
- (int64_t)currentTime { return _player ? libvlc_media_player_get_time(_player) : 0; }
- (int64_t)duration { return _player ? libvlc_media_player_get_length(_player) : 0; }
- (float)position { return _player ? libvlc_media_player_get_position(_player) : 0; }
- (void)setPosition:(float)position { if (_player) libvlc_media_player_set_position(_player, position); }
- (int)volume { return _player ? libvlc_audio_get_volume(_player) : 0; }
- (void)setVolume:(int)volume { if (_player) libvlc_audio_set_volume(_player, volume); }

- (void)dealloc {
    if (_player) {
        libvlc_media_player_stop(_player);
        libvlc_media_player_release(_player);
    }
    if (_instance) libvlc_release(_instance);
}

@end
