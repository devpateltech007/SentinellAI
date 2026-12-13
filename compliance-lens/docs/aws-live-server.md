# The live demo server: how it was actually built

The demo dashboard (deleted on 2026-12-11) was built by hand, not with
[`deploy/aws/`](../deploy/aws/README.md) (stage 6, CloudFormation) or
[`aws-server.md`](aws-server.md) (stage 5). It runs **without Docker**: a Python venv,
a systemd service and Caddy for HTTPS. These are the real steps, rebuilt on 2026-12-06 from
the server's user data and its Session Manager command history.

## The original server (made in the EC2 console, 2026-12-01)

| Setting | Value |
| --- | --- |
| Name, ID | `compliancelens-dashboard`, `i-01c4a66a6c6344762` |
| Type, OS | `t3.small`, Ubuntu 24.04 (amd64), us-east-1a |
| Disk | 20 GB gp3, encrypted |
| Metadata | IMDSv2 required |
| IAM role | `compliancelens-server-role`: `SecurityAudit` + `AmazonSSMManagedInstanceCore` |
| Key pair | none (admin through Session Manager only) |
| Security group | `compliancelens-dashboard-sg`: inbound 80 and 443 from anywhere, nothing else |
| Public IP | Elastic IP `100.59.236.107` (the HTTPS name is built from it) |

## Step 1: user data (first boot)

Pasted into *Advanced details → User data*. Log: `/var/log/compliancelens-setup.log`.

```bash
#!/bin/bash
set -euxo pipefail
exec > /var/log/compliancelens-setup.log 2>&1

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y git make python3-venv python3-pip \
  libpango-1.0-0 libpangoft2-1.0-0 libharfbuzz-subset0

APP_USER=ubuntu
APP_HOME=/home/$APP_USER
APP_DIR=$APP_HOME/SentinellAI/compliance-lens

sudo -u "$APP_USER" -H bash -c '
set -euxo pipefail
cd ~
git clone https://github.com/devpateltech007/SentinellAI.git
cd SentinellAI/compliance-lens
make setup PYTHON=python3
cp -n .env.example .env
chmod 600 .env
# The app uses AWS_PROFILE=compliancelens. Point that profile at the instance role (no stored keys).
mkdir -p ~/.aws
printf "[profile compliancelens]\nregion = us-east-1\ncredential_source = Ec2InstanceMetadata\n" > ~/.aws/config
chmod 600 ~/.aws/config
'

"$APP_DIR/.venv/bin/python" -m playwright install-deps chromium

cat > /etc/systemd/system/compliancelens-dashboard.service <<EOF
[Unit]
Description=ComplianceLens dashboard (localhost only)
After=network-online.target
Wants=network-online.target

[Service]
User=$APP_USER
WorkingDirectory=$APP_DIR
ExecStart=$APP_DIR/.venv/bin/python -m compliancelens.dashboard --host 127.0.0.1 --port 8000
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now compliancelens-dashboard.service
touch /var/log/compliancelens-setup.done
```

## Step 2: secrets (by hand, 2026-12-03)

In `/home/ubuntu/SentinellAI/compliance-lens/.env`, set `DASHBOARD_PASSWORD`,
`GITHUB_TOKEN`, `COMPLIANCELENS_AI_API_KEY` and `AWS_PROFILE=compliancelens`, then
`sudo systemctl restart compliancelens-dashboard`. (Some shell commands had been pasted
into `.env` by mistake. They were removed the same day.)

## Step 3: HTTPS with Caddy (Session Manager → Run Command, 2026-12-03)

```bash
apt-get update -q && apt-get install -y -q caddy
```

`/home/ubuntu/serve_public.py`: the dashboard, still on 127.0.0.1, but accepting the
public host name and Caddy's `X-Forwarded-Proto`:

```python
import os

import uvicorn
from dotenv import load_dotenv

from compliancelens import logsetup
from compliancelens.cli import PROJECT_ROOT, RULES_FILE
from compliancelens.dashboard import app, auth

load_dotenv(PROJECT_ROOT / ".env")
public_host = os.environ["PUBLIC_HOST"]
settings = auth.Settings.from_env(RULES_FILE, (*auth.LOCAL_HOSTS, public_host))
if settings.password is None:
    print(f"Warning: {auth.PASSWORD_ENV} is not set in .env: nobody can sign in.")
print(f"ComplianceLens dashboard: https://{public_host}/ (via Caddy -> 127.0.0.1:8000)")
uvicorn.run(
    app.create_app(settings),
    host="127.0.0.1",
    port=8000,
    workers=1,
    proxy_headers=True,
    forwarded_allow_ips="127.0.0.1",
    log_config=logsetup.uvicorn_config(),
)
```

`/etc/systemd/system/compliancelens-dashboard.service.d/public.conf`, which runs that
script in place of the default start command:

```ini
[Service]
ExecStart=
ExecStart=/home/ubuntu/SentinellAI/compliance-lens/.venv/bin/python /home/ubuntu/serve_public.py
Environment=PUBLIC_HOST=100-59-236-107.sslip.io
```

`/etc/caddy/Caddyfile` (Caddy gets the Let's Encrypt certificate itself):

```
100-59-236-107.sslip.io {
	encode gzip
	header Strict-Transport-Security "max-age=31536000"
	reverse_proxy 127.0.0.1:8000
}

http://100.59.236.107 {
	redir https://100-59-236-107.sslip.io{uri} permanent
}
```

Then:

```bash
caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
systemctl daemon-reload
systemctl restart compliancelens-dashboard
systemctl enable caddy && systemctl restart caddy
```

## Current state (2026-12-11): all deleted

The server ran again from 2026-12-07 to 2026-12-11 (`i-05a6a46a3824a8d1a`, Elastic IP
`54.173.220.30`) for the demo. On 2026-12-11 the server, its disk, the Elastic IP and the
image `compliancelens-dashboard-2026-12-06` (with its snapshot) were all deleted. Nothing
of this server is left in AWS. To run it again, rebuild it from the steps above.

## The other server

`compliancelens-server` (`i-0fc39fbdc64d1ad00`, `t4g.small`, 2026-11-28) had no user
data, no IAM role, no key pair, no Session Manager history and an unencrypted disk. It
was not part of the demo. Deleted on 2026-12-06 without saving an image.
