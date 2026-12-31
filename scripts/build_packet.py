"""Compile the Apple packet backend from an isolated checkout of pinned dependencies."""
import argparse
from pathlib import Path
import os, platform, shutil, subprocess, tempfile

source = Path(__file__).resolve().parents[1] / "core/xray-mobile"
parser = argparse.ArgumentParser()
parser.add_argument("target", choices=("test", "ios", "macos"))
parser.add_argument("--out", type=Path)
args = parser.parse_args()
module = "github.com/xtls/xray-core"

def run(*cmd, env=None):
    subprocess.run(cmd,cwd=work,env=env,check=True)

with tempfile.TemporaryDirectory(prefix="pvpacket-") as temp:
    root = Path(temp)
    work = root / "mobile"
    work.mkdir()
    for name in ("pvxray","cmd"):
        shutil.copytree(source/name,work/name)
    for name in ("go.mod","go.sum"):
        if (source/name).is_file():
            shutil.copyfile(source/name,work/name)
    run("go","mod","tidy")
    cached = Path(subprocess.check_output(["go","list","-m","-f","{{.Dir}}",module],cwd=work,text=True).strip())
    if not cached.name.endswith("5ca6f4b7d4dc"):
        raise RuntimeError("Review packet integration before changing the Xray revision")
    # The system TUN backend is replaced in a private, disposable build tree.
    # No private KVC, file-descriptor scanning, shell commands or route changes.
    dep = root / "xray"
    shutil.copytree(cached,dep,copy_function=shutil.copyfile)
    backend = {"Windows":"windows","Darwin":"darwin","Linux":"linux"}[platform.system()]
    (dep/"proxy/tun"/f"tun_{backend}.go").write_bytes((source/"apple/packet_tun.go.in").read_bytes())
    run("go","mod","edit",f"-replace={module}={dep.as_posix()}")
    run("go","mod","tidy")
    run("go","test","-tags=pvpacket","-count=2","-timeout=90s","-ldflags=-checklinkname=0","-run=^TestPacketFlow$","-v","./pvxray")
    if args.target!="test":
        if backend!="darwin" or not args.out:
            raise RuntimeError("Apple archive needs macOS and --out")
        out = args.out.resolve()
        out.mkdir(parents=True,exist_ok=True)
        ios = args.target=="ios"
        sdk = "iphoneos" if ios else "macosx"
        def xcrun(*fields):
            return subprocess.check_output(["xcrun","--sdk",sdk,*fields],text=True).strip()
        archives=[]
        for arch in (["arm64"] if ios else ["arm64","amd64"]):
            cpu = "x86_64" if arch=="amd64" else arch
            flags = f"-isysroot {xcrun('--show-sdk-path')} -arch {cpu} " + ("-miphoneos-version-min=15.0" if ios else "-mmacosx-version-min=11.0")
            env = dict(os.environ,GOOS="ios" if ios else "darwin",GOARCH=arch,CGO_ENABLED="1",
                       CC=xcrun("--find","clang"),CGO_CFLAGS=flags,CGO_LDFLAGS=flags)
            lib=root/f"PVPacket-{arch}.a"
            run("go","build","-tags=pvpacket","-trimpath","-buildmode=c-archive",
                "-ldflags=-s -w -checklinkname=0","-o",str(lib),"./cmd/pvapple",env=env)
            archives.append(str(lib))
        run("xcrun","lipo","-create",*archives,"-output",str(out/"libPVPacket.a"))
        shutil.copyfile(root/"PVPacket-arm64.h",out/"PVPacket.h")
        run("xcrun","lipo","-info",str(out/"libPVPacket.a"))
