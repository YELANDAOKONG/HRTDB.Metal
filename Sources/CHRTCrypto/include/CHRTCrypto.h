#pragma once
#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>
#ifdef __cplusplus
extern "C" {
#endif
bool hrt_argon_import(const uint8_t*,size_t,const uint8_t*,size_t,uint8_t*,size_t,size_t,size_t);
bool hrt_argon(const uint8_t*,size_t,const uint8_t*,size_t,uint8_t*,size_t);
bool hrt_cipher(int,bool,const uint8_t*,const uint8_t*,const uint8_t*,size_t,const uint8_t*,size_t,uint8_t*,size_t);
typedef struct HRTKey HRTKey;
HRTKey* hrt_generate(bool,uint8_t*);
void hrt_destroy(HRTKey*);
bool hrt_valid_dh(const uint8_t*);
bool hrt_agree(HRTKey*,const uint8_t*,uint8_t*);
bool hrt_sign(HRTKey*,const uint8_t*,size_t,const uint8_t*,uint8_t*);
bool hrt_verify(const uint8_t*,const uint8_t*,size_t,const uint8_t*,const uint8_t*);
bool hrt_valid_signer(const uint8_t*);
#ifdef __cplusplus
}
#endif
