// POC 02 Phase 7 & 13: Persistent, idempotent PR comment manager with dynamic preview refresh across open PRs.
const { execFileSync, spawnSync } = require('node:child_process');
const { existsSync, readFileSync, mkdtempSync } = require('node:fs');
const { tmpdir } = require('node:os');
const { join } = require('node:path');

const MARKER = '<!-- release-impact-certification-marker:v2 -->';

function run(cmd, args, input) {
  return execFileSync(cmd, args, { encoding: 'utf8', input }).trim();
}

function tryRun(cmd, args) {
  try {
    return run(cmd, args);
  } catch {
    return null;
  }
}

function sanitizeText(value) {
  if (value === null || value === undefined) return '';
  return String(value)
    .replace(/ghp_[A-Za-z0-9_]+/g, '[REDACTED]')
    .replace(/github_pat_[A-Za-z0-9_]+/g, '[REDACTED]')
    .replace(/gho_[A-Za-z0-9_]+/g, '[REDACTED]')
    .slice(0, 600);
}

function buildPendingComment(preview, certStatus = 'PENDING') {
  const repo = preview.repository;
  const runUrl = `https://github.com/${repo}/actions/runs/${preview.workflow_run_id}`;
  const candidateUrl =
    preview.rc_status?.candidate_url || `https://github.com/${repo}/tree/${encodeURIComponent(preview.candidate_tag)}`;
  const nextVersionDisplay = preview.expected_next_tag
    ? preview.expected_next_tag
    : 'None (no release triggered — remains ' + preview.current_stable_tag + ')';
  const individualDisplay = preview.individual_next_tag
    ? `${preview.individual_release_type} (${preview.individual_next_tag})`
    : `NONE (no increment alone — remains ${preview.current_stable_tag})`;
  const pendingMainDisplay = preview.pending_main_tag
    ? `${preview.pending_main_tag} (${preview.pending_main_type})`
    : 'None (no unreleased eligible commits on main)';
  const transitionDisplay = preview.expected_next_tag
    ? `${preview.current_stable_tag} -> ${preview.expected_next_tag}`
    : `${preview.current_stable_tag} -> ${preview.current_stable_tag} (no release)`;
  const releasePrDisplay = preview.existing_release_pr
    ? `#${preview.existing_release_pr.number} (${sanitizeText(preview.existing_release_pr.title)})`
    : 'None';
  const baseSyncDisplay = preview.base_stale
    ? `REQUIRED (PR base ${preview.base_sha.slice(0, 7)} != main ${preview.current_main_sha.slice(0, 7)})`
    : `UP_TO_DATE (${preview.current_main_sha.slice(0, 7)})`;

  const lines = [
    MARKER,
    `<!-- metadata ${preview.metadata_digest} -->`,
    '## Release Impact & Certification',
    '',
    `Current stable version: ${preview.current_stable_tag}`,
    `Individual change: ${individualDisplay}`,
    `Pending release on main: ${pendingMainDisplay}`,
    `Expected next version: ${nextVersionDisplay}`,
    `Expected release including this PR: ${transitionDisplay}`,
    `Release type: ${preview.release_type}`,
    `Release strategy: ${preview.release_strategy || 'ACCUMULATED'}`,
    `Breaking changes: ${sanitizeText(preview.breaking_summary)}`,
    `Issue labels & consistency: ${sanitizeText(preview.label_consistency?.summary || 'None')}`,
    `Open Release PR: ${releasePrDisplay}`,
    '',
    'Candidate:',
    `${preview.candidate_tag}`,
    '',
    `Candidate SHA: ${preview.head_sha}`,
    `Base SHA: ${preview.base_sha}`,
    `Current Main SHA: ${preview.current_main_sha}`,
    `Tested Merge SHA: ${preview.tested_sha}`,
    `Certified Tree SHA: ${preview.tree_sha}`,
    `Base synchronization: ${baseSyncDisplay}`,
    `Certification: ${certStatus}`,
    '',
    'Infrastructure certification:',
    '',
    '| Validation | Status |',
    '|---|---|',
    `| Terraform Contract Tests | ${certStatus} |`,
    `| Fresh Installation | ${certStatus} |`,
    `| Consumer Upgrade (External & Internal) | ${certStatus} |`,
    `| Upgrade Plan Policy | ${certStatus} |`,
    `| Post-upgrade Idempotency | ${certStatus} |`,
    `| Cleanup | ${certStatus} |`,
    '',
    `Overall result: ${certStatus}`,
    '',
    `Workflow run: [Run #${preview.workflow_run_id}](${runUrl}) · Candidate: [\`${preview.candidate_tag}\`](${candidateUrl})`,
    '',
    preview.base_stale
      ? `Publication: BLOCKED — Base branch main advanced to ${preview.current_main_sha.slice(0, 7)}. Synchronize branch to recertify.`
      : 'Publication: Pending protected merge and final certification.',
    '',
    'This version is a preview and may change before publication.',
  ];
  return lines.join('\n');
}

function botComment(comment) {
  return (comment.user?.id === 41898282 || comment.user?.id === 82914085) && comment.body?.startsWith(MARKER);
}

function commentsFor(repo, number) {
  return JSON.parse(run('gh', ['api', '--paginate', '--slurp', `repos/${repo}/issues/${number}/comments`])).flat();
}

function reportCompleted(repo) {
  const event = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH));
  const ci = event.workflow_run;
  if (ci.path !== '.github/workflows/ci.yml' || ci.event !== 'pull_request' ||
      ci.repository.full_name !== repo || ci.pull_requests.length !== 1) return;
  const number = ci.pull_requests[0].number;
  const pr = JSON.parse(run('gh', ['api', `repos/${repo}/pulls/${number}`]));
  if (pr.state !== 'open' || pr.head.sha !== ci.head_sha || pr.base.ref !== 'main') return;
  const latest = JSON.parse(run('gh', ['api',
    `repos/${repo}/actions/workflows/ci.yml/runs?head_sha=${ci.head_sha}&event=pull_request&per_page=1`])).workflow_runs[0];
  if (latest?.id !== ci.id || latest.run_attempt !== ci.run_attempt) return;
  const comment = commentsFor(repo, number).find(botComment);
  const digest = require('node:crypto').createHash('sha256').update(JSON.stringify([pr.title.trim(), (pr.body || '').trim()])).digest('hex');
  if (!comment?.body.includes(`<!-- metadata ${digest} -->`) ||
      !comment.body.includes(`Candidate SHA: ${pr.head.sha}`) || !comment.body.includes(`Base SHA: ${pr.base.sha}`)) return;
  const {jobs} = JSON.parse(run('gh',['api',`repos/${repo}/actions/runs/${ci.id}/attempts/${ci.run_attempt}/jobs`]));
  const statusUpper = ci.conclusion.toUpperCase();
  const prefix = comment.body
    .split('Infrastructure certification:')[0]
    .replace(/^Certification:.*$/m, `Certification: ${statusUpper}`);
  const body = prefix + 'Infrastructure certification:\n\n' +
    jobs.map(j => `- [${j.name.replace(/[^a-z0-9 &-]/gi, '')}](${j.html_url}) · ${j.conclusion}`).join('\n') +
    `\n\nOverall result: ${statusUpper}\n\n[Execution and evidence](${ci.html_url})\n\nThis version is a preview and may change before publication.`;
  run('gh',['api',`repos/${repo}/issues/comments/${comment.id}`,'-X','PATCH','--input','-'],JSON.stringify({body}));
}

function upsertComment(repo, prNumber, body) {
  const existing = commentsFor(repo, prNumber).find(botComment);
  if (existing) {
    const targetId = existing.id;
    const updated = JSON.parse(run('gh', ['api', `repos/${repo}/issues/comments/${targetId}`,
      '-X','PATCH','--input','-'], JSON.stringify({body})));
    console.log(`Updated existing PR #${prNumber} comment ${targetId}: ${updated.html_url}`);
    return updated;
  } else {
    const payload = JSON.stringify({ body });
    const created = JSON.parse(
      run('gh', ['api', `repos/${repo}/issues/${prNumber}/comments`, '-X', 'POST', '--input', '-'], payload)
    );
    console.log(`Created new PR #${prNumber} comment ${created.id}: ${created.html_url}`);
    return created;
  }
}

function invalidateStaleOpenPrs(repo, publicationPending = false) {
  const currentMainSha = run('git', ['rev-parse', 'HEAD']);
  run('git', ['update-ref', 'refs/remotes/origin/main', currentMainSha]);

  const openPrs = JSON.parse(
    run('gh', [
      'pr',
      'list',
      '--repo',
      repo,
      '--base',
      'main',
      '--state',
      'open',
      '--json',
      'number,title,body,headRefName,headRefOid',
    ])
  );

  const tmpDir = mkdtempSync(join(tmpdir(), 'pr-refresh-'));

  for (const pr of openPrs) {
    if (pr.headRefName === 'release-please--branches--main') continue;
    const pending = reason => upsertComment(repo, pr.number,
      [MARKER, '## Release Impact & Certification', reason, 'Certification: INVALIDATED',
        'Overall result: PENDING_RECERTIFICATION'].join('\n\n'));
    if (publicationPending) {
      pending('Version preview pending until stable tag, release and certificate are reconciled.');
      continue;
    }
    const prDetail = JSON.parse(run('gh', ['api', `repos/${repo}/pulls/${pr.number}`]));
    const existing = commentsFor(repo, pr.number).find(botComment);
    const baseMatch = existing?.body.match(/^Base SHA:\s*([0-9a-f]{40})/m);
    const recordedBase = baseMatch ? baseMatch[1] : prDetail.base.sha;

    // Fetch PR head & merge commit if available
    tryRun('git', ['fetch', 'origin', `+refs/pull/${pr.number}/head:refs/remotes/pull/${pr.number}/head`]);
    const fetchedMerge = tryRun('git', ['fetch', 'origin', `refs/pull/${pr.number}/merge`]);
    const testedSha = fetchedMerge === null ? null : run('git', ['rev-parse', 'FETCH_HEAD']);
    const mergeAvailable = testedSha && run('git', ['show', '-s', '--format=%P', testedSha]) ===
      `${currentMainSha} ${pr.headRefOid}`;

    const previewFile = join(tmpDir, `preview-pr-${pr.number}.json`);
    const env = {
      ...process.env,
      GITHUB_REPOSITORY: repo,
      PR_NUMBER: String(pr.number),
      PR_TITLE: pr.title,
      PR_BODY: pr.body || '',
      PR_HEAD_SHA: pr.headRefOid,
      PR_BASE_SHA: recordedBase,
      PR_HEAD_REF: pr.headRefName,
      TESTED_SHA: mergeAvailable ? testedSha : pr.headRefOid,
    };

    const res = spawnSync(process.execPath, [join(__dirname, 'preview.cjs'), previewFile], {
      encoding: 'utf8',
      env,
    });

    if (res.status === 0 && existsSync(previewFile)) {
      const preview = JSON.parse(readFileSync(previewFile, 'utf8'));
      if (!mergeAvailable) {
        pending([
          `Current stable version: ${preview.current_stable_tag}`,
          `Individual change: ${preview.individual_release_type}`,
          `Pending release on main: ${preview.pending_main_tag || 'None'}`,
          `Expected release including this PR: ${preview.expected_next_tag || 'None'}`,
          'Base synchronization: REQUIRED. Candidate pending a current merge reference.',
        ].join('\n\n'));
        continue;
      }
      // Create new candidate ref if needed (e.g., when expectedNextVersion changed from 6.2.2 -> 6.3.0 -> 6.3.1)
      const created = spawnSync(process.execPath, [join(__dirname, 'rc.cjs'), previewFile], {
        encoding: 'utf8',
        env,
      });
      if (created.status !== 0) {
        pending('Candidate creation failed; synchronization and recertification required.');
        process.exitCode = 1;
        continue;
      }
      const updatedPreview = JSON.parse(readFileSync(previewFile, 'utf8'));
      const isStale = recordedBase !== currentMainSha || updatedPreview.base_stale;
      const statusLabel = isStale
        ? `INVALIDATED (Main advanced to ${currentMainSha.slice(0, 7)} / stable ${updatedPreview.current_stable_tag})`
        : 'PENDING_RECERTIFICATION';
      let body = buildPendingComment(updatedPreview, statusLabel);
      if (isStale) {
        body += `\n\n### Automatic Preview & Baseline Refresh\n- **Previous Base SHA**: \`${recordedBase}\`\n- **Current Main SHA**: \`${currentMainSha}\`\n- **Current Stable Baseline**: \`${updatedPreview.current_stable_tag}\`\n- **Recalculated Expected Version**: \`${updatedPreview.expected_next_tag || 'None'}\` (Individual: \`${updatedPreview.individual_release_type}\`, Pending on main: \`${updatedPreview.pending_main_tag || 'None'}\`)\n- **Action Required**: Synchronize/rebase branch onto \`main\` and recertify.`;
      }
      upsertComment(repo, pr.number, body);
      console.log(`Refreshed preview and comment on open PR #${pr.number} -> expected ${updatedPreview.expected_next_tag} (stable ${updatedPreview.current_stable_tag})`);
    } else {
      pending('Preview reconciliation pending. Verify the published baseline and rerun reconciliation.');
      process.exitCode = 1;
    }
  }
}

function main() {
  const mode = process.argv[2];
  const filePath = process.argv[3];
  const repo = process.env.GITHUB_REPOSITORY || 'TomasAlric/abc-modules-ecs-cluster';

  if (mode === 'completed') return reportCompleted(repo);
  if (mode === 'publication-pending') return invalidateStaleOpenPrs(repo, true);
  if (mode === 'invalidate-stale') {
    invalidateStaleOpenPrs(repo);
    return;
  }

  if (!filePath || !existsSync(filePath)) {
    throw new Error(`Missing input file for comment mode '${mode}': ${filePath}`);
  }

  const data = JSON.parse(readFileSync(filePath, 'utf8'));
  if (mode === 'pending') {
    const body = buildPendingComment(data, 'PENDING');
    upsertComment(data.repository, data.pr_number, body);
  } else {
    throw new Error(`Unknown comment mode: ${mode}`);
  }
}

try {
  main();
} catch (err) {
  console.error(err.message);
  process.exitCode = 1;
}
