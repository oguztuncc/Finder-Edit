#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface BLVLCPlayer : NSObject

@property (nonatomic, readonly, getter=isPlaying) BOOL playing;
@property (nonatomic, readonly) int64_t currentTime;
@property (nonatomic, readonly) int64_t duration;
@property (nonatomic) float position;
@property (nonatomic) int volume;

- (instancetype)initWithVideoView:(NSView *)videoView;
- (BOOL)openURL:(NSURL *)url error:(NSError **)error;
- (void)play;
- (void)pause;
- (void)stop;
- (BOOL)saveSnapshotToURL:(NSURL *)url width:(unsigned int)width height:(unsigned int)height;

@end

typedef void (^BLThumbnailCompletion)(NSImage * _Nullable image, NSError * _Nullable error);

@interface BLVLCThumbnailer : NSObject
+ (void)thumbnailForURL:(NSURL *)url
                maxSize:(CGSize)maxSize
             completion:(BLThumbnailCompletion)completion;
@end

FOUNDATION_EXPORT NSString * _Nullable BLVLCPluginPath(void);

NS_ASSUME_NONNULL_END
