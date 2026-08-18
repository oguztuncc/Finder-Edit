#import <Foundation/Foundation.h>
#import <vlc/vlc.h>
#import <unistd.h>

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc < 3) {
            fprintf(stderr, "usage: VLCProbe <plugin-dir> <media>...\n");
            return 2;
        }
        setenv("VLC_PLUGIN_PATH", argv[1], 1);
        const char *arguments[] = {"--quiet"};
        libvlc_instance_t *instance = libvlc_new(1, arguments);
        if (!instance) {
            fprintf(stderr, "libVLC could not start\n");
            return 3;
        }

        int failures = 0;
        for (int index = 2; index < argc; index++) {
            libvlc_media_t *media = libvlc_media_new_path(instance, argv[index]);
            if (!media) {
                fprintf(stderr, "FAIL %s: media could not be created\n", argv[index]);
                failures++;
                continue;
            }
            libvlc_media_parse_with_options(media, libvlc_media_parse_local, 5000);
            libvlc_media_parsed_status_t status = libvlc_media_parsed_status_skipped;
            for (int attempt = 0; attempt < 100; attempt++) {
                status = libvlc_media_get_parsed_status(media);
                if (status == libvlc_media_parsed_status_done || status == libvlc_media_parsed_status_failed || status == libvlc_media_parsed_status_timeout) break;
                usleep(50 * 1000);
            }
            libvlc_time_t duration = libvlc_media_get_duration(media);
            libvlc_media_track_t **tracks = NULL;
            unsigned trackCount = libvlc_media_tracks_get(media, &tracks);
            if (status != libvlc_media_parsed_status_done || duration <= 0 || trackCount == 0) {
                fprintf(stderr, "FAIL %s: status=%d duration=%lld tracks=%u\n", argv[index], status, duration, trackCount);
                failures++;
            } else {
                printf("PASS %s duration=%lldms tracks=%u\n", argv[index], duration, trackCount);
            }
            if (tracks) libvlc_media_tracks_release(tracks, trackCount);
            libvlc_media_release(media);
        }
        libvlc_release(instance);
        return failures == 0 ? 0 : 1;
    }
}
