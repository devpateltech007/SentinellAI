# deploy/aws — one-click install on a server in your AWS account

**Version:** V7 (Docker plan, stage 6). The manual version of the same setup, step by
step, is [`docs/aws-server.md`](../../docs/aws-server.md). The live demo server was built
neither way: see [`docs/aws-live-server.md`](../../docs/aws-live-server.md).

| File | What it is |
| --- | --- |
| `compliancelens-server.yaml` | CloudFormation template: the whole install from one form |
| `server-setup.sh` | What the server runs on first boot (the template starts it), and later to change or update it |

## What the stack creates
- A **read-only IAM role** for the server: `SecurityAudit` (the audit) and
  `AmazonSSMManagedInstanceCore` (Session Manager), plus reading its own secret.
- One **Secrets Manager secret** with everything typed into the form. The server reads
  it; the values never appear in the server's start-up script or logs.
- A `t4g.small` **Ubuntu 24.04** server with an encrypted disk, IMDSv2 only and a
  security group with **no inbound rules**.
- Optional: a policy that lets one IAM user open the dashboard and a shell on **this
  server only**, through Session Manager.
- Optional: read access to **one S3 object**, your employee list (`EmployeesFile`).

On first boot the server installs Docker (and 2 GB of swap), clones ComplianceLens
(`SourceRef`, default `main`), builds the image, writes `config/settings.yaml` and `.env`
from the secret, copies the employee list from S3, starts the dashboard (on the server's
127.0.0.1:8000) and schedules a daily audit at 06:00 UTC (the employee list is read again
first; API checks, no screenshots on the server yet).

The stack **waits for the setup**: it says `CREATE_COMPLETE` only once the dashboard
answers (about 10–15 minutes). If the setup fails, the stack fails with the line that
broke, and rolls back unless you chose to keep the resources (then read
`/var/log/compliancelens-setup.log` through OpenShell).

## Install (someone with admin rights in the account)
Network: by default the server goes into the region's **default VPC**. If the account
has none (the EC2 launch page warns "no VPCs in this region"), create it first: VPC
console → Actions → **Create default VPC**. Or give `VpcId` and `SubnetId`: a subnet with
outbound internet (a public IP or a NAT gateway), in a zone that offers `t4g` servers.

Employee list (optional): upload your `employees.csv` (the columns of
`data/employees.example.csv`) to a private S3 bucket in the account and give its address
as `EmployeesFile`, e.g. `s3://example-hr/compliancelens/employees.csv`.

Console: CloudFormation → **Create stack** → *Upload a template file* →
`compliancelens-server.yaml` → fill in the form → tick the two acknowledgements (it
creates IAM resources and uses a transform) → **Submit**.

Or the AWS CLI:
```bash
aws cloudformation deploy --region us-east-1 --stack-name compliancelens --template-file deploy/aws/compliancelens-server.yaml --capabilities CAPABILITY_IAM CAPABILITY_AUTO_EXPAND --parameter-overrides Company="Example Labs" GitHubOrg=example-org GitHubRepo=example-repo GitHubToken=... AiApiKey=... DashboardPassword=... SessionUser=your-iam-user EmployeesFile=s3://example-hr/compliancelens/employees.csv
```

The GitHub token is the same read-only, organization-owned token the main README
describes (step 10).

## Use it
The stack's **Outputs** give the commands (they need the Session Manager plugin:
`brew install --cask session-manager-plugin`):
- **OpenDashboard**: run it on your computer, then open http://127.0.0.1:8001 and sign
  in with the dashboard password.
- **OpenShell**: a shell on the server. The setup log is
  `/var/log/compliancelens-setup.log`, the daily audits' log
  `/var/log/compliancelens-audit.log`.

Still done by hand after the install: your own policy documents (`policies/private/`
on the server), and the employee list if you left `EmployeesFile` empty
(`data/employees.csv`; until then HR-01 is NEEDS REVIEW).

## Change, update or remove it
Each change is one command in OpenShell, after `cd /opt/compliancelens/compliance-lens`:
- **New values** (password, token, AI key, organization...): edit the secret (Outputs →
  SettingsSecret), then
  `sudo STEPS="config secrets employees start health" bash deploy/aws/server-setup.sh`.
  All dashboard sign-ins end.
- **New employee list**: upload it to the same S3 address. The next daily audit reads it,
  or now: `sudo STEPS=employees bash deploy/aws/server-setup.sh`.
- **Newer ComplianceLens**: `sudo STEPS="update build start health" bash deploy/aws/server-setup.sh`
  (the branch it was installed from; add `SOURCE_REF=<branch or tag>` after `sudo` for
  another). Evidence, reports and the database are kept.
- **Delete the stack** to remove everything it created, the server, its evidence and its
  database included. Copy `evidence/`, `reports/` and `compliance.db` off first to keep them.

## Cost
About 2 cents an hour for the server, a little for its 20 GB disk, and $0.40 a month for
the secret, while the stack exists.

## Tested
Offline: `cfn-lint` (template) and `shellcheck` (script) pass; `tests/test_deploy_aws.py`
checks the template's safety properties (read-only role, no inbound port, secrets hidden,
the form's free text never in shell code, the S3 access limited to one object, the wait
for the setup) and runs the script's steps on awkward values (quotes, `$( )`, backticks,
`$HOME` in a password). **Not yet run in a real account.**
