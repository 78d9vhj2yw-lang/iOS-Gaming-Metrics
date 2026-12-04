# RM Monitor — monitor de hardware para iPhone 16 (A18)

> **Estado:** código escrito pero **NO compilado ni probado** en un iPhone (se generó sin Xcode). Espera errores menores de compilación y valida cada lectura en tu dispositivo.

## 1. Veredicto

**¿Se puede tener un monitor de GHz del CPU en tiempo real en un iPhone 16?**

- **Frecuencia instantánea REAL (la del juego, por núcleo): no, con los medios actuales.** Requiere contadores PMU / kperf (privilegios root) o acceso a servicios internos de gestión de energía; una app normal no los tiene. En el hilo del foro de Apple donde alguien pregunta justo esto con un iPhone 17 Pro, no aparece ninguna API oficial (developer.apple.com/forums/thread/817836).
- **Frecuencia ESTIMADA: sí.** Un microbenchmark de ADD dependientes mide los GHz que un núcleo alcanza *mientras corre la sonda*. Sirve como indicador de **margen de frecuencia / throttling**, no como lectura de lo que hace el juego.
- **Jailbreak (enfoque C): no existe para A18.** A fecha de dic-2026 no hay jailbreak público para iPhone 16/17 (A18/A19). Dopamine 3.0 llega a iOS 26.0–26.0.1 solo en A12/A13 (iclarified.com/jailbreak, theapplewiki.com/wiki/jailbreak). TrollStore tampoco funciona en iOS 18+. No ejecuté ni preparé ningún exploit.

## 2. Qué mide el prototipo (por etiqueta)

| Métrica | Etiqueta | Cómo |
|---|---|---|
| GHz "clase P" | ESTIMADO | `FreqProbe.c`: cadena de 32 ADD dependientes × N, tiempo con `mach_absolute_time`. Hilo QoS `userInteractive` |
| GHz "clase E" | ESTIMADO | Igual con QoS `background`. Si > 2.6 GHz el hilo corrió con seguridad en núcleo P |
| Margen vs 4.05 GHz | ESTIMADO | 4.05 GHz es cifra **no oficial** de prensa |
| Utilización por núcleo | REAL | `host_processor_info` |
| RAM de la app | REAL | `task_vm_info.phys_footprint` |
| RAM sistema usada | ESTIMADO | active+wired+compressor (definición propia) |
| Desglose RAM | REAL (contadores Mach) | active, inactive, wired, compressor y free; global, no por proceso |
| RAM del juego / otras apps | N/D en la app iOS | el sandbox no permite consultar la huella de memoria de otros procesos |
| Estado térmico | REAL | `ProcessInfo.thermalState` (4 niveles, sin °C) |
| FPS | REAL, **solo esta app** | `CADisplayLink`; no mide otros juegos |
| Temp. batería, potencia | EXPERIMENTAL | IOKit vía `dlopen` (solo Debug, `PRIVATE_PROBES`). Sin verificar en iOS 18+ |
| Carga GPU | EXPERIMENTAL / N/D | `IOAccelerator.PerformanceStatistics`. Probablemente N/D |
| Frecuencia GPU, por núcleo real, PMU, potencia por componente | N/D | No accesibles sin privilegios |

La pestaña **Diagnóstico sysctl** muestra qué `hw.*` existen realmente en tu iPhone (por ejemplo `hw.perflevel0.logicalcpu`, `hw.cpufrequency`), sin suponer nada.

### Límites de la estimación (léelo)
1. **Efecto observador:** la sonda sube la frecuencia del núcleo. Mide "lo que puede alcanzar ahora", no la del juego.
2. **No se fija el núcleo:** QoS solo sesga la planificación.
3. **Supone 1 ciclo por ADD dependiente.** Calibración: con el teléfono frío y sondeando P, la lectura máxima debería rondar ~4 GHz. Si sale ~2× o ~½×, ajusta `cyclesPerAdd` en `FrequencyProbe.swift`.
4. **Resolución:** 4 rodajas de ~1 ms; la primera puede ir por debajo mientras el governor sube.
5. Duty cycle de la sonda ≈ 5–10 %. Se puede desactivar con el interruptor.

## 3. Métodos investigados

| Método | Resultado |
|---|---|
| APIs públicas (ProcessInfo, MetricKit, Mach, UIDevice) | CPU%, RAM, térmico 4 niveles, batería. **Sin GHz** |
| `sysctl` | Útil para topología (`hw.perflevel*`); no da frecuencia actual. Comprobar con el diagnóstico de la app |
| IOKit / IORegistry | Batería y quizá estadísticas de acelerador; las tablas DVFS (voltage-states) darían frecuencias *máximas/discretas*, no la actual. Sandbox limita; sin verificar |
| PMU / kperf / kpc | Requiere root + entitlements privados. Solo jailbreak o herramientas de Apple |
| Instruments (Mac + USB) | Contadores de CPU y Game Performance; no hay contador de frecuencia documentado. Fuera de la app, requiere Mac |
| Metal Performance HUD | FPS/GPU time reales, pero **solo en apps que compilas e instalas tú** (Ajustes > Desarrollador > Graphics HUD); no en juegos de terceros (doc. Apple "Monitoring your Metal app's graphics performance") |
| Performance Trace (WWDC26 sesión 388) | Pista a investigar: grabación con lookback en iOS vía ajustes de desarrollador; no verificado si cubre juegos de terceros |
| Jailbreak + tweak | Descartado en iPhone 16 (no existe). Diseño para dispositivos soportados en §6 |

## 4. Mantener el monitor visible mientras juegas

| Vía | Veredicto |
|---|---|
| **PiP con contenido propio** (`AVSampleBufferDisplayLayer`) | Técnicamente viable: proyectos open source lo usan para relojes flotantes (github.com/Luffky/gaber). Implementado. Riesgos: revisión de App Store, ventana pequeña, sin interacción, hay que **probarlo sobre un juego real** |
| Live Activity / Dynamic Island | Viable para valores aproximados; límites de frecuencia de actualización impuestos por el sistema, no es 2 Hz fiable. No implementado (fase 2, requiere widget extension) |
| Widgets | No son tiempo real |
| Overlay genérico / Accesibilidad | Sin API pública para dibujar sobre otras apps. Apple lo confirma indirectamente en foros (no hay control de accesibilidad para esto) |
| Jailbreak (SpringBoard/tweak) | Único método de overlay verdadero; no disponible en A18 |


### RAM: desglose y límites
La tarjeta RAM abre una hoja con la huella física de RM Monitor y los contadores globales de memoria activa, inactiva, cableada, comprimida y libre. **No son categorías exclusivas por app**: las estadísticas globales pueden incluir al juego, otras apps y servicios del sistema. La app no puede consultar por sí sola cuánta RAM exacta usa el juego ni cada otra app; esos renglones se muestran como N/D para no inventar cifras. No sumes la huella de RM Monitor a los contadores globales: ya está incluida en ellos.

### Modo Juego y uso encima de un juego
iOS administra Game Mode automáticamente al abrir un juego compatible. Apple no ofrece una API pública para que una app de terceros lo active o cambie directamente. El botón **Preparar monitor para jugar** desactiva la sonda sintética de CPU y solicita el PiP; después cambia manualmente al juego. El PiP puede seguir visible, pero iOS puede suspender la app o limitar los temporizadores y la consulta de métricas cuando está en segundo plano. Por eso no se promete muestreo continuo hasta validarlo en el iPhone real.

## 5. Comparativa de enfoques

| | A. App convencional | B. Avanzada (IOKit/dlopen, no convencional) | C. Jailbreak |
|---|---|---|---|
| Métricas | CPU%, RAM, térmico, FPS propio, GHz estimado | + temp. batería/potencia (si el sandbox lo permite), ¿GPU%? | + PMU, frecuencias reales, FPS global |
| Precisión GHz | Estimada (±, con efecto observador) | Igual; tablas DVFS solo dan máximos | Real |
| Compatibilidad | iOS 17+ (probado en diseño para 17–27) | Mismo; APIs sin documentar pueden romper entre versiones | **iPhone 16: ninguna** |
| Herramientas | Xcode + cuenta Apple (gratis vale 7 días) | Igual (solo builds de desarrollo) | No existen para A18 |
| Dificultad | Media | Media-alta, resultados inciertos | Alta y hoy imposible |
| App Store | Sí (PiP: riesgo) | **No** (APIs privadas) | No |

**Elegido: A + sondas opcionales de B (solo Debug).** Es lo único ejecutable en un iPhone 16 sin modificarlo.

## 6. Diseño para jailbreak (sin código)
No incluyo implementación porque ningún iPhone 16 puede ejecutarla ni probarla. Diseño para A12/A13 (iOS 26.0.x con Dopamine 3.0) o equivalentes: daemon rootless en C que habilite contadores con `kperf/kpc` (cycles, instructions), calcule frecuencia = cycles/Δt por CPU, y publique por socket UNIX; un tweak de SpringBoard dibuja el overlay. Tendría que ser un proyecto aparte y solo con tu autorización explícita sobre un dispositivo soportado.

## 7. Compilar, instalar, probar
1. Instala Xcode 16+ y XcodeGen (`brew install xcodegen`).
2. En la carpeta: `xcodegen generate` → abre `RedMagicMonitor.xcodeproj`.
3. Target > Signing & Capabilities: elige tu Team y cambia el Bundle ID.
4. Conecta el iPhone 16 (Modo Desarrollador activado), selecciona el dispositivo y ejecuta en **Debug**. Las sondas IOKit privadas están desactivadas por defecto; no se recomiendan para uso normal ni distribución.
5. No funciona en el simulador (x86/ARM Mac: la sonda devuelve 0 en x86 y el PiP no está soportado).

### Checklist de validación en tu iPhone
- [ ] Diagnóstico sysctl: ¿existen `hw.perflevel0.logicalcpu` / `hw.cpufrequency`?
- [ ] Sonda P en frío: ¿≈ 3.5–4.1 GHz? Si no, calibra `cyclesPerAdd`.
- [ ] Sonda E (background): ¿≈ 1–2.4 GHz o cae en P?
- [ ] Calienta el teléfono (juego 10+ min): ¿baja el margen y sube `thermalState`?
- [ ] ¿Temp. de batería / potencia aparecen o quedan N/D?
- [ ] PiP sobre un juego: ¿visible, y el muestreo continúa?
- [ ] Cuánto sube la sonda el consumo/temperatura (apágala y compara).

## 8. Estructura
```
Sources/FreqProbe/   sonda en C (ensamblador arm64)
Sources/App/         Models, FrequencyProbe, SystemReaders, PrivateProbes,
                     MetricsEngine, PiPOverlay, DashboardView, App
project.yml          proyecto XcodeGen
```


---

## 9. Ronda 2 de investigación: GPU, FPS de otras apps, historial

Fuentes revisadas: pymobiledevice3 (PR #1999 y docs), idb, py-ios-device, idevice (Rust, usado por StikDebug), foros de Apple, PerfDog/gameperf.

| Dato | ¿Alcanzable? | Cómo |
|---|---|---|
| **GPU %** (Device/Renderer/Tiler) | **Sí, con Developer Services (DVT)** | Canal `com.apple.instruments.server.services.graphics.opengl`. Requiere Modo Desarrollador + conexión de herramienta de desarrollo. Una app normal no puede abrirlo |
| **FPS de otras apps** | **Sí, con DVT** | `CoreAnimationFramesPerSecond` = fotogramas de **toda la pantalla**, así que refleja la app en primer plano. ~1 muestra/s, marca 0 con imagen estática. Probado por terceros en iOS 16.7; no verificado por mí en iOS 17+ |
| CPU/RAM por proceso | Sí, con DVT | `sysmontap` |
| **GHz del CPU** | **No** | Ningún canal DVT lo entrega. PMU/kpc exige entitlement privado; un reporte en foros de Apple muestra que Instruments puede fallar con "Operation not permitted" al configurar kpc |
| Frecuencia GPU | **No** | Ingeniero de Apple en foros: no hay forma de consultarla |
| Temperatura en °C | Solo vía IORegistry (`diagnostics_relay`) con herramientas de desarrollo | Apple DTS: no hay API soportada en la app |
| **Historial de GHz** | Sí (de la estimación) | Se guarda hasta ~1 h y se exporta a CSV desde la app |

### Qué integré
1. **companion/rm_companion.py**: lee `pymobiledevice3 developer dvt graphics` y sirve `GET /metrics` por HTTP. Su parser se probó sin dispositivo (selftest). **El flujo completo con un iPhone real no se ha probado.**
2. **App**: tarjeta "Fuente externa" donde escribes `IP:puerto`; GPU % y FPS de pantalla pasan a **REAL** cuando llegan datos recientes (< 3 s). Sin companion siguen N/D / solo-FPS-propio.
3. **Historial**: archivo de hasta 7 200 muestras (~1 h a 2 Hz) y botón **Exportar CSV** (GHz estimados, CPU, RAM, térmico, GPU, FPS). Columnas vacías = dato no disponible.

### Uso del companion
```bash
pip install -U pymobiledevice3
# iOS 17+ (otra terminal):  sudo pymobiledevice3 remote tunneld
python3 companion/rm_companion.py --tunnel     # iOS 16 o inferior: sin --tunnel
```
El script imprime `IP:puerto` (por defecto 8765) y genera un token aleatorio de acceso. Copia ambos en la app, en los campos de Companion. El iPhone y el ordenador deben estar en la misma Wi-Fi; acepta el permiso de red local. El iPhone debe seguir conectado por USB al ordenador; el juego se ejecuta en el propio iPhone.

**Seguridad:** `/metrics` requiere `Authorization: Bearer <token>`. No publiques el puerto en Internet ni compartas el token. Detén el companion con Ctrl+C. Puedes proporcionar un token propio con `--token` (mínimo 24 caracteres).

### Fase 3 (no implementada): todo en el iPhone, sin ordenador
La librería Rust `idevice` expone `dvt` (con `graphics` y `sysmontap`) y `diagnostics_relay`, y StikDebug demuestra el patrón en el dispositivo (archivo de emparejamiento + VPN loopback, iOS 17.4+). Integrarla requiere compilar la librería para iOS y enlazarla; no lo he hecho ni verificado que el canal gráfico funcione de este modo. Es la vía más prometedora para quitar el ordenador.
