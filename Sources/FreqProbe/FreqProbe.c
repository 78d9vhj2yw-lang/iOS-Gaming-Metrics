#include "FreqProbe.h"
#include <mach/mach_time.h>

#define A1  "add %[x], %[x], #1\n\t"
#define A4  A1 A1 A1 A1
#define A8  A4 A4
#define A32 A8 A8 A8 A8

double fp_measure_slice_ghz(uint64_t iterations, double cycles_per_add) {
#if defined(__aarch64__)
    static mach_timebase_info_data_t tb;
    if (tb.denom == 0) mach_timebase_info(&tb);

    uint64_t x = 0, n = iterations;
    uint64_t t0 = mach_absolute_time();
    __asm__ volatile(
        "1:\n\t"
        A32
        "subs %[n], %[n], #1\n\t"
        "b.ne 1b\n\t"
        : [x] "+r"(x), [n] "+r"(n)
        :
        : "cc");
    uint64_t t1 = mach_absolute_time();

    double ns = (double)(t1 - t0) * (double)tb.numer / (double)tb.denom;
    if (ns <= 0.0) return 0.0;
    double cycles = (double)iterations * 32.0 * cycles_per_add;
    return cycles / ns; /* ciclos por nanosegundo == GHz */
#else
    (void)iterations; (void)cycles_per_add;
    return 0.0; /* simulador x86_64: no hay medición válida */
#endif
}
