"""Install the five-day release check as a per-user macOS LaunchAgent."""
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys

label = "ai.sidc.astral.deploy"
folder = Path(sys.argv[1]).resolve()
source = folder / "source"
python = folder.parent / "repo/.venv/bin/python"
pw = folder / "playwright-core"
agent = Path.home() / "Library/LaunchAgents" / (label + ".plist")
domain = "gui/" + str(os.getuid())
if agent.exists():
    sys.exit("LaunchAgent already present. Unload it and archive its plist before reinstalling.")
for path in (python, source / ".git", source / "build/production/tools/sdks",
             source / "build/production/tools/swiftpkg", pw / "package.json"):
    if not path.exists():
        sys.exit(f"Missing prerequisite: {path}")
os.umask(0o077)
env = {
    "PATH": os.pathsep.join([str(Path(shutil.which(name)).parent) for name in ("node", "netlify", "gh")]
                            + ["/usr/bin", "/bin", "/usr/sbin", "/sbin"]),
    "ASTRAL_PLAYWRIGHT": str(pw),
    "DEVELOPER_DIR": "/Applications/Xcode.app/Contents/Developer",
    "GIT_TERMINAL_PROMPT": "0",
    "NETLIFY_CLI_TELEMETRY_DISABLED": "1",
    "CI": "true",
}
runner = folder / "auto_deploy.py"
shutil.copyfile(Path(__file__).with_name(runner.name), runner)
# RunAtLoad handles logins after a missed interval. The hourly local wake checks
# the persisted due date before any network operation or build.
config = {
    "Label": label, "RunAtLoad": True, "StartInterval": 3600,
    "ProcessType": "Background", "WorkingDirectory": str(folder),
    "ProgramArguments": [str(python), "-B", "-u", str(runner)],
    "EnvironmentVariables": env,
    "StandardOutPath": str(folder / "release.log"),
    "StandardErrorPath": str(folder / "release.log"),
}
agent.parent.mkdir(parents=True, exist_ok=True)
with agent.open("xb") as fp:
    plistlib.dump(config, fp)
subprocess.run(["plutil", "-lint", agent], check=True)
subprocess.run(["launchctl", "bootstrap", domain, agent], check=True)
print("Started", label)
