"""Portable packaging smoke tests with mocked Xcode and ditto; no IPA is signed."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SOURCE = Path(__file__).resolve().parents[1] / "build-unsigned.sh"


class PackagingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name)
        self.ios = self.root / "ios"
        self.ios.mkdir()
        shutil.copyfile(SOURCE, self.ios / "build-unsigned.sh")
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.command("xcodegen", "exit 0")
        self.command("xcodebuild", r'''
while [ "$#" -gt 0 ]; do
    if [ "$1" = -derivedDataPath ]; then shift; derived=$1; fi
    shift
done
app="$derived/Build/Products/Release-iphoneos/TomatoPersonal.app"
mkdir -p "$app"
printf new > "$app/current"
''')
        self.command("ditto", r'''
if [ "$1" = -c ]; then
    [ "${FAIL_ARCHIVE:-0}" = 0 ] || exit 42
    shift 3
    (cd "$(dirname "$1")" && find Payload -type f | sort) > "$2"
else
    cp -R "$1" "$2"
fi
''')
        self.env = os.environ.copy()
        self.env["PATH"] = str(self.bin) + os.pathsep + self.env.get("PATH", "")
        git_bash = Path(r"C:\Program Files\Git\bin\bash.exe")
        self.bash = str(git_bash) if os.name == "nt" and git_bash.exists() else shutil.which("bash")

    def tearDown(self):
        self.temp.cleanup()

    def command(self, name, body):
        path = self.bin / name
        path.write_text("#!/bin/sh\nset -eu\n" + body + "\n", encoding="utf-8")
        path.chmod(0o755)

    def run_build(self, *args, fail=False):
        env = dict(self.env, FAIL_ARCHIVE="1" if fail else "0")
        return subprocess.run([self.bash, str(self.ios / "build-unsigned.sh"), *args],
                              env=env, capture_output=True, text=True)

    def test_isolated_payload_and_previous_ipa_survives_failure(self):
        output = self.ios / "build" / "unsigned"
        (output / "Payload" / "TomatoPersonal.app").mkdir(parents=True)
        (output / "Payload" / "TomatoPersonal.app" / "stale").write_text("stale")
        ipa = output / "TomatoPersonal-unsigned.ipa"
        ipa.write_text("previous")
        failed = self.run_build(fail=True)
        self.assertNotEqual(failed.returncode, 0, failed.stderr)
        self.assertEqual(ipa.read_text(), "previous")
        self.assertFalse(list(output.glob(".ipa-stage.*")))
        success = self.run_build()
        self.assertEqual(success.returncode, 0, success.stderr)
        self.assertEqual(ipa.read_text().splitlines(), ["Payload/TomatoPersonal.app/current"])
        self.assertTrue((output / "Payload" / "TomatoPersonal.app" / "stale").exists())
        self.assertFalse(list(output.glob(".ipa-stage.*")))

    def test_player_test_archive_uses_separate_name(self):
        result = self.run_build("--player-test")
        self.assertEqual(result.returncode, 0, result.stderr)
        output = self.ios / "build" / "unsigned"
        self.assertEqual((output / "TomatoPlayerTest-unsigned.ipa").read_text().splitlines(),
                         ["Payload/TomatoPersonal.app/current"])


if __name__ == "__main__":
    unittest.main()
