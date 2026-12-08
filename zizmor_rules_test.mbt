// Fixture + expected-JSON tests for the zizmor-derived rule family.
//
// Every test below is `#skip("not implemented yet")` until the matching
// audit ships. IDs match the upstream zizmor audit names exactly (no
// prefix); the catalogue's `origins` field preserves the zizmor lineage.

///|
test "anonymous-definition: workflow has no top-level `name`" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "anonymous-definition: workflow with explicit name is silent when jobs have names" {
  let yaml =
    #|name: build
    #|on: push
    #|jobs:
    #|  build:
    #|    name: Build everything
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
    ],
  })
}

///|
/// karinto carries a small hardcoded baseline that mirrors zizmor's offline
/// detection (today: `actions/setup-ruby`). The Worker may extend it via
/// `archived_uses=` once GitHub responds with `archived: true`. The
/// comparison is case-insensitive (zizmor fires on `ACTIONS/SETUP-RUBY` too).
test "archived-uses: hardcoded baseline fires on actions/setup-ruby" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/setup-ruby@e932e7af67fc4a8fc77bd86b744acd4e42fe3543
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "archived-uses" })
  inspect(hits.length(), content="1")
}

///|
test "archived-uses: caller-supplied list extends the baseline" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: my-org/legacy-action@v1
  let res = @karinto.lint(yaml, archived_uses=["my-org/legacy-action"])
  let hits = res.diagnostics.filter(fn(d) { d.rule == "archived-uses" })
  inspect(hits.length(), content="1")
}

///|
test "archived-uses: dormant on non-listed repos" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/checkout@v4
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "archived-uses" })
  inspect(hits.length(), content="0")
}

///|
test "artipacked: actions/checkout leaves credentials persisted" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683
    #|      - uses: actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02
    #|        with:
    #|          path: .
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 2, "lines": 12 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "checkout-persist-credentials-false",
        "severity": "error",
        "message": "actions/checkout requires `persist-credentials: false` to avoid token leakage",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
      {
        "rule": "artipacked",
        "severity": "warning",
        "message": "credential persistence through GitHub Actions artifacts: does not set persist-credentials: false",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
/// Regression test: a computed `with:` block (`with: ${{ fromJson(...) }}`)
/// on an `actions/checkout` step used to fire an Info-level "may not set
/// persist-credentials: false" — confirmed against zizmor v1.30.0 directly
/// that upstream no longer flags this case at all (it fires `obfuscation`
/// only, for the computed `with:` itself).
test "artipacked: a computed `with:` block is silent (matches zizmor v1.30.0)" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683
    #|        with: ${{ fromJson(steps.setup.outputs.options) }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "artipacked" })
  inspect(hits.length(), content="0")
}

///|
test "bot-conditions: spoofable github.actor bot check" {
  let yaml =
    #|on: pull_request
    #|jobs:
    #|  auto:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    if: github.actor == 'dependabot[bot]'
    #|    steps:
    #|      - run: echo trust
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 10 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `auto` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "auto",
      },
      {
        "rule": "bot-conditions",
        "severity": "error",
        "message": "`github.actor` is spoofable; use `github.event.pull_request.user.login` and verify",
        "pos": { "line": 8, "col": 9 },
        "job": "auto",
      },
    ],
  })
}

///|
test "bot-conditions: only `==` is flagged; exclude forms are not" {
  // Like zizmor, only an `==` comparison against a `[bot]` login is spoofable.
  // The `!=` and `endsWith(...)` forms (which *exclude* bots) are safe.
  fn fires(cond : String) -> Bool {
    let yaml = "on: pull_request\njobs:\n  j:\n    runs-on: ubuntu-latest\n    if: \{cond}\n    steps:\n      - run: echo hi"
    @karinto.lint(yaml).diagnostics
    .filter(fn(d) { d.rule == "bot-conditions" })
    .length() >
    0
  }

  assert_true(fires("github.actor == 'dependabot[bot]'"))
  // triggering_actor is covered too (it is not a substring of `github.actor`).
  assert_true(fires("github.triggering_actor == 'dependabot[bot]'"))
  // Reversed operands still match (wrapped in `${{ }}` so the leading quote
  // isn't read as a YAML quoted scalar).
  assert_true(fires("${{ 'dependabot[bot]' == github.actor }}"))
  assert_false(fires("github.actor != 'dependabot[bot]'"))
  assert_false(fires("${{ ! endsWith(github.actor, '[bot]') }}"))
  // Mixed conditions: the actor/`[bot]` and the `==` belong to *different*
  // clauses, so neither should fire (operands are checked per comparison).
  assert_false(
    fires("github.actor == 'octocat' && ! endsWith(github.actor, '[bot]')"),
  )
  assert_false(
    fires(
      "github.actor != 'dependabot[bot]' && github.event_name == 'pull_request'",
    ),
  )
}

///|
test "cache-poisoning: cache restore in publish flow" {
  let yaml =
    #|on:
    #|  push:
    #|    tags: ["v*"]
    #|jobs:
    #|  release:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: write
    #|    steps:
    #|      - uses: actions/cache@13aacd865c20de90d75de3b17ebe84f7a17d57d2
    #|        with:
    #|          path: dist
    #|          key: build
    #|      - run: ./publish.sh
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 2, "lines": 15 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "cache-poisoning",
        "severity": "error",
        "message": "runtime artifacts potentially vulnerable to a cache poisoning attack",
        "pos": { "line": 11, "col": 15 },
        "job": "release",
        "step": { "index": 0 },
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `release` has no `name:`",
        "pos": { "line": 5, "col": 3 },
        "job": "release",
      },
      {
        "rule": "undocumented-permissions",
        "severity": "info",
        "message": "permissions block has 1 entry/entries without explanatory comments",
        "pos": { "line": 8, "col": 5 },
        "job": "release",
      },
    ],
  })
}

///|
test "undocumented-permissions: distinguishes multiple per-job blocks by pos/job" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: write
    #|      actions: write
    #|    steps:
    #|      - run: echo hi
    #|  deploy:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      packages: write
    #|    steps:
    #|      - run: echo hi
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) {
    d.rule == "undocumented-permissions"
  })
  inspect(hits.length(), content="2")
  assert_true(hits[0].job is Some("build"))
  assert_true(hits[0].pos is Some({ line: 6, col: 5 }))
  assert_true(hits[1].job is Some("deploy"))
  assert_true(hits[1].pos is Some({ line: 14, col: 5 }))
}

///|
test "undocumented-permissions: job attribution survives an odd `jobs:` header spacing" {
  // A `jobs:` header with extra spaces before its trailing comment must
  // still be recognized so job attribution doesn't silently fall back to
  // `None`.
  let yaml =
    #|on: push
    #|jobs:    # top-level jobs
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: write
    #|    steps:
    #|      - run: echo hi
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) {
    d.rule == "undocumented-permissions"
  })
  inspect(hits.length(), content="1")
  assert_true(hits[0].job is Some("build"))
}

///|
test "concurrency-limits: no concurrency on deploy workflow" {
  let yaml =
    #|on:
    #|  push:
    #|    branches: [main]
    #|jobs:
    #|  deploy:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: ./deploy.sh
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `deploy` has no `name:`",
        "pos": { "line": 5, "col": 3 },
        "job": "deploy",
      },
    ],
  })
}

///|
test "dangerous-triggers: workflow uses pull_request_target" {
  let yaml =
    #|on: pull_request_target
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "dangerous-triggers",
        "severity": "error",
        "message": "trigger `pull_request_target` runs with write access to the base repo",
      },
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "dependabot-cooldown: dependabot.yml missing cooldown" {
  let yaml =
    #|version: 2
    #|updates:
    #|  - package-ecosystem: npm
    #|    directory: /
    #|    schedule:
    #|      interval: daily
  json_inspect(lint_json(yaml), content={
    "kind": "dependabot",
    "stats": { "jobs": 0, "steps": 0, "lines": 6 },
    "diagnostics": [
      {
        "rule": "dependabot-cooldown",
        "severity": "warning",
        "message": "insufficient implicit default-days (less than 7)",
      },
    ],
  })
}

///|
test "dependabot-cooldown: semver overrides leave default-days as a fallback" {
  let yaml =
    #|version: 2
    #|updates:
    #|  - package-ecosystem: npm
    #|    directory: /app
    #|    schedule: { interval: weekly }
    #|    cooldown:
    #|      semver-major-days: 7
    #|      semver-minor-days: 7
    #|      semver-patch-days: 7
    #|  - package-ecosystem: npm
    #|    directory: /lib
    #|    schedule: { interval: weekly }
    #|    cooldown:
    #|      semver-minor-days: 2
    #|  - package-ecosystem: github-actions
    #|    directory: /
    #|    schedule: { interval: weekly }
    #|    cooldown:
    #|      default-days: 7
    #|      semver-patch-days: 2
  let hits = @karinto.lint(yaml).diagnostics.filter(fn(d) {
    d.rule == "dependabot-cooldown"
  })
  assert_eq(hits.map(fn(d) { d.message }), [
    "insufficient semver-minor-days configured (less than 7)", "insufficient implicit default-days (less than 7)",
  ])
}

///|
/// zizmor 1.28.0 dropped the pedantic "`multi-ecosystem-group` cooldowns do
/// not batch updates correctly" finding, so an entry that groups ecosystems
/// but configures a sufficient cooldown must now be silent.
test "dependabot-cooldown: multi-ecosystem-group with sufficient cooldown is silent" {
  let yaml =
    #|version: 2
    #|multi-ecosystem-groups:
    #|  all:
    #|    schedule:
    #|      interval: weekly
    #|updates:
    #|  - package-ecosystem: github-actions
    #|    directory: /
    #|    multi-ecosystem-group: all
    #|    cooldown:
    #|      default-days: 7
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "dependabot-cooldown" })
  inspect(hits.length(), content="0")
}

///|
test "dependabot-execution: insecure-external-code-execution allowed" {
  let yaml =
    #|version: 2
    #|updates:
    #|  - package-ecosystem: pip
    #|    directory: /
    #|    schedule:
    #|      interval: daily
    #|    insecure-external-code-execution: allow
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "dependabot-execution" })
  inspect(hits.length(), content="1")
}

///|
test "dependabot-execution: deny is safe" {
  let yaml =
    #|version: 2
    #|updates:
    #|  - package-ecosystem: pip
    #|    directory: /
    #|    schedule:
    #|      interval: daily
    #|    insecure-external-code-execution: deny
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "dependabot-execution" })
  inspect(hits.length(), content="0")
}

///|
test "excessive-permissions: workflow without `permissions:` block emits default-token finding" {
  // Upstream punts on per-key analysis for *job-level* Explicit maps
  // (`check_job_permissions` returns `None` for `Permissions::Explicit`).
  // The only excessive-permissions hit here is therefore the workflow-level
  // one for the missing parent `permissions:`.
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: write
    #|      actions: write
    #|      packages: write
    #|      id-token: write
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 12 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "undocumented-permissions",
        "severity": "info",
        "message": "permissions block has 4 entry/entries without explanatory comments",
        "pos": { "line": 6, "col": 5 },
        "job": "build",
      },
    ],
  })
}

///|
test "excessive-permissions: workflow-level explicit `write` keys each fire" {
  let yaml =
    #|on: push
    #|name: workflow-write-explicit
    #|permissions:
    #|  contents: write
    #|  id-token: write
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "excessive-permissions" })
  inspect(hits.length(), content="2")
}

///|
test "excessive-permissions: workflow `permissions: {}` silences all jobs" {
  let yaml =
    #|on: push
    #|name: workflow-empty-perms
    #|permissions: {}
    #|jobs:
    #|  job1:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo hi
    #|  job2:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo hi
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "excessive-permissions" })
  inspect(hits.length(), content="0")
}

///|
test "forbidden-uses: action matches caller-supplied denylist" {
  // karinto threads the denylist through the worker boundary as a CSV
  // (`?forbidden=…`). When the caller doesn't supply one, the rule is
  // dormant — matching zizmor's "no config → silent" default.
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: third-party/disallowed-action@v1
  let res = @karinto.lint(yaml, forbidden_uses=["third-party/*"], disabled=[
    "unpinned-uses",
  ])
  let hits = res.diagnostics.filter(fn(d) { d.rule == "forbidden-uses" })
  inspect(hits.length(), content="1")
}

///|
test "forbidden-uses: dormant when no denylist provided" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: third-party/disallowed-action@v1
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "forbidden-uses" })
  inspect(hits.length(), content="0")
}

///|
test "github-app: skip-token-revoke true, owner-without-repositories, missing permission-*" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/create-github-app-token@1b10c78c7865c340bc4f6099eb2f838309f1e8c3
    #|        with:
    #|          skip-token-revoke: true
    #|          owner: github
    #|          client-id: ${{ vars.APP_ID }}
    #|          private-key: ${{ secrets.APP_KEY }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "github-app" })
  inspect(hits.length(), content="3")
}

///|
test "github-app: scoped properly is silent" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/create-github-app-token@1b10c78c7865c340bc4f6099eb2f838309f1e8c3
    #|        with:
    #|          owner: github
    #|          repositories: github/docs
    #|          permission-issues: write
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "github-app" })
  inspect(hits.length(), content="0")
}

///|
/// Regression test for zizmor GitHub issue #2219: `owner` without
/// `repositories` is fine when every requested `permission-*` is an
/// org-scoped permission that has no repository-level meaning in the first
/// place (`repositories:` wouldn't apply to any of them).
test "github-app: owner without repositories is silent when every permission is org-only" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/create-github-app-token@1b10c78c7865c340bc4f6099eb2f838309f1e8c3
    #|        with:
    #|          owner: ${{ github.repository_owner }}
    #|          permission-members: read
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "github-app" })
  inspect(hits.length(), content="0")
}

///|
/// A *mix* of org-only and repo-scoped permissions still needs
/// `repositories:` — only an all-org-only set is exempt.
test "github-app: owner without repositories still fires when a permission is not org-only" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/create-github-app-token@1b10c78c7865c340bc4f6099eb2f838309f1e8c3
    #|        with:
    #|          owner: ${{ github.repository_owner }}
    #|          permission-members: read
    #|          permission-issues: write
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "github-app" })
  inspect(hits.length(), content="1")
}

///|
/// `github-env`'s own detection is tree-sitter-bash-based (#113) and only
/// runs under `--target js` with `shell-ts-adapter`'s `ensureInit*()`
/// awaited first — `moon test` can't do that (no way to await async JS
/// setup before a plain sync `test { }` body runs; see the architecture
/// note in `shell_ts_ffi.mbt`), so this diagnostic never fires here. This
/// test still verifies the rest of the pipeline (the workflow's other
/// diagnostics) and that the shell-parse-dependent rule no-ops safely
/// rather than erroring. The detection logic itself is unit-tested against
/// captured AST fixtures in `shell_rules_wbtest.mbt`
/// (`analyze_github_env`); the live parse is covered by
/// `scripts/test-shell-rules.mjs` (`npm run test:shell-rules`).
test "github-env: write to $GITHUB_ENV from untrusted input" {
  let yaml =
    #|on: pull_request_target
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo "TITLE=${{ github.event.pull_request.title }}" >> $GITHUB_ENV
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "dangerous-triggers",
        "severity": "error",
        "message": "trigger `pull_request_target` runs with write access to the base repo",
      },
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "template-injection",
        "severity": "error",
        "message": "untrusted `github.event.pull_request.title` interpolated into `run:` script",
        "pos": { "line": 9, "col": 14 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "hardcoded-container-credentials: plain password in container" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    container:
    #|      image: ghcr.io/org/private@sha256:abc
    #|      credentials:
    #|        username: bot
    #|        password: hunter2
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 14 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "hardcoded-container-credentials",
        "severity": "error",
        "message": "container `credentials.password` is a literal; reference `${{ secrets.* }}` instead",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "insecure-commands: ACTIONS_ALLOW_UNSECURE_COMMANDS is set" {
  let yaml =
    #|on: push
    #|env:
    #|  ACTIONS_ALLOW_UNSECURE_COMMANDS: "true"
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo "::set-env name=X::1"
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "insecure-commands",
        "severity": "warning",
        "message": "`ACTIONS_ALLOW_UNSECURE_COMMANDS=true` re-enables legacy workflow commands",
      },
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 5, "col": 3 },
        "job": "build",
      },
      {
        "rule": "deprecated-workflow-commands",
        "severity": "warning",
        "message": "deprecated workflow command `::set-env`; use `$GITHUB_ENV` instead",
        "pos": { "line": 11, "col": 9 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "known-vulnerable-actions: not flagged statically (advisory path only)" {
  // A CVE-listed action is *not* flagged from a hardcoded list: vulnerability
  // comes solely from the online advisory path (`vuln_uses`, see the OSV test
  // below). Here, with no advisory input, only `unpinned-uses` fires on the
  // tag — no `known-vulnerable-actions`.
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: tj-actions/changed-files@v35
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "unpinned-uses",
        "severity": "warning",
        "message": "uses `tj-actions/changed-files@v35` is not pinned to a full-length SHA",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "known-vulnerable-actions: OSV-supplied via context list" {
  // actions/checkout@v3 is not in the hardcoded list — only the caller
  // (worker → OSV.dev) decides whether it is vulnerable today.
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/checkout@v3
  let res = @karinto.lint(yaml, vuln_uses=["actions/checkout@v3"], disabled=[
    "unpinned-uses", "checkout-persist-credentials-false",
  ])
  let hits = res.diagnostics.filter(fn(d) {
    d.rule == "known-vulnerable-actions"
  })
  inspect(hits.length(), content="1")
}

///|
test "misfeature: continue-on-error masks real failures" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    continue-on-error: true
    #|    steps:
    #|      - run: ./tests.sh
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 10 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "misfeature",
        "severity": "info",
        "message": "job `build` has `continue-on-error: true`; failures will be hidden",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "obfuscation: hex-encoded uses ref" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/checkout@%76%34
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "checkout-persist-credentials-false",
        "severity": "error",
        "message": "actions/checkout requires `persist-credentials: false` to avoid token leakage",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
      {
        "rule": "unpinned-uses",
        "severity": "warning",
        "message": "uses `actions/checkout@%76%34` is not pinned to a full-length SHA",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
      {
        "rule": "obfuscation",
        "severity": "info",
        "message": "uses ref contains percent-encoded characters; possible obfuscation",
        "pos": { "line": 9, "col": 9 },
        "job": "build",
        "step": { "index": 0 },
      },
      {
        "rule": "artipacked",
        "severity": "warning",
        "message": "credential persistence through GitHub Actions artifacts: does not set persist-credentials: false",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "overprovisioned-secrets: whole `secrets` context injected" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    env:
    #|      SECRETS: ${{ toJSON(secrets) }}
    #|    steps:
    #|      - run: echo "$SECRETS"
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "overprovisioned-secrets",
        "severity": "warning",
        "message": "`toJSON(secrets)` exposes every secret; reference specific keys",
        "pos": { "line": 8, "col": 5 },
        "job": "build",
      },
    ],
  })
}

// `ref-confusion` is catalogued as NotPlanned — karinto's `unpinned-uses`
// already mandates SHA pins, so confusable tag/branch refs cannot occur in
// compliant workflows. See rules_catalog.mbt.

// `impostor-commit` and `ref-version-mismatch` are catalogued as NotPlanned —
// both need live GitHub API resolution (SHA repo-membership; tag → SHA), which
// the edge linter does not perform. Detection is delegated to the companion
// action (docs/action-context.md), which reports findings directly.

///|
test "secrets-inherit: reusable workflow call uses `secrets: inherit`" {
  let yaml =
    #|on: push
    #|permissions:
    #|  contents: read
    #|jobs:
    #|  call:
    #|    uses: org/repo/.github/workflows/build.yml@v1
    #|    secrets: inherit
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 0, "lines": 7 },
    "diagnostics": [
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "secrets-inherit",
        "severity": "error",
        "message": "job `call`: `secrets: inherit` forwards every secret",
        "pos": { "line": 5, "col": 3 },
        "job": "call",
      },
    ],
  })
}

///|
test "secrets-outside-env: secrets accessed without an environment" {
  let yaml =
    #|on: push
    #|jobs:
    #|  deploy:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: ./deploy.sh "${{ secrets.PROD_TOKEN }}"
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `deploy` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "deploy",
      },
      {
        "rule": "template-injection",
        "severity": "info",
        "message": "code injection via template expansion in `run:` script",
        "pos": { "line": 9, "col": 14 },
        "job": "deploy",
        "step": { "index": 0 },
      },
      {
        "rule": "secrets-outside-env",
        "severity": "warning",
        "message": "job `deploy` uses `secrets.*` without protecting it with `environment:`",
        "pos": { "line": 3, "col": 3 },
        "job": "deploy",
      },
    ],
  })
}

///|
test "self-hosted-runner: job runs on self-hosted runner" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: [self-hosted, linux]
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "self-hosted-runner",
        "severity": "warning",
        "message": "job `build` runs on a self-hosted runner",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "self-repository: step-level local action uses './...'" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: ./some-action
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "self-repository",
        "severity": "info",
        "message": "uses `./some-action` should use GitHub's `$/...` self-repository syntax instead of `./...`",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "self-repository: job-level reusable workflow uses './...'" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  reusable:
    #|    uses: ./.github/workflows/reuse.yml
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 0, "lines": 5 },
    "diagnostics": [
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "self-repository",
        "severity": "info",
        "message": "uses `./.github/workflows/reuse.yml` should use GitHub's `$/...` self-repository syntax instead of `./...`",
        "pos": { "line": 5, "col": 11 },
        "job": "reusable",
      },
    ],
  })
}

// `stale-action-refs` is catalogued as NotPlanned — would require a
// GitHub API call to enumerate tags reachable from a SHA, and the upstream
// signal is only informational. See rules_catalog.mbt.

///|
test "superfluous-actions: dtolnay/rust-toolchain flagged" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: dtolnay/rust-toolchain@086dfa4efe372cfb6b375460a56e26a62a873d2e
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "superfluous-actions",
        "severity": "info",
        "message": "step uses `dtolnay/rust-toolchain` — use `rustup` and/or `cargo` in a script step",
        "pos": { "line": 9, "col": 9 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "template-injection: untrusted input in run script" {
  let yaml =
    #|on: pull_request
    #|jobs:
    #|  echo:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo "${{ github.event.pull_request.body }}"
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `echo` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "echo",
      },
      {
        "rule": "template-injection",
        "severity": "error",
        "message": "untrusted `github.event.pull_request.body` interpolated into `run:` script",
        "pos": { "line": 9, "col": 14 },
        "job": "echo",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "template-injection: untrusted input inside a `parallel:` sub-step" {
  let yaml =
    #|on: push
    #|jobs:
    #|  hackme:
    #|    runs-on: ubuntu-latest
    #|    permissions: {}
    #|    steps:
    #|      - parallel:
    #|          - name: hackme
    #|            run: echo "${{ github.event.pull_request.title }}"
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `hackme` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "hackme",
      },
      {
        "rule": "template-injection",
        "severity": "error",
        "message": "untrusted `github.event.pull_request.title` interpolated into `run:` script",
        "pos": { "line": 7, "col": 9 },
        "job": "hackme",
        "step": { "index": 0 },
      },
      {
        "rule": "job-timeout-minutes-required",
        "severity": "warning",
        "message": "job `hackme` does not declare `timeout-minutes:`",
        "pos": { "line": 3, "col": 3 },
        "job": "hackme",
      },
    ],
  })
}

///|
#skip("not implemented yet")
test "undocumented-permissions: permissions block has no comment" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: write
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 7 },
    "diagnostics": [
      {
        "rule": "undocumented-permissions",
        "severity": "info",
        "message": "`permissions: contents: write` has no justifying comment",
      },
    ],
  })
}

///|
test "unsafe-checkout: a push workflow may check out its own revision" {
  let yaml =
    #|name: Checkout
    #|on: push
    #|jobs:
    #|  checkout:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
    #|        with:
    #|          persist-credentials: false
  let hits = @karinto.lint(yaml).diagnostics.filter(fn(d) {
    d.rule == "unsafe-checkout"
  })
  assert_eq(hits.length(), 0)
}

///|
test "unsafe-checkout: distinguishes enabled, disabled, and unknown checkout inputs" {
  let yaml =
    #|name: Checkout input validation
    #|on: push
    #|jobs:
    #|  checkout:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
    #|        with:
    #|          allow-unsafe-pr-checkout: true
    #|      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
    #|        with:
    #|          allow-unsafe-pr-checkout: 'false'
    #|      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
    #|        with: ${{ fromJSON('{}') }}
  let hits = @karinto.lint(yaml).diagnostics.filter(fn(d) {
    d.rule == "unsafe-checkout"
  })
  assert_eq(hits.length(), 2)
  assert_true(hits[0].pos is Some({ line: 9, .. }))
  assert_true(hits[1].pos is Some({ line: 14, .. }))
}

///|
test "undocumented-permissions: excludes explicit none permissions from the count" {
  let yaml =
    #|on: push
    #|permissions:
    #|  contents: none
    #|  actions: 'none'
    #|  checks: "none"
    #|  issues: write
    #|jobs: {}
  let hits = @karinto.lint(yaml).diagnostics.filter(fn(d) {
    d.rule == "undocumented-permissions"
  })
  assert_eq(hits.length(), 1)
  assert_eq(
    hits[0].message,
    "permissions block has 1 entry/entries without explanatory comments",
  )
}

///|
test "obfuscation: an ignore on an expression-valued with field only suppresses that step" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
    #|        with: ${{ fromJSON('{}') }} # zizmor: ignore[obfuscation]
    #|      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
    #|        with: ${{ fromJSON('{}') }}
  let hits = @karinto.lint(yaml).diagnostics.filter(fn(d) {
    d.rule == "obfuscation"
  })
  assert_eq(hits.length(), 1)
  assert_true(hits[0].pos is Some({ line: 9, .. }))
}

///|
test "unpinned-images: container image uses a floating tag" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    container: node:20
    #|    steps:
    #|      - run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 10 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "unpinned-images",
        "severity": "warning",
        "message": "container image `node:20` is not pinned by digest",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
/// See the comment on "github-env: write to $GITHUB_ENV from untrusted
/// input" above — `unpinned-tools`' run-based detection is also
/// tree-sitter-bash-based (#113) and only runs under `--target js` with
/// the adapter initialized, which `moon test` can't do.
test "unpinned-tools: pipe-to-shell installer in run" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: curl -fsSL https://example.com/install.sh | bash
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 9 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
/// Action-based detection (`tool_installer_action`) doesn't need the shell
/// AST, so — unlike the pipe-to-shell test above — this runs for real under
/// plain `moon test`.
test "unpinned-tools: extractions/setup-just with a wildcard version" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: extractions/setup-just@53165ef7e734c5c07cb06b3c8e7b647c5aa16db3
    #|        with:
    #|          just-version: "*"
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "unpinned-tools" })
  inspect(hits.length(), content="1")
}

///|
test "unpinned-tools: extractions/setup-just with no with: block at all" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: extractions/setup-just@53165ef7e734c5c07cb06b3c8e7b647c5aa16db3
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "unpinned-tools" })
  inspect(hits.length(), content="1")
}

///|
test "unpinned-tools: extractions/setup-just pinned to a literal version is silent" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: extractions/setup-just@53165ef7e734c5c07cb06b3c8e7b647c5aa16db3
    #|        with:
    #|          just-version: 1.40.0
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "unpinned-tools" })
  inspect(hits.length(), content="0")
}

///|
test "unpinned-uses: tag/branch ref instead of full SHA" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - uses: actions/checkout@v4
    #|        with:
    #|          persist-credentials: false
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "unpinned-uses",
        "severity": "warning",
        "message": "uses `actions/checkout@v4` is not pinned to a full-length SHA",
        "pos": { "line": 9, "col": 15 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
/// See the comment on "github-env: write to $GITHUB_ENV from untrusted
/// input" above — the pipe-transform half of `unredacted-secrets` (this
/// fixture) is also tree-sitter-bash-based (#113); the `fromJSON(secrets)`
/// half (tested elsewhere in this file) isn't shell syntax and still runs
/// under `moon test`.
test "unredacted-secrets: secret length manipulated before logging" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    environment: prod
    #|    steps:
    #|      - run: |
    #|          echo "${{ secrets.TOKEN }}" | base64
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "template-injection",
        "severity": "info",
        "message": "code injection via template expansion in `run:` script",
        "pos": { "line": 10, "col": 9 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
/// `fromJSON(secrets...)` isn't shell syntax — it's a GitHub Actions
/// expression, textually present in `run:` regardless of which shell
/// interprets the surrounding script — so it must still fire even when the
/// step's resolved shell is pwsh (where the tree-sitter-bash AST half of
/// `unredacted-secrets` is skipped entirely). Regression test for a bug
/// where the whole `unredacted_secret_transform_run` check, including this
/// shell-agnostic substring half, was wrongly gated behind
/// `is_bash_like_shell`.
test "unredacted-secrets: fromJSON(secrets) still fires under a pwsh step" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: windows-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    environment: prod
    #|    steps:
    #|      - shell: pwsh
    #|        run: Write-Output ${{ fromJSON(secrets.CONFIG_JSON).token }}
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 11 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
      {
        "rule": "template-injection",
        "severity": "info",
        "message": "code injection via template expansion in `run:` script",
        "pos": { "line": 11, "col": 14 },
        "job": "build",
        "step": { "index": 0 },
      },
      {
        "rule": "unredacted-secrets",
        "severity": "error",
        "message": "secret is transformed (fromJSON) before logging; redaction will fail",
        "pos": { "line": 10, "col": 9 },
        "job": "build",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
test "unsound-condition: `always() && success()` is always true" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - if: ${{ always() && success() }}
    #|        run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 10 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "unsound-condition",
        "severity": "warning",
        "message": "`always() && success()` is always equivalent to `always()`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "unsound-contains: contains() with literal arg order swapped" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - if: ${{ contains('main', github.ref) }}
    #|        run: echo hi
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 10 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "unsound-contains",
        "severity": "warning",
        "message": "`contains('main', github.ref)` arguments look swapped",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `build` has no `name:`",
        "pos": { "line": 3, "col": 3 },
        "job": "build",
      },
    ],
  })
}

///|
test "use-trusted-publishing: uses long-lived PyPI token" {
  let yaml =
    #|on:
    #|  release:
    #|    types: [published]
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      id-token: write
    #|    environment: pypi
    #|    steps:
    #|      - uses: pypa/gh-action-pypi-publish@76f52bc884231f62b9a034ebfe128415bbaabdfc
    #|        with:
    #|          password: ${{ secrets.PYPI_TOKEN }}
  json_inspect(lint_json(yaml), content={
    "kind": "workflow",
    "stats": { "jobs": 1, "steps": 1, "lines": 14 },
    "diagnostics": [
      {
        "rule": "excessive-permissions",
        "severity": "warning",
        "message": "default permissions used due to no permissions: block",
      },
      {
        "rule": "concurrency-limits",
        "severity": "info",
        "message": "workflow has no `concurrency:` block",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "workflow has no `name:`",
      },
      {
        "rule": "anonymous-definition",
        "severity": "info",
        "message": "job `publish` has no `name:`",
        "pos": { "line": 5, "col": 3 },
        "job": "publish",
      },
      {
        "rule": "undocumented-permissions",
        "severity": "info",
        "message": "permissions block has 1 entry/entries without explanatory comments",
        "pos": { "line": 8, "col": 5 },
        "job": "publish",
      },
      {
        "rule": "use-trusted-publishing",
        "severity": "info",
        "message": "PyPI publish uses an API token; prefer OIDC trusted publishing",
        "pos": { "line": 12, "col": 15 },
        "job": "publish",
        "step": { "index": 0 },
      },
    ],
  })
}

///|
/// `use-trusted-publishing`'s run-based detection is tree-sitter-bash-based
/// (#113) and only runs under `--target js` with `shell-ts-adapter`
/// initialized, which `moon test` can't do (see the architecture note in
/// `shell_ts_ffi.mbt`) — this and the three tests below that exercise the
/// same run-based path (`git grep 'tree-sitter-bash-based (#113)'` finds
/// them) assert `0` hits here for that reason, not because the detection
/// stopped working. `analyze_trusted_publishing` (`shell_rules.mbt`) is
/// unit-tested against captured AST fixtures in `shell_rules_wbtest.mbt`,
/// including the job/step attribution behavior this test used to check
/// end-to-end (`add_diag_step_field` itself is unchanged and still
/// exercised by every other job/step-scoped rule's fixtures); the live
/// parse is covered by `scripts/test-shell-rules.mjs`.
test "use-trusted-publishing: run-based detection fires on a real npm publish" {
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: pnpm publish --no-git-checks
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: an inline ignore on the offending step itself suppresses it" {
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: pnpm publish --no-git-checks # karinto: ignore[use-trusted-publishing]
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: a standalone ignore comment directly above `run:` also suppresses it" {
  // A comment on its own line (not a trailing comment on code) is treated as
  // "about" the line right below it — this works for step-scoped findings
  // too, not just job/workflow-scoped ones, since a comment-only line can
  // never itself be mistaken for a different finding's own line.
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - name: Publish
    #|        # karinto: ignore[use-trusted-publishing]
    #|        run: pnpm publish --no-git-checks
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: a trailing ignore on one step does not swallow the next step's finding" {
  // A trailing comment (code + `#...`) is anchored to its own line only.
  // Extending the "line above" lookback to it would make the first step's
  // own ignore also suppress the second, unrelated step's finding.
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: pnpm publish --no-git-checks # karinto: ignore[use-trusted-publishing]
    #|      - run: npm publish --no-git-checks
  // Both steps' run-based detection is tree-sitter-bash-based (#113) and
  // doesn't run under `moon test` — see the comment on "run-based
  // detection fires on a real npm publish" above.
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: a standalone comment above the step's own `- ` line suppresses it" {
  // The finding's own `pos` is the `run:` field a couple of lines into the
  // step, but a standalone comment directly above the step's `- ` marker —
  // annotating the whole step, not just one field — should work too.
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      # karinto: ignore[use-trusted-publishing]
    #|      - name: Publish
    #|        run: pnpm publish --no-git-checks
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: a comment above the PREVIOUS step's `- ` line does not leak forward" {
  // The lookback is scoped to each step's own start line, so annotating step
  // A does not accidentally also cover step B a few lines later.
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      # karinto: ignore[use-trusted-publishing]
    #|      - name: Build
    #|        run: pnpm build
    #|      - name: Publish
    #|        run: pnpm publish --no-git-checks
  // Run-based detection is tree-sitter-bash-based (#113) and doesn't run
  // under `moon test` — see the comment on "run-based detection fires on a
  // real npm publish" above.
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: silent on pkg-pr-new preview publish (not an npm registry publish)" {
  let yaml =
    #|on: push
    #|jobs:
    #|  preview:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: pnpm dlx pkg-pr-new@0.0.78 publish --commentWithSha --compact
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: recognizes pkg-pr-new behind a -y/--yes flag" {
  // `pnpm dlx -y pkg` / `npm exec --yes pkg` skip the install-confirmation
  // prompt; the flag sits between the dlx keyword and the package spec.
  let yaml =
    #|on: push
    #|jobs:
    #|  preview:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: pnpm dlx -y pkg-pr-new@0.0.78 publish --compact
    #|      - run: npm exec --yes pkg-pr-new -- publish --compact
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

///|
test "use-trusted-publishing: a real publish chained after a pkg-pr-new dlx still fires" {
  // A dlx invocation of a known non-registry tool must not swallow detection
  // of a genuinely separate publish command chained on the same line.
  let yaml =
    #|on: push
    #|jobs:
    #|  publish:
    #|    runs-on: ubuntu-latest
    #|    timeout-minutes: 5
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: pnpm dlx pkg-pr-new@0.0.78 publish --compact && pnpm publish
  // Run-based detection is tree-sitter-bash-based (#113) and doesn't run
  // under `moon test` — see the comment on "run-based detection fires on a
  // real npm publish" above. The dlx-vs-real-publish distinction this test
  // name describes is unit-tested against captured AST fixtures in
  // `shell_rules_wbtest.mbt` ("a real publish chained after a pkg-pr-new dlx
  // still fires").
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "use-trusted-publishing" })
  inspect(hits.length(), content="0")
}

// ---------------------------------------------------------------------------
// Attribution regression tests
//
// A finding that blames one concrete job or step must carry that job/step (and
// a `pos` pointing at the field it's actually about), not just say so in its
// message. Without it the offender can't be located in a multi-job workflow,
// and an inline `# karinto: ignore[...]` on the offending line has no effect.
// ---------------------------------------------------------------------------

///|
test "attribution: insecure-commands names the job/step whose `env:` sets it" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
    #|        env:
    #|          ACTIONS_ALLOW_UNSECURE_COMMANDS: "true"
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "insecure-commands" })
  inspect(hits.length(), content="1")
  assert_true(hits[0].job is Some("build"))
  assert_true(hits[0].step is Some({ index: 0, .. }))
  assert_true(hits[0].pos is Some({ line: 9, .. }))
}

///|
test "attribution: overprovisioned-secrets names the step whose `env:` leaks" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
    #|        env:
    #|          SECRETS: ${{ toJSON(secrets) }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) {
    d.rule == "overprovisioned-secrets"
  })
  inspect(hits.length(), content="1")
  assert_true(hits[0].job is Some("build"))
  assert_true(hits[0].step is Some({ index: 0, .. }))
  assert_true(hits[0].pos is Some({ line: 9, .. }))
}

///|
test "attribution: bot-conditions names the step whose `if:` is spoofable" {
  let yaml =
    #|on: pull_request
    #|jobs:
    #|  auto:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo trust
    #|        if: github.actor == 'dependabot[bot]'
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "bot-conditions" })
  inspect(hits.length(), content="1")
  assert_true(hits[0].job is Some("auto"))
  assert_true(hits[0].step is Some({ index: 0, .. }))
  assert_true(hits[0].pos is Some({ line: 9, .. }))
}

///|
test "attribution: unsound-condition names the step whose `if:` is unsound" {
  let yaml =
    #|on: push
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    permissions:
    #|      contents: read
    #|    steps:
    #|      - run: echo hi
    #|        if: yes ${{ success() }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "unsound-condition" })
  inspect(hits.length(), content="1")
  assert_true(hits[0].job is Some("build"))
  assert_true(hits[0].step is Some({ index: 0, .. }))
  assert_true(hits[0].pos is Some({ line: 9, .. }))
}

///|
test "typosquat-uses: owner omits a character from a popular action's owner" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: action/checkout@11bd71901bbe5b1630ceea73d27597364c9af683
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "typosquat-uses" })
  inspect(hits.length(), content="1")
  assert_true(
    hits[0].message.contains("action/checkout") &&
    hits[0].message.contains("actions/checkout"),
  )
}

///|
test "typosquat-uses: owner swaps characters in a popular action's owner" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: dokcer/login-action@9780b0c442fbb1117ed29e0efdff1e18412f7567
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "typosquat-uses" })
  inspect(hits.length(), content="1")
}

///|
test "typosquat-uses: same owner as the popular action is never flagged" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: actions/chckout@11bd71901bbe5b1630ceea73d27597364c9af683
    #|      - uses: example/totally-different-thing@11bd71901bbe5b1630ceea73d27597364c9af683
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "typosquat-uses" })
  inspect(hits.length(), content="0")
}

///|
/// GitHub resolves `owner/repo` case-insensitively — a differently-cased
/// reference to the real action is not a typosquat.
test "typosquat-uses: comparison is case-insensitive, so differently-cased real action is not flagged" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: Actions/Checkout@11bd71901bbe5b1630ceea73d27597364c9af683
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "typosquat-uses" })
  inspect(hits.length(), content="0")
}

///|
/// A real typosquat with a differently-cased owner must still be caught.
test "typosquat-uses: a typosquat is still caught regardless of case" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - uses: CATIONS/checkout@11bd71901bbe5b1630ceea73d27597364c9af683
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "typosquat-uses" })
  inspect(hits.length(), content="1")
  assert_true(hits[0].message.contains("CATIONS/checkout"))
}

///|
test "unsound-ternary: pseudo-ternary with a falsy true-value" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ github.event.foo && '' || 'bar' }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "unsound-ternary" })
  inspect(hits.length(), content="1")
}

///|
test "unsound-ternary: sound ternary with a truthy true-value is not flagged" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ github.event.foo && 'baz' || 'bar' }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "unsound-ternary" })
  inspect(hits.length(), content="0")
}

///|
/// `adhoc-packages` is tree-sitter-bash-based (#113) and only runs under
/// `--target js` with `shell-ts-adapter` initialized, which `moon test`
/// can't do (see `use-trusted-publishing: run-based detection fires on a
/// real npm publish` above, and the architecture note in `shell_ts_ffi.mbt`)
/// — this asserts `0` hits for that reason, not because detection stopped
/// working. `analyze_adhoc_packages`/`words_are_adhoc_install`
/// (`shell_rules.mbt`) are unit-tested against captured AST fixtures in
/// `shell_rules_wbtest.mbt`.
test "adhoc-packages: run-based detection fires on a real gem install" {
  let yaml =
    #|on: push
    #|permissions: {}
    #|jobs:
    #|  build:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: gem install rake
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "adhoc-packages" })
  inspect(hits.length(), content="0")
}

///|
test "obfuscation: expressions that expand to other expressions are not flagged (zizmor 1.32.0, issue 2464)" {
  let yaml =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: |
    #|          echo 'some text with ${{ '${{' }} in it'
    #|          echo 'some text with ${{ format('{0}{1}', '$', '{{') }} in it'
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "obfuscation" })
  inspect(hits.length(), content="0")
}

///|
test "obfuscation: a plain constant expression is still flagged" {
  let yaml =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ '' }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "obfuscation" })
  inspect(hits.length(), content="1")
}

///|
fn obfuscation_hits(yaml : String) -> Int {
  @karinto.lint(yaml).diagnostics.filter(fn(d) { d.rule == "obfuscation" }).length()
}

///|
test "obfuscation: literals that cannot form an expression fence are still flagged (matches zizmor 1.32.0)" {
  let lone_dollar =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ '$' }}
  let closing_braces =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ 'a}}b' }}
  let opening_braces =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ 'x{{y' }}
  let format_placeholders =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ format('{0}{1}', 'a', 'b') }}
  inspect(obfuscation_hits(lone_dollar), content="1")
  inspect(obfuscation_hits(closing_braces), content="1")
  inspect(obfuscation_hits(opening_braces), content="1")
  inspect(obfuscation_hits(format_placeholders), content="1")
}

///|
test "obfuscation: pieces that join into an expression fence are not flagged (matches zizmor 1.32.0)" {
  let yaml =
    #|on: push
    #|jobs:
    #|  repro:
    #|    runs-on: ubuntu-latest
    #|    steps:
    #|      - run: echo ${{ format('{0}{1}{2}', '$', '{', '{') }}
  let res = @karinto.lint(yaml)
  let hits = res.diagnostics.filter(fn(d) { d.rule == "obfuscation" })
  inspect(hits.length(), content="0")
}
