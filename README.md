<div align="center">

<img src="assets/USBLadk-mini.png" alt="Logo oficial USBLadk" width="175">

# ⚡ USBLadk

### Tu imagen. Tu USB. Tu arranque.

**Crea memorias USB de arranque con una interfaz simple, moderna y de código abierto.**

Compatible con **Linux · Windows · Android** *(v0.1.0 experimental)*

<br>

[![GitHub Actions](https://github.com/programador777lolxddd-dot/USBLadk/actions/workflows/build.yml/badge.svg)](https://github.com/programador777lolxddd-dot/USBLadk/actions/workflows/build.yml)
![Flutter](https://img.shields.io/badge/Flutter-multiplataforma-02569B?logo=flutter&logoColor=white)
![Versión](https://img.shields.io/badge/versi%C3%B3n-0.1.0-14B8FF)
[![Apache License 2.0](https://img.shields.io/badge/licencia-Apache--2.0-8A63D2)](LICENSE)

**[📦 Obtener la app](#-descargas) · [✨ Funciones](#-características) · [🛠️ Compilar](#%EF%B8%8F-compilar-desde-el-c%C3%B3digo) · [🛡️ Seguridad](#%EF%B8%8F-seguridad)**

</div>

---

## 🌌 ¿Qué es USBLadk?

**USBLadk** es una herramienta libre para escribir imágenes **ISO** e **IMG** directamente en memorias USB. Su objetivo es que preparar un medio de arranque sea fácil de entender, sin menús complicados.

<div align="center">

**📁 ISO / IMG → ⚡ USBLadk → 🔌 Memoria USB**

</div>

> **Estado del proyecto:** versión **0.1.0 experimental**. Las compilaciones automáticas han pasado, pero todavía falta validar la grabación y el arranque con hardware USB real en los diferentes sistemas.

## ✨ Características

| | Función | Descripción |
|:---:|---|---|
| 📂 | **ISO e IMG** | Selección de imágenes locales para grabar. |
| 🔌 | **Detección de USB** | Lista dispositivos externos compatibles. |
| 🔎 | **Comprobación de tamaño** | Rechaza imágenes vacías o mayores que la capacidad de destino. |
| 🛡️ | **Confirmación antes de borrar** | Exige escribir **BORRAR** antes de sobrescribir datos. |
| 📊 | **Progreso de escritura** | Muestra el avance cuando el sistema lo permite. |
| 🎨 | **Interfaz moderna** | Aplicación Flutter con tema oscuro. |
| 🌍 | **Varias plataformas** | Motores específicos para Linux, Windows y Android. |

---

## 📦 Descargas

Las nuevas compilaciones se publicarán mediante **GitHub Actions**. Consulta [la página oficial](https://usbladk.vercel.app/) para descargar los paquetes disponibles. Los enlaces anteriores de GitLab se mantienen temporalmente como respaldo.

| Sistema | Paquete | Descarga | Estado |
|---|---|---|---|
| 🐧 **Linux x64** | Carpeta de aplicación comprimida | [Descargar Linux](https://gitlab.com/Xevrion/usbladk/-/jobs/artifacts/main/download?job=build_linux) | Compila |
| 🪟 **Windows x64** | Aplicación y archivos necesarios | [Descargar Windows](https://gitlab.com/Xevrion/usbladk/-/jobs/artifacts/main/download?job=build_windows) | Compila |
| 🤖 **Android** | `USBLadk-Android-debug.apk` | [Descargar APK](https://gitlab.com/Xevrion/usbladk/-/jobs/artifacts/main/download?job=build_android) | Compila · experimental |

**También puedes revisar todas las compilaciones en [GitHub Actions](https://github.com/programador777lolxddd-dot/USBLadk/actions).**

<details>
<summary><strong>📋 Requisitos y observaciones por sistema</strong></summary>

- **Linux:** la escritura usa `pkexec`, `dd` y `udisksctl`. Necesita las herramientas del sistema y autorización de administrador.
- **Windows:** el acceso al disco físico necesita ejecutar la aplicación como administrador. Algunos dispositivos requieren desmontaje manual.
- **Android:** se necesita **USB OTG**, permisos del sistema y una memoria USB mass-storage compatible. El APK publicado es de **pruebas (debug)**, no de Google Play.

</details>

## 🧭 Cómo funciona

1. **📂 Elige tu imagen:** selecciona un archivo `.iso` o `.img`.
2. **🔌 Conecta una memoria USB:** usa una unidad que puedas borrar por completo.
3. **🔎 Busca dispositivos:** comprueba cuidadosamente el nombre y la capacidad.
4. **🛡️ Confirma la operación:** escribe `BORRAR` en el cuadro de seguridad.
5. **⚡ Inicia la escritura:** no desconectes la unidad durante el proceso.
6. **✅ Finaliza:** cuando termine, expulsa el dispositivo de forma segura.

> **⚠️ Advertencia importante**
>
> Grabar una imagen **sobrescribe los datos y las particiones del USB seleccionado**. Haz una copia de los archivos que quieras conservar. La detección automática no sustituye la comprobación manual del destino. **No uses discos con información importante para las primeras pruebas.**

---

## 🛠️ Compilar desde el código

Requiere el [SDK oficial de Flutter](https://docs.flutter.dev/get-started/install) y las herramientas nativas de la plataforma en que vayas a compilar.

```bash
git clone https://github.com/programador777lolxddd-dot/USBLadk.git
cd USBLadk
flutter create --platforms=linux,windows,android --org com.usbladk --project-name usbladk .
python3 scripts/bootstrap_android.py
flutter pub get
```

**Generar la app** para tu plataforma:

```bash
flutter build linux --release
# o
flutter build windows --release
# o
flutter build apk --debug
```

En **Windows**, usa PowerShell y reemplaza `python3` por `python`. El paso `bootstrap_android.py` integra el código Kotlin del motor USB OTG; es necesario al preparar el proyecto Android.

### 🧩 Estructura del proyecto

```text
USBLadk/
├── assets/
│   ├── USBLadk-mini.png      # Logo oficial PNG (256x256)
│   ├── usbladk.svg           # Variante SVG anterior
│   └── windows_flash.ps1     # Escritura en Windows
├── lib/
│   ├── main.dart             # Interfaz Flutter
│   └── services/
│       └── usb_service.dart  # Gestión de imágenes y unidades USB
├── native/
│   └── android/
│       └── MainActivity.kt   # Integración Android OTG
├── scripts/
│   └── bootstrap_android.py  # Preparación Android
├── test/
├── .github/workflows/        # Compilaciones en la nube
├── .gitlab-ci.yml            # Configuración anterior
├── LICENSE
└── README.md
```

## 🛡️ Seguridad y limitaciones

- El programa intenta mostrar **solo unidades USB** y vuelve a comprobar el destino antes de grabar.
- En Linux bloquea determinadas particiones del sistema; en Windows comprueba las marcas de disco de arranque/sistema.
- Es posible que una imagen se copie correctamente pero **no sea arrancable**: también depende de su formato y del firmware de la computadora.
- La compatibilidad con memorias, controladores y teléfonos **aún necesita pruebas físicas**.

## 🤝 Contribuir

¿Encontraste un error? Abre un [issue](https://github.com/programador777lolxddd-dot/USBLadk/issues), indica el sistema operativo y explica cómo reproducirlo, evitando publicar datos privados.

Las mejoras de seguridad, compatibilidad, traducciones y diseño son bienvenidas.

---

<div align="center">

**USBLadk** · Hecho con Flutter · **Open Source**

📜 Distribuido bajo la **[Apache License 2.0](LICENSE)**

**Xevrion Dev · 2026**

<sub>Un proyecto para preparar memorias de arranque con más claridad y control.</sub>

</div>
