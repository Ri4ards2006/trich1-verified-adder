// tb_bist.cpp -- Verilator testbench for bist_top in SIM mode (clk = test clock = 27 MHz domain).
// Decodes the UART output (234 clocks per bit) and stops after the first report line.
#include "Vbist_top.h"
#include "verilated.h"
#include <chrono>
#include <cstdio>
#include <string>

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Vbist_top* t = new Vbist_top;
    const int DIV = 234;
    std::string line;
    unsigned long long cyc = 0, limit = 1300000000ULL;
    int state = 0, cnt = 0, bit = 0, byte = 0, lines = 0;
    int prev = 1;
    auto t0 = std::chrono::steady_clock::now();
    t->clk = 0; t->eval();
    while (cyc < limit) {
        t->clk = 1; t->eval();
        t->clk = 0; t->eval();
        ++cyc;
        int tx = t->uart_tx;
        // simple UART receiver: wait for falling edge, sample in the middle of each bit
        if (state == 0) { if (prev == 1 && tx == 0) { state = 1; cnt = DIV / 2; } }
        else if (--cnt == 0) {
            if (state == 1) { state = 2; bit = 0; byte = 0; cnt = DIV; }
            else if (state == 2) { byte |= (tx & 1) << bit; if (++bit == 8) state = 3; cnt = DIV; }
            else { state = 0;
                   if (byte == '\n') { printf("[cycle %llu] %s\n", cyc, line.c_str()); line.clear(); if (++lines == 1) break; }
                   else if (byte != '\r') line.push_back((char)byte); }
        }
        prev = tx;
    }
    double dt = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
    printf("simulated %llu cycles in %.1f s (%.1f Mcyc/s), leds=0x%02x\n", cyc, dt, cyc / dt / 1e6, t->led);
    delete t;
    return lines ? 0 : 1;
}
