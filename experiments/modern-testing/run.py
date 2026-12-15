#!/usr/bin/env python3
"""Run isolated Terraform tests and a provider-free scheduling benchmark."""

import argparse
import json
import os
from pathlib import Path
import platform
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from xml.etree import ElementTree

HERE = Path(__file__).resolve().parent
FIXTURES = HERE / "fixtures"
AWS_ADDRESS = "registry.terraform.io/hashicorp/aws"
INIT = ["init", "-no-color", "-input=false", "-lockfile=readonly"]
TEST = ["test", "-no-color"]


class ExperimentError(RuntimeError):
    pass


def invoke(tf, args, work, evidence, *, expected=0, measure=False):
    home = work / ".test-home"
    home.mkdir(exist_ok=True)
    cli_config = home / "terraform.rc"
    cli_config.touch(exist_ok=True)
    env = {
        "PATH": os.defpath,
        "HOME": str(home),
        "TF_CLI_CONFIG_FILE": str(cli_config),
        "TF_IN_AUTOMATION": "true",
        "CHECKPOINT_DISABLE": "1",
        "AWS_CONFIG_FILE": os.devnull,
        "AWS_SHARED_CREDENTIALS_FILE": os.devnull,
        "AWS_EC2_METADATA_DISABLED": "true",
        "AWS_IGNORE_CONFIGURED_ENDPOINT_URLS": "true",
    }
    with evidence.open("w") as stream:
        started = time.monotonic()
        with subprocess.Popen(
            [tf, *args], cwd=work, env=env, stdout=stream, stderr=subprocess.STDOUT,
        ) as child:
            _, status, usage = os.wait4(child.pid, 0)
            child.returncode = os.waitstatus_to_exitcode(status)
            elapsed = time.monotonic() - started

    if child.returncode != expected:
        details = evidence.read_text()[-6000:]
        raise ExperimentError(
            f"{work.name}: {args} exited {child.returncode}; expected {expected}\n"
            f"{details}\nFull output: {evidence}"
        )
    if measure:
        memory_kib = usage.ru_maxrss / 1024 if sys.platform == "darwin" else usage.ru_maxrss
        return {"seconds": elapsed, "max_rss_kib": memory_kib}


def fixture_copy(name, destination):
    return shutil.copytree(
        FIXTURES / name, destination,
        ignore=shutil.ignore_patterns(".terraform", ".test-home", "*.tfstate*"),
    )


def junit_report(path, expected):
    root = ElementTree.parse(path).getroot()
    cases = {}
    totals = dict(tests=0, failures=0, skipped=0, errors=0)
    if root.tag != "testsuites":
        raise ExperimentError(f"Unexpected JUnit root in {path}: {root.tag}")
    for suite in root.findall("testsuite"):
        found = dict(tests=0, failures=0, skipped=0, errors=0)
        for case in suite.findall("testcase"):
            found["tests"] += 1
            name = case.get("name")
            if name in cases:
                raise ExperimentError(f"Duplicate testcase {name} in {path}")
            state = "pass"
            for tag, counter in (("failure", "failures"), ("skipped", "skipped"), ("error", "errors")):
                if case.find(tag) is not None:
                    found[counter] += 1
                    state = tag
            cases[name] = state
        for key, count in found.items():
            if int(suite.attrib[key]) != count:
                raise ExperimentError(f"JUnit {key} mismatch in {path}: {suite.attrib} vs {found}")
            totals[key] += count
    if cases != expected:
        raise ExperimentError(f"Unexpected JUnit cases in {path}: {cases}; expected {expected}")
    return totals


def check_version(tf, expected, work, out):
    path = out / f"terraform-{expected}.json"
    invoke(tf, ["version", "-json"], work, path)
    version = json.loads(path.read_text())["terraform_version"]
    if version != expected:
        raise ExperimentError(f"Expected Terraform {expected}, received {version}")


def mutate(path, old, new):
    source = path.read_text()
    if source.count(old) != 1:
        raise ExperimentError(f"Expected one mutation target in {path}: {old!r}")
    path.write_text(source.replace(old, new))


def verify_mock_bindings(work):
    terraform_files = list(work.rglob("*.tf"))
    resources = 0
    for path in terraform_files:
        source = path.read_text()
        if re.search(r"(?m)^\s*provider\s+\"", source):
            raise ExperimentError(f"Real provider configuration in {path}")
        resources += len(re.findall(r'(?m)^(?:resource|data) "aws_', source))
        for body in re.findall(r'(?ms)^(?:resource|data) "aws_.*?\{\n(.*?)^}', source):
            if not re.search(r"(?m)^\s*provider\s*=\s*aws\.sandbox\s*$", body):
                raise ExperimentError(f"Missing explicit sandbox alias in {path}")
    if resources != 8:
        raise ExperimentError("Unexpected resource inventory in AWS fixture")
    tests = sorted(work.rglob("*.tftest.hcl"))
    if [path.name for path in tests] != ["topology-overrides.tftest.hcl", "topology-plan.tftest.hcl"]:
        raise ExperimentError("Unexpected test file inventory in AWS fixture")
    for test in tests:
        source = test.read_text()
        if source.count("providers = { aws.sandbox = aws.sandbox }") != 1:
            raise ExperimentError(f"Missing explicit mock binding in {test}")
        if source.count('mock_provider "aws"') != 1 or re.search(r'(?m)^\s*provider\s+"', source):
            raise ExperimentError(f"Expected only the sandbox AWS mock in {test}")
        if not re.search(r'(?m)^\s*alias\s*=\s*"sandbox"\s*$', source):
            raise ExperimentError(f"The declared AWS mock must provide the sandbox alias in {test}")
    if list(work.rglob("*.tf.json")) or list(work.rglob("*.tftest.json")):
        raise ExperimentError("Unexpected JSON Terraform configuration in AWS fixture")


def checks(args, work):
    out = args.out
    scenarios = {}
    check_version(args.baseline, "1.6.6", work, out)
    check_version(args.modern, "1.17.3", work, out)
    capacity_tests = {
        "accept_boundary": "pass",
        "reject_below_minimum": "pass",
        "reject_above_maximum": "pass",
    }
    for fixture, version, tf in (
        ("precondition", "1.6.6", args.baseline),
        ("precondition", "1.17.3", args.modern),
        ("cross-variable", "1.17.3", args.modern),
    ):
        name = f"{fixture}-{version}"
        root = fixture_copy(fixture, work / name)
        invoke(tf, INIT, root, out / f"{name}-init.log")
        cmd = [*TEST]
        report = out / f"{name}.xml"
        if version == "1.17.3":
            cmd.append(f"-junit-xml={report}")
        log = out / f"{name}.log"
        invoke(tf, cmd, root, log)
        if version == "1.17.3":
            scenarios[name] = junit_report(report, capacity_tests)
        else:
            if "3 passed, 0 failed" not in log.read_text():
                raise ExperimentError(f"Missing three passing tests in {log}")
            scenarios[name] = {"tests": 3, "failures": 0}

    for fixture in ("precondition", "cross-variable"):
        name = f"{fixture}-mutation"
        root = fixture_copy(fixture, work / name)
        mutate(root / "main.tf", "var.desired_capacity <= var.max_size", "var.desired_capacity < var.max_size")
        invoke(args.modern, INIT, root, out / f"{name}-init.log")
        report = out / f"{name}.xml"
        invoke(args.modern, [*TEST, f"-junit-xml={report}"], root, out / f"{name}.log", expected=1)
        scenarios[name] = junit_report(
            report,
            {"accept_boundary": "error", "reject_below_minimum": "skipped", "reject_above_maximum": "skipped"},
        )

    name = "junit-assertion-mutation"
    root = fixture_copy("precondition", work / name)
    mutate(root / "main.tf", "input = var.desired_capacity", "input = var.desired_capacity - 1")
    invoke(args.modern, INIT, root, out / f"{name}-init.log")
    report = out / f"{name}.xml"
    invoke(args.modern, [*TEST, f"-junit-xml={report}"], root, out / f"{name}.log", expected=1)
    scenarios[name] = junit_report(
        report,
        {"accept_boundary": "failure", "reject_below_minimum": "pass", "reject_above_maximum": "pass"},
    )

    if args.include_aws:
        expected = {"plan_topology": "pass", "apply_isolated_overrides": "pass"}
        for name, change in (
            ("aws-mock", None),
            ("aws-mutation-imdsv2", ('http_tokens                 = "required"', 'http_tokens                 = "optional"', "The launch template must require IMDSv2")),
            ("aws-mutation-ebs", ("encrypted             = true", "encrypted             = false", "The launch template must use an encrypted")),
            ("aws-mutation-spot", ('spot_allocation_strategy                 = "price-capacity-optimized"', 'spot_allocation_strategy                 = "capacity-optimized"', "The ASG must prefer the configured Spot strategy")),
        ):
            root = fixture_copy("aws", work / name)
            verify_mock_bindings(root)
            if change:
                mutate(root / "topology/main.tf", change[0], change[1])
            home = root / ".test-home"
            home.mkdir()
            if args.provider_mirror:
                config = f"provider_installation {{\n  filesystem_mirror {{\n    path = {json.dumps(str(args.provider_mirror))}\n  }}\n}}\n"
                (home / "terraform.rc").write_text(config)
            invoke(args.modern, INIT, root, out / f"{name}-init.log")
            inventory = out / f"{name}-providers.log"
            invoke(args.modern, ["providers", "-no-color"], root, inventory)
            addresses = set(re.findall(r"provider\[([^\]]+)\]", inventory.read_text()))
            if addresses != {AWS_ADDRESS}:
                raise ExperimentError(f"Unexpected providers in {inventory}: {addresses}")
            report = out / f"{name}.xml"
            log = out / f"{name}.log"
            invoke(
                args.modern, [*TEST, f"-junit-xml={report}"], root, log,
                expected=1 if change else 0,
            )
            if change and change[2] not in log.read_text():
                raise ExperimentError(f"Mutation did not trigger its intended assertion in {log}")
            cases = {"plan_topology": "failure", "apply_isolated_overrides": "pass"} if change else expected
            scenarios[name] = junit_report(report, cases)
    (out / "checks.json").write_text(json.dumps(scenarios, indent=2) + "\n")


def benchmark_project(root, modern):
    root.mkdir()
    tests = root / "tests"
    tests.mkdir()
    (root / "main.tf").write_text('terraform {\n  required_version = ">= 1.6.6, < 2.0.0"\n}\n')
    blocks = ["test {\n  parallel = true\n}\n"] if modern else []
    for i in range(8):
        module = root / f"workload-{i}"
        module.mkdir()
        shutil.copyfile(FIXTURES / "benchmark/workload.tf", module / "main.tf")
        blocks.append(
            f'run "workload_{i}" {{\n'
            '  command = apply\n'
            '  module {\n'
            f'    source = "./workload-{i}"\n'
            '  }\n'
            '  assert {\n'
            '    condition     = output.value == "provider-free"\n'
            '    error_message = "Expected the completed local workload."\n'
            '  }\n'
            '}\n'
        )
    (tests / "workload.tftest.hcl").write_text("\n".join(blocks))


def observed_runs(report):
    active = set()
    completed = set()
    peak = 0
    conclusion = {}
    for line in report.read_text().splitlines():
        event = json.loads(line)
        if event["type"] == "test_run":
            data = event["test_run"]
            run = event["@testrun"]
            if data["progress"] == "starting":
                active.add(run)
                peak = max(peak, len(active))
            if data["progress"] == "complete":
                active.discard(run)
                if data["status"] == "pass":
                    completed.add(run)
        if event["type"] == "test_summary":
            conclusion = event["test_summary"]
    if active or len(completed) != 8 or conclusion.get("status") != "pass":
        raise ExperimentError(f"Invalid execution result in {report}: {conclusion}, {completed}, {active}")
    return peak


def benchmark(args, work):
    out = args.out
    check_version(args.baseline, "1.6.6", work, out)
    check_version(args.modern, "1.17.3", work, out)
    scenarios = [("1.6.6", args.baseline, 1), *(("1.17.3", args.modern, p) for p in (1, 2, 4, 8))]
    groups = {f"{version}-p{p}": [] for version, _, p in scenarios}
    # Rotate scenario order across five rounds to distribute cache and machine drift.
    for repetition in range(5):
        offset = repetition % len(scenarios)
        order = scenarios[offset:] + scenarios[:offset]
        for version, tf, parallelism in order:
            key = f"{version}-p{parallelism}"
            name = f"{key}-sample-{repetition + 1}"
            root = work / name
            modern = version == "1.17.3"
            benchmark_project(root, modern)
            init = invoke(tf, INIT, root, out / f"{name}-init.log", measure=True)
            log = out / f"{name}-test.ndjson"
            cmd = [*TEST, "-json"]
            if modern:
                cmd += [f"-run-parallelism={parallelism}"]
            test = invoke(tf, cmd, root, log, measure=True)
            peak = observed_runs(log)
            if peak != parallelism:
                raise ExperimentError(f"{name}: observed {peak} active runs; expected {parallelism}")
            groups[key].append({"sample": repetition + 1, "init": init, "test": test, "peak_active_runs": peak})

    medians = {}
    for scenario, samples in groups.items():
        medians[scenario] = {
            phase: {field: statistics.median(sample[phase][field] for sample in samples)
                    for field in ("seconds", "max_rss_kib")}
            for phase in ("init", "test")
        }
    result = {"platform": platform.platform(), "samples": groups, "medians": medians}
    (out / "benchmark.json").write_text(json.dumps(result, indent=2) + "\n")
    print(json.dumps(medians, indent=2))


def executable(path):
    resolved = shutil.which(path)
    if not resolved:
        raise argparse.ArgumentTypeError(f"Terraform executable not found: {path}")
    return Path(resolved).resolve()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task", choices=("checks", "benchmark"))
    parser.add_argument("--baseline", required=True, type=executable)
    parser.add_argument("--modern", required=True, type=executable)
    parser.add_argument("--out", required=True, type=lambda path: Path(path).resolve())
    parser.add_argument("--include-aws", action="store_true")
    parser.add_argument("--provider-mirror", type=lambda path: Path(path).resolve())
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    try:
        with tempfile.TemporaryDirectory(prefix="modern-tf-") as temp:
            {"checks": checks, "benchmark": benchmark}[args.task](args, Path(temp))
    except ExperimentError as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
