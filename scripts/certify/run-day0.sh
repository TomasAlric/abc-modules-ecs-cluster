#!/usr/bin/env bash
# POC 02: Fresh Installation Certification (Day 0) for abc-modules-ecs-cluster via remote Git candidate reference.
set -euo pipefail

CANDIDATE_REF="${1:?Usage: run-day0.sh <candidate_ref> <output_json> [repo_url]}"
OUTPUT_JSON="${2:?Usage: run-day0.sh <candidate_ref> <output_json> [repo_url]}"
REPO_URL="${3:-https://github.com/TomasAlric/abc-modules-ecs-cluster.git}"

EXPECTED_MODULE_HASH="$(git rev-parse 'HEAD^{tree}')"
WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/ecs-day0-cert-XXXXXX")"
SCENARIOS=("fresh_defaults" "fresh_custom")
DAY0_STATUS="FAIL"
CLEANUP_STATUS="PASS"
IDEMPOTENCY_STATUS="PASS"
CONTRACTS_STATUS="PASS"
FAILURE_REASON=""
SCENARIO_RESULTS="[]"

cleanup_day0() {
  local exit_code=$?
  for scenario in "${SCENARIOS[@]}"; do
    local dir="$WORK_ROOT/$scenario"
    if [[ -d "$dir" && -f "$dir/terraform.tfstate" ]]; then
      local remaining
      remaining="$(jq '.resources | length' "$dir/terraform.tfstate" 2>/dev/null || echo 1)"
      if [[ "$remaining" != "0" ]]; then
        if (cd "$dir" && terraform destroy -auto-approve -input=false >/dev/null 2>&1); then
          remaining="$(jq '.resources | length' "$dir/terraform.tfstate" 2>/dev/null || echo 1)"
        fi
      fi
      if [[ "$remaining" != "0" ]]; then
        CLEANUP_STATUS="FAIL"
        FAILURE_REASON="${FAILURE_REASON:-Cleanup left residual resources in $scenario}"
      fi
    fi
    rm -rf "$dir"
  done
  rm -rf "$WORK_ROOT"
  if [[ "$exit_code" -ne 0 && "$DAY0_STATUS" == "PASS" ]]; then
    DAY0_STATUS="FAIL"
  fi
  if [[ "$CLEANUP_STATUS" != "PASS" ]]; then
    DAY0_STATUS="FAIL"
  fi
  jq -n \
    --arg result "$DAY0_STATUS" \
    --arg cleanup "$CLEANUP_STATUS" \
    --arg idempotency "$IDEMPOTENCY_STATUS" \
    --arg contracts "$CONTRACTS_STATUS" \
    --arg candidate_ref "$CANDIDATE_REF" \
    --arg expected_module_hash "$EXPECTED_MODULE_HASH" \
    --arg failure_reason "$FAILURE_REASON" \
    --argjson scenarios "$SCENARIO_RESULTS" \
    '{
      result: $result,
      fresh_installation: $result,
      terraform_contracts: $contracts,
      idempotency: $idempotency,
      cleanup: $cleanup,
      candidate_ref: $candidate_ref,
      expected_module_hash: $expected_module_hash,
      failure_reason: (if $failure_reason == "" then null else $failure_reason end),
      scenarios: $scenarios
    }' > "$OUTPUT_JSON"
}
trap cleanup_day0 EXIT

write_consumer_config() {
  local scenario="$1"
  local dir="$2"
  mkdir -p "$dir"
  if [[ "$scenario" == "fresh_defaults" ]]; then
    cat > "$dir/main.tf" <<EOF
terraform {
  required_version = ">= 1.6.6, < 2.0.0"
}

module "ecs_cluster" {
  source = "git::${REPO_URL}?ref=${CANDIDATE_REF}"

  cluster_name = "consumer-day0-defaults"
}

output "cluster" {
  value = module.ecs_cluster.cluster
}

output "critical_ids" {
  value = module.ecs_cluster.critical_ids
}
EOF
  else
    cat > "$dir/main.tf" <<EOF
terraform {
  required_version = ">= 1.6.6, < 2.0.0"
}

module "ecs_cluster" {
  source = "git::${REPO_URL}?ref=${CANDIDATE_REF}"

  cluster_name         = "consumer-day0-custom"
  capacity_provider    = "FARGATE_SPOT"
  bottlerocket_version = "1.25.0+build.1"
  architecture         = "amd64"
  desired_capacity     = 3
  min_size             = 1
  max_size             = 6
  container_insights   = true
  tags                 = { environment = "certification", phase = "day0" }
}

output "cluster" {
  value = module.ecs_cluster.cluster
}

output "critical_ids" {
  value = module.ecs_cluster.critical_ids
}
EOF
  fi
}

run_scenario() {
  local scenario="$1"
  local dir="$WORK_ROOT/$scenario"
  write_consumer_config "$scenario" "$dir"

  terraform -chdir="$dir" init -input=false -no-color >/dev/null

  local recorded_source
  recorded_source="$(jq -r '.Modules[] | select(.Key=="ecs_cluster") | .Source' "$dir/.terraform/modules/modules.json")"
  if [[ "$recorded_source" != *"ref=${CANDIDATE_REF}" ]]; then
    FAILURE_REASON="Module source in modules.json ($recorded_source) does not match candidate ref ${CANDIDATE_REF}"
    return 1
  fi

  local downloaded_hash
  downloaded_hash="$(cd "$dir/.terraform/modules/ecs_cluster" && git rev-parse 'HEAD^{tree}')"
  if [[ "$downloaded_hash" != "$EXPECTED_MODULE_HASH" ]]; then
    FAILURE_REASON="Downloaded candidate module tree ($downloaded_hash) differs from certified workspace tree ($EXPECTED_MODULE_HASH)"
    return 1
  fi

  terraform -chdir="$dir" validate -no-color >/dev/null
  terraform -chdir="$dir" plan -input=false -no-color -out=day0.tfplan >/dev/null
  terraform -chdir="$dir" apply -input=false -no-color day0.tfplan >/dev/null

  local outputs_json
  outputs_json="$(terraform -chdir="$dir" output -json)"
  if [[ "$scenario" == "fresh_defaults" ]]; then
    echo "$outputs_json" | jq -e '
      .cluster.value.name == "consumer-day0-defaults" and
      .cluster.value.capacity_provider == "EC2" and
      .cluster.value.bottlerocket_version == "1.24.0" and
      .cluster.value.architecture == "x86_64" and
      .cluster.value.desired_capacity == 2 and
      .cluster.value.min_size == 1 and
      .cluster.value.max_size == 4 and
      .cluster.value.container_insights == true
    ' >/dev/null
  else
    echo "$outputs_json" | jq -e '
      .cluster.value.name == "consumer-day0-custom" and
      .cluster.value.capacity_provider == "FARGATE_SPOT" and
      .cluster.value.bottlerocket_version == "1.25.0+build.1" and
      .cluster.value.architecture == "x86_64" and
      .cluster.value.desired_capacity == 3 and
      .cluster.value.max_size == 6 and
      .cluster.value.tags.environment == "certification"
    ' >/dev/null
  fi

  local resource_id_hash
  resource_id_hash="$(echo "$outputs_json" | jq -r '.critical_ids.value.cluster_id' | shasum -a 256 | awk '{print $1}')"

  local plan_rc=0
  terraform -chdir="$dir" plan -detailed-exitcode -input=false -no-color >/dev/null || plan_rc=$?
  if [[ "$plan_rc" -ne 0 ]]; then
    IDEMPOTENCY_STATUS="FAIL"
    FAILURE_REASON="Day 0 idempotency plan failed with exit code $plan_rc in $scenario"
    return 1
  fi

  terraform -chdir="$dir" destroy -auto-approve -input=false -no-color >/dev/null
  local remaining_resources
  remaining_resources="$(jq '.resources | length' "$dir/terraform.tfstate")"
  if [[ "$remaining_resources" != "0" ]]; then
    CLEANUP_STATUS="FAIL"
    FAILURE_REASON="Day 0 destroy left $remaining_resources resources in $scenario"
    return 1
  fi
  rm -rf "$dir"

  SCENARIO_RESULTS="$(
    echo "$SCENARIO_RESULTS" | jq \
      --arg name "$scenario" \
      --arg source "$recorded_source" \
      --arg module_hash "$downloaded_hash" \
      --arg resource_digest "$resource_id_hash" \
      '. + [{
        scenario: $name,
        remote_source: $source,
        module_content_hash: $module_hash,
        resource_id_sha256: $resource_digest,
        contract_verified: true,
        idempotent: true,
        destroyed_cleanly: true
      }]'
  )"
}

for scenario in "${SCENARIOS[@]}"; do
  run_scenario "$scenario"
done

DAY0_STATUS="PASS"
echo "Day 0 Fresh Installation Certification: PASS (${CANDIDATE_REF})"
