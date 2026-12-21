"""Local release job. Install a stable copy beside the isolated deployment checkout."""
import fcntl
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
from datetime import datetime, timezone

HOME = Path(__file__).resolve().parent
SOURCE = HOME / "source"
STATE = HOME / "status.json"
INTERVAL = 5 * 24 * 60 * 60
SITE = "astral-sidc"
DOMAIN = "astral.sidc.ai"
ORIGIN = "https://github.com/nirayana/astral-journey.git"


def timestamp(seconds):
    return datetime.fromtimestamp(seconds, timezone.utc).isoformat(timespec="seconds")


def save(state, phase):
    state.update(phase=phase, updated=timestamp(time.time()))
    temp = STATE.with_suffix(".tmp")
    temp.write_text(json.dumps(state, indent=2) + "\n")
    temp.replace(STATE)
    print(state["updated"], phase, flush=True)


def run(*args, cwd=SOURCE, capture=False, timeout=900):
    # Never log API responses, credential helpers or request bodies.
    result = subprocess.run(args, cwd=cwd, text=True, check=True, timeout=timeout,
                            stdout=subprocess.PIPE if capture else None,
                            stderr=subprocess.PIPE if capture else None)
    return result.stdout.strip() if capture else None


def head():
    if run("git", "remote", "get-url", "origin", capture=True) != ORIGIN:
        raise RuntimeError("Unexpected origin")
    run("git", "fetch", "--no-tags", "origin", "refs/heads/main:refs/remotes/origin/main", timeout=120)
    return run("git", "rev-parse", "--verify", "refs/remotes/origin/main^{commit}", capture=True)


def site():
    data = json.loads(run("netlify", "api", "getSite", "--data",
                          json.dumps({"site_id": SITE + ".netlify.app"}), capture=True, timeout=90))
    if data["name"] != SITE or data["custom_domain"] != DOMAIN or not data["force_ssl"]:
        raise RuntimeError("Unexpected production domain or HTTPS configuration")
    return data["id"], data["published_deploy"]["id"]


def upload(stage, sha, production=False):
    flags = ["--prod"] if production else []
    result = json.loads(run("netlify", "deploy", "--site", SITE, "--no-build", "--json",
                            "--message", "main " + sha, *flags, cwd=stage, capture=True))
    deploy_id = result["deploy_id"]
    if not re.fullmatch("[0-9a-f]{24}", deploy_id) or result["site_name"] != SITE:
        raise RuntimeError("Unexpected deployment")
    return deploy_id


def prepare(sha):
    if run("git", "status", "--porcelain", capture=True):
        raise RuntimeError("Release checkout has local edits")
    run("git", "switch", "--detach", sha)
    run("swift", "build", "--package-path", "web", "--scratch-path", "build/web",
        "-c", "release", "--only-use-versions-from-resolved-file")
    for path in sorted((SOURCE / "frontend").rglob("*.js")):
        run("node", "--check", path)
    run("node", "--check", "web/production/astral.mjs")
    run(sys.executable, "-B", "-S", "web/test_chart.py")
    run(sys.executable, "-B", "-m", "unittest", "discover", "-s", "tests")
    run(sys.executable, "-B", "web/production/test_auto_deploy.py")
    run("sh", "web/production/build.sh")
    return Path(run(sys.executable, "-B", "web/production/package.py", capture=True))


def verify(url):
    run(sys.executable, "-B", "web/production/verify.py", url, timeout=420)
    run("node", "web/production/smoke.mjs", url, timeout=180)


def release(state):
    sha = head()
    state["candidate"] = sha
    state["checked"] = timestamp(time.time())
    if state.get("published") == sha:
        save(state, "unchanged")
        return
    save(state, "building and testing")
    stage = prepare(sha)
    site_id, previous = site()
    state["previous_deploy"] = previous
    save(state, "uploading draft")
    draft = upload(stage, sha)
    state["draft"] = draft
    save(state, "testing draft")
    verify(f"https://{draft}--{SITE}.netlify.app")
    save(state, "checking for newer releases")
    if head() != sha or site() != (site_id, previous):
        save(state, "superseded")
        return
    save(state, "publishing")
    production = upload(stage, sha, production=True)
    state["deploy"] = production
    save(state, "checking production")
    if site() != (site_id, production):
        raise RuntimeError("Another deploy is live")
    try:
        verify("https://" + DOMAIN)
    except Exception:
        # Never replace an intervening release or publish an untested fallback.
        if site() == (site_id, production):
            save(state, "restoring previous deploy")
            run("netlify", "api", "restoreSiteDeploy", "--data",
                json.dumps({"site_id": site_id, "deploy_id": previous}), capture=True)
            if site() != (site_id, previous):
                raise RuntimeError("Rollback unconfirmed")
            save(state, "rolled back")
        raise
    state.update(published=sha, published_at=timestamp(time.time()))
    save(state, "live")


def check(now):
    state = json.loads(STATE.read_text()) if STATE.exists() else {}
    if now < state.get("next_check_epoch", 0):
        return
    state.update(next_check_epoch=now + INTERVAL, next_check=timestamp(now + INTERVAL))
    state.pop("error", None)
    save(state, "checking main")
    try:
        release(state)
    except Exception as exc:
        state["error"] = type(exc).__name__ + " during " + state["phase"]
        if isinstance(exc, subprocess.CalledProcessError):
            state["error"] += f" ({Path(exc.cmd[0]).name} exited {exc.returncode})"
        if state["phase"] == "checking main":
            # An offline Mac has not completed the scheduled check yet.
            state.update(next_check_epoch=now + 3600, next_check=timestamp(now + 3600))
        save(state, "failed" if state["phase"] != "rolled back" else "rolled back")
        print(state["error"], file=sys.stderr)
        return 1


if __name__ == "__main__":
    os.umask(0o077)
    if not (SOURCE / ".git").is_dir():
        sys.exit("Run the installed job beside its dedicated source checkout.")
    with (HOME / "release.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            sys.exit("A release is already running.")
        sys.exit(check(int(time.time())))
