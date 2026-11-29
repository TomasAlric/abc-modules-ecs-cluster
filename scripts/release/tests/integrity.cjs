// Exercise the production baseline validator and fingerprint with real Git trees.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { validateBaseline } = require('../baseline.cjs');
const { computeEquivalenceContract } = require('../preview.cjs');
const original = process.cwd();
const dir = fs.mkdtempSync(path.join(os.tmpdir(),'integrity-'));
try {
  process.chdir(dir);
  const git = (...args) => execFileSync('git',args,{encoding:'utf8'}).trim();
  git('init','-q');
  const repo = 'fixture/module', tag = 'v6.2.0';
  fs.writeFileSync('main.tf','# fixture\n');
  git('add','main.tf');
  const tree = git('write-tree');
  const commit = git('-c','user.name=Fixture','-c','user.email=f@example.invalid','commit-tree',tree,'-m','manual');
  const initial = computeEquivalenceContract(tree,'6.2.0',commit).fingerprint;
  for (const file of ['new.tf','cluster.tf.json','modules/child/main.tf','templates/launch.tftpl','bin/helper',
    'fixtures/consumer/main.tf','config.json','.terraform.lock.hcl','scripts/release/package-lock.json',
    '.github/workflows/ci.yml','scripts/certify.sh']) {
    fs.mkdirSync(path.dirname(file),{recursive:true});
    fs.writeFileSync(file,'fixture'); git('add',file);
    assert.notEqual(computeEquivalenceContract(git('write-tree'),'6.2.0',commit).fingerprint,initial);
    git('read-tree',tree);
    console.log('PASS changed fingerprint',file);
  }
  assert.notEqual(computeEquivalenceContract(tree,'6.1.1',commit).fingerprint,initial);
  const release = {id:620,tag_name:tag,prerelease:false,draft:false,target_commitish:commit};
  const proof = {repository:repo,version:'6.2.0',result:'success',merge_commit:commit,certified_tree:tree};
  const anchor = {repository:repo,tag,commit,release_id:620};
  validateBaseline(release,anchor,null,repo,tag,commit,tree);
  validateBaseline(release,null,proof,repo,tag,commit,tree);
  for (const args of [
    [{...release,tag_name:'v6.1.1'},anchor,null], [release,{...anchor,commit:tree},null],
    [release,{...anchor,release_id:1},null], [{...release,draft:true},null,proof],
    [release,null,null], [release,null,{...proof,certified_tree:commit}], [release,null,{...proof,result:'failure'}],
  ]) assert.throws(()=>validateBaseline(...args,repo,tag,commit,tree));
  console.log('PASS manual and certified baseline; seven incompatible states refused');
} finally { process.chdir(original); fs.rmSync(dir,{recursive:true,force:true}); }


// H56 (Section 16.1): Combined-change interaction test in isolated fixture
// Change 1 raises default desired_capacity from 2 to 5 (individually valid against max_size=6 in its branch or plan).
// Change 2 lowers default max_size from 4 to 3 (individually valid against desired_capacity=2).
// When combined together on main/Release PR (desired_capacity=5, max_size=3), capacity invariant desired_capacity <= max_size fails!
{
  const combDir = fs.mkdtempSync(path.join(os.tmpdir(), 'combined-h56-'));
  try {
    const baseMain = [
      'variable "desired_capacity" {',
      '  type    = number',
      '  default = 2',
      '}',
      'variable "max_size" {',
      '  type    = number',
      '  default = 4',
      '}',
      'locals {',
      '  valid_bounds = var.desired_capacity <= var.max_size',
      '}',
      'resource "terraform_data" "capacity_guard" {',
      '  input = { desired = var.desired_capacity, max = var.max_size }',
      '  lifecycle {',
      '    precondition {',
      '      condition     = local.valid_bounds',
      '      error_message = "Combined capacity conflict: desired_capacity exceeds max_size."',
      '    }',
      '  }',
      '}',
    ].join('\n');
    const pr1Alone = baseMain.replace('default = 2', 'default = 4'); // desired=4 <= max=4 PASS
    const pr2Alone = baseMain.replace('default = 4', 'default = 3'); // desired=2 <= max=3 PASS
    const combined = pr2Alone.replace('default = 2', 'default = 4'); // desired=4 <= max=3 FAIL!

    for (const [name, tf, shouldPass] of [['pr1-alone', pr1Alone, true], ['pr2-alone', pr2Alone, true], ['combined-conflict', combined, false]]) {
      const d = path.join(combDir, name);
      fs.mkdirSync(d);
      fs.writeFileSync(path.join(d, 'main.tf'), tf);
      execFileSync('terraform', ['-chdir=' + d, 'init', '-backend=false', '-input=false', '-no-color'], { stdio: 'ignore' });
      let passed = true;
      try {
        execFileSync('terraform', ['-chdir=' + d, 'plan', '-input=false', '-no-color'], { stdio: 'ignore' });
      } catch {
        passed = false;
      }
      assert.equal(passed, shouldPass, `Unexpected result for ${name}`);
      console.log('PASS H56 combined interaction check', name, 'passed=' + passed);
    }
  } finally {
    fs.rmSync(combDir, { recursive: true, force: true });
  }
}
