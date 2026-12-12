"""Verify the minimum bundle metadata needed for distributing a test IPA."""
import plistlib
import sys
import zipfile

path = sys.argv[1]
with zipfile.ZipFile(path) as archive:
    bad_entry = archive.testzip()
    if bad_entry:
        raise SystemExit(f'Corrupt ZIP entry: {bad_entry}')
    info_files = [name for name in archive.namelist()
                  if name.startswith('Payload/') and name.endswith('.app/Info.plist')
                  and name.count('/') == 2]
    if len(info_files) != 1:
        raise SystemExit('Expected exactly one application Info.plist')
    info = plistlib.loads(archive.read(info_files[0]))
    for key in ('CFBundleIdentifier', 'CFBundleExecutable', 'CFBundleVersion',
                'CFBundleShortVersionString', 'CFBundlePackageType'):
        if not isinstance(info.get(key), str) or not info[key].strip():
            raise SystemExit(f'Missing or invalid {key}')
    if info['CFBundlePackageType'] != 'APPL':
        raise SystemExit('Invalid CFBundlePackageType')
    executable = info_files[0].rsplit('/', 1)[0] + '/' + info['CFBundleExecutable']
    if executable not in archive.namelist():
        raise SystemExit('App executable is missing')
    print(f"Validated {info['CFBundleIdentifier']} version {info['CFBundleShortVersionString']} ({info['CFBundleVersion']})")
