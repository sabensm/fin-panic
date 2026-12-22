// The sample-by-sample parts of the instruments (everything with feedback in it). Built by synth.py with clang.
#include <math.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#define SR 44100.0
static uint32_t rs = 1;
static double rnd(void) { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs / 2147483648.0 - 1.0; }

// Plucked string (extended Karplus-Strong). hz: pitch per sample (slides, bends, vibrato). ev_t/ev_v: pluck times
// (samples) and strengths, so tremolo picking re-strikes a string that's still ringing.
// bright 0..1 loop brightness, soft 0..1 how rounded the pluck is, pos pick position, t60 ring time (s), damp_at sample.
void pluck(double *out, int n, const double *hz, const int *ev_t, const double *ev_v, int ne, double t60, double bright,
           double soft, double pos, int damp_at, double damp_t60, uint32_t seed) {
  rs = seed | 1;
  int N = 4096; double *d = calloc(N, sizeof(double)); int w = 0;
  double lp = 0, dc_x = 0, dc_y = 0, a = 0.02 + 0.6 * (1 - bright);
  double *ex = calloc(n, sizeof(double));
  for (int e = 0; e < ne; e++) {
    double P = SR / hz[ev_t[e] < n ? ev_t[e] : n - 1]; int L = (int)P; double y1 = 0, y2 = 0;
    double c = exp(-6.28318 * (900 + 9000 * (1 - soft) * (0.35 + 0.65 * ev_v[e])) / SR);
    double *b = calloc(L + 1, sizeof(double));
    double mean = 0;
    for (int i = 0; i < L; i++) {  // a rounded triangle (the string pulled aside) plus some scrape
      double x = (double)i / L; double tri = x < pos ? x / pos : (1 - x) / (1 - pos);
      double v = 0.75 * (tri - 0.5) * 2 + (0.25 + 0.5 * (1 - soft)) * rnd();
      y1 = c * y1 + (1 - c) * v; y2 = c * y2 + (1 - c) * y1; b[i] = y2; mean += y2;
    }
    mean /= L > 0 ? L : 1;
    int k = (int)(pos * P); if (k < 1) k = 1;
    for (int i = 0; i < L + k; i++) {
      int t = ev_t[e] + i; if (t >= n) break;
      double v = i < L ? b[i] - mean : 0; if (i >= k && i - k < L) v -= 0.8 * (b[i - k] - mean);
      ex[t] += v * ev_v[e];
    }
    free(b);
  }
  for (int i = 0; i < n; i++) {
    double f = hz[i], P = SR / f, T = i >= damp_at ? damp_t60 : t60;
    double g = pow(10, -3.0 / (T * f));
    double D = P - a / (1 - a) - 1.0; if (D < 2) D = 2;
    int di = (int)D; double fr = D - di;
    // 4-point Lagrange read
    double xm = d[(w - di + 1 + N) & (N - 1)], x0 = d[(w - di + N) & (N - 1)], x1 = d[(w - di - 1 + N) & (N - 1)], x2 = d[(w - di - 2 + N) & (N - 1)];
    double r = xm * (-fr * (fr - 1) * (fr - 2) / 6) + x0 * ((fr + 1) * (fr - 1) * (fr - 2) / 2) + x1 * (-(fr + 1) * fr * (fr - 2) / 2) + x2 * ((fr + 1) * fr * (fr - 1) / 6);
    lp = a * lp + (1 - a) * r;
    double y = g * lp + ex[i];
    dc_y = y - dc_x + 0.9985 * dc_y; dc_x = y;
    w = (w + 1) & (N - 1); d[w] = y;
    out[i] = dc_y;
  }
  free(d); free(ex);
}

static double blep(double t, double dt) {
  if (t < dt) { t /= dt; return t + t - t * t - 1; }
  if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; }
  return 0;
}
// Band-limited saw (shape 0) .. pulse (shape 1, width pw) following hz per sample.
void osc(double *out, int n, const double *hz, double shape, double pw, double ph) {
  for (int i = 0; i < n; i++) {
    double dt = hz[i] / SR; ph += dt; if (ph >= 1) ph -= 1;
    double saw = 2 * ph - 1 - blep(ph, dt);
    double q = ph + 1 - pw; if (q >= 1) q -= 1;
    double saw2 = 2 * q - 1 - blep(q, dt);
    out[i] = (1 - shape) * saw + shape * (saw - saw2);
  }
}
// Four-pole ladder low-pass with a soft clip inside; cut = cutoff per sample, res 0..4. Two passes per sample.
void ladder(double *x, int n, const double *cut, double res, double drive) {
  double s[4] = {0, 0, 0, 0};
  for (int i = 0; i < n; i++) {
    double g = 1 - exp(-6.283185 * fmin(cut[i], 18000) / (2 * SR));
    for (int k = 0; k < 2; k++) {
      double u = tanh(drive * x[i] * (1 + 0.35 * res) - res * s[3]);
      s[0] += g * (u - s[0]); s[1] += g * (s[0] - s[1]); s[2] += g * (s[1] - s[2]); s[3] += g * (s[2] - s[3]);
    }
    x[i] = s[3];
  }
}
// State-variable filter with moving cutoff: mode 0 low, 1 band, 2 high.
void svf(double *x, int n, const double *cut, double q, int mode) {
  double a = 0, b = 0, k = 1 / q;
  for (int i = 0; i < n; i++) {
    double g = tan(3.14159265 * fmin(cut[i], 20000) / SR), h = 1 / (1 + g * (g + k));
    double v3 = x[i] - b, v1 = h * (a + g * v3), v2 = b + g * v1;
    a = 2 * v1 - a; b = 2 * v2 - b;
    x[i] = mode == 0 ? v2 : mode == 1 ? k * v1 : x[i] - k * v1 - v2;
  }
}
void biquad(double *x, int n, double b0, double b1, double b2, double a1, double a2) {
  double z1 = 0, z2 = 0;
  for (int i = 0; i < n; i++) { double y = b0 * x[i] + z1; z1 = b1 * x[i] - a1 * y + z2; z2 = b2 * x[i] - a2 * y; x[i] = y; }
}
// Stereo-linked feed-forward compressor. key: level it listens to.
void comp(double *l, double *r, const double *key, int n, double thr_db, double ratio, double att, double rel, double knee) {
  double e = 0, ca = exp(-1 / (att * SR)), cr = exp(-1 / (rel * SR));
  for (int i = 0; i < n; i++) {
    double v = 20 * log10(fabs(key[i]) + 1e-9), over = v - thr_db, gr;
    if (over < -knee / 2) gr = 0; else if (over < knee / 2) gr = (over + knee / 2) * (over + knee / 2) / (2 * knee); else gr = over;
    gr *= 1 - 1 / ratio;
    e = gr > e ? ca * e + (1 - ca) * gr : cr * e + (1 - cr) * gr;
    double g = pow(10, -e / 20); l[i] *= g; r[i] *= g;
  }
}
