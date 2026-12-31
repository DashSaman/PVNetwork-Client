"""Launch checks for disposable GitHub-hosted macOS machines.

The signed device VPN capability and a real egress test are separate gates.
"""
import json
import os
import plistlib
from pathlib import Path
import subprocess
import sys
import time

platform, path = sys.argv[1:]
app = Path(path).resolve()
if os.environ.get('GITHUB_ACTIONS') != 'true' or os.environ.get('RUNNER_OS') != 'macOS':
    raise SystemExit('Use the isolated macOS validation runner')
if platform == 'macos':
    for cycle in (1, 2):
        with subprocess.Popen([str(app/'Contents/MacOS/PVNetwork')]) as proc:
            try:
                time.sleep(6)
                if proc.poll() is not None:
                    raise RuntimeError(f'Application exited early with {proc.returncode}')
                print(f'macOS launch {cycle} stayed running')
            finally:
                if proc.poll() is None:
                    proc.terminate()
                    proc.wait(timeout=15)
elif platform == 'ios':
    def sim(*args):
        return subprocess.check_output(['xcrun','simctl',*args], text=True, timeout=240).strip()

    devices = json.loads(sim('list','devices','available','--json'))['devices']
    phone = next(d['udid'] for key, values in reversed(list(devices.items()))
                 if '.iOS-' in key for d in values if d['name'].startswith('iPhone') and d['isAvailable'])
    bundle = plistlib.loads((app/'Info.plist').read_bytes())['CFBundleIdentifier']
    sim('bootstatus',phone,'-b')
    try:
        sim('install',phone,str(app))
        for cycle in (1, 2):
            pid = sim('launch','--terminate-running-process',phone,bundle).rsplit(':',1)[-1].strip()
            time.sleep(7)
            if not pid.isdigit() or int(pid) < 2:
                raise RuntimeError('No simulator PID')
            os.kill(int(pid),0)
            sim('terminate',phone,bundle)
            print(f'iPhone simulator launch {cycle} stayed running')
    finally:
        sim('shutdown',phone)
else:
    raise ValueError(platform)
