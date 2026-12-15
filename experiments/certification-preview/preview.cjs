const { resolve } = require('node:path');
if (!process.env.KIT_ROOT) throw Error('Set KIT_ROOT to a trusted framework kit checkout');
const { render } = require(resolve(process.env.KIT_ROOT, 'release/compact-comment.cjs'));

// Presentation only. This v3 preview has no verified v4 evidence.
function renderPreview(p, status) {
  if (p?.policy_version !== 3 || !/^[\w.-]+\/[\w.-]+$/.test(p.repository)) {
    throw Error('Expected an ECS v3 preview');
  }
  const ctx = {url: 'https://github.com/' + p.repository};
  if (p.base_stale !== false || !/^[a-f0-9]{40}$/.test(p.base_sha) ||
      p.base_sha !== p.current_main_sha || /^INVALIDATED\b/.test(status)) {
    return render(ctx, null, 'INVALIDADA');
  }
  const request = {
    release_pr: p.is_release_pr, head: p.head_sha, base: p.base_sha,
    tested: p.tested_sha, tree: p.tree_sha, metadata_digest: p.metadata_digest,
    stable: {tag: p.current_stable_tag, commit: p.stable_tag_sha},
    candidate: {ref: p.candidate_tag, commit: p.candidate_commit_sha},
    forecast: {
      individual: {tag: p.individual_next_tag, increment: p.individual_release_type},
      accumulated: {tag: p.pending_main_tag, increment: p.pending_main_type},
      combined: {tag: p.expected_next_tag, increment: p.release_type},
      breaking: {
        individual: p.declared_breaking_in_pr ? [p.breaking_summary] : [],
        accumulated: p.declared_breaking_in_main ? [p.breaking_summary] : [],
      },
    },
  };
  const pending = status === 'PENDING' || status === 'PENDING_RECERTIFICATION';
  return render(ctx, request, pending ? 'PENDENTE' : 'SEM_RESULTADO');
}

module.exports = {renderPreview};
