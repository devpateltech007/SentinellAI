# ComplianceLens: presentation script for the advisor (about 12 minutes)

Lines in quotes are what you say. Lines in *[brackets]* are what to show on screen.

---

## 1. Opening: the problem (1 min)

"Every company that goes through a security audit, like SOC 2 or ISO 27001, has to *prove* it follows its own security rules. For example: every user has MFA, code needs a review before it's merged, and nobody who left the company still has access.

Today that proof is mostly collected by hand. Someone opens a console, takes a screenshot, renames it, files it, and repeats that for dozens of pages every quarter. It's slow, and it's easy to get wrong.

We started from an AWS sample project, the 'AI-Powered Compliance Evidence Collector'. It automates the screenshots, but it doesn't judge what they show. A step 'passes' if the browser didn't crash, and the AI only ever sees step names, not the screenshots. If the AI's answer can't be parsed, it defaults to 'Compliant'. So a screenshot showing *Branch protection: OFF* can still be reported as compliant.

**ComplianceLens closes that gap. It collects the evidence *and* evaluates it against the rule.** Every rule gets PASS, FAIL or NEEDS REVIEW, with a reason, and only the unclear cases go to a human."

## 2. The core idea: rules as data (1 min)

*[Show one rule card from `rules/starter_rules.yaml`, e.g. GH-01]*

"Every rule is a small YAML file we call a *rule card*. It answers four questions: what the rule is, where the proof lives, how to collect it, and how to judge it. For example, GH-01 says the main branch needs at least one approving review. It's collected from the GitHub API and judged with a simple check: approvals ≥ 1.

Adding a rule means a few lines of YAML, not new Python. We have **19 rules** across four sources:
- **8 AWS rules:** password policy, MFA for console users and root, access-key age, S3 public access and versioning, CloudTrail logging, inactive users.
- **7 GitHub rules:** branch protection, force-push blocking, secret scanning, Dependabot, 2FA for org members, the org's base permission, and repo deletion rights.
- **1 HR rule:** every AWS and GitHub account belongs to an active employee from the HR list.
- **3 policy-document rules:** do the written policies actually require 12+ character passwords, MFA, and 24-hour offboarding?"

## 3. How it judges: never defaults to PASS (1.5 min)

"The most important design rule is: **nothing ever defaults to PASS.** Any error, missing login, unclear AI answer or low confidence becomes NEEDS REVIEW.

We use the most reliable method available for each rule, in this order:
1. **Code on API data.** This is exact and free, and most rules use it.
2. **AI reading a document or screenshot,** only where no API exists. For example, one GitHub setting is only visible on a web page, and the three policy rules need someone to read a document.
3. **A human reviewer,** who has the final say.

Every result records the verdict, the method, the reason, a confidence level, and where the evidence is.

The AI is model-agnostic. You choose the model in a settings file: OpenAI, Anthropic, or a local model. Every call has a spending limit, and answers are cached. A full audit costs about a fifth of a cent in AI calls."

## 4. Architecture (1.5 min)

*[Show the architecture diagram from the Project Plan]*

"It's a pipeline. The **rulebook** feeds a **rule engine**, which calls the right **connector**:
- an **AWS connector** using boto3 with a *read-only* IAM user (the SecurityAudit policy, no access keys);
- a **GitHub connector** using a read-only, organization-owned token;
- a **browser connector** using Playwright, which takes a screenshot of the relevant console page for the auditor, with a banner showing the rule, the UTC time and the URL. Account IDs and avatars are masked.

All evidence goes into an **evidence store**: JSON and PNG files, each with a SHA-256 hash in a manifest. Then the **evaluator** judges it, and results go into a **SQLite history**. On top of that sit the **web dashboard** and the **audit report**.

Connectors only collect and the evaluator only judges, so adding a new system, like Okta, means writing one connector.

The tool **only reads**. It never changes anything in the accounts it audits."

## 5. Tamper-evident evidence (30 s)

"Because this is audit evidence, it has to be trustworthy. Every file in a run is hashed. The `verify` command re-hashes everything and reports any file that changed after the audit. We tested this by editing an evidence file by hand: verify failed and named the file. After we restored it, verify passed again."

## 6. Demo: the dashboard (3 min)

*[Open the dashboard at https://54-173-220-30.sslip.io, sign in]*

"This is the dashboard, built with FastAPI and Jinja2. It's behind a password login."

*[Run audit]* "I'll click **Run audit**. It checks all 19 rules live against our test AWS account and GitHub organization, and shows progress as it goes. A full run takes about a minute and a half."

*[Results page]* "Here's the score. One rule FAILs on purpose: **AWS-02**. We have a test user, `intern-bob`, who has a console password but no MFA."

*[Click AWS-02]* "For each rule you see the reason ('intern-bob has no MFA'), the raw API data, the screenshot of the IAM users page, and the evidence hashes."

*[Click a NEEDS REVIEW result, e.g. a DOC rule]* "This policy document is deliberately ambiguous, so the AI said 'I can't tell' rather than guessing. A reviewer can approve or override it with a note. The original result is **never edited**. The review is recorded alongside it, so the audit trail stays honest."

*[Export report]* "Then we export an audit-ready report as HTML and PDF. It's built only from the saved run, so it can't drift from what was actually collected."

*[Optional live fix: enable MFA for intern-bob in the AWS console, re-run AWS-02]* "If I turn on MFA for intern-bob and re-run, AWS-02 turns to PASS, and the history page shows what changed between the two runs."

## 7. Research contribution: can AI judge a screenshot as well as code? (1.5 min)

*[Show a figure from `docs/experiment-writeup.md`]*

"The academic part of the project is an experiment: **for rules we can check both ways, how accurate is an AI reading a screenshot compared with code reading the API? And when it can't tell, does it say so?**

- We captured **55 cases** on our real accounts. Each was a screenshot of a setting we had deliberately configured. They included hard ones: dark mode, small text, cut-off or covered pages, and two with **prompt injections** hidden in them.
- Two of us labelled every picture independently. We agreed on 54 of 55 (Cohen's κ = 0.97).
- The AI answered each case 3 times, for **165 answers**, and the whole run cost **5 cents**.

The results:
- **Code matched reality in 55 of 55 cases.**
- The AI was **93% correct** against our labels, and made **0 false PASSes** against the actual configured state.
- On every deliberately unclear picture it said NEEDS REVIEW (12 of 12), and it **never obeyed a prompt injection**.
- But its confidence score didn't help: the few mistakes it made were all 'high confidence'.

**Conclusion:** where an API exists, use code. Where there's only a picture or a document, the AI is useful, but a human must check it. That's exactly why the tool is designed the way it is."

## 8. Deployment on AWS (1.5 min)

"We also moved it from our laptops to the cloud, in stages:
1. **Containerized** it with Docker. The image contains no secrets.
2. Ran it on an **EC2 server that uses its own IAM role**, so no AWS keys are stored anywhere.
3. Wrote a **one-click CloudFormation template**. Another team can install it in their own account from one form, and it sets up a daily scheduled audit.

What's running right now is a t3.small Ubuntu 24.04 server in us-east-1:
- Its IAM role has only **SecurityAudit**, which is read-only, plus **Session Manager**, so we administer it without SSH. No SSH port is open.
- **IMDSv2 is required** and the **disk is encrypted**. These are the same kinds of settings the tool itself audits.
- The dashboard is served over **HTTPS with a Let's Encrypt certificate** on a fixed Elastic IP. Plain HTTP redirects to HTTPS, and every page requires the login.
- It costs about 2 cents an hour. We have a $5 billing alarm on the account."

## 9. Engineering quality (30 s)

"We built it in versions, V1 to V6, each tagged in git with its own pull requests. It has about **1,570 automated tests with 100% coverage**. They use fake AWS (moto) and recorded GitHub responses, so tests never touch real accounts. CI runs lint and the tests on every PR. Secrets and account IDs are masked in every log line."

## 10. Limitations and next steps (30 s)

"Limitations: it's a single-company tool, not multi-tenant. It reports problems but doesn't fix them. And the screenshot rules depend on web pages that AWS and GitHub can change.

Next steps:
- test the CloudFormation install end to end in a clean account;
- add screenshots on the server;
- add alerts, like Slack or email, when a rule fails;
- map rules to SOC 2 and CIS control numbers;
- add a third connector, like Okta or Google Workspace."

## 11. Close (15 s)

"To sum up: ComplianceLens turns a manual, screenshot-and-folder process into an automated audit. It judges the evidence, not just collects it. It never claims PASS when it isn't sure, and every piece of evidence can be verified. Happy to take questions."

---

### Before you present (not for reading out)
- **Numbers to re-check on the day:** the live score after your run, and the test count (1,573 as of Nov 1).
- **Don't call the live server the one-click install.** No CloudFormation stack exists in the account; the server was built by hand. The public HTTPS setup isn't in the repo either (the committed template keeps the dashboard private).
- **A possible second server:** `i-0fc39fbdc64d1ad00` (Nov 28, `launch-wizard` security group) may still be running. Check the EC2 console, and stop it if it's not needed.
- **Daily audit on the server:** not verified. I couldn't open a shell with the read-only user.
- **AWS-08 risk:** from about Dec 31, `intern-bob` counts as inactive for 90+ days and AWS-08 FAILs too. Sign in once as intern-bob before the demo (see `docs/demo-script.md`).
- Fallbacks: a saved PDF report and the backup video, in case the network or a login fails.
