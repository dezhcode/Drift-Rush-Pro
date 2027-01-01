#!/usr/bin/env python3
"""Build the native audio extension from the exact bundled MIT sources.
Run on Linux; target linux x86_64 or Android arm64 (NDK API 24).
"""
import argparse, concurrent.futures, hashlib, os, re, shlex, shutil, subprocess, sys, zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent / "DriftRush"
VENDOR = HERE / "vendor"
PINS = {
    "revforge-main-source.zip": "05fb53798e2dc6f5d5b1a288b13dbedf119c7e38980efbac9859a2028c033903",
    "godot-cpp-4.5-stable-source.zip": "0316ea168750b5f4f1caea6457657a6c64241f890f78e2f042aee4be2b1085bf",
}

def run(args, cwd=None, env=None):
    subprocess.run([str(x) for x in args], cwd=cwd, env=env, check=True)

def unpack(name, dest):
    archive = VENDOR / name
    if hashlib.sha256(archive.read_bytes()).hexdigest() != PINS[name]:
        raise RuntimeError(f"Digest mismatch: {name}")
    with zipfile.ZipFile(archive) as z:
        root = z.namelist()[0].split("/")[0]
        if not (dest / root).exists():
            z.extractall(dest)
    return dest / root

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=["linux","android"])
    parser.add_argument("--jobs", type=int, default=min(6, os.cpu_count() or 2))
    args = parser.parse_args()
    target = args.platform
    arch = "arm64" if target=="android" else "x86_64"
    work = HERE / "_build" / target
    work.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    if target=="android":
        ndk = Path(env.get("ANDROID_NDK_ROOT","")).resolve()
        toolchain = ndk / "toolchains/llvm/prebuilt/linux-x86_64/bin"
        cxx = toolchain / "aarch64-linux-android24-clang++"
        ar = toolchain / "llvm-ar"
        strip = toolchain / "llvm-strip"
        if not cxx.is_file():
            raise SystemExit("Set ANDROID_NDK_ROOT to Android NDK r28b.")
        env["ANDROID_NDK_ROOT"] = str(ndk)
        # godot-cpp 4.5 expects an SDK-style NDK location even on a standalone NDK.
        sdk = work / "sdk"
        (sdk/"ndk").mkdir(parents=True,exist_ok=True)
        ndk_link=sdk/"ndk/28.1.13356709"
        if ndk_link.is_symlink() and ndk_link.resolve()!=ndk:
            ndk_link.unlink()
        if not ndk_link.exists():ndk_link.symlink_to(ndk,target_is_directory=True)
        env["ANDROID_HOME"]=str(sdk)
        env["ANDROID_SDK_ROOT"]=str(sdk)
        platform_flags = ["-DANDROID_ENABLED","-DUNIX_ENABLED"]
        link_flags = ["-static-libstdc++","-Wl,-z,max-page-size=16384","-llog","-landroid"]
        libname = "libdrift_turbo.android.arm64.so"
    else:
        cxx = os.environ.get("CXX","g++")
        ar = os.environ.get("AR","ar")
        strip = os.environ.get("STRIP","strip")
        platform_flags = ["-DLINUX_ENABLED","-DUNIX_ENABLED"]
        link_flags = []
        libname = "libdrift_turbo.so"
    rev = unpack("revforge-main-source.zip", work)
    godot = unpack("godot-cpp-4.5-stable-source.zip", work)
    generated = work / "generated"
    generated.mkdir(exist_ok=True)
    run([sys.executable,rev/"scripts/gen_presets.py",rev/"presets/presets.json",generated/"presets_data.inc"])
    block = re.search(r"add_library\(revforge_core STATIC(.*?)\)",(rev/"CMakeLists.txt").read_text(),re.S).group(1)
    sources = re.findall(r"core/src/[^\s]+\.cpp",block)
    objects = work / "objects"; objects.mkdir(exist_ok=True)
    def compile_one(src):
        out = objects/(Path(src).stem+".o")
        run([cxx,"-std=c++20","-O2","-fPIC","-ffp-contract=off","-fno-fast-math",f"-I{rev/'core/include'}",f"-I{rev/'core/src'}",f"-I{generated}","-c",rev/src,"-o",out],env=env)
        return out
    static=work/"librevforge.a"
    core_key=hashlib.sha256((PINS["revforge-main-source.zip"]+str(cxx)+str(target)).encode()).hexdigest()
    marker=work/"core-build-key"
    if not (static.is_file() and marker.is_file() and marker.read_text()==core_key):
        with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
            objs = list(pool.map(compile_one,sources))
        run([ar,"rcs",static,*objs],env=env)
        marker.write_text(core_key)
    scons=shutil.which("scons")
    if scons: command=[scons]
    else: command=[sys.executable,"-m","SCons"]
    command += [f"platform={target}","target=template_release",f"arch={arch}",f"build_profile={HERE/'godot-cpp-profile.json'}",f"-j{args.jobs}"]
    if target=="android": command += ["android_api_level=24","ndk_version=28.1.13356709",f"ANDROID_HOME={sdk}"]
    run(command,cwd=godot,env=env)
    libs=list((godot/"bin").glob(f"libgodot-cpp.{target}.template_release.{arch}*.a"))
    if len(libs)!=1: raise RuntimeError(f"Expected one static binding library: {libs}")
    out=PROJECT/"turbo_native"/libname
    run([cxx,"-std=c++20","-O2","-shared","-fPIC",*platform_flags,f"-I{godot/'include'}",f"-I{godot/'gen/include'}",f"-I{godot/'gdextension'}",f"-I{rev/'core/include'}",HERE/"drift_turbo.cpp",libs[0],static,"-pthread",*link_flags,"-o",out],env=env)
    run([strip,"--strip-unneeded",out],env=env)
    if target=="android": shutil.copyfile(ndk/"NOTICE.toolchain", PROJECT/"turbo_native/ANDROID-NDK-LICENSE.txt")
    desc=PROJECT/"turbo_native"/"drift_turbo.gdextension"
    key=f"{target}.{arch}"
    line=f'{key} = "res://turbo_native/{libname}"'
    content=desc.read_text()
    content=re.sub(rf"^{re.escape(key)}\s*=.*$",line,content,flags=re.M) if re.search(rf"^{re.escape(key)}\s*=",content,re.M) else content.rstrip()+"\n"+line+"\n"
    desc.write_text(content)
    print("Built",out)

if __name__=="__main__": main()
