# SHIELD Tablet K1 Optimized — Magisk Module

[![Magisk](https://img.shields.io/badge/Magisk-24%2B-green.svg)](https://github.com/topjohnwu/Magisk)
[![Android](https://img.shields.io/badge/Android-7.0%2B-blue.svg)](https://www.android.com/)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

> **Fusión optimizada** de `ram-tweaks` + `shield-tweaks` para NVIDIA SHIELD Tablet K1 (Tegra K1, 2GB RAM).  
> Un solo módulo que configura I/O, CPU, VM, ZRAM, LMK y swapfile de forma coherente.

---

## 📋 Tabla de Contenidos

- [Características](#-características)
- [Requisitos](#-requisitos)
- [Instalación](#-instalación)
- [Configuración Aplicada](#-configuración-aplicada)
- [Personalización](#-personalización)
- [Verificación](#-verificación)
- [Desinstalación](#-desinstalación)
- [Changelog](#-changelog)
- [Licencia](#-licencia)

---

## ✨ Características

| Área | Optimización |
|------|--------------|
| **I/O Scheduler** | `deadline` + `read_ahead_kb=256` (mejor latencia en eMMC que `cfq`) |
| **CPU Governor** | `interactive` tunado: hispeed=564MHz, target_load=85%, timer_rate=80ms |
| **VM / Memoria** | swappiness=80, vfs_cache_pressure=150, dirty_background_ratio=5% |
| **ZRAM** | 512 MB LZO (máx. kernel 3.10), prioridad 10 |
| **Swapfile** | 512 MB en `/data/swapfile`, prioridad 5 (después de ZRAM) |
| **LMK** | Adaptive + minfree=4/4/8/16/24/32 MB (equilibrado para 2GB) |
| **Red** | TCP buffers optimizados para WiFi móvil |

**Total swap efectivo: ~1 GB** (512 MB comprimido en RAM + 512 MB en disco)

---

## 📦 Requisitos

- **Dispositivo:** NVIDIA SHIELD Tablet K1 (`shieldtablet`, board `tn8`)
- **Kernel:** 3.10.96+ (stock o custom basado en stock)
- **Root:** Magisk 24+ (probado en Magisk 26+)
- **Android:** 7.0+ (probado en 8.1.0 / API 27)

> ⚠️ **No compatible** con dispositivos que no sean SHIELD Tablet K1 (tn8).

---

## 🚀 Instalación

### Opción A: Desde Magisk App (recomendado)

1. Descarga el último `shield-optimized-vX.X.zip` de [Releases](https://github.com/manuti/shield-optimized/releases)
2. Abre **Magisk App** → **Módulos** → **Instalar desde almacenamiento**
3. Selecciona el ZIP → **Reiniciar**

### Opción B: Instalación manual (ADB/Termux)

```bash
# Copiar ZIP al dispositivo
adb push shield-optimized-v1.0.zip /sdcard/

# Instalar via Magisk (requiere root)
adb shell su -c "magisk --install-module /sdcard/shield-optimized-v1.0.zip"

# Reiniciar
adb reboot
```

### Opción C: Compilar desde fuente

```bash
git clone https://github.com/manuti/shield-optimized.git
cd shield-optimized
./build.sh  # Genera ZIP en ./out/
```

---

## ⚙️ Configuración Aplicada

### I/O Scheduler (`deadline`)

```bash
# Aplicado a todos los mmcblk*
echo deadline > /sys/block/mmcblk*/queue/scheduler
echo 256 > /sys/block/mmcblk*/queue/read_ahead_kb
```

**Por qué:** `deadline` evita starvation de escrituras y reduce latencia en eMMC vs `cfq` (default). `read_ahead=256KB` mejora throughput secuencial.

---

### CPU Governor (`interactive` tunado)

```bash
# Ruta global en kernel 3.10: /sys/devices/system/cpu/cpufreq/interactive/
hispeed_freq        = 564000    # Frecuencia base para "high speed"
target_loads        = 85        # Subir frecuencia al 85% de carga
above_hispeed_delay = 20000     # 20ms antes de subir más
timer_rate          = 80000     # Muestreo cada 80ms
min_sample_time     = 40000     # Mínimo 40ms entre decisiones
go_hispeed_load     = 99        # Casi inmediato a hispeed_freq
io_is_busy          = 1         # I/O cuenta como carga CPU
boost               = 1         # Boost pulse habilitado
boostpulse_duration = 40000     # Duración boost 40ms
```

**Por qué:** Cortex-A15 responde bien a hispeed_freq conservador (564 MHz) con target_load alto (85%), evitando saltos bruscos a 2.2 GHz que disparan temperatura.

---

### VM / Memoria Virtual

```bash
swappiness              = 80      # Balance: swap antes de OOM, pero no demasiado agresivo
vfs_cache_pressure      = 150     # Reclaim dentry/inode > páginas anónimas
dirty_background_ratio  = 5       # Writeback temprano (evita stalls)
dirty_ratio             = 20      # Límite duro writeback
dirty_expire_centisecs  = 500     # Páginas sucias expiran a 5s
dirty_writeback_centisecs = 100   # Flush periódico cada 1s
min_free_kbytes         = 57344   # ~57 MB reservados (2.8% RAM)
overcommit_memory       = 1       # Heurístico: permitir overcommit moderado
overcommit_ratio        = 50      # +50% sobre RAM física
page-cluster            = 3       # Leer 8 páginas adyacentes en page fault
```

**Por qué swappiness=80:** En 2GB RAM, 60 es muy conservador (OOM kills), 100 demasiado agresivo (thrashing). 80 es el punto dulce empírico.

---

### ZRAM (512 MB LZO)

```bash
echo lzo > /sys/block/zram0/comp_algorithm
echo 1 > /sys/block/zram0/reset
echo 536870912 > /sys/block/zram0/disksize   # 512 MB (límite kernel 3.10)
mkswap /dev/block/zram0
swapon /dev/block/zram0 -p 10               # Prioridad 10 (alta)
```

**Por qué 512 MB:** Este kernel no permite >512 MB en `disksize`. LZO ofrece mejor ratio velocidad/compresión que `lzo-rle` y está siempre disponible (zstd no).

---

### Swapfile (512 MB en `/data`)

```bash
dd if=/dev/zero of=/data/swapfile bs=1M count=512
mkswap /data/swapfile
swapon /data/swapfile -p 5                  # Prioridad 5 (baja, después de ZRAM)
```

**Por qué:** ZRAM comprime (ratio típico 2-3x → ~1-1.5 GB efectivo). Swapfile en eMMC maneja overflow sin comprimir. Prioridades escalonadas = ZRAM primero.

---

### LowMemoryKiller (Adaptive + minfree equilibrado)

```bash
# Valores en páginas de 4 KB
echo "1024,1024,2048,4096,6144,8192" > /sys/module/lowmemorykiller/parameters/minfree
# Foreground=4MB, Visible=4MB, Secondary=8MB, Hidden=16MB, Content=24MB, Empty=32MB
echo 1 > /sys/module/lowmemorykiller/parameters/enable_adaptive_lmk
```

**Por qué:** Umbrales más altos que stock (que mata muy pronto) pero conservando margen para foreground. Adaptive LMK ajusta dinámicamente según presión real.

---

### Red (TCP para WiFi móvil)

```bash
echo "4096 16384 262144" > /proc/sys/net/ipv4/tcp_rmem
echo "4096 16384 262144" > /proc/sys/net/ipv4/tcp_wmem
echo 1 > /proc/sys/net/ipv4/tcp_slow_start_after_idle
```

**Por qué:** Buffers mayores absorben variabilidad de latencia WiFi. `slow_start_after_idle=1` evita slow-start tras idle (mejor para conexiones intermitentes).

---

## 🔧 Personalización

Edita `service.sh` antes de empaquetar o usa **Magisk Module Template** para overlays:

```bash
# Valores recomendados alternativos:

# Más conservador (menos swap, más RAM libre):
swappiness=60
vfs_cache_pressure=100

# Más agresivo (máximo swap, menos kills):
swappiness=100
vfs_cache_pressure=200

# ZRAM mayor (si kernel custom lo permite):
# echo 1073741824 > /sys/block/zram0/disksize  # 1 GB

# LMK más permisivo (mantener más apps):
# echo "512,512,1024,2048,4096,6144" > /sys/module/lowmemorykiller/parameters/minfree
```

### Overlay persistente (sin recompilar)

Crea `/data/adb/modules/shield-optimized/overlay.d/99-custom.sh`:

```bash
#!/system/bin/sh
# Ejecuta DESPUÉS de service.sh (orden alfabético)
echo 60 > /proc/sys/vm/swappiness
```

---

## ✅ Verificación

Tras reiniciar, ejecuta como root:

```bash
# Swap activo
cat /proc/swaps
# Debe mostrar zram0 (512MB, prio 10) + swapfile (512MB, prio 5)

# ZRAM
cat /sys/block/zram0/disksize        # 536870912
cat /sys/block/zram0/comp_algorithm  # [lzo]

# VM
cat /proc/sys/vm/swappiness          # 80
cat /proc/sys/vm/vfs_cache_pressure  # 150

# CPU
cat /sys/devices/system/cpu/cpufreq/interactive/hispeed_freq  # 564000
cat /sys/devices/system/cpu/cpufreq/interactive/target_loads  # 85

# I/O
cat /sys/block/mmcblk0/queue/scheduler  # noop [deadline] cfq

# LMK
cat /sys/module/lowmemorykiller/parameters/minfree  # 1024,1024,2048,4096,6144,8192
```

---

## 🗑️ Desinstalación

1. **Magisk App** → Módulos → `SHIELD Tablet K1 Optimized` → **Eliminar** → Reiniciar
2. O manual: `rm -rf /data/adb/modules/shield-optimized && reboot`

> El módulo **no modifica `/system` ni `boot.img`**. La desinstalación es limpia.

---

## 📝 Changelog

### v1.0 (2026-12-07)
- 🎉 Release inicial
- Fusión de `ram-tweaks` (manuti) + `shield-tweaks` (claude)
- I/O: deadline + read_ahead 256KB
- CPU: interactive tunado (hispeed=564MHz, target=85%)
- VM: swappiness=80, vfs_cache_pressure=150, dirty_bg=5%
- ZRAM: 512MB LZO (prio 10)
- Swapfile: 512MB /data (prio 5)
- LMK: adaptive + minfree 4/4/8/16/24/32 MB
- Network: TCP buffers WiFi

---

## 📄 Licencia

```
MIT License

Copyright (c) 2026 manuti

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

---

## 🙏 Créditos

- **manuti** — `ram-tweaks` original (base de ZRAM/LMK/swapfile)
- **claude** — `shield-tweaks` original (base I/O/CPU/VM)
- **topjohnwu** — Magisk
- Comunidad **XDA/Telegram SHIELD Tablet** — testing y feedback

---

## 🔗 Enlaces

- **Repo:** https://github.com/manuti/shield-optimized
- **Releases:** https://github.com/manuti/shield-optimized/releases
- **Issues:** https://github.com/manuti/shield-optimized/issues
- **Discusión:** [XDA Thread](https://forum.xda-developers.com/t/shield-tablet-k1-optimized-magisk-module.XXXXXX/)