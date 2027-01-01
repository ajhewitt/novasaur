// Brush strokes: the anisotropic Kuwahara filter by Kyprianidis et al. with polynomial weights.
//
// Around every pixel lies an ellipse that follows the edges of the picture, cut into eight sectors. Each sector has a
// mean and a variance, and the calm ones count most. So colors run along the shapes, but not across an edge.
//
//   im      the picture, 3 values per pixel
//   tx, ty  direction along the edge, length 1
//   thin    0: no direction, a circle. 1: a clear edge, a long ellipse
//   radius  in pixels. sharp: how much calm sectors are preferred
#include <math.h>

#define SECTORS 8
static float square(float v) { return v * v; }
static float positive(float v) { return v > 0 ? v : 0; }
static int within(int v, int n) { return v < 0 ? 0 : v >= n ? n - 1 : v; }

void brush(const float *im, const float *tx, const float *ty, const float *thin, int w, int h, float radius, float sharp, float *out) {
  const float zeta = 2 / (radius > 1 ? radius : 1), eighth = 3.14159265f / 8;
  const float eta = (2 + cosf(eighth)) / square(sinf(eighth));
  #pragma omp parallel for schedule(dynamic, 8)
  for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
    const int here = y * w + x;
    const float c = tx[here], s = ty[here];
    const float a = radius * fminf(2, 1 + thin[here]), b = radius * fmaxf(0.5f, 1 / (1 + thin[here]));       // the ellipse
    const int mx = sqrtf(square(a * c) + square(b * s)) + 0.5f, my = sqrtf(square(a * s) + square(b * c)) + 0.5f;
    float sum[SECTORS][3] = {{0}}, squares[SECTORS][3] = {{0}}, weight[SECTORS] = {0};

    for (int dy = -my; dy <= my; dy++) for (int dx = -mx; dx <= mx; dx++) {
      const float u = (c * dx + s * dy) * 0.5f / a, v = (-s * dx + c * dy) * 0.5f / b;                       // in the ellipse, 0.5 at its edge
      if (u * u + v * v > 0.25f) continue;
      const float *p = im + 3 * (within(y + dy, h) * w + within(x + dx, w));
      float part[SECTORS], all = 0;
      for (int turn = 0; turn < 2; turn++) {                                                                 // four sectors, then four between them
        const float q = turn ? 0.70710678f * (u - v) : u, r = turn ? 0.70710678f * (u + v) : v;
        const float flat = zeta - eta * q * q, tall = zeta - eta * r * r;
        part[turn] = square(positive(r + flat)); part[turn + 2] = square(positive(tall - q));
        part[turn + 4] = square(positive(flat - r)); part[turn + 6] = square(positive(tall + q));
      }
      for (int k = 0; k < SECTORS; k++) all += part[k];
      if (all <= 0) continue;
      const float g = expf(-3.125f * (u * u + v * v)) / all;
      for (int k = 0; k < SECTORS; k++) {
        const float f = part[k] * g;
        for (int j = 0; j < 3; j++) { sum[k][j] += p[j] * f; squares[k][j] += p[j] * p[j] * f; }
        weight[k] += f;
      }
    }

    float mixed[3] = {0}, all = 0;
    for (int k = 0; k < SECTORS; k++) if (weight[k] > 0) {
      float variance = 0;
      for (int j = 0; j < 3; j++) { sum[k][j] /= weight[k]; variance += fabsf(squares[k][j] / weight[k] - square(sum[k][j])); }
      const float f = 1 / (1 + powf(1020 * variance, 0.5f * sharp));
      for (int j = 0; j < 3; j++) mixed[j] += sum[k][j] * f;
      all += f;
    }
    for (int j = 0; j < 3; j++) out[3 * here + j] = all > 0 ? mixed[j] / all : im[3 * here + j];
  }
}
