import json
import pathlib
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]

class DebianPort(unittest.TestCase):
    def test_manifests(self):
        packages = set((ROOT / "install/packages").read_text().splitlines())
        self.assertTrue({"firefox-esr", "webext-ublock-origin-firefox", "greetd", "tuigreet",
                         "python3-gi", "xsecurelock", "xss-lock", "pipewire-audio",
                         "libxinerama-dev", "network-manager", "bluez"} <= packages)
        self.assertFalse({"base-devel", "openai-codex", "greetd-tuigreet", "python-gobject"} & packages)
        self.assertEqual(len(list((ROOT / "config/oxwm-patches").glob("*.patch"))), 4)

    def test_hardware(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            cpu = root / "cpuinfo"
            cpu.write_text("vendor_id : GenuineIntel\n")
            gpu = root / "sys/bus/pci/devices/gpu"
            gpu.mkdir(parents=True)
            (gpu / "class").write_text("0x030000\n")
            (gpu / "vendor").write_text("0x8086\n")
            output = subprocess.check_output(["bash", "-c", 'source "$1"; hardware_packages "$2" "$3"',
                "test", str(ROOT / "install/hardware.sh"), str(root / "sys"), str(cpu)], text=True)
            self.assertTrue({"intel-microcode", "firmware-sof-signed", "firmware-intel-graphics",
                             "intel-media-va-driver"} <= set(output.splitlines()))

    def test_firefox(self):
        policy = json.loads((ROOT / "etc/firefox/policies/policies.json").read_text())["policies"]
        self.assertTrue(policy["DisableTelemetry"])
        self.assertIn("firefox-esr.desktop", (ROOT / "config/mimeapps.list").read_text())

if __name__ == "__main__":
    unittest.main()
