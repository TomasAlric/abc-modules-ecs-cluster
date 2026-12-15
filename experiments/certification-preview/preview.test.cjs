const test = require('node:test');
const assert = require('node:assert/strict');
const {renderPreview} = require('./preview.cjs');

// Synthetic subset of scripts/release/preview.cjs output.
const preview = {
  repository: 'example/modules-cluster', policy_version: 3, is_release_pr: false,
  base_stale: false, current_main_sha: 'b'.repeat(40), base_sha: 'b'.repeat(40),
  head_sha: 'a'.repeat(40), tested_sha: 'c'.repeat(40), tree_sha: 'd'.repeat(40),
  metadata_digest: 'e'.repeat(64), current_stable_tag: 'v1.1.0', stable_tag_sha: 'f'.repeat(40),
  candidate_tag: 'v1.2.0-rc.pr8.aaaaaaa', candidate_commit_sha: 'c'.repeat(40),
  individual_next_tag: 'v1.1.1', individual_release_type: 'PATCH',
  pending_main_tag: 'v1.2.0', pending_main_type: 'MINOR',
  expected_next_tag: 'v1.2.0', release_type: 'MINOR',
  declared_breaking_in_pr: false, declared_breaking_in_main: false,
};

test('preserves Release Please predictions and the actual candidate commit', () => {
  const out = renderPreview(preview, 'PENDING');
  assert.match(out, /v1\.1\.0 → previsão v1\.2\.0 · MINOR/);
  assert.match(out, /Neste PR .*PATCH.*Acumulado na base .*MINOR/);
  assert.match(out, /Pendente/);
  assert.ok(out.includes('/tree/' + preview.candidate_commit_sha));
  const release = renderPreview({...preview, is_release_pr: true, declared_breaking_in_main: true,
    breaking_summary: 'Declared in accumulated commits on main',
    expected_next_tag: 'v2.0.0', release_type: 'MAJOR'}, 'PENDING_RECERTIFICATION');
  assert.match(release, /Release PR/);
  assert.match(release, /Mudança incompatível declarada na base/);
});

test('withholds stale forecast and candidate even if legacy status says success', () => {
  for (const [changes, status] of [
    [{base_stale: true}, 'SUCCESS'], [{current_main_sha: '1'.repeat(40)}, 'PENDING'],
    [{base_stale: undefined}, 'PENDING'], [{}, 'INVALIDATED (Main advanced)'],
  ]) {
    const out = renderPreview({...preview, ...changes}, status);
    assert.match(out, /Invalidada/);
    assert.doesNotMatch(out, /previsão|Candidato|✅/);
  }
});

test('cannot convert legacy success or missing results to v4 approval', () => {
  for (const status of ['SUCCESS', 'PASS', 'APROVADA', undefined]) {
    const out = renderPreview(preview, status);
    assert.match(out, /Sem resultado verificável/);
    assert.doesNotMatch(out, /✅|Impacto agregado|Execução do CI/);
  }
  assert.throws(() => renderPreview({...preview, policy_version: 4}, 'PASS'), /v3/);
});
