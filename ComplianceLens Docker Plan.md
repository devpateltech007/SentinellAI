# ComplianceLens — Docker and "install it like a startup" plan

**Goal:** ComplianceLens runs from a Docker image, first on a laptop, then on a server in
an AWS account, by following only a written install guide. This is the V7 stretch goal
"Docker" and the first step towards other people using the tool.

**Rule for every stage:** one branch and one PR; `make test` and `make lint` stay green;
the stage's test is run for real before the next stage starts. No audit logic changes.

**Fake startup used for testing:** the team's AWS test account and GitHub org
`compliancelens-lab-sjsu` (with the planned failure user `intern-bob`). Never write the
account ID in this file: the repository is public.

| Stage | What we build | How we test it | Done when |
| --- | --- | --- | --- |
| 1. Image | `Dockerfile` (Python 3.12, pinned libraries, Chromium, Pango, fonts), `.dockerignore` | `docker build`; list the image's files; run the test suite inside the container | Image builds, contains no `.env`, `sessions/`, `evidence/`, `*.db`, `employees.csv`; all tests pass on Linux |
| 2. CLI in a container | `docker-compose.yml`: mounts `config/`, `data/`, `policies/`, `evidence/`, `sessions/`, the database, `~/.aws` (read-only); reads `.env` | `docker compose run` an audit with `--no-screenshots` | Same verdicts as the laptop runs (`run-0044`, `run-0047`); `verify` passes from the laptop; `history` shows the run |
| 3. Dashboard in a container | Dashboard on `--host 0.0.0.0`, port published on `127.0.0.1:8000` only | In the browser: sign in, Run audit, review a result, export HTML and PDF | All five work; the PDF has its pictures; the database lock still allows one audit at a time |
| 4. Screenshots in a container | Logins saved on the laptop (`make login`), used by the container through `sessions/` | Full audit with screenshots | All screenshots taken; masking and stamp look the same as on the laptop |
| 5. Run in AWS by hand (**live test needs an account admin**) | `docker-compose.server.yml`, `docs/aws-server.md`: one small EC2 server with an IAM role (SecurityAudit + Session Manager), no `AWS_PROFILE`; dashboard reached only by Session Manager port forwarding | Offline: the container with no profile and no `~/.aws`. Live: `sts get-caller-identity` shows the role; full audit from the server's dashboard | Audit runs with no IAM user and no `aws login`; server stopped after the test |
| 6. One-click install (**live test needs an account admin**) | `deploy/aws/`: a CloudFormation template (role, secret, server with no inbound port, optional Session Manager access for one user) and the first-boot script it runs | Offline: `cfn-lint`, `shellcheck`, tests of the template's safety and of the script on awkward values. Live: create the stack, open the dashboard from its Outputs, delete the stack | The stack installs a working dashboard and a daily audit with no manual step except the employee list |
| 7. Install guide and a new customer (live) | `docs/install.md`; a second free GitHub org with its own policies | Someone follows only the guide, start to finish | Every step that was needed is in the guide; Progress file updated |

**Progress**

- **Stage 1 ✅ (Nov 25):** `compliance-lens/Dockerfile` (stages `base`, `test`, `runtime`)
  and `.dockerignore`. `docker build -t compliancelens .` makes the runtime image
  (2.17 GB, mostly Chromium); `--target test` adds the tests. Runs as user `app`, not root.
  No private file in either image, and none of the `.env` secret values in any of its
  27,883 files. 1,573 tests pass on Linux (coverage 99.95%: the only lines not run read
  the git commit, and there is no git in the image). Chromium starts and a PDF is made.
  Found for stage 2: audits in the container save the code's commit as unknown
  (`run-context.json`); pass it in at build time if the report should show it.
- **Stage 2 ✅ (Nov 26):** `compliance-lens/docker-compose.yml` (service `audit`),
  `make docker` (builds with the git commit) and `make dockertest`. The image saves its
  commit in `COMPLIANCELENS_GIT_COMMIT`; `_git_state` uses it when there is no git.
  Mounted from the project folder: `config/`, `data/`, `policies/` (read-only),
  `sessions/`, `evidence/`, `reports/`, `logs/`, the database's folder; `~/.aws` for the
  `aws login` session. Results: GitHub + documents `run-0048` 9 PASS / 1 NEEDS REVIEW and
  AWS + HR `run-0049` 8 PASS / 1 FAIL, the same as the Mac's `run-0044` and `run-0047`;
  live AI call works; both runs listed by `make history` and verified on the Mac; database
  integrity OK; files owned by the Mac user; commit saved. 1,574 tests pass on the Mac
  (100%) and in Linux (99.95%).
  Found: the "one audit at a time" file lock does **not** reach between the Mac and the
  container (`run-0050` ran while the Mac held it). Inside one container it still works.
  Don't audit from both at once; on a server only the container runs.
- **Stage 3 ✅ (Nov 26):** service `dashboard` in `docker-compose.yml`
  (`docker compose up -d dashboard`), listening on `0.0.0.0` in the container and
  published on the computer's `127.0.0.1:8000` only; both services share one block of
  settings and mounts. Tested on a copy on port 8001 with a throwaway password: pages
  need sign-in (303 to `/login`); sign in; the Run page's checks read `.env`, settings
  and logins correctly; `run-0051` started from the browser (10 rules, 5 s, same verdicts);
  AWS-02 approved as FAIL with a note; HTML (0.1 s) and PDF (0.6 s) exported, saved in
  `reports/run-0051/`, PDF renders with real fonts and shows the commit; verify and
  database integrity OK on the Mac. The audit lock **does** work between two containers
  (both refused with "already running"); only Mac ↔ container is unprotected.
- **Stage 4 ✅ (Nov 26), no file changes needed:** logins saved on the Mac
  (`make login SITE=github|aws`) are used by the container through `sessions/`.
  AWS: `run-0054` from Docker, **8 of 8 screenshots** in 38 s, same verdicts; same size
  (1440×932), stamp, fonts and masking as the Mac's (`run-0055`). GitHub: `run-0052`,
  1 of 7, but the Mac gets the same 404s: the GitHub account that signed in is not a
  member of `compliancelens-lab-sjsu`, so its settings pages are hidden (not a Docker
  problem; an organization owner must invite it). Evidence of both runs verifies.
  Found, not Docker-specific (to fix separately):
  1. **Masking leak:** in the Mac's `run-0055/AWS-01.png` the AWS account menu was open;
     the mask covers only its button, and the ID pattern `[0-9]{12}` misses the menu's
     dashed form (`1234-5678-9012`), so the account ID, account name and IAM user show.
  2. GH-05's screenshot taken by a non-member shows "We couldn't find any matching
     members", which looks like a PASS picture (the verdict comes from the API).
  Item 1 is fixed separately (PR #49).
- **Stage 5 🟡 prepared (Nov 26); the live run needs the account admin:**
  `docker-compose.server.yml` (no `~/.aws`, host networking so the containers reach the
  EC2 role's credentials, dashboard on the server's 127.0.0.1 only, reached by Session
  Manager port forwarding); `docs/aws-server.md` (the admin's console steps: role with
  SecurityAudit + AmazonSSMManagedInstanceCore, `t4g.small` Ubuntu Arm server with no
  inbound port, an inline policy letting one IAM user open sessions on that server only;
  then the commands to install, configure, run and clean up). The dashboard's AWS check
  now recognises a server role ("this server's EC2 IAM role (no sign-in needed)")
  instead of warning "no AWS_PROFILE". Tested locally: the container with no `~/.aws` and
  no profile, given credentials only through the environment, gives the same AWS
  verdicts (`run-0057`). Found: an **empty** `AWS_PROFILE` breaks boto3, so the server's
  `.env` must leave it out. 1,580 tests, 100%.

- **Stage 6 🟡 built (Nov 26); the live run needs an account admin:** `deploy/aws/`
  (`compliancelens-server.yaml`, `server-setup.sh`, `README.md`). Everything typed into the
  stack's form goes into one Secrets Manager secret; the server's start-up script holds
  only checked values (repository, branch, the secret's ARN, region), so no value can be
  run as a command. The server: Ubuntu 24.04 Arm `t4g.small`, encrypted disk, IMDSv2,
  no inbound rule; its role is SecurityAudit + Session Manager + reading its own secret.
  First boot: Docker, clone, build, settings and `.env` from the secret, dashboard on
  127.0.0.1, daily audit at 06:00 UTC. Tested offline: `cfn-lint` and `shellcheck` clean;
  the script run in a fresh Ubuntu 24.04 container on awkward values (quotes, `$( )`,
  backticks); the tool reads the settings it writes; `tests/test_deploy_aws.py` (9 tests).
  Found and fixed: Compose expands `$NAME` inside `.env` values, which changed a test
  password; `.env` values are now quoted with `$$`. 1,589 tests, 100%.

**Risks to watch**

- SQLite on a Docker Desktop folder mount: works one audit at a time (stage 2); the lock
  doesn't cross between Mac and container, so never audit from both at once.
- `~/.aws` is mounted writable so the `aws login` session can refresh; on a server
  (stage 5) the IAM role replaces it.
- Linux fonts change how screenshots and the PDF look (stages 1, 4).
- Saved AWS console logins last ~12 hours (stage 4): log in just before the test.
- AWS cost (stage 5): a small instance for a few hours costs cents; terminate it after.

- **Stage 6 completed in code (Dec 12):** the stack now waits for the setup (a wait
  condition: `CREATE_COMPLETE` only once the dashboard answers; a failed setup fails the
  stack with the line that broke); optional employee list from one S3 object, read again
  before each daily audit (the last manual step, now optional); optional VPC and subnet;
  2 GB swap, log rotation; one-command changes and updates (`STEPS=... server-setup.sh`).
  Tested offline: `cfn-lint`, `shellcheck`, the steps and both signals in Ubuntu 24.04.
- **Status (Dec 12):** stages 5 and 6 were never run live. The demo server (Dec 1–11) was
  built by hand without Docker (venv, systemd, Caddy for HTTPS) and is deleted; its real
  steps are in `compliance-lens/docs/aws-live-server.md`. Stage 7 was not started.

**Not in this plan (later product work):** GitHub App instead of a token, a setup page
instead of YAML/CSV files, evidence in S3, logins from the dashboard.
