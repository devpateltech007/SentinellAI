#!/usr/bin/env bash
# First-boot setup of ComplianceLens on an EC2 server (Docker plan, stage 6).
#
# The CloudFormation template (compliancelens-server.yaml) clones the repository and runs
# this script as root. Everything the person typed into the stack's form (company,
# GitHub organization, tokens, AI key, dashboard password) is read from ONE Secrets
# Manager secret, never pasted into shell code, so no value can break or inject a command.
#
# Environment:
#   APP_DIR      the compliance-lens folder           (default /opt/compliancelens/compliance-lens)
#   SECRET_ID    the secret's ARN or name             (the template sets it)
#   SECRET_FILE  read the secret's JSON from this file instead (tests)
#   SOURCE_REF   branch or tag to update to           (step update; default: the current branch)
#   STEPS        which steps to run, in order         (default: the first-boot steps)
#
# First boot: packages build config secrets employees start health schedule
# (the image must exist before the secret can be read through it).
# Later, by hand (see deploy/aws/README.md):
#   new settings         STEPS="config secrets employees start health"
#   newer ComplianceLens STEPS="update build start health"
# Logs: /var/log/compliancelens-setup.log (first boot), /var/log/compliancelens-audit.log.

set -euo pipefail

SETTINGS_FILE=/etc/default/compliancelens # written by the schedule step: where the secret is
# Run again by hand later: find the secret and the folder the first boot saved.
if [ -z "${SECRET_ID:-}${SECRET_FILE:-}" ] && [ -f "$SETTINGS_FILE" ]; then
    set -a
    # shellcheck disable=SC1090
    . "$SETTINGS_FILE"
    set +a
fi

APP_DIR="${APP_DIR:-/opt/compliancelens/compliance-lens}"
STEPS="${STEPS:-packages build config secrets employees start health schedule}"
COMPOSE=(docker compose -f docker-compose.server.yml)
APP_UID=1000 # the image's `app` user, who writes evidence, reports, logs and the database

say() { printf '[compliancelens-setup] %s\n' "$*"; }

# The secret's JSON (one object of strings) on stdout.
read_secret() {
    if [ -n "${SECRET_FILE:-}" ]; then
        cat "$SECRET_FILE"
        return
    fi
    : "${SECRET_ID:?SECRET_ID is not set}"
    # The image has boto3 and reaches the server's IAM role on the host network.
    "${COMPOSE[@]}" run --rm -T -e SECRET_ID --entrypoint python audit -c \
        'import boto3, os; print(boto3.client("secretsmanager").get_secret_value(SecretId=os.environ["SECRET_ID"])["SecretString"])'
}

# One field of the secret on stdout ("" when it is missing).
secret_field() {
    read_secret | python3 -c 'import json, sys; print(json.load(sys.stdin).get(sys.argv[1]) or "")' "$1"
}

step_packages() {
    say "installing Docker, Compose and make"
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -q
    apt-get install -y -q docker.io docker-compose-v2 make python3 git curl
    systemctl enable --now docker

    # A t4g.small has 2 GB of memory: building the image and running Chromium can need more.
    if [ -z "$(swapon --show --noheadings)" ]; then
        say "adding 2 GB of swap"
        fallocate -l 2G /swapfile
        chmod 600 /swapfile
        mkswap /swapfile >/dev/null
        swapon /swapfile
        grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >>/etc/fstab
    fi

    cat >/etc/logrotate.d/compliancelens <<'EOF'
/var/log/compliancelens-audit.log {
    weekly
    rotate 8
    compress
    missingok
    notifempty
}
EOF
}

step_update() {
    local ref="${SOURCE_REF:-$(git rev-parse --abbrev-ref HEAD)}"
    if [ "$ref" = "HEAD" ]; then
        say "installed from a tag: set SOURCE_REF to the branch or tag to update to"
        exit 2
    fi
    say "updating ComplianceLens to the latest $ref"
    # The clone is shallow; settings, .env, data and evidence are not tracked, so a hard
    # reset to the fetched commit keeps them.
    git fetch --depth 1 origin "$ref"
    git reset --hard FETCH_HEAD
}

step_config() {
    say "writing config/settings.yaml from the stack's settings"
    read_secret | python3 -c '
import json, sys

s = json.load(sys.stdin)
q = json.dumps  # a JSON string is a valid YAML string, quotes and all

def users(text):
    return "[" + ", ".join(q(u.strip()) for u in text.split(",") if u.strip()) + "]"

lines = [
    "# Written by deploy/aws/server-setup.sh from the CloudFormation stack (no secrets here).",
    "company: " + q(s["company"]),
    "github:",
    "  org: " + q(s["github_org"]),
    "  repo: " + q(s["github_repo"]),
    "  branch: " + q(s.get("github_branch") or "main"),
    "aws:",
    "  region: " + q(s["aws_region"]),
]
if s.get("screenshot_bucket"):
    lines.append("  screenshot_bucket: " + q(s["screenshot_bucket"]))
lines += [
    "hr:",
    "  employees_file: data/employees.csv",
    "  allow_aws: " + users(s.get("allow_aws", "")),
    "  allow_github: []",
]
open("config/settings.yaml", "w").write("\n".join(lines) + "\n")
'
}

step_build() {
    say "building the Docker image"
    GIT_COMMIT="$(git rev-parse HEAD 2>/dev/null || true)" "${COMPOSE[@]}" build
}

step_secrets() {
    say "writing .env from the secret (values never printed)"
    # shellcheck disable=SC2016  # the $ signs below are Python text, meant literally
    (umask 077 && read_secret | python3 -c '
import json, secrets, sys

s = json.load(sys.stdin)
env = {
    "GITHUB_TOKEN": s.get("github_token", ""),
    "COMPLIANCELENS_AI_MODEL": s.get("ai_model", ""),
    "COMPLIANCELENS_AI_API_KEY": s.get("ai_api_key", ""),
    "DASHBOARD_PASSWORD": s.get("dashboard_password", ""),
    # Keeps dashboard sign-ins valid across restarts; made here, never leaves the server.
    "DASHBOARD_SESSION_SECRET": secrets.token_urlsafe(32),
}
for name, value in env.items():
    if "\n" in value or "\r" in value:
        sys.exit(f"{name} contains a line break")


def quoted(value):
    # Compose reads .env with variable expansion: "$HOME" in a password would be replaced.
    # Inside double quotes, $$ is a literal $, and \\ and \" are a backslash and a quote.
    escaped = value.replace("\\", "\\\\").replace("\"", "\\\"").replace("$", "$$")
    return "\"" + escaped + "\""


# No AWS_PROFILE: the server reads AWS with its IAM role (an empty one breaks boto3).
sys.stdout.write("".join(f"{k}={quoted(v)}\n" for k, v in env.items() if v))
' >.env.new && mv .env.new .env)
}

step_employees() {
    local source
    source="$(secret_field employees_file)"
    if [ -z "$source" ]; then
        say "no employee list in the stack's settings: put data/employees.csv here by hand (HR-01 is NEEDS REVIEW until then)"
        return
    fi
    if ! [[ "$source" =~ ^s3://[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]/.+\.csv$ ]]; then
        say "the employee list must be an s3://bucket/key.csv address"
        exit 2
    fi
    say "copying the employee list from S3"
    mkdir -p data
    # Through the image's boto3 and the server's role (allowed to read this one object).
    "${COMPOSE[@]}" run --rm -T -e EMPLOYEES_SOURCE="$source" --entrypoint python audit -c '
import os, sys, boto3
bucket, key = os.environ["EMPLOYEES_SOURCE"][len("s3://"):].split("/", 1)
body = boto3.client("s3").get_object(Bucket=bucket, Key=key)["Body"].read()
if not body.strip():
    sys.exit("the employee list in S3 is empty")
open("/app/data/employees.csv.new", "wb").write(body)
'
    mv data/employees.csv.new data/employees.csv
    chown "$APP_UID:$APP_UID" data/employees.csv
}

step_start() {
    say "starting the dashboard (on this server's 127.0.0.1:8000 only)"
    mkdir -p evidence reports logs sessions data
    chown -R "$APP_UID:$APP_UID" .
    "${COMPOSE[@]}" up -d --force-recreate dashboard
}

step_health() {
    say "waiting for the dashboard to answer"
    local i
    for i in $(seq 1 60); do
        if curl -fsS -o /dev/null http://127.0.0.1:8000/login; then
            say "the dashboard is up"
            return
        fi
        sleep 2
    done
    say "the dashboard did not answer within 2 minutes: docker compose -f docker-compose.server.yml logs dashboard"
    exit 1
}

step_schedule() {
    say "scheduling a daily audit at 06:00 (EC2 clocks are UTC; API checks, no screenshots)"
    # Not secret: where the settings live. The daily job reads the employee list again first.
    cat >"$SETTINGS_FILE" <<EOF
APP_DIR=$APP_DIR
SECRET_ID=${SECRET_ID:-}
AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-us-east-1}
EOF
    chmod 644 "$SETTINGS_FILE"
    cat >/etc/cron.d/compliancelens <<EOF
# ComplianceLens: daily audit (written by deploy/aws/server-setup.sh)
0 6 * * * root cd $APP_DIR && { STEPS=employees bash deploy/aws/server-setup.sh; AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-us-east-1} docker compose -f docker-compose.server.yml run --rm audit run --no-screenshots; } >>/var/log/compliancelens-audit.log 2>&1
EOF
    chmod 644 /etc/cron.d/compliancelens
}

cd "$APP_DIR"
# Compose needs .env to exist; the secrets step fills it. Only root can read it.
if [ ! -f .env ]; then
    (umask 077 && : >.env)
fi
for step in $STEPS; do
    case "$step" in
    packages | update | build | config | secrets | employees | start | health | schedule) "step_$step" ;;
    *)
        say "unknown step: $step"
        exit 2
        ;;
    esac
done
say "done: $STEPS"
