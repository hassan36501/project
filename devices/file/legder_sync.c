#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/types.h>

#ifdef _WIN32
#include <io.h>
#include <sys/stat.h>
typedef struct _stat64 legder_stat_t;
#define LEGDER_OPEN _open
#define LEGDER_CLOSE _close
#define LEGDER_READ _read
#define LEGDER_WRITE _write
#define LEGDER_SEEK _lseeki64
#define LEGDER_FSTAT _fstat64
#define LEGDER_BINARY _O_BINARY
#else
#include <sys/stat.h>
#include <unistd.h>
typedef struct stat legder_stat_t;
#define LEGDER_OPEN open
#define LEGDER_CLOSE close
#define LEGDER_READ read
#define LEGDER_WRITE write
#define LEGDER_SEEK lseek
#define LEGDER_FSTAT fstat
#define LEGDER_BINARY 0
#endif

#define LEGDER_BLOCK_SIZE 512

static int device_fd = -1;

int legder_open_device(const char *path, int create_new)
{
    if (device_fd >= 0) {
        return -1;
    }

    int flags = O_RDWR | LEGDER_BINARY;
    if (create_new) {
        flags |= O_CREAT | O_EXCL;
    }
    device_fd = LEGDER_OPEN(path, flags, 0666);
    return device_fd >= 0 ? 0 : -1;
}

int64_t legder_device_size(void)
{
    legder_stat_t info;
    if (device_fd < 0 || LEGDER_FSTAT(device_fd, &info) != 0) {
        return -1;
    }
    return (int64_t)info.st_size;
}

static int transfer_block(uint32_t index, void *buffer, int writing)
{
    if (device_fd < 0 || LEGDER_SEEK(device_fd,
            (int64_t)index * LEGDER_BLOCK_SIZE, SEEK_SET) < 0) {
        return -1;
    }

    unsigned char *bytes = (unsigned char *)buffer;
    size_t offset = 0;
    while (offset < LEGDER_BLOCK_SIZE) {
#ifdef _WIN32
        unsigned int remaining = (unsigned int)(LEGDER_BLOCK_SIZE - offset);
        int count = writing
            ? LEGDER_WRITE(device_fd, bytes + offset, remaining)
            : LEGDER_READ(device_fd, bytes + offset, remaining);
#else
        ssize_t count = writing
            ? LEGDER_WRITE(device_fd, bytes + offset, LEGDER_BLOCK_SIZE - offset)
            : LEGDER_READ(device_fd, bytes + offset, LEGDER_BLOCK_SIZE - offset);
#endif
        if (count < 0 && errno == EINTR) {
            continue;
        }
        if (count <= 0) {
            return -1;
        }
        offset += (size_t)count;
    }
    return 0;
}

int legder_read_block(uint32_t index, void *buffer)
{
    return transfer_block(index, buffer, 0);
}

int legder_write_block(uint32_t index, const void *buffer)
{
    return transfer_block(index, (void *)buffer, 1);
}

int legder_sync_device(void)
{
    if (device_fd < 0) {
        return -1;
    }
#ifdef _WIN32
    return _commit(device_fd);
#else
    int result;
    do {
        result = fsync(device_fd);
    } while (result < 0 && errno == EINTR);
    return result;
#endif
}

int legder_close_device(void)
{
    if (device_fd < 0) {
        return 0;
    }
    int result = LEGDER_CLOSE(device_fd);
    device_fd = -1;
    return result;
}

/* Test-only fault hooks used by file_device_test.adb. */
int legder_test_truncate_device(const char *path)
{
#ifdef _WIN32
    int fd = _open(path, _O_RDWR | _O_BINARY);
    if (fd < 0) return -1;
    int result = _chsize_s(fd, 0) == 0 ? 0 : -1;
    _close(fd);
    return result;
#else
    return truncate(path, 0);
#endif
}

int legder_test_close_device(void)
{
    return legder_close_device();
}
