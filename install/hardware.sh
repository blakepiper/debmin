#!/usr/bin/env bash
hardware_packages() {
  local sys_root=${1:-/sys} cpuinfo=${2:-/proc/cpuinfo} vendor device
  vendor=$(awk -F ': ' '/vendor_id/ {print $2; exit}' "$cpuinfo")
  case $vendor in
    GenuineIntel) echo intel-microcode; echo firmware-sof-signed ;;
    AuthenticAMD) echo amd64-microcode ;;
  esac
  for device in "$sys_root"/bus/pci/devices/*; do
    [[ -r $device/class && -r $device/vendor ]] || continue
    [[ $(<"$device/class") == 0x03* ]] || continue
    case $(<"$device/vendor") in
      0x8086) echo firmware-intel-graphics; echo intel-media-va-driver; echo vainfo ;;
      0x1002) echo firmware-amd-graphics ;;
      0x10de) echo firmware-nvidia-graphics ;;
    esac
  done
  for device in "$sys_root"/class/power_supply/*; do
    [[ -r $device/type ]] || continue
    [[ $(<"$device/type") == Battery ]] || continue
    [[ ! -r $device/scope || $(<"$device/scope") != Device ]] || continue
    if ! dpkg-query -W -f='${db:Status-Status}\n' tlp tuned system76-power 2>/dev/null | grep -qx installed; then
      echo power-profiles-daemon
    fi
    break
  done
  return 0
}
