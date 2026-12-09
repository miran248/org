# release-please opens its release pull request with the repository's own
# `GITHUB_TOKEN`. GitHub refuses that while the repository does not allow
# Actions to create and approve pull requests, which is why the first release
# run on `multica-sandbox` and `multica-workspace` failed with "GitHub Actions
# is not permitted to create or approve pull requests".
#
# The set below is the whole switch. A repository keyed here may create and
# approve pull requests from Actions; a repository absent from it keeps the
# account default. The default token stays read-only: each release workflow
# declares the `contents` / `issues` / `pull-requests` write scopes it needs, so
# widening the default would hand every workflow a scope it never asked for.
locals {
  actions_can_open_pull_requests = toset([
    "multica-sandbox",
    "multica-workspace",
  ])
}

resource "github_workflow_repository_permissions" "actions_can_open_pull_requests" {
  for_each = local.actions_can_open_pull_requests

  repository                       = github_repository.public[each.key].name
  default_workflow_permissions     = "read"
  can_approve_pull_request_reviews = true
}
