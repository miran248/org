integration: MIR-466

## Problem Statement

`miran248/multica-workspace` and `miran248/multica-sandbox` each run one pull-request workflow that gates their merges: `validate` in the catalog, `launcher` in the sandbox. Neither repository enforces the Factory's fourth operator prerequisite, "Require branches to be up to date before merging". A read at `2026-12-05T19:16:34Z`, re-read at `2026-12-05T20:05:58Z`, found both repositories public, with auto-merge off, head-branch deletion on and their project bindings intact, and both answering `404 Branch not protected` on `branches/main/protection` with an empty `rulesets` list.

The consequence is that a pull request whose head is behind `main` merges green over a tree no run has seen. On an integration branch that is the normal state: every sibling merge moves the integration base, and the release PR into `main` can be several merges behind the tree GitHub will actually fast-forward onto. The check that gates the merge and the tree the merge lands on are two different commits, and nothing in the policy notices.

The policy for the public repositories already lives in this repository's bootstrap root, where all sixteen public repositories are declared and kept — fourteen through the public map and its import blocks, and `org` and `terraform-talos-modules` through their own resource blocks. The requirement belongs beside that policy, not in a click made against two repositories that a later `terraform apply` would quietly not reproduce.

## Solution

The bootstrap root declares one ruleset per repository that has a pull-request-triggered check, on its `main` branch, requiring that repository's own check with the up-to-date policy on. Today that is two repositories — `multica-workspace` requiring `validate`, `multica-sandbox` requiring `launcher` — and the map that carries a repository's required context is the only way a repository joins.

Both repositories answer the same requirement through the same carrier, a repository ruleset rather than classic branch protection, because a ruleset is the current API, is available on public repositories without a paid plan, and cannot silently coexist with a second conflicting carrier. The consequence is a read that must be told about: a ruleset-governed branch still answers `404 Branch not protected`, so the policy is confirmed through the rulesets and branch-rules endpoints, not through the protection endpoint alone.

The private half stays uncovered and is recorded, not declared: `miran248/org-private` answers `403 "Upgrade to GitHub Pro or make this repository public to enable this feature."` on both `rulesets` and `branches/main/protection`, so a resource there would fail the apply rather than sit inert. The governance spec's no-paid-plan decision is amended to say exactly that: unavailable on the private repositories, in force on the public ones that can prove it.

## User Stories

1. As the account owner, I want `main` in both Multica repositories to refuse a merge whose head is behind `main`, so that the tree that lands is the tree the check ran against.
2. As the account owner, I want each repository's own pull-request check to be required, so that a merge cannot land before that check reports.
3. As the account owner, I want the requirement declared in the same Terraform root that owns the public repositories, so that the policy is code and not a setting someone clicked.
4. As the account owner, I want one carrier per repository and not two, so that there is exactly one place a merge rule lives.
5. As the account owner, I want the ruleset to cover `refs/heads/main` only, so that nothing else about the repository changes.
6. As the account owner, I want the integration branches the Factory forges per epic to stay unprotected, so that the base of every spec and delivery pull request stays writable and deletable by the Planner at acceptance.
7. As the account owner, I want no ruleset over all branches, so that a per-epic branch is never mistaken for a protected one.
8. As the account owner, I want the required check to be one that the repository actually reports, so that enabling the rule cannot block every merge.
9. As the account owner, I want the required context to be the job name the check run reports, not the workflow filename, so that the rule matches a real check run and not a near-miss.
10. As the account owner, I want a stated rule for when a later public repository may join, so that the next addition is a decision and not a guess.
11. As the account owner, I want the remaining public repositories to keep today's behaviour, so that a repository whose only workflow is `push` or `release` does not acquire a requirement no check can satisfy.
12. As the account owner, I want no private repository to gain a ruleset, so that the policy never depends on a paid plan.
13. As the account owner, I want the private half's inability recorded with its HTTP evidence, so that the next reader does not re-derive it.
14. As the account owner, I want the confirming read to name every endpoint it uses, so that a `404` on one endpoint is never read as "no policy".
15. As a reviewer, I want a plan that proposes exactly the two rulesets and no change to any repository resource, so that the diff proves its own scope.
16. As a reviewer, I want the governance spec amended where it no longer holds, so that the repository's stated decisions do not contradict the resources it declares.
17. As the account owner, I want the requirement verified against the live API after the release merge, so that the proof is GitHub's answer and not Terraform's opinion.
18. As the Factory, I want a release pull request into `main` to be reviewed only after it is up to date, so that the last merge of a slice is checked against the final tree.
19. As the Planner, I want the two repositories' Terraform resources to be the only writer of this policy, so that a hand-made ruleset shows up as drift in the next plan.
20. As the Reviewer, I want the proposed breakdown in this spec to match the published children exactly, so that the merge approves a set I can see.

## Implementation Decisions

### The carrier: one repository ruleset per repository

Each participating repository gets exactly one repository ruleset — a Terraform resource of the ruleset type, `target = "branch"`, `enforcement = "active"` — and gets no classic branch protection. The two forms are alternatives, never both: classic protection and a ruleset would each claim the branch, and the protection endpoint would then report one of them while the rules endpoint reported the other.

A ruleset is chosen over classic branch protection because it is the current API, it is available on public repositories without a paid plan, and its rules are readable per branch through an endpoint that reports the rules actually in force. The resource is named `main-required-checks` in every repository, so the confirming read names one object and not a per-repository invention.

No bypass actors are configured. The rules bind every actor, including the account owner, which is the point of a policy repository: the recorded escape from a stuck `main` is a reviewed Terraform change to the enforcement level, never a click that leaves no trace.

### The rule: required status checks with the up-to-date policy on

The ruleset carries exactly one rule, required status checks, with the strict policy on and one required check — the repository's own pull-request check. The strict policy *is* the up-to-date requirement: GitHub refuses the merge until the head has the base, so a stale green head cannot land.

No other rule is added: no required pull request, no approval count, no linear-history rule, no signed-commit rule, no deletion or force-push rule. Each of those is a different policy with its own consequences for the release lane, and this slice's approved direction is the up-to-date requirement and its own check. In particular an approval count above zero would deadlock every agent merge, since no lane has a second reviewer; and the direct-push consequence is left to a later slice rather than smuggled in here.

### The target: `main` literally, never all branches

The ruleset's ref conditions include `refs/heads/main` and exclude nothing. It does not use a wildcard and it does not use the default-branch alias: the requirement is about the branch `main`, the confirming read quotes that branch, and the alias would silently move with a default-branch change that no one reviewed. Both repositories' default branch is `main` today, so the literal form and the alias agree right now — which is exactly why the literal is the honest one to write down.

### Where it lives and how the check name is carried

The resources live in the bootstrap root under `terraform/bootstrap/`, the root that already declares, imports and keeps the public repositories, in a new file beside the public repository map. They are not a new module, not a new Terraform Cloud workspace, and not part of the private root.

The per-repository check name is carried by a new locals map in that root: repository name to required check context. The ruleset resource iterates that map and takes the repository from the existing `github_repository.public` resource for that key, so a ruleset can never name a repository the root does not own, and a repository absent from the map is unprotected by construction. Adding a repository later is one entry in that map, and its removal is the deletion of one entry — the map is the whole switch.

The switch is exactly the map's keys, and the map is keyed into `github_repository.public`, which is the fourteen-repository public map. A public repository the root keeps in its own resource block — `org` and `terraform-talos-modules` today — therefore cannot join by a map entry alone: it joins after a prefactor moves that block into the map under a `moved` block, which is neither an import nor a recreate but is still work outside this slice. That is why neither is in scope here, and the rule a later reader needs is that the join rule below applies to the fourteen map-held repositories first and to a block-held one only after that prefactor.

The existing `public_repos` snapshot map is not extended with a check-name field. That map exists to mirror live repository settings so that an import moves no field, and a policy field per entry would put fourteen empty lists into a snapshot whose job is to be boring.

### The scope rule

A repository joins the map when all of the following hold, and a repository that fails one does not:

1. it is public, and it is one of the repositories the public root owns;
2. it reports at least one active workflow that runs on `pull_request` (in the head repository itself, not only on `push` or `release`);
3. the check run that workflow produces has a stable name, and that name is the job name GitHub reports — not the workflow's filename and not its display name;
4. that check is the repository's merge gate, not a documentation or packaging step that its own maintainers do not wait for;
5. every path to `main` is pull-request-shaped, so that the required check has a head to run against.

The read at `2026-12-05T20:05:58Z` over all sixteen public repositories in the root leaves exactly two that satisfy it. `multica-workspace` runs `validate` on `pull_request` against `main`; `multica-sandbox` runs its `ci` workflow, whose one job reports the check run `launcher`, on every `pull_request`. Three more report a check run but never on a pull-request head: `abortable` has only `push` and `release` workflows, `terra` only a release workflow, and `terraform-talos-modules` only a release workflow that runs on `push` to `main` and `workflow_dispatch`. The remaining eleven — `org`, `babel-test`, `css-blend-mode-test`, `cuttlebelle-test`, `dotfiles-macos`, `dydx-v4-test`, `envs`, `fets-response-status-repro`, `protoactor-remote-test`, `roarfest` and `text-twister` — report no active workflow at all. A required context in any of those fourteen does not report on a pull-request head, so requiring it would match nothing the merge is checked against and would block every merge into the branch — the rule would convert a permissive repository into a frozen one.

`org` itself is in that non-qualifying set and is worth naming separately: the release pull request of this very slice targets `org`'s `main`. A ruleset there requiring a check that never runs would block the merge that is supposed to prove the slice.

### The check-context trap

The required context is the check run's name. `multica-sandbox`'s workflow file is `ci` and its workflow name is `ci`, but its single job is `launcher` and the check run GitHub reports on both `push` and `pull_request` is named `launcher`. Requiring `ci` there would match nothing and block every merge, with a passing-looking configuration.

The rule follows from that: the context written into the map is copied from a check run observed on the repository's own commits — `repos/{owner}/{repo}/commits/{sha}/check-runs` — never from a workflow name or a file path. A repository whose job name later changes moves out of the map's truth and shows up as a merge that cannot complete; the fix is the map entry, in Terraform.

### The negative space

- Integration branches (`<EPIC-KEY>`) carry no ruleset, and no ruleset covers all branches. They are the base of every spec and delivery pull request and are deleted by the Planner at acceptance; a required check or a deletion rule there would fight the lane's own lifecycle.
- No private repository gains a ruleset, and none gains classic protection: `miran248/org-private` answers `403 "Upgrade to GitHub Pro or make this repository public to enable this feature."` on `rulesets` and on `branches/main/protection`, and the sixteen private repositories the private root owns are on the same plan.
- No repository outside the map is touched. The other fourteen public repositories keep empty rulesets and their current merge flags.
- No ruleset is created by hand, by script or by the GitHub UI. The apply is the only writer; anything else is drift in the next plan.

### The confirming read

The policy is confirmed through three endpoints, and all three are named because each one alone can be read wrong:

1. `GET /repos/{owner}/{repo}/rulesets` — exactly one entry, named `main-required-checks`, `target: branch`, `enforcement: active`.
2. `GET /repos/{owner}/{repo}/rules/branches/main` — the effective rules for `main` include required status checks with the strict policy and exactly the mapped context. This is the endpoint that proves the ruleset reaches the branch; the ruleset's own record proves only that it exists.
3. `GET /repos/{owner}/{repo}/branches/main/protection` — `404 Branch not protected`. On a ruleset-governed branch this is the expected answer and it is not an absence: a read that stops here records a false negative, which is why the first two endpoints are part of the same read and never an optional extra.

The negative half of the read is equally part of the confirming read: `rules/branches/<EPIC-KEY>` reports no required status checks, `repos/miran248/org-private/rulesets` still answers `403`, and every public repository outside the map still answers an empty `rulesets` list.

The release verifies this against the live API after the release pull request has merged, because the release is the only point at which the policy exists on a branch that the read is looking at.

### The governance-spec amendment

`docs/specs/github-repo-governance.md` records user story 21 as "no branch protection or rulesets, so that this slice does not depend on a GitHub paid plan", and repeats the same claim in its implementation decisions and in its out-of-scope list. The claim is still true for the private repositories and is no longer the whole truth for the public ones, whose protection is free.

The amendment keeps the private reason and narrows the public claim, in the three places the sentence appears, and points at this spec for the public half. It does not rewrite the governance spec's maps, its snapshots or its release verification: this slice adds a policy, it does not re-open a merged slice.

### What must not change

- No repository is imported or recreated, and no repository's settings move: visibility, merge flags, delete-on-merge, description, homepage, topics, issues, projects and wiki keep their snapshot values.
- The two participating repositories keep auto-merge off and delete-on-merge on; nothing in the ruleset rewrites those.
- The catalog's own contract is untouched. `multica-workspace` publishes roles, skills, workflows and the by-name sync; a ruleset judges merges and changes nothing a consumer reads.
- The plan after the change proposes exactly two creations and no change to any repository resource. A plan that proposes a repository update means the ruleset and the snapshot map disagree and the change is wrong, not the snapshot.
- The private root gains no resource, and the private limitation stays recorded rather than attempted.

### Integration branch and release

This spec records `integration: MIR-466`. The integration branch `MIR-466` is forked from `main` at the spec sha before the approval pull request exists; this spec's child heads its own key and targets `MIR-466`, never `main`. The release child merges `MIR-466` into `main` as one squash. `MIR-466` is not itself protected by anything here, and it disappears at acceptance.

## Testing Decisions

Good verification asserts externally observable state: a Terraform plan and GitHub's own answers about the branch. Nothing in this repository can be unit-tested, and asserting on Terraform state would only prove the code agrees with itself.

- **Plan seam.** In the `bootstrap` workspace, `terraform plan` after the change proposes two ruleset creations, no change to any `github_repository` resource and no destroy. `terraform fmt -check` and `terraform validate` pass in the root. This is the drift check and the scope proof at once.
- **Rules seam.** The live read pairs `rulesets` with `rules/branches/main` so that the strict policy and the exact context are proven on the branch, and pairs them with `branches/main/protection` so that the documented `404` is recorded as expected rather than as absence.
- **Negative seam.** The live read also shows the integration branch ungoverned, the private repository still `403` and every other public repository still empty. A read that only confirms the positive half has not tested the scope rule.
- **Prior art.** The governance spec's release verification is the precedent: the release proves the slice through the GitHub API against the spec's own tables, and this slice follows the same shape at a much smaller scale. Neither slice adds a test harness to the repository, and this one does not either.

## Out of Scope

- Classic branch protection as a second carrier, in any repository.
- Rulesets on private repositories (unavailable on GitHub Free for user-owned private repositories; recorded as a limitation).
- Rulesets on the fourteen public repositories without a pull-request check, until each one reports a check the rule can require.
- An all-branches ruleset, or any rule covering the per-epic integration branches.
- Rules this slice does not need: required pull requests, approval counts, linear history, signed commits, force-push and deletion prevention, merge queue, deployment environments.
- Changing merge flags, auto-merge, delete-on-merge or any other repository setting.
- The apply itself and the account-level confirmation: those are the operator's readback on the epic, not a sandboxed lane's acceptance.
- Re-opening the governance slice's maps, snapshots or release verification beyond the amendment named above.

## Proposed breakdown

| Stage | Ticket | Assignee | Blocked by | Delivers |
| --- | --- | --- | --- | --- |
| 1 | **Spec: the `main` rulesets in the public root** | Planner | — | This spec, the exact resources, the scope rule, the confirming read, the governance-spec amendment. |
| 2 | **Terraform: the `main` rulesets in the bootstrap root** | Implementer | — | The check-name map and the two rulesets in `terraform/bootstrap/`, and the plan that shows two creations and no repository change. |
| 3 | **Release the `main` rulesets** | Release | — | `MIR-466` merged into `main` as one squash, and the live read that confirms the requirement, the negative space and the recorded private limitation. |

Stage 2 is implemented in `miran248/org` on `Branch: MIR-466`; stage 3 releases the same repository on `Branch: main`. Both are published in `backlog` under MIR-466 before this approval pull request leaves `spec_progress`, and neither is created after the merge that approves it.

## Further Notes

- Read at `2026-12-05T19:16:34Z` (parent) and re-read at `2026-12-05T20:05:58Z` (this spec): both repositories public, `allow_auto_merge: false`, `delete_branch_on_merge: true`, `branches/main/protection` → `404 Branch not protected`, `rulesets` → `[]`.
- Check-run evidence at `2026-12-05T20:05:58Z`: `multica-workspace` at `9b591fa` reports one check run named `validate`; `multica-sandbox` at `e0ff7fe` reports one named `launcher`. `multica-sandbox`'s workflow is named `ci` with a single job `launcher`; the check run context is the job name.
- Workflow read over all sixteen public repositories at the same time: only `multica-workspace` (`validate.yaml`, `pull_request` on `main`) and `multica-sandbox` (`ci.yml`, `pull_request`) trigger on pull requests. `abortable` has `push` and `release` workflows; `terra` and `terraform-talos-modules` have only a release workflow (`terraform-talos-modules`'s runs on `push` to `main` and `workflow_dispatch`, and reports the check run `release`); the remaining eleven have no active workflow.
- Private evidence at `2026-12-05T20:05:58Z`: `repos/miran248/org-private/rulesets` and `repos/miran248/org-private/branches/main/protection` both answer `403 "Upgrade to GitHub Pro or make this repository public to enable this feature."`
- The provider is `integrations/github` 6.11.1 in this root; the ruleset resource and the strict required-status-checks rule are available in it. The apply runs in the existing `bootstrap` workspace, whose token is already stored.
- This slice's own approval pull request merges into `MIR-466`, not `main`, so the rule this spec declares never stands between this spec and its approval; the release pull request into `main` is where the requirement is first exercised.
- On a spec rework during the reslice window, added commits land on the same head; the published set is reconciled in place, never duplicated.
