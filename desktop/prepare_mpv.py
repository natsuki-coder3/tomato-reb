"""Prepare the upstream mpv Windows executable and record its provenance."""
import hashlib
import json
import os
import pathlib
import shutil
import subprocess
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent
RESOURCES = ROOT / 'src-tauri' / 'resources'
RESOURCES.mkdir(exist_ok=True)
VERSION = 'v0.42.0'
EXPECTED_SHA256 = '8dd69cbab079086765fa5d873c09513b2834b85d146c1301718a757e8c0595ef'

def request(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'YumePlayer-Desktop-Build'}), timeout=90)

def licenses():
    """Include the notices published with the exact upstream source revision."""
    with request(f'https://api.github.com/repos/mpv-player/mpv/contents?ref={VERSION}') as response:
        files = json.load(response)
    for item in files:
        name = item['name']
        if item['type'] == 'file' and name.lower().startswith(('copyright', 'license', 'copying')):
            with request(item['download_url']) as response:
                (RESOURCES / ('mpv-' + name)).write_bytes(response.read())

def prepare_runtime():
    """Bundle the x64 Visual C++ redistributable beside mpv.exe."""
    vswhere = pathlib.Path(os.environ['ProgramFiles(x86)']) / 'Microsoft Visual Studio' / 'Installer' / 'vswhere.exe'
    installs = subprocess.check_output([
        str(vswhere), '-products', '*', '-requires',
        'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
        '-property', 'installationPath', '-utf8',
    ], encoding='utf-8').splitlines()
    candidates = []
    for install in installs:
        for folder in (pathlib.Path(install) / 'VC' / 'Redist' / 'MSVC').glob('*/x64/Microsoft.VC*.CRT'):
            version = folder.parents[1].name
            if all(part.isdigit() for part in version.split('.')):
                candidates.append((tuple(map(int, version.split('.'))), folder))
    if not candidates or max(version for version, _ in candidates) < (14, 44):
        raise SystemExit('Install Visual Studio C++ x64 tools with redistributable 14.44 or newer.')
    version, folder = max(candidates)
    hashes = {}
    for library in sorted(folder.glob('*.dll')):
        shutil.copy2(library, RESOURCES / library.name)
        hashes[library.name] = hashlib.sha256(library.read_bytes()).hexdigest()
    if not {'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll'} <= hashes.keys():
        raise SystemExit('The Visual C++ redistributable is incomplete.')
    metadata = {'version': '.'.join(map(str, version)), 'architecture': 'x64', 'sha256': hashes}
    (RESOURCES / 'msvc-runtime-provenance.json').write_text(json.dumps(metadata, indent=2), encoding='utf-8')
    print('Prepared Visual C++ runtime', metadata['version'])

if (RESOURCES / 'mpv.exe').is_file() and (RESOURCES / 'mpv-provenance.json').is_file():
    metadata = json.loads((RESOURCES / 'mpv-provenance.json').read_text(encoding='utf-8'))
    if metadata.get('version') == VERSION and metadata.get('sha256') == EXPECTED_SHA256:
        if not list(RESOURCES.glob('mpv-LICENSE*')) and not list(RESOURCES.glob('mpv-Copyright*')):
            licenses()
        prepare_runtime()
        print('mpv already prepared')
        raise SystemExit(0)

with request(f'https://api.github.com/repos/mpv-player/mpv/releases/tags/{VERSION}') as response:
    release = json.load(response)
assets = [a for a in release['assets'] if a['name'].endswith('x86_64-pc-windows-msvc.zip') and 'libmpv' not in a['name']]
if not assets:
    raise SystemExit('The upstream release does not contain a Windows x64 executable.')
asset = assets[0]
archive = ROOT / '.mpv-download.zip'
with request(asset['browser_download_url']) as response, archive.open('wb') as output:
    shutil.copyfileobj(response, output)
with archive.open('rb') as stream:
    digest = hashlib.file_digest(stream, 'sha256').hexdigest()
if digest != EXPECTED_SHA256 or (asset.get('digest') and asset['digest'] != 'sha256:' + digest):
    raise SystemExit('The mpv archive checksum did not match.')
with zipfile.ZipFile(archive) as package:
    binaries = [member for member in package.infolist() if pathlib.PurePosixPath(member.filename).name.lower() in ('mpv.exe', 'mpv.com') or member.filename.lower().endswith('.dll')]
    if not any(pathlib.PurePosixPath(item.filename).name.lower() == 'mpv.exe' for item in binaries):
        raise SystemExit('mpv.exe not found in upstream package.')
    for item in package.infolist():
        name = pathlib.PurePosixPath(item.filename).name
        if item in binaries or name.lower().startswith(('license', 'copying', 'copyright')):
            with package.open(item) as source, (RESOURCES / name).open('wb') as output:
                shutil.copyfileobj(source, output)
metadata = {'version': release['tag_name'], 'release': release['html_url'], 'archive': asset['browser_download_url'], 'sha256': digest, 'source': release['tarball_url']}
(RESOURCES / 'mpv-provenance.json').write_text(json.dumps(metadata, indent=2), encoding='utf-8')
licenses()
prepare_runtime()
archive.unlink()
print('Prepared mpv', release['tag_name'], digest)
