"""Create a small environment-verification app from the installed IDE template."""
import argparse
import json
import shutil
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--ide", default=r"D:\DevTools\DevEcoStudio\DevEco Studio")
parser.add_argument("--project", default=r"D:\HarmonyProjects\CampusMall")
args = parser.parse_args()
ide = Path(args.ide)
project = Path(args.project)
template = ide / "plugins/deveco-code-plugin/previewProjectTemplate"
assert (ide / "product-info.json").exists(), "IDE installation is not ready"
assert (template / "entry/src/main/ets/pages/Index.ets").exists(), "Bundled template is missing"
if project.exists() and any(project.iterdir()):
    raise RuntimeError(f"Refusing to overwrite a nonempty project: {project}")
project.mkdir(parents=True, exist_ok=True)


def write_json(relative, value):
    target = project / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


shutil.copytree(template / "AppScope/resources", project / "AppScope/resources")
shutil.copytree(template / "entry/src/main/resources", project / "entry/src/main/resources")
for relative in ["hvigorfile.ts", "entry/hvigorfile.ts", "entry/oh-package.json5"]:
    target = project / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(template / relative, target)
for relative in ["entry/src/main/ets/entryability/EntryAbility.ets", "entry/src/main/ets/pages/Index.ets"]:
    target = project / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(template / relative, target)

write_json("AppScope/app.json5", {"app": {
    "bundleName": "com.example.campusmall", "vendor": "campusmall",
    "versionCode": 1000000, "versionName": "1.0.0",
    "icon": "$media:layered_image", "label": "$string:app_name"
}})
write_json("AppScope/resources/base/element/string.json", {"string": [{"name": "app_name", "value": "CampusMall"}]})
write_json("build-profile.json5", {
    "app": {"signingConfigs": [], "products": [{
        "name": "default", "compatibleSdkVersion": "6.1.1(24)",
        "targetSdkVersion": "6.1.1(24)", "runtimeOS": "HarmonyOS"
    }], "buildModeSet": [{"name": "debug"}, {"name": "release"}]},
    "modules": [{"name": "entry", "srcPath": "./entry", "targets": [{"name": "default", "applyToProducts": ["default"]}]}]
})
write_json("oh-package.json5", {"modelVersion": "6.1.1", "description": "CampusMall environment verification", "dependencies": {}, "devDependencies": {}})
write_json("hvigor/hvigor-config.json5", {"modelVersion": "6.1.1", "dependencies": {}})
write_json("entry/build-profile.json5", {"apiType": "stageMode", "buildOption": {}, "targets": [{"name": "default"}]})
write_json("entry/src/main/module.json5", {"module": {
    "name": "entry", "type": "entry", "description": "$string:module_desc",
    "mainElement": "EntryAbility", "deviceTypes": ["phone"],
    "deliveryWithInstall": True, "installationFree": False, "pages": "$profile:main_pages",
    "abilities": [{"name": "EntryAbility", "srcEntry": "./ets/entryability/EntryAbility.ets",
        "description": "$string:EntryAbility_desc", "icon": "$media:layered_image",
        "label": "$string:EntryAbility_label", "startWindowIcon": "$media:startIcon",
        "startWindowBackground": "$color:start_window_background", "exported": True,
        "skills": [{"entities": ["entity.system.home"], "actions": ["action.system.home"]}]}]
}})
write_json("entry/src/main/resources/base/profile/main_pages.json", {"src": ["pages/Index"]})
(project / "local.properties").write_text("sdk.dir=" + str(ide / "sdk").replace("\\", "/") + "\n", encoding="utf-8")
(project / ".gitignore").write_text("oh_modules/\n.hvigor/\nbuild/\n**/build/\n.idea/\nlocal.properties\n*.p12\n*.cer\n*.p7b\n", encoding="utf-8")
(project / "TEMPLATE_SOURCE.txt").write_text(
    "Created from the previewProjectTemplate bundled with DevEco Studio 6.1.1.460.\n"
    "Adjusted project identity, Phone-only module, API 24 and modelVersion 6.1.1.\n"
    "This initial app verifies the development environment; coursework features are not implemented.\n", encoding="utf-8")
print(f"Created minimal project at {project}")
