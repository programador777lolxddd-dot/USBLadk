<div align="center">

<img src="assets/usbladk.svg" alt="USBLadk" width="116">

# USBLadk

**Tu imagen. Tu USB. Tu arranque.**

Aplicación de código abierto para grabar imágenes **ISO / IMG** en memorias USB desde **Linux, Windows y Android**.

[![GitLab CI](https://gitlab.com/Xevrion/usbladk/badges/main/pipeline.svg)](https://gitlab.com/Xevrion/usbladk/-/pipelines)
![Version](https://img.shields.io/badge/version-0.1.0-14b8ff)
[![Apache 2.0](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)

[Descargas de CI](https://gitlab.com/Xevrion/usbladk/-/pipelines) · [Código fuente](https://gitlab.com/Xevrion/usbladk) · [Reportar error](https://gitlab.com/Xevrion/usbladk/-/issues)

</div>

---

## ¿Qué puede hacer?

- **ISO / IMG:** seleccionar una imagen local y validar su tamaño.
- **USB real:** detectar unidades USB, sin presentar discos internos como destino.
- **Protección:** confirmación explícita, tamaño comprobado y advertencias antes de sobrescribir.
- **Escritura por bloques:** no se limita a copiar el archivo ISO a la memoria.
- **Progreso:** indicador durante el proceso (cuando el sistema lo permite).
- **Multiplataforma:** interfaz Flutter y motores específicos para cada sistema.

## Compatibilidad actual (0.1.0)

| Plataforma | Generación CI | Escritura | Notas |
|---|---|---|---|
| Linux | Bundle x64 | Sí, mediante `pkexec` + `dd` | Requiere polkit y `udisksctl` para desmontar particiones. |
| Windows | Bundle x64 | Experimental | Ejecutar como administrador; algunas unidades requieren desmontaje manual. |
| Android | APK debug | Experimental | Requiere adaptador **OTG**, permiso USB y dispositivo mass-storage compatible; no hay soporte sin USB físico conectado. |

**Importante:** que una imagen se grabe correctamente no garantiza que sea arrancable. Depende de la ISO/IMG y del firmware de la PC.

## Instalación y compilación

Abre **CI/CD → Pipelines** en GitLab y selecciona una ejecución exitosa. Descarga los **artifacts** de `build_linux`, `build_windows` o `build_android`. El APK es de pruebas (debug), no una versión de Play Store.

Para ejecutar localmente necesitas Flutter SDK, y para generar los archivos nativos por primera vez:

```bash
flutter create --platforms=linux,windows,android --org com.usbladk --project-name usbladk .
python3 scripts/bootstrap_android.py
flutter pub get
flutter run -d linux
```

En Windows, ejecuta los comandos en PowerShell y sustituye `python3` por `python`. El paso `bootstrap_android.py` instala el código Kotlin para USB host.

**No conectes un USB que tenga archivos importantes.** Una grabación sobrescribe sus particiones y datos.

## Uso

1. Conecta una memoria USB que puedas borrar.
2. Elige una imagen `.iso` o `.img`.
3. Pulsa **Buscar dispositivos** y selecciona el USB correspondiente.
4. Revisa nombre y capacidad; confirma la operación escribiendo **BORRAR**.
5. Inicia el proceso, espera la finalización y expulsa el dispositivo de forma segura.

## Seguridad

El programa rechaza imágenes mayores que el dispositivo, no lista discos locales internos y vuelve a comprobar el destino antes de escribir. En Linux evita dispositivos que tengan puntos de montaje del sistema; en Windows evita discos identificados como de arranque/sistema. La detección no es infalible: **verifica siempre qué unidad seleccionaste**. No se han realizado pruebas físicas en todos los dispositivos o sistemas.

**Android:** muchos teléfonos no admiten dispositivos USB sin OTG; la app no puede inventar esa capacidad. El acceso USB depende de permisos del sistema.

## Arquitectura

```text
lib/
  main.dart                Interfaz y confirmación
  services/usb_service.dart Motor Linux, Windows y canal Android
native/android/
  MainActivity.kt           Motor Android USB host
scripts/
  bootstrap_android.py      Integra el motor Android al proyecto Flutter
assets/
  windows_flash.ps1         Grabador Windows (requiere permisos de administrador)
.gitlab-ci.yml              Builds en la nube
```

## Contribuir

Abre un issue, documenta el sistema operativo y adjunta mensajes de error (sin información privada). Se agradecen pruebas con memorias desechables, correcciones y mejoras de accesibilidad.

**Licencia:** Apache 2.0 · **Autor:** Xevrion Dev · **Estado:** 0.1.0 experimental
