"""Wire a verified, disposable copy of Veepin to the app's OS-owned TUN."""
import json
from pathlib import Path
import shutil
import subprocess
import sys

module = "github.com/xen0bit/veepin"
release = "v1.0.0"
checksum = "h1:ChTxqXF52gRkn0979P4yghKD0zdyvDoDm8KrBo2dxBI="
source = Path(__file__).resolve().parents[1] / "core/xray-mobile/ppp"


def stage(work, dest):
    def go(*args):
        return subprocess.check_output(["go", *args], cwd=work, text=True)
    metadata = json.loads(go("mod", "download", "-json", module + "@" + release))
    if metadata["Sum"] != checksum or metadata["Version"] != release:
        raise RuntimeError("Unexpected Veepin dependency")
    shutil.copytree(metadata["Dir"], dest, copy_function=shutil.copyfile)
    # copytree preserves Go's read-only cache directory modes on Unix even
    # when individual files use copyfile. Only change the private build copy.
    target = dest / "dataplane"
    target.chmod(target.stat().st_mode | 0o200)
    shutil.copyfile(source / "device.go.in", dest / "dataplane/pv_device.go")
    for proto in ["sstp", "l2tp"]:
        for name in [proto, "server"]:
            file = dest / proto / (name + ".go")
            data = file.read_text(encoding="utf-8")
            if data.count("dataplane.OpenTUN(cfg.TUNName)") != 1:
                raise RuntimeError("Review upstream TUN ownership")
            data = data.replace("dataplane.TUN", "dataplane.PVDevice")
            data = data.replace("dataplane.OpenTUN(cfg.TUNName)", "dataplane.PVOpen(cfg.TUNName)")
            if proto == "l2tp":
                # Windows reserves UDP 4500. A test server and its test client
                # may request an ephemeral port. The app always leaves it zero.
                data = data.replace("TUNName  string", "TUNName  string\n\tTestNATPort int", 1) if name == "l2tp" else data.replace("TUNName string", "TUNName string\n\tTestNATPort int", 1)
                data = data.replace("port := cfg.Port", "nattPort := nattPort\n\tif cfg.TestNATPort != 0 { nattPort = cfg.TestNATPort }\n\tport := cfg.Port", 1)
            if name == "sstp":
                # Bound the HTTP/SSTP exchange too, beyond TLS DialContext.
                anchor = "if err := sstpHandshake(tlsConn, cfg.Server);"
                if data.count(anchor) != 1:
                    raise RuntimeError("Review SSTP handshake deadline")
                data = data.replace(anchor, "if d,ok := ctx.Deadline(); ok { _ = tlsConn.SetDeadline(d); defer tlsConn.SetDeadline(time.Time{}) }\n\t" + anchor)
            file.write_text(data, encoding="utf-8")
    for path in source.glob("ppp*.go.in"):
        shutil.copyfile(path, work / "pvxray" / path.stem)
    go("mod", "edit", "-go=1.27.0", "-require=" + module + "@" + release,
       "-replace=" + module + "=" + dest.resolve().as_posix())
    print("Staged verified Veepin", release, "with app-managed packet I/O")


if __name__ == "__main__":
    stage(Path.cwd(), Path(sys.argv[1]).resolve())
