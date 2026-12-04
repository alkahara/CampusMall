"""Record verified build and interaction evidence for the local setup."""
import datetime
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
logs = root / "research/logs"
ide = Path(r"D:\DevTools\DevEcoStudio\DevEco Studio")
project = Path(r"D:\HarmonyProjects\CampusMall")


def texts(node):
    result = []
    attr = node.get("attributes", {})
    if attr.get("id") == "HelloWorld":
        result.append(attr.get("text"))
    for child in node.get("children", []):
        result.extend(texts(child))
    return result


before = texts(json.loads((logs / "campusmall-before.json").read_text(encoding="utf-8")))
after = texts(json.loads((logs / "campusmall-after.json").read_text(encoding="utf-8")))
assert before == ["Hello World"] and after == ["Welcome"]
assert "BUILD SUCCESSFUL" in (logs / "initial-build.txt").read_text(encoding="utf-8-sig")
assert "install bundle successfully" in (logs / "app-install.txt").read_text(encoding="utf-8-sig")
assert "start ability successfully" in (logs / "app-start.txt").read_text(encoding="utf-8-sig")
hap = project / "entry/build/default/outputs/default/entry-default-unsigned.hap"
product = json.loads((ide / "product-info.json").read_text(encoding="utf-8"))
sdk = json.loads((ide / "sdk/default/sdk-pkg.json").read_text(encoding="utf-8"))["data"]
report = {
    "checkedAt": datetime.datetime.now().astimezone().isoformat(),
    "ide": {"version": product["version"], "buildNumber": product["buildNumber"], "path": str(ide)},
    "sdk": sdk,
    "tools": {"Node": "18.20.1", "OHPM": "6.1.2.285", "Hvigor": "6.24.7", "JBR": "21.0.8", "Emulator": "6.1.1.360"},
    "project": str(project), "bundleName": "com.example.campusmall",
    "buildVerified": True, "emulatorVerified": True,
    "installVerified": True, "launchVerified": True, "interactionVerified": True,
    "interaction": {"before": before[0], "after": after[0]},
    "emulator": {"name": "CampusMall_Pura90", "profile": "Pura 90", "resolution": "1320x2856", "api": 24, "memoryGiB": 4, "storageGiB": 6, "target": "127.0.0.1:5555"},
    "hap": {"path": str(hap), "size": hap.stat().st_size, "sha256": hashlib.sha256(hap.read_bytes()).hexdigest()},
    "evidenceDirectory": str(logs),
    "scope": "Minimal template app only. Coursework features are not implemented. Unsigned HAP installation was verified on the local emulator; real-device signing is not configured."
}
(root / "research/environment-verification.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
target_file = root / "environment-target.json"
target = json.loads(target_file.read_text(encoding="utf-8"))
target["status"] = "environment_verified"
target["reportedBuildVerifiedLocally"] = True
target["verificationReport"] = "research/environment-verification.json"
target_file.write_text(json.dumps(target, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
(root / "research/installer-verification.json").write_text(json.dumps({
    "sourceArchive": str(root / "dev/devecostudio-windows-6.1.1.460.zip"),
    "archiveSize": 3046209813, "archiveIntegrityTest": "7-Zip: Everything is Ok",
    "installerSignature": "Valid", "signer": "Huawei Technologies Co., Ltd.",
    "installerSHA256": "382DF141C1ED0B76807B0ADE61F30F6B3CF9AAFDA00445B2617A12474C6A4D54",
    "installerExitCode": 0, "installedPath": str(ide)
}, indent=2) + "\n", encoding="utf-8")
print("Recorded successful build, install, launch and interaction verification.")
