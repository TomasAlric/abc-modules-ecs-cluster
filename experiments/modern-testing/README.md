# Experimental Terraform testing

The module and its original contract suite remain at Terraform 1.6.6. The standalone fixtures use Terraform 1.6.6 and 1.17.3. Each invocation creates temporary copies and independent state.

```sh
python3 experiments/modern-testing/run.py checks \
  --baseline /path/to/1.6.6/terraform --modern /path/to/1.17.3/terraform \
  --out /tmp/terraform-experimental/checks

python3 experiments/modern-testing/run.py benchmark \
  --baseline /path/to/1.6.6/terraform --modern /path/to/1.17.3/terraform \
  --out /tmp/terraform-experimental/benchmark
```

Add `--include-aws` to exercise the separate AWS fixture. A verified package mirror can be supplied with `--provider-mirror /path/to/mirror`. The hosted workflow verifies the Terraform and provider archives before it runs the fixtures in an isolated network namespace. AWS resources and data sources each require the `aws.sandbox` alias, and both test files explicitly bind it to their mock. The only external provider is `hashicorp/aws` at 6.64.0, scoped to this fixture. The runner passes a minimal environment with no AWS credentials or metadata access. Terraform still starts the provider plugin to read its schema, so the host must allow a local plugin socket.

The unmodified fixture exercises computed plan-time values, mock data and resources, resource/data/module overrides, and a mocked apply with native cleanup. Plan-time generation is scoped to the plan test. The apply test uses normal apply-time generation because synthetic values generated early can change when Terraform expands the final plan. Temporary mutations relax IMDSv2, remove EBS encryption, and change the Spot strategy. Each mutation must fail its targeted assertion. The capacity fixtures compare equivalent preconditions and cross-variable rules with passing boundary tests and expected failures on both sides of the allowed range. Temporary mutations exercise JUnit failure, error and skip states.

The benchmark uses eight independent applies with a 350 ms local wait per apply and validates observed concurrency from Terraform JSON events. Terraform 1.17.3 uses `-run-parallelism` for test runs. `-parallelism` governs operations within a run. The benchmark measures init and test separately across five rotated rounds on the same host. Peak RSS covers the Terraform process. The workload measures scheduling of independent waits and is synthetic.

The workflow runs only on `poc/terraform-modern-testing`. Its JUnit, logs and measurements are experimental evidence.
