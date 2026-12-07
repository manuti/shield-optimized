#!/system/bin/sh
# SHIELD Tablet K1 Optimized - Fusión de ram-tweaks + shield-tweaks
# Ejecuta 30s después del boot para dar tiempo a YAKT y otros módulos

sleep 30

IPATH=/sys/devices/system/cpu/cpufreq/interactive
VMPATH=/proc/sys/vm
ZRAM=/sys/block/zram0
LMK=/sys/module/lowmemorykiller/parameters

log() { echo "[shield-optimized] $1" > /dev/kmsg 2>/dev/null || true; }

log "Starting optimizations..."

# ============================================================
# I/O SCHEDULER: deadline > cfq para eMMC (latencia + throughput)
# ============================================================
for dev in /sys/block/mmcblk*/queue/scheduler; do
    echo deadline > "$dev" 2>/dev/null
done
for dev in /sys/block/mmcblk*/queue/read_ahead_kb; do
    echo 256 > "$dev" 2>/dev/null
done
log "I/O: deadline scheduler + 256KB read_ahead"

# ============================================================
# CPU GOVERNOR: interactive tunado para Tegra K1 (Cortex-A15)
# Ruta global (no por CPU) en este kernel
# ============================================================
echo 564000  > "$IPATH/hispeed_freq" 2>/dev/null
echo 85      > "$IPATH/target_loads" 2>/dev/null
echo 20000   > "$IPATH/above_hispeed_delay" 2>/dev/null
echo 80000   > "$IPATH/timer_rate" 2>/dev/null
echo 40000   > "$IPATH/min_sample_time" 2>/dev/null
echo 1       > "$IPATH/io_is_busy" 2>/dev/null
echo 99      > "$IPATH/go_hispeed_load" 2>/dev/null
echo 1       > "$IPATH/boost" 2>/dev/null
echo 40000   > "$IPATH/boostpulse_duration" 2>/dev/null
log "CPU: interactive tuned (hispeed=564MHz, target_load=85%)"

# ============================================================
# VM / MEMORIA: Optimizado para 2GB RAM
# ============================================================
echo 80       > "$VMPATH/swappiness"
echo 150      > "$VMPATH/vfs_cache_pressure"
echo 5        > "$VMPATH/dirty_background_ratio"
echo 20       > "$VMPATH/dirty_ratio"
echo 500      > "$VMPATH/dirty_expire_centisecs"
echo 100      > "$VMPATH/dirty_writeback_centisecs"
echo "57344 57344 57344" > "$VMPATH/min_free_kbytes" 2>/dev/null
echo 1        > "$VMPATH/overcommit_memory"
echo 50       > "$VMPATH/overcommit_ratio"
echo 3        > "$VMPATH/page-cluster" 2>/dev/null
log "VM: swappiness=80, vfs_cache_pressure=150, dirty_bg=5%, min_free=57MB"

# ============================================================
# ZRAM: 512MB LZO (máximo soportado por este kernel)
# ============================================================
if [ -f "$ZRAM/comp_algorithm" ]; then
    echo lzo > "$ZRAM/comp_algorithm" 2>/dev/null
fi
swapoff /dev/block/zram0 2>/dev/null
echo 1 > "$ZRAM/reset" 2>/dev/null
echo 536870912 > "$ZRAM/disksize" 2>/dev/null
mkswap /dev/block/zram0 2>/dev/null
swapon /dev/block/zram0 -p 10 2>/dev/null
log "ZRAM: 512MB LZO, priority=10"

# ============================================================
# LOWMEMORYKILLER: Umbrales equilibrados para 2GB
# Valores en páginas de 4KB (multiplicar x4 para KB)
# ============================================================
if [ -f "$LMK/minfree" ]; then
    # Foreground: 4MB, Visible: 4MB, Secondary: 8MB, Hidden: 16MB, Content: 24MB, Empty: 32MB
    echo "1024,1024,2048,4096,6144,8192" > "$LMK/minfree"
fi
if [ -f "$LMK/enable_adaptive_lmk" ]; then
    echo 1 > "$LMK/enable_adaptive_lmk"
fi
log "LMK: adaptive enabled, minfree=4/4/8/16/24/32 MB"

# ============================================================
# SWAPFILE: 512MB en /data (prioridad 5 = después de zram)
# ============================================================
if [ ! -f /data/swapfile ]; then
    dd if=/dev/zero of=/data/swapfile bs=1M count=512 2>/dev/null
    chmod 600 /data/swapfile
    mkswap /data/swapfile 2>/dev/null
fi
swapon /data/swapfile -p 5 2>/dev/null
log "Swapfile: 512MB /data/swapfile, priority=5"

# ============================================================
# NETWORK: TCP buffers para WiFi móvil (latencia variable)
# ============================================================
echo "4096 16384 262144" > /proc/sys/net/ipv4/tcp_rmem 2>/dev/null
echo "4096 16384 262144" > /proc/sys/net/ipv4/tcp_wmem 2>/dev/null
echo 1 > /proc/sys/net/ipv4/tcp_slow_start_after_idle 2>/dev/null

log "All optimizations applied OK"