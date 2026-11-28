// tb_exhaustive.cpp -- exhaustive check of the 9-trit 2B1T adder: all 3^9 * 3^9 * 3 = 3^19 inputs
#include "Vtadd.h"
#include "verilated.h"
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <vector>

static const int N = 9, P = 19683;                      // 3^9
int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vtadd* top = new Vtadd;
    std::vector<uint32_t> enc(P); std::vector<int> val(P);
    for (int i = 0; i < P; ++i) {                        // index i <-> value v = i - 9841
        int v = i - (P - 1) / 2, x = v; uint32_t w = 0;
        for (int k = 0; k < N; ++k) {
            int r = ((x % 3) + 3) % 3;
            if (r == 1)      { w |= 1u << (2 * k);     x = (x - 1) / 3; }   // +1 -> 01
            else if (r == 2) { w |= 2u << (2 * k);     x = (x + 1) / 3; }   // -1 -> 10
            else             {                         x = x / 3;       }
        }
        enc[i] = w; val[i] = v;
    }
    std::vector<int32_t> dec(1u << (2 * N)); std::vector<uint8_t> ok(1u << (2 * N));
    for (uint32_t w = 0; w < (1u << (2 * N)); ++w) {     // 2B1T word -> value, validity flag
        int acc = 0; bool valid = true;
        for (int k = N - 1; k >= 0; --k) {
            uint32_t t = (w >> (2 * k)) & 3u;
            if (t == 3u) valid = false;
            acc = acc * 3 + (int)(t & 1u) - (int)(t >> 1);
        }
        dec[w] = acc; ok[w] = valid;
    }
    const uint8_t cenc[3] = {2u, 0u, 1u}; const int cval[3] = {-1, 0, 1};
    uint64_t n = 0, bad = 0, invalid = 0;
    auto t0 = std::chrono::steady_clock::now();
    for (int i = 0; i < P; ++i) {
        top->a = enc[i];
        for (int j = 0; j < P; ++j) {
            top->b = enc[j];
            for (int c = 0; c < 3; ++c) {
                top->ci = cenc[c];
                top->eval();
                uint32_t s = top->s, co = top->co;
                if (!ok[s] || co == 3u) ++invalid;
                int lhs = dec[s] + P * ((int)(co & 1u) - (int)(co >> 1));
                if (lhs != val[i] + val[j] + cval[c]) ++bad;
                ++n;
            }
        }
    }
    double dt = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    std::printf("vectors=%llu mismatches=%llu invalid_outputs=%llu time=%.1f s (%.1f Mvec/s)\n",
                (unsigned long long)n, (unsigned long long)bad, (unsigned long long)invalid, dt, n / dt / 1e6);
    delete top;
    return bad || invalid ? 1 : 0;
}
