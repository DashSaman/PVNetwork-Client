"""Compile the Apple packet backend from an isolated checkout of pinned dependencies."""
import argparse
from stage_ppp import stage
from pathlib import Path
import os, platform, shutil, socket, subprocess, tempfile, threading

source = Path(__file__).resolve().parents[1] / "core/xray-mobile"
parser = argparse.ArgumentParser()
parser.add_argument("target", choices=("test", "ios", "macos", "simulator"))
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
    stage(work,root / "veepin")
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
    run("go","test","-tags=pvpacket","-count=2","-timeout=120s","-ldflags=-checklinkname=0","-run=^Test(PacketFlow|PPPBridge|PPPInput)$","-v","./pvxray")
    if args.target!="test":
        if backend!="darwin" or not args.out:
            raise RuntimeError("Apple archive needs macOS and --out")
        out = args.out.resolve()
        out.mkdir(parents=True,exist_ok=True)
        simulator = args.target == "simulator"
        ios = args.target in ("ios","simulator")
        sdk = "iphonesimulator" if simulator else ("iphoneos" if ios else "macosx")
        def xcrun(*fields):
            return subprocess.check_output(["xcrun","--sdk",sdk,*fields],text=True).strip()
        archives=[]
        # A generic iPhone Simulator destination may link both CPU slices,
        # even when the runner and the selected simulator use Apple silicon.
        for arch in (["arm64"] if sdk == "iphoneos" else ["arm64","amd64"]):
            cpu = "x86_64" if arch=="amd64" else arch
            flags = f"-isysroot {xcrun('--show-sdk-path')} -arch {cpu} " + ("-miphoneos-version-min=15.0" if ios else "-mmacosx-version-min=11.0")
            if simulator:
                flags = f"-isysroot {xcrun('--show-sdk-path')} -target {cpu}-apple-ios15.0-simulator"
            env = dict(os.environ,GOOS="ios" if ios else "darwin",GOARCH=arch,CGO_ENABLED="1",
                       CC=xcrun("--find","clang"),CGO_CFLAGS=flags,CGO_LDFLAGS=flags)
            lib=root/f"PVPacket-{arch}.a"
            run("go","build","-tags=pvpacket","-trimpath","-buildmode=c-archive",
                "-ldflags=-s -w -checklinkname=0","-o",str(lib),"./cmd/pvapple",env=env)
            archives.append(str(lib))
        run("xcrun","lipo","-create",*archives,"-output",str(out/"libPVPacket.a"))
        shutil.copyfile(root/"PVPacket-arm64.h",out/"PVPacket.h")
        run("xcrun","lipo","-info",str(out/"libPVPacket.a"))
        if simulator:
            run("xcrun","lipo",str(out/"libPVPacket.a"),"-verify_arch","arm64","x86_64")
            expected = {"_PVAddress","_PVDown","_PVInput","_PVOutput","_PVProbe","_PVReset","_PVStart","_PVStop","_PVUp"}
            for cpu in ("arm64","x86_64"):
                symbols = xcrun("nm","-arch",cpu,"-gUj",str(out/"libPVPacket.a"))
                missing = expected.difference(symbols.split())
                if missing:
                    raise RuntimeError(f"Missing simulator exports for {cpu}: {sorted(missing)}")
                print(f"Verified all {len(expected)} packet exports for {cpu}")
        if not ios:
            smoke = root/"PacketSmoke"
            run("xcrun", "swiftc", str(Path(__file__).with_name("PacketSmoke.swift").resolve()),
                "-import-objc-header", str(out/"PVPacket.h"), str(out/"libPVPacket.a"),
                "-framework", "Security", "-framework", "SystemConfiguration",
                "-framework", "CoreFoundation", "-lresolv", "-o", str(smoke))
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as responder:
                responder.bind(("127.0.0.1",0))
                responder.settimeout(20)
                def echo():
                    for i in range(1,4):
                        data, peer = responder.recvfrom(1024)
                        if data != f"PV-apple-{i}".encode() or peer[0] != "127.0.0.1":
                            return
                        responder.sendto(b"reply-" + data,peer)
                thread = threading.Thread(target=echo,daemon=True)
                thread.start()
                subprocess.run([str(smoke),str(responder.getsockname()[1])],timeout=30,check=True)
                thread.join(2)
                if thread.is_alive():
                    raise RuntimeError("Missing Swift packet reply")
