"""Extract only the x64 VPN runtime and notices. No MSI install or custom actions."""
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import olefile

SHA256 = "47ee1b2cf10a872109f1523d168d8f658b0215ee8f4b14dfb62b8dc112906a35"
FILES = {
    "bin.openvpn.exe": "openvpn.exe",
    "libcrypto_3_x64.dll": "libcrypto-3-x64.dll",
    "libssl_3_x64.dll": "libssl-3-x64.dll",
    "libpkcs11_helper_1.dll": "libpkcs11-helper-1.dll",
    "vcruntime140.dll": "vcruntime140.dll",
    "openvpnservmsg.dll": "openvpnservmsg.dll",
    "license.txt": "OpenVPN-LICENSE.txt",
    "LICENSE_OpenSSL.txt": "LICENSE_OpenSSL.txt",
    "gpl_2.0.txt": "gpl_2.0.txt",
}


def stage(msi, target):
    if hashlib.sha256(msi.read_bytes()).hexdigest() != SHA256:
        raise ValueError("Unexpected OpenVPN MSI hash")
    target.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp, olefile.OleFileIO(msi) as source:
        cab = Path(tmp) / "runtime.cab"
        for item in source.listdir():
            stream = source.openstream(item)
            if stream.read(4) == b"MSCF":
                stream.seek(0)
                cab.write_bytes(stream.read())
                break
        if not cab.exists():
            raise ValueError("OpenVPN cabinet missing")
        subprocess.run(["expand.exe", "-F:*", str(cab), tmp], check=True, stdout=subprocess.DEVNULL)
        for src, dst in FILES.items():
            shutil.copyfile(Path(tmp) / src, target / dst)
    version = subprocess.run([str(target / "openvpn.exe"), "--version"],
                             capture_output=True, timeout=10)
    if version.returncode or b"OpenVPN 2.6.20" not in version.stdout:
        raise ValueError(f"OpenVPN runtime check failed ({version.returncode})")
    print(version.stdout.splitlines()[0].decode("ascii", "replace"))


if __name__ == "__main__":
    stage(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve())
