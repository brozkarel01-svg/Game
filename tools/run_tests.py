"""Run isolated Godot suites; script errors fail even when Godot exits zero."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = Path(os.environ.get('UTR_TEST_RUNTIME', ROOT / '.test-runtime')).expanduser().resolve()
GODOT = shutil.which(os.path.expanduser(os.environ.get('GODOT_BIN', 'godot')))
if GODOT is None:
    sys.exit('Godot 4.6.3 is required; set GODOT_BIN to its executable.')
NAMES = sorted(path.stem for path in (ROOT / 'tests').glob('test_*.gd'))

def run(name):
    folder = RUNTIME / name
    folder.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, XDG_DATA_HOME=str(folder),
               XDG_CONFIG_HOME=str(folder / 'config'),
               XDG_CACHE_HOME=str(folder / 'cache'))
    try:
        # The 1800-second colony journey competes with three other suites in
        # this batch. Preserve its full survival coverage with a larger wall-
        # clock budget; standalone completion is substantially faster.
        deadline = 90 if name == 'test_first_playable_journey' else 45
        result = subprocess.run([GODOT, '--headless', '--path', str(ROOT), '--script', f'tests/{name}.gd'],
                                env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=deadline)
        output = result.stdout
        failed = result.returncode != 0 or 'SCRIPT ERROR' in output or 'ERROR:' in output or 'PASS:' not in output
    except subprocess.TimeoutExpired as error:
        partial = error.stdout or ''
        if isinstance(partial, bytes):
            partial = partial.decode(errors='replace')
        output = partial + '\n' + str(error)
        failed = True
    (folder / 'result.log').write_text(output)
    return name, failed, output

with ThreadPoolExecutor(max_workers=4) as pool:
    results = list(pool.map(run, NAMES))
for name, failed, output in results:
    print(('FAIL ' if failed else 'PASS ') + name)
    if failed:
        print(output[:2500])
print(f'{sum(not result[1] for result in results)}/{len(results)} suites passed')
sys.exit(any(result[1] for result in results))
