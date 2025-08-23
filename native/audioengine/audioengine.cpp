#define MINIAUDIO_IMPLEMENTATION
#define MA_NO_DECODING
#define MA_NO_ENCODING
#include "third_party/miniaudio.h"

#include <vector>
#include <mutex>
#include <string>
#include <atomic>
#include <cmath>
#include "dsp.hpp"
#include "audioengine.h"

static ma_context g_ctx;
static ma_device  g_dev;
static std::mutex g_mtx;
static std::atomic<bool> g_running{false};
static int g_deviceIndex = -1;

struct EQBand { float f=32, g=0, q=1; Biquad biq; };
static std::vector<EQBand> g_eq(10);
static float g_stereoWidth = 0.f;
static SimpleReverb g_reverb;
static bool  g_nrEnabled=false; static float g_nrStrength=0.3f; // (placeholder hızlı)
static bool  g_excEnabled=false; static float g_excAmt=0.2f;
static int   g_over=1;
static Dither g_dither;
static int   g_power=0; // 0 AB, 1 H

static void rebuild_filters(int fsEff){
  for(auto& b : g_eq) b.biq = Biquad::Peaking((double)fsEff, b.f, b.q, b.g);
  g_reverb.prepare(fsEff);
}

static void data_cb(ma_device* dev, void* out, const void* in, ma_uint32 frameCount)
{
  float* outF = (float*)out;
  const float* inF = (const float*)in;
  std::lock_guard<std::mutex> lk(g_mtx);

  // giriş yoksa sıfırla
  for (ma_uint32 i=0;i<frameCount*dev->playback.channels;i++) outF[i]=0.f;

  int fs = dev->sampleRate;
  int over = g_power==1 ? 1 : g_over;
  int fsEff = fs*over;

  // Oversample buffer
  std::vector<float> bufL(frameCount*over), bufR(frameCount*over);

  // Up-sample (lineer)
  auto up = [&](const float* src, std::vector<float>& dst){
    for (ma_uint32 i=0;i<frameCount;i++){
      ma_uint32 nextIdx = (i + 1 < frameCount) ? (i + 1) : (frameCount - 1);
      float x0 = src[i];
      float x1 = src[nextIdx];
      for (int k=0;k<over;k++){
        float t = (float)k/(float)over;
        dst[i*over+k] = x0*(1.f-t)+x1*t;
      }
    }
  };

  // input: out-of-scope (loopback yoksa null geliyor) – biz sessizden çalışıyoruz
  const float* inL = inF ? inF+0 : nullptr;
  const float* inR = inF ? inF+1 : nullptr;

  // eğer giriş yoksa sessiz
  std::vector<float> dryL(frameCount,0.f), dryR(frameCount,0.f);
  if(inF) {
    for (ma_uint32 i=0;i<frameCount;i++){
      dryL[i] = inF[i*dev->capture.channels + 0];
      dryR[i] = dev->capture.channels>1 ? inF[i*dev->capture.channels + 1] : dryL[i];
    }
  }

  up(dryL.data(), bufL); up(dryR.data(), bufR);

  // EQ
  for (size_t i=0;i<bufL.size(); i++){
    float L = bufL[i], R = bufR[i];
    for(auto& b : g_eq) b.biq.process(L,R);
    // Exciter
    if(g_excEnabled) exciter(L,R, g_excAmt);
    // Stereo width
  stereo_width(L,R, g_stereoWidth);
    // Reverb
    if(g_reverb.mix>0.001f) g_reverb.process(L,R);
    bufL[i]=L; bufR[i]=R;
  }

  // Downsample & dither
  for (ma_uint32 i=0;i<frameCount;i++){
    float L = bufL[i*over], R=bufR[i*over];
    if(g_dither.dither) g_dither.process(L,R);
    outF[i*dev->playback.channels + 0] = L;
    if (dev->playback.channels>1) outF[i*dev->playback.channels + 1] = R;
  }
}

extern "C" {

int ae_start(int sample_rate, int block_size){
  if (g_running.load()) return 0;

  if (ma_context_init(NULL, 0, NULL, &g_ctx) != MA_SUCCESS) return -1;

  ma_device_config cfg = ma_device_config_init(ma_device_type_playback);
  cfg.playback.format   = ma_format_f32;
  cfg.playback.channels = 2;
  cfg.sampleRate        = sample_rate;
  cfg.periodSizeInFrames = block_size;
  cfg.dataCallback      = data_cb;

  if (g_deviceIndex>=0){
    ma_device_info* pPlaybackInfos; ma_uint32 playbackCount;
    if (ma_context_get_devices(&g_ctx, &pPlaybackInfos, &playbackCount, NULL, NULL)==MA_SUCCESS){
      if ((ma_uint32)g_deviceIndex < playbackCount)
        cfg.playback.pDeviceID = &pPlaybackInfos[g_deviceIndex].id;
    }
  }

  if (ma_device_init(&g_ctx, &cfg, &g_dev) != MA_SUCCESS) {
    ma_context_uninit(&g_ctx);
    return -2;
  }

  // defaults
  {
    std::lock_guard<std::mutex> lk(g_mtx);
    int fsEff = sample_rate * (g_power==1?1:g_over);
    if (g_eq[0].f < 20) {
      // init bands
      float freqs[10] = {32,64,125,250,500,1000,2000,4000,8000,16000};
      for(int i=0;i<10;i++){ g_eq[i].f=freqs[i]; g_eq[i].g=0; g_eq[i].q=1.0f; }
    }
    rebuild_filters(fsEff);
  }

  if (ma_device_start(&g_dev) != MA_SUCCESS) {
    ma_device_uninit(&g_dev); ma_context_uninit(&g_ctx);
    return -3;
  }
  g_running.store(true);
  return 0;
}

void ae_stop(){
  if (!g_running.load()) return;
  ma_device_uninit(&g_dev);
  ma_context_uninit(&g_ctx);
  g_running.store(false);
}

int ae_get_device_count(){
  ma_device_info* pPlaybackInfos; ma_uint32 playbackCount;
  if (ma_context_init(NULL,0,NULL,&g_ctx) != MA_SUCCESS) return 0;
  ma_context_get_devices(&g_ctx, &pPlaybackInfos, &playbackCount, NULL, NULL);
  ma_context_uninit(&g_ctx);
  return (int)playbackCount;
}

int ae_get_device_name(int index, uint8_t* out_utf8, int max_len){
  ma_device_info* pPlaybackInfos; ma_uint32 playbackCount;
  if (ma_context_init(NULL,0,NULL,&g_ctx) != MA_SUCCESS) return 0;
  if (ma_context_get_devices(&g_ctx, &pPlaybackInfos, &playbackCount, NULL, NULL) != MA_SUCCESS){
    ma_context_uninit(&g_ctx); return 0;
  }
  if (index<0 || (ma_uint32)index>=playbackCount){ ma_context_uninit(&g_ctx); return 0; }
  std::string name = pPlaybackInfos[index].name ? pPlaybackInfos[index].name : "Device";
  ma_context_uninit(&g_ctx);
  int n = (int)std::min<size_t>(name.size(), max_len);
  memcpy(out_utf8, name.data(), n);
  return n;
}

void ae_set_device_index(int index){ g_deviceIndex = index; }

void ae_set_eq(int idx, float f, float g, float q){
  std::lock_guard<std::mutex> lk(g_mtx);
  if (idx<0 || idx>= (int)g_eq.size()) return;
  g_eq[idx].f=f; g_eq[idx].g=g; g_eq[idx].q=q;
  if (g_running.load()){
    int fsEff = g_dev.sampleRate * (g_power==1?1:g_over);
    g_eq[idx].biq = Biquad::Peaking((double)fsEff, f, q, g);
  }
}

void ae_set_stereo_width(float w){ std::lock_guard<std::mutex> lk(g_mtx); g_stereoWidth = clamp_val(w,0.f,1.f); }
void ae_set_reverb(float mix,float pre,float dec,float dam){
  std::lock_guard<std::mutex> lk(g_mtx);
  g_reverb.mix = mix; g_reverb.pre=pre; g_reverb.decay=dec; g_reverb.damping=dam;
}
void ae_set_nr(uint8_t en,float s){ std::lock_guard<std::mutex> lk(g_mtx); g_nrEnabled = en!=0; g_nrStrength=s; }
void ae_set_exciter(uint8_t en,float amt){ std::lock_guard<std::mutex> lk(g_mtx); g_excEnabled = en!=0; g_excAmt = amt; }
void ae_set_oversample(int f){
  std::lock_guard<std::mutex> lk(g_mtx); g_over = (f==4?4:(f==2?2:1));
  if (g_running.load()) rebuild_filters(g_dev.sampleRate * (g_power==1?1:g_over));
}
void ae_set_dither(uint8_t d, uint8_t ns){ std::lock_guard<std::mutex> lk(g_mtx); g_dither.dither=d!=0; g_dither.ns=ns!=0; }
void ae_set_power(int m){
  std::lock_guard<std::mutex> lk(g_mtx); g_power = (m==1?1:0);
  if (g_running.load()) rebuild_filters(g_dev.sampleRate * (g_power==1?1:g_over));
}

} // extern "C"
