"""Uso: python3 scripts/audit-release.py TAG [PR RUN_ID] (checkout com gh autenticado)."""
import base64
import hashlib
import json
import re
import subprocess
import sys

tag = sys.argv[1]
pull_number = sys.argv[2] if len(sys.argv) > 2 else None
run_id = sys.argv[3] if len(sys.argv) > 3 else None
repo = "TomasAlric/abc-modules-ecs-cluster"


def github(*args):
    return subprocess.check_output(["gh", *args], text=True)


def api(path):
    return json.loads(github("api", f"repos/{repo}/{path}"))


def at_tag(path):
    content = api(f"contents/{path}?ref={tag}")
    return base64.b64decode(content["content"]).decode()


release = api(f"releases/tags/{tag}")
commit = api(f"commits/{tag}")
changelog = at_tag("CHANGELOG.md")
assert tag[1:] in changelog and release["body"].strip()
tree = commit["commit"]["tree"]["sha"]

manual_tags = {"v6.0.0", "v6.1.0", "v6.1.1", "v6.2.0"}
if tag in manual_tags:
    assert release["author"]["login"] == "TomasAlric"
    assert not release["draft"] and not release["prerelease"]
    print(json.dumps({
        "tag": tag,
        "type": "manual_legacy",
        "commit": commit["sha"],
        "tree": tree,
        "release_id": release["id"],
        "release": release["html_url"],
    }))
    sys.exit(0)

assert pull_number and run_id, "Automated releases require PR and RUN_ID"
pr = api(f"pulls/{pull_number}")
run = api(f"actions/runs/{run_id}")
assert pr["merged"] and pr["merge_commit_sha"] == commit["sha"]
assert run["path"] == ".github/workflows/ci.yml" and run["event"] == "pull_request"
assert run["conclusion"] == "success" and run["head_sha"] == pr["head"]["sha"]
assert json.loads(at_tag(".release-please-manifest.json"))["."] == tag[1:]
assert pr["base"]["ref"] == "main" and pr["head"]["ref"] == "release-please--branches--main"
assert release["body"].strip() in changelog
log = github("run", "view", run_id, "--repo", repo, "--log")
assert re.search(r"\t[0-9ZT:.-]+ " + tree + r"\s*$", log, re.MULTILINE)
has_certificate = any(a["name"] == "certification.json" for a in release.get("assets", []))
assert has_certificate, "published certificate missing"
cert_raw = github("release", "download", tag, "--repo", repo, "--pattern", "certification.json", "--output", "-")
cert_doc = json.loads(cert_raw)
assert cert_doc["certified_tree"] == tree and cert_doc["merge_commit"] == commit["sha"]
assert cert_doc["policy_version"] == 3
c = cert_doc["certification"]
for k in ("result", "fresh_installation", "consumer_upgrade", "terraform_contracts",
          "upgrade_impact_policy", "post_upgrade_idempotency", "cleanup"):
    assert c[k] == "PASS"
annotation = api("git/ref/tags/" + tag)["object"]
assert annotation["type"] == "tag"
target = api("git/tags/" + annotation["sha"])
assert target["object"]["sha"] == commit["sha"] and target["object"]["type"] == "commit"
proposal = {"proof": cert_doc, "name": release["name"], "notes": release["body"]}
encoded = json.dumps(proposal, separators=(",", ":"), ensure_ascii=False).encode()
digest = hashlib.sha256(encoded).hexdigest()
assert target["message"].strip() == "proposal-sha256 " + digest
assert cert_doc["run_id"] == int(run_id) and cert_doc["candidate_head"] == run["head_sha"]
assert cert_doc["evidence_reuse"]["reused"] is False
print(json.dumps({
    "tag": tag,
    "type": "automated_certified",
    "commit": commit["sha"],
    "tree": tree,
    "certified_head": run["head_sha"],
    "release_candidate": cert_doc["release_candidate"]["reference"],
    "external_consumer": cert_doc.get("external_consumer"),
    "proposal_sha256": digest,
    "tag_object": annotation["sha"],
    "pr": pr["html_url"],
    "ci": run["html_url"],
    "release": release["html_url"],
}))
