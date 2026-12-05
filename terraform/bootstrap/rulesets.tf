# The `main` rulesets for the public repositories whose merge gate a
# pull-request check can satisfy: `main` refuses a merge whose head is behind
# it. See docs/specs/github-main-rulesets.md.
#
# The map below is the whole switch. A repository keyed here gets exactly one
# ruleset on `main` requiring its own check with the up-to-date policy on; a
# repository absent from it stays exactly as it is. The ruleset takes its
# repository from `github_repository.public`, so a key the root does not own
# cannot be named here.
locals {
  # repository name => the context of the check run that gates its merges.
  #
  # Copy a context from a check run observed on the repository's own commits —
  # `repos/{owner}/{repo}/commits/{sha}/check-runs` — never from a workflow name
  # or a file path. `multica-sandbox`'s workflow is named `ci`, but the check run
  # its one job reports is `launcher`; requiring `ci` would match nothing and
  # block every merge with a passing-looking configuration.
  main_required_checks = {
    multica-sandbox   = "launcher"
    multica-workspace = "validate"
  }
}

resource "github_repository_ruleset" "main_required_checks" {
  for_each = local.main_required_checks

  name        = "main-required-checks"
  repository  = github_repository.public[each.key].name
  target      = "branch"
  enforcement = "active"

  # `main` literally: no wildcard and no `~DEFAULT_BRANCH`, so a default-branch
  # change nobody reviewed never moves the requirement.
  conditions {
    ref_name {
      include = ["refs/heads/main"]
      exclude = []
    }
  }

  # One rule, and the strict policy is the up-to-date requirement itself.
  # No pull-request rule, no approval count, no bypass actor.
  rules {
    required_status_checks {
      strict_required_status_checks_policy = true

      required_check {
        context = each.value
      }
    }
  }
}
