#pragma once
#include <stdint.h>

#ifdef _WIN32
  #define AE_API __declspec(dllexport)
#else
  #define AE_API __attribute__((visibility("default")))
#endif

extern "C" {
// lifecycle
AE_API int  ae_start(int sample_rate, int block_size); // 0 = ok
AE_API void ae_stop();

// device
AE_API int  ae_get_device_count();
AE_API int  ae_get_device_name(int index, uint8_t* out_utf8, int max_len); // returns length
AE_API void ae_set_device_index(int index); // call before start

// params
AE_API void ae_set_eq(int bandIndex, float freq, float gain_db, float q);
AE_API void ae_set_stereo_width(float width);
AE_API void ae_set_reverb(float mix, float pre_delay, float decay, float damping);
AE_API void ae_set_nr(uint8_t enabled, float strength);
AE_API void ae_set_exciter(uint8_t enabled, float amount);
AE_API void ae_set_oversample(int factor);      // 1/2/4
AE_API void ae_set_dither(uint8_t dither, uint8_t noise_shaping);
AE_API void ae_set_power(int mode);             // 0=AB, 1=H
}
