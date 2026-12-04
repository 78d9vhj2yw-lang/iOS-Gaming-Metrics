#ifndef FreqProbe_h
#define FreqProbe_h
#include <stdint.h>

/// Ejecuta `iterations` * 32 ADD dependientes en el hilo actual y devuelve GHz efectivos.
/// SUPUESTO: cada ADD dependiente tarda `cycles_per_add` ciclos (1.0 por defecto).
/// Es una ESTIMACIÓN: mide la frecuencia que el núcleo alcanza MIENTRAS corre la sonda.
double fp_measure_slice_ghz(uint64_t iterations, double cycles_per_add);

#endif
