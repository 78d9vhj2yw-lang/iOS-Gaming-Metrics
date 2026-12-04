# Compilar RM Monitor desde Windows con GitHub Actions

Este flujo compila en un runner macOS de GitHub y entrega un IPA **sin firma**. No requiere instalar macOS en la Lenovo. El IPA debe firmarse en Windows con AltServer/AltStore antes de instalarlo.

## 1. Crear repositorio

1. Entra a https://github.com/ e inicia sesión.
2. Pulsa **New repository**.
3. Nombre: `RedMagicMonitor`.
4. Recomiendo **Private** para no publicar el código. En repositorios privados el uso consume la cuota mensual de Actions; los runners macOS consumen cuota más rápido que Linux. En repositorios públicos, los runners estándar son gratuitos, pero cualquiera podrá ver el código.
5. Crea el repositorio sin README, .gitignore ni licencia.

## 2. Subir el proyecto

1. Descomprime este ZIP en Windows.
2. En el repositorio nuevo pulsa **Add file → Upload files**.
3. Sube el contenido de la carpeta `RedMagicMonitor` (incluido `.github`; si no aparece, activa mostrar archivos ocultos o usa GitHub Desktop).
4. Pulsa **Commit changes**.

La estructura en GitHub debe incluir en la raíz `project.yml`, `Sources/`, `companion/` y `.github/workflows/ios-build.yml`.

## 3. Ejecutar la compilación

1. Abre la pestaña **Actions** del repositorio.
2. Selecciona **Build RM Monitor for iPhone**.
3. Pulsa **Run workflow → Run workflow**.
4. Espera a que termine. Si falla, abre el trabajo `build` y revisa el paso rojo; descarga el log si hace falta.
5. Si termina en verde, abre el resultado de la ejecución y baja el artefacto `RedMagicMonitor-iOS-build`.
6. Descomprime el artefacto. Debe contener `RedMagicMonitor-unsigned.ipa`.

## 4. Firmar e instalar desde Windows con AltStore

1. Descarga AltStore/AltServer solo desde https://altstore.io/ y sigue la guía oficial de Windows: https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows
2. Instala iTunes e iCloud desde los enlaces de Apple indicados en la guía de AltStore (no las versiones Microsoft Store, si sigues el método clásico).
3. Instala AltServer, ejecútalo como administrador y conecta el iPhone por USB. Confía en el ordenador y habilita Wi-Fi Sync en iTunes.
4. Instala AltStore en el iPhone siguiendo la guía oficial.
5. En el iPhone abre AltStore → **My Apps** → botón **+** → selecciona `RedMagicMonitor-unsigned.ipa` desde Archivos (pásalo al iPhone con iCloud Drive, OneDrive o cable).
6. Deja que AltStore lo firme e instale. Si solicita iniciar sesión con Apple Account, hazlo dentro de AltStore/AltServer oficial; nunca envíes tu contraseña por chat.
7. Si iOS lo solicita, ve a **Ajustes → General → VPN y gestión de dispositivos** y confía en el perfil de desarrollador.

Con una cuenta Apple gratuita, las firmas de desarrollo caducan a los 7 días; tendrás que refrescar la app regularmente con AltStore/AltServer. Apple documenta este límite para Personal Team: https://developer.apple.com/help/account/basics/about-your-developer-account/.

## Importante

- El workflow **no firma** el IPA y no necesita certificados, contraseñas ni secretos de Apple en GitHub.
- No actives firma automática con secretos que no entiendas ni subas certificados privados a un repositorio.
- El primer build puede revelar errores de compilación: el proyecto no ha sido validado previamente en Xcode. Si falla, comparte el texto del primer error rojo (no datos privados).
- Compilar no garantiza que DVT, PiP ni el monitor flotante funcionen como se espera en iOS. Hay que probarlo en el iPhone real.
- La app usa red local para el companion. El companion Python se ejecuta en Windows por separado; no lo confundas con el build iOS.
