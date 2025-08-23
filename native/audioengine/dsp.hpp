#pragma once

// Ensure M_PI is available on MSVC
#ifndef _USE_MATH_DEFINES
#define _USE_MATH_DEFINES
#endif
#include <cmath>
#include <vector>
#include <algorithm>
#include <cstdlib>

// Provide a small clamp helper to avoid std::clamp portability issues.
template<typename T>
inline T clamp_val(T v, T lo, T hi) { return v < lo ? lo : (v > hi ? hi : v); }

#ifndef M_PI
constexpr double M_PI = 3.14159265358979323846;
#endif

// ---- Basit biquad peaking ----
struct Biquad {
  double b0=1,b1=0,b2=0,a1=0,a2=0;
  double z1L=0,z2L=0,z1R=0,z2R=0;

  static Biquad Peaking(double fs, double f0, double Q, double gainDb){
    Biquad q;
    const double A = std::pow(10.0, gainDb/40.0);
    const double w0 = 2.0*M_PI*f0/fs;
    // Avoid Windows "max" macro collisions by not using std::max here.
    const double Qsafe = (Q < 0.1 ? 0.1 : Q);
    const double alpha = std::sin(w0)/(2.0*Qsafe);
    const double b0 = 1 + alpha*A;
    const double b1 = -2*std::cos(w0);
    const double b2 = 1 - alpha*A;
    const double a0 = 1 + alpha/A;
    const double a1 = -2*std::cos(w0);
    const double a2 = 1 - alpha/A;
    q.b0 = b0/a0; q.b1=b1/a0; q.b2=b2/a0; q.a1=a1/a0; q.a2=a2/a0;
    return q;
  }
  inline void process(float& xL, float& xR){
    // L
    double yL = b0*xL + z1L;
    z1L = b1*xL - a1*yL + z2L;
    z2L = b2*xL - a2*yL;
    xL = (float)yL;
    // R
    double yR = b0*xR + z1R;
    z1R = b1*xR - a1*yR + z2R;
    z2R = b2*xR - a2*yR;
    xR = (float)yR;
  }
};

// ---- Stereo width (Mid/Side) ----
inline void stereo_width(float& L, float& R, float width){
  const float mid = 0.5f*(L+R);
  float side = 0.5f*(L-R);
  side *= (1.f + 2.f*clamp_val(width,0.f,1.f));
  L = mid + side;
  R = mid - side;
}

// ---- Basit Schroeder reverb (çok hafif) ----
struct SimpleReverb {
  int fs=48000; float mix=0.1f, pre=0.f, decay=1.2f, damping=0.2f;
  std::vector<float> bufL, bufR; size_t idx=0; // tek comb havuzu gibi davran
  void prepare(int _fs){ fs=_fs; bufL.assign(fs*2,0); bufR.assign(fs*2,0); idx=0; }
  inline void process(float& L, float& R){
    // 35ms civarı gecikmeli basit feedback+lowpass
    const int d = (fs/28) > 1 ? (fs/28) : 1;
    size_t read = (idx + bufL.size() - d) % bufL.size();
    float inL = L, inR = R;
    float fbL = bufL[read], fbR = bufR[read];
    // damping tek kutuplu
    static float aL=0, aR=0; aL = (1.0f-damping)*fbL + damping*aL; aR = (1.0f-damping)*fbR + damping*aR;
    float outL = inL*(1.0f-mix) + (aL*decay)*mix;
    float outR = inR*(1.0f-mix) + (aR*decay)*mix;
    bufL[idx] = inL + aL*decay*0.5f;
    bufR[idx] = inR + aR*decay*0.5f;
    idx = (idx+1)%bufL.size();
    L = outL; R = outR;
  }
};

// ---- Exciter (DSEE-benzeri basit) ----
inline void exciter(float& L, float& R, float amt){
  auto f = [amt](float x){
    float y = std::tanh(3.f*x) - x;         // harmonikler
    // high-pass (ilk fark yaklaşımı)
    static float prev=0; float hp = y - prev; prev = y;
    return clamp_val(x + amt*hp, -1.f, 1.f);
  };
  L = f(L); R = f(R);
}

// ---- Dither + 1. dereceden noise shaping ----
struct Dither {
  bool dither=true, ns=true; float eL=0, eR=0;
  inline void process(float& L, float& R){
    constexpr float scale = 32767.f;
    auto q = [&](float x, float& e){
      if(ns) x += 0.95f*e;
      float d = ((float)rand()/RAND_MAX - (float)rand()/RAND_MAX) * (1.0f/scale);
      float q = std::round(clamp_val(x + (dither?d:0.f), -1.f, 1.f)*scale)/scale;
      e = x - q; return q;
    };
    L = q(L,eL); R = q(R,eR);
  }
};

// ---- Oversample x2/x4 (lineer) ----
inline void oversample_linear(const float* in, int n, int factor, std::vector<float>& outLR){
  outLR.resize(n*factor*2);
  for(int i=0;i<n;i++){
    int i2 = i*2; // stereo interleaved?
  }
}
