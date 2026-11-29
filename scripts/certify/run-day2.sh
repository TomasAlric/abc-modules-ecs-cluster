#!/usr/bin/env bash
# POC 02: Consumer Upgrade Certification (Day 2), Upgrade Impact Analysis, and Cross-Repository External Consumer (H50).
set -euo pipefail

STABLE_TAG="${1:?Usage: run-day2.sh <stable_tag> <candidate_ref> <release_type> <declared_breaking> <migration_doc_present> <output_json> [repo_url]}"
CANDIDATE_REF="${2:?Usage: run-day2.sh <stable_tag> <candidate_ref> <release_type> <declared_breaking> <migration_doc_present> <output_json> [repo_url]}"
RELEASE_TYPE="${3:-PATCH}"
DECLARED_BREAKING="${4:-false}"
MIGRATION_DOC_PRESENT="${5:-true}"
OUTPUT_JSON="${6:?Usage: run-day2.sh <stable_tag> <candidate_ref> <release_type> <declared_breaking> <migration_doc_present> <output_json> [repo_url]}"
REPO_URL="${7:-https://github.com/TomasAlric/abc-modules-ecs-cluster.git}"
REPO_ROOT="$(pwd)"

CONSUMER_REPO_URL="https://github.com/TomasAlric/terraform-module-release-please-poc.git"
CONSUMER_BRANCH="poc/brownfield-external-consumer"
EXPECTED_CONSUMER_SHA="afd4d182d36f1bef06d1fce4e5c4d56fdf4035f5"

EXPECTED_MODULE_HASH="$(git rev-parse 'HEAD^{tree}')"
WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/ecs-day2-cert-XXXXXX")"
SCENARIOS=("defaults" "fargate_custom" "historical_v6_1_1")

DAY2_STATUS="FAIL"
UPGRADE_POLICY_STATUS="PASS"
IDEMPOTENCY_STATUS="PASS"
CLEANUP_STATUS="PASS"
CRITICAL_PRESERVATION="PASS"
CONTRACT_COMPATIBILITY="PASS"
UPGRADE_AUTHORIZATION="PASS"
FAILURE_REASON=""
VIOLATIONS_JSON="[]"
SCENARIO_RESULTS="[]"
EXTERNAL_CONSUMER_JSON="null"
TOTAL_CREATE=0
TOTAL_UPDATE=0
TOTAL_REPLACE=0
TOTAL_DELETE=0

cleanup_day2() {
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
        FAILURE_REASON="${FAILURE_REASON:-Cleanup left residual resources in scenario $scenario}"
      fi
    fi
    rm -rf "$dir"
  done
  rm -rf "$WORK_ROOT"
  if [[ "$exit_code" -ne 0 && "$DAY2_STATUS" == "PASS" ]]; then
    DAY2_STATUS="FAIL"
  fi
  if [[ "$CLEANUP_STATUS" != "PASS" || "$UPGRADE_POLICY_STATUS" != "PASS" || "$IDEMPOTENCY_STATUS" != "PASS" ]]; then
    DAY2_STATUS="FAIL"
  fi

  jq -n \
    --arg result "$DAY2_STATUS" \
    --arg consumer_upgrade "$DAY2_STATUS" \
    --arg upgrade_impact_policy "$UPGRADE_POLICY_STATUS" \
    --arg post_upgrade_idempotency "$IDEMPOTENCY_STATUS" \
    --arg cleanup "$CLEANUP_STATUS" \
    --arg critical_preservation "$CRITICAL_PRESERVATION" \
    --arg contract_compatibility "$CONTRACT_COMPATIBILITY" \
    --arg upgrade_authorization "$UPGRADE_AUTHORIZATION" \
    --arg stable_tag "$STABLE_TAG" \
    --arg candidate_ref "$CANDIDATE_REF" \
    --arg failure_reason "$FAILURE_REASON" \
    --argjson create "$TOTAL_CREATE" \
    --argjson update "$TOTAL_UPDATE" \
    --argjson replace "$TOTAL_REPLACE" \
    --argjson delete "$TOTAL_DELETE" \
    --argjson violations "$VIOLATIONS_JSON" \
    --argjson scenarios "$SCENARIO_RESULTS" \
    --argjson external_consumer "$EXTERNAL_CONSUMER_JSON" \
    '{
      result: $result,
      consumer_upgrade: $consumer_upgrade,
      upgrade_impact_policy: $upgrade_impact_policy,
      post_upgrade_idempotency: $post_upgrade_idempotency,
      cleanup: $cleanup,
      stable_tag: $stable_tag,
      candidate_ref: $candidate_ref,
      upgrade_impact: {
        create: $create,
        update: $update,
        replace: $replace,
        delete: $delete
      },
      upgrade_policy_details: {
        critical_resource_preservation: $critical_preservation,
        contract_compatibility: $contract_compatibility,
        upgrade_authorization: $upgrade_authorization
      },
      external_consumer: $external_consumer,
      failure_reason: (if $failure_reason == "" then null else $failure_reason end),
      violations: $violations,
      scenarios: $scenarios
    }' > "$OUTPUT_JSON"
}
trap cleanup_day2 EXIT

# 1. Execute Cross-Repository External Consumer Upgrade (H50) from TomasAlric/terraform-module-release-please-poc
EXT_REPO_DIR="$WORK_ROOT/ext-consumer-repo"
git clone --quiet --branch "$CONSUMER_BRANCH" "$CONSUMER_REPO_URL" "$EXT_REPO_DIR"
git -C "$EXT_REPO_DIR" checkout --quiet --detach "$EXPECTED_CONSUMER_SHA"
ACTUAL_CONSUMER_SHA="$(git -C "$EXT_REPO_DIR" rev-parse HEAD)"
if [[ "$ACTUAL_CONSUMER_SHA" != "$EXPECTED_CONSUMER_SHA" ]]; then
  FAILURE_REASON="External consumer branch SHA ($ACTUAL_CONSUMER_SHA) differs from pinned SHA ($EXPECTED_CONSUMER_SHA)"
  exit 1
fi
bash "$EXT_REPO_DIR/external-consumer/run-external-consumer.sh" \
  "$STABLE_TAG" \
  "$CANDIDATE_REF" \
  "$EXPECTED_MODULE_HASH" \
  "$WORK_ROOT/external_consumer.json" \
  "$REPO_URL"
EXTERNAL_CONSUMER_JSON="$(cat "$WORK_ROOT/external_consumer.json")"
if [[ "$(echo "$EXTERNAL_CONSUMER_JSON" | jq -r '.result')" != "PASS" ]]; then
  FAILURE_REASON="Cross-repository external consumer upgrade failed"
  exit 1
fi

write_config() {
  local scenario="$1"
  local ref="$2"
  local phase="$3"
  local dir="$4"
  mkdir -p "$dir"
  if [[ "$scenario" == "defaults" ]]; then
    cat > "$dir/main.tf" <<EOF
terraform {
  required_version = ">= 1.6.6, < 2.0.0"
}

module "ecs_cluster" {
  source = "git::${REPO_URL}?ref=${ref}"

  cluster_name = "upgrade-ecs-defaults"
}

resource "terraform_data" "data_integrity_marker" {
  input = {
    cluster_name   = module.ecs_cluster.cluster.name
    marker_token   = "integrity-defaults-v1"
    origin_version = "${STABLE_TAG}"
  }
}

output "cluster" {
  value = module.ecs_cluster.cluster
}

output "critical_ids" {
  value = module.ecs_cluster.critical_ids
}
EOF
  elif [[ "$scenario" == "fargate_custom" ]]; then
    local desired=2
    [[ "$phase" == "upgrade" ]] && desired=3
    cat > "$dir/main.tf" <<EOF
terraform {
  required_version = ">= 1.6.6, < 2.0.0"
}

module "ecs_cluster" {
  source = "git::${REPO_URL}?ref=${ref}"

  cluster_name         = "upgrade-ecs-fargate"
  capacity_provider    = "FARGATE_SPOT"
  bottlerocket_version = "1.25.0"
  architecture         = "arm64"
  desired_capacity     = ${desired}
  min_size             = 1
  max_size             = 6
  tags                 = { environment = "prod", phase = "${phase}" }
}

resource "terraform_data" "data_integrity_marker" {
  input = {
    cluster_name   = module.ecs_cluster.cluster.name
    marker_token   = "integrity-fargate-v1"
    origin_version = "${STABLE_TAG}"
  }
}

output "cluster" {
  value = module.ecs_cluster.cluster
}

output "critical_ids" {
  value = module.ecs_cluster.critical_ids
}
EOF
  else
    # historical_v6_1_1 -> candidate migration
    local src_ref="v6.1.1"
    local arch="x86_64"
    if [[ "$phase" == "upgrade" ]]; then
      src_ref="$ref"
      arch="arm64"
    fi
    cat > "$dir/main.tf" <<EOF
terraform {
  required_version = ">= 1.6.6, < 2.0.0"
}

module "ecs_cluster" {
  source = "git::${REPO_URL}?ref=${src_ref}"

  cluster_name      = "upgrade-ecs-historical"
  capacity_provider = "EC2"
  architecture      = "${arch}"
  desired_capacity  = 2
  min_size          = 1
  max_size          = 4
  tags              = { legacy = "v6.1.1" }
}

resource "terraform_data" "data_integrity_marker" {
  input = {
    cluster_name   = module.ecs_cluster.cluster.name
    marker_token   = "integrity-historical-v1"
    origin_version = "v6.1.1"
  }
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

run_upgrade_scenario() {
  local scenario="$1"
  local dir="$WORK_ROOT/$scenario"
  write_config "$scenario" "$STABLE_TAG" "baseline" "$dir"

  terraform -chdir="$dir" init -input=false -no-color >/dev/null
  terraform -chdir="$dir" plan -input=false -no-color -out=baseline.tfplan >/dev/null
  terraform -chdir="$dir" apply -input=false -no-color baseline.tfplan >/dev/null

  local base_lineage base_serial base_cluster_id base_cp_id
  base_lineage="$(jq -r '.lineage' "$dir/terraform.tfstate")"
  base_serial="$(jq -r '.serial' "$dir/terraform.tfstate")"
  base_cluster_id="$(terraform -chdir="$dir" output -json | jq -r '.critical_ids.value.cluster_id')"
  base_cp_id="$(terraform -chdir="$dir" output -json | jq -r '.critical_ids.value.capacity_provider_id')"

  write_config "$scenario" "$CANDIDATE_REF" "upgrade" "$dir"
  terraform -chdir="$dir" init -upgrade -input=false -no-color >/dev/null

  local downloaded_hash
  downloaded_hash="$(cd "$dir/.terraform/modules/ecs_cluster" && git rev-parse 'HEAD^{tree}')"
  if [[ "$downloaded_hash" != "$EXPECTED_MODULE_HASH" ]]; then
    FAILURE_REASON="Upgraded module tree ($downloaded_hash) differs from certified workspace tree ($EXPECTED_MODULE_HASH)"
    return 1
  fi

  terraform -chdir="$dir" validate -no-color >/dev/null
  terraform -chdir="$dir" plan -input=false -no-color -out=upgrade.tfplan >/dev/null
  terraform -chdir="$dir" show -json upgrade.tfplan > "$dir/upgrade-plan.json"

  local impact_rc=0
  python3 "$REPO_ROOT/scripts/certify/analyze-plan.py" \
    --plan-json "$dir/upgrade-plan.json" \
    --scenario "$scenario" \
    --stable-version "$STABLE_TAG" \
    --candidate-ref "$CANDIDATE_REF" \
    --release-type "$RELEASE_TYPE" \
    --declared-breaking "$DECLARED_BREAKING" \
    --migration-doc-present "$MIGRATION_DOC_PRESENT" \
    --output-json "$dir/impact.json" >/dev/null || impact_rc=$?

  local c_create c_update c_replace c_delete
  c_create="$(jq '.counts.create' "$dir/impact.json")"
  c_update="$(jq '.counts.update' "$dir/impact.json")"
  c_replace="$(jq '.counts.replace' "$dir/impact.json")"
  c_delete="$(jq '.counts.delete' "$dir/impact.json")"
  TOTAL_CREATE=$((TOTAL_CREATE + c_create))
  TOTAL_UPDATE=$((TOTAL_UPDATE + c_update))
  TOTAL_REPLACE=$((TOTAL_REPLACE + c_replace))
  TOTAL_DELETE=$((TOTAL_DELETE + c_delete))

  if [[ "$(jq -r '.upgrade_authorization' "$dir/impact.json")" != "PASS" || "$impact_rc" -ne 0 ]]; then
    UPGRADE_AUTHORIZATION="FAIL"
    UPGRADE_POLICY_STATUS="FAIL"
    VIOLATIONS_JSON="$(jq -c '.violations' "$dir/impact.json")"
    FAILURE_REASON="$(jq -r '.violations[0] // "Upgrade impact policy blocked upgrade"' "$dir/impact.json")"
    return 1
  fi

  terraform -chdir="$dir" apply -input=false -no-color upgrade.tfplan >/dev/null

  local post_lineage post_serial post_cluster_id post_cp_id
  post_lineage="$(jq -r '.lineage' "$dir/terraform.tfstate")"
  post_serial="$(jq -r '.serial' "$dir/terraform.tfstate")"
  post_cluster_id="$(terraform -chdir="$dir" output -json | jq -r '.critical_ids.value.cluster_id')"
  post_cp_id="$(terraform -chdir="$dir" output -json | jq -r '.critical_ids.value.capacity_provider_id')"

  if [[ "$post_lineage" != "$base_lineage" || "$post_cluster_id" != "$base_cluster_id" || "$post_cp_id" != "$base_cp_id" ]]; then
    CRITICAL_PRESERVATION="FAIL"
    UPGRADE_POLICY_STATUS="FAIL"
    FAILURE_REASON="Critical ECS resource ID or state lineage changed during upgrade in $scenario"
    return 1
  fi

  local idemp_rc=0
  terraform -chdir="$dir" plan -detailed-exitcode -input=false -no-color >/dev/null || idemp_rc=$?
  if [[ "$idemp_rc" -ne 0 ]]; then
    IDEMPOTENCY_STATUS="FAIL"
    FAILURE_REASON="Post-upgrade idempotency plan failed in $scenario"
    return 1
  fi

  terraform -chdir="$dir" destroy -auto-approve -input=false -no-color >/dev/null
  local remaining
  remaining="$(jq '.resources | length' "$dir/terraform.tfstate")"
  if [[ "$remaining" != "0" ]]; then
    CLEANUP_STATUS="FAIL"
    FAILURE_REASON="Post-upgrade destroy left $remaining resources in $scenario"
    return 1
  fi

  local lineage_hash cluster_id_hash
  lineage_hash="$(printf '%s' "$post_lineage" | shasum -a 256 | awk '{print $1}')"
  cluster_id_hash="$(printf '%s' "$post_cluster_id" | shasum -a 256 | awk '{print $1}')"

  SCENARIO_RESULTS="$(
    echo "$SCENARIO_RESULTS" | jq \
      --arg name "$scenario" \
      --arg lineage_sha256 "$lineage_hash" \
      --arg cluster_id_sha256 "$cluster_id_hash" \
      --argjson base_serial "$base_serial" \
      --argjson post_serial "$post_serial" \
      --argjson impact "$(jq '.counts' "$dir/impact.json")" \
      '. + [{
        scenario: $name,
        same_state_lineage_preserved: true,
        state_lineage_sha256: $lineage_sha256,
        serial_before: $base_serial,
        serial_after: $post_serial,
        cluster_resource_id_preserved: true,
        cluster_resource_id_sha256: $cluster_id_sha256,
        impact: $impact,
        post_upgrade_idempotent: true,
        destroyed_cleanly: true
      }]'
  )"
  rm -rf "$dir"
}

for scenario in "${SCENARIOS[@]}"; do
  run_upgrade_scenario "$scenario"
done

DAY2_STATUS="PASS"
echo "Day 2 Consumer Upgrade Certification (including cross-repo consumer): PASS (${STABLE_TAG} -> ${CANDIDATE_REF})"
