// Saját Remote Play híd a chiaki könyvtárhoz (képfogadás feliratfordításhoz).
#ifndef RPBRIDGE_H
#define RPBRIDGE_H
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Egy teljes H.264 képkocka (Annex B, start code-okkal) érkezett.
typedef void (*rp_video_cb)(const uint8_t *buf, size_t size, void *user);

/// Utolsó naplóüzenet (hibakereséshez).
const char *rp_last_log(void);

/// Párosítás. 0 = siker. Kimenet: regist_key (16 bájt), morning (16 bájt).
int rp_register(const char *host, const uint8_t *account_id8, uint32_t pin,
                uint8_t *regist_key_out16, uint8_t *morning_out16);

/// Kapcsolódás. resolution: 1=360p, 2=540p, 3=720p, 4=1080p. NULL = hiba.
void *rp_connect(const char *host, const uint8_t *regist_key16, const uint8_t *morning16,
                 const uint8_t *account_id8, int resolution, rp_video_cb cb, void *user);

/// 1 = csatlakozva, 0 = csatlakozik, -1 = megszakadt.
int rp_status(void *h);
const char *rp_quit_reason(void *h);
void rp_close(void *h);

#ifdef __cplusplus
}
#endif
#endif
