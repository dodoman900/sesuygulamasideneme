#pragma once
#include <vector>
#include <cmath>
#include <algorithm>
#include <cstdlib>

// ---- Peaking biquad (Q kontrollü) ----
struct Biquad {
  double b0=1,b1=0,b2=0,a1=0,a2=0;
  double z1L=0,z2L=0,z1R=0,z2R=0;

  static Biquad Peaking(double fs, double f0, double Q, double gainDb){
    Biquad q;
    const double A = std::pow(10.0, gainDb/40.0);
    const double w0 = 2.0*M_PI*f0/fs;
    const double alpha = std::sin(w0)/(2.0*std::max(0.05, Q));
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

// ---- Mid/Side stereo genişletme ----
inline void stereo_width(float& L, float& R, float width){
  const float mid = 0.5f*(L+R);
  float side = 0.5f*(L-R);
  side *= (1.f + 2.f*std::clamp(width,0.f,1.f));
  L = mid + side;
  R = mid - side;
}

// ---- Hafif Schroeder reverb ----
struct SimpleReverb {
  int fs=48000; float mix=0.12f, pre=0.0f, decay=1.3f, damp=0.2f;
  std::vector<float> bufL, bufR; size_t idx=0;
  float lpL=0,lpR=0;
  void prepare(int _fs){ fs=_fs; bufL.assign(fs*2,0); bufR.assign(fs*2,0); idx=0; lpL=lpR=0; }
  inline void process(float& L, float& R){
    const int d = std::max(1, fs/30); // ~33ms
    size_t read = (idx + bufL.size() - d) % bufL.size();
    float inL = L, inR = R;
    float fbL = bufL[read], fbR = bufR[read];
    lpL = (1-damp)*fbL + damp*lpL; lpR = (1-damp)*fbR + damp*lpR;
    float wetL = lpL*decay, wetR = lpR*decay;
    L = inL*(1.0f-mix) + wetL*mix;
    R = inR*(1.0f-mix) + wetR*mix;
    bufL[idx] = inL + wetL*0.5f;
    bufR[idx] = inR + wetR*0.5f;
    idx = (idx+1)%bufL.size();
  }
};

// ---- DSEE-benzeri exciter (hafif harmonik) ----
inline void exciter(float& L, float& R, float amt){
  auto f = [amt](float x){
    float y = std::tanh(3.f*x) - x;    // harmonikler
    static float prev=0; float hp = y - prev; prev = y; // yüksek frekans vurgusu
    float out = std::clamp(x + amt*hp, -1.f, 1.f);
    return out;
  };
  L = f(L); R = f(R);
}

// ---- Çok basit çok bantlı gürültü az. (spektral gate yaklaşımı yok; hafif) ----
struct MultiBandNR {
  bool enabled=false; float strength=0.3f;
  // 5 bant RMS izleyici
  float envL[5]{}, envR[5]{};
  void process(float& L, float& R){
    if(!enabled) return;
    // kabaca 5 bant: 0-300,300-1k,1-3k,3-8k,8k+
    auto follow = [](float& e, float x){ e = 0.995f*e + 0.005f*std::fabs(x); };
    // çok kaba ayrıştırma (cheap IIR)
    float b0L=L, b0R=R;
    float b1L=L - 0.995f*b0L, b1R=R - 0.995f*b0R;
    follow(envL[0], b0L); follow(envR[0], b0R);
    follow(envL[1], b1L); follow(envR[1], b1R);
    // Gate: zayıf enerjiyi kısmak
    float g = 1.0f - strength*0.6f*(1.0f/(1.0f+50.0f*(envL[0]+envL[1])));
    L *= g; R *= g;
  }
};

// ---- Dither + 1. dereceden noise shaping ----
struct Dither {
  bool dither=true, ns=true; float eL=0, eR=0;
  inline void process(float& L, float& R){
    constexpr float scale = 32767.f;
    auto q = [&](float x, float& e){
      if(ns) x += 0.95f*e;
      float d = ((float)std::rand()/RAND_MAX - (float)std::rand()/RAND_MAX) * (1.0f/scale);
      float q = std::round(std::clamp(x + (dither?d:0.f), -1.f, 1.f)*scale)/scale;
      e = x - q; return q;
    };
    L = q(L,eL); R = q(R,eR);
  }
};
