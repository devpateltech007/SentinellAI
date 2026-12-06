# Report figures (final project report)

The 21 figures the report cites, as PNG files ready for Google Docs (Insert > Image >
Upload). Set each to the full text width and put its caption **below** it, in the same
style as the tables: `Figure 2.1: ...`.

## List of Figures

| Figure | Caption (paste below the image) | Section | File | Source |
|---|---|---|---|---|
| 1.1 | UML use case diagram: what the auditor and the administrator do with ComplianceLens, and the outside systems involved | 1.1.2 | `fig-1-1-use-cases.png` | Lucid |
| 2.1 | The ComplianceLens audit pipeline, with the running example AWS-02 at each step | 2.1.2 | `fig-2-1-pipeline.png` | Lucid |
| 2.2 | The system architecture: client, middle and data tiers, and the outside systems | 2.2 | `fig-2-2-architecture.png` | Lucid |
| 2.3 | How the evaluator decides a verdict: code first, then AI, then a person | 2.2.3 | `fig-2-3-evaluator.png` | Lucid (was Figure 2.2) |
| 4.1 | The dashboard's Results page for one run, one row per rule | 4.1.2 | `fig-4-1-dashboard-results.png` | dashboard, made-up audit |
| 4.2 | The Review queue, listing the results still marked NEEDS REVIEW | 4.1.2 | `fig-4-2-review-queue.png` | dashboard, made-up audit |
| 4.3 | The cover of an audit report (sample audit of the fictional company Example Labs) | 4.1.3 | `fig-4-3-report-cover.png` | `docs/sample-report.html` |
| 4.4 | The rule card for AWS-02 and what each part of it describes | 4.2.1 | `fig-4-4-rule-card.png` | drawn from `rules/starter_rules.yaml` |
| 4.5 | A screenshot saved as evidence for AWS-02 in run-0042, with the ComplianceLens banner and the account menu masked | 4.2.2 | `fig-4-5-screenshot-banner.png` | real evidence, run-0042 |
| 4.6 | The database schema: five tables and the links between them | 4.3.1 | `fig-4-6-schema.png` | Lucid ERD, from `storage/db.py` |
| 4.7 | The layout of a run's evidence folder | 4.3.2 | `fig-4-7-evidence-folder.png` | Lucid, from run-0042 |
| 5.1 | The Rule detail page for AWS-02: verdict, review form, and evidence with its hashes | 5.1.1 | `fig-5-1-rule-detail.png` | dashboard, made-up audit |
| 5.2 | The steps of an audit run, and what happens when a step fails | 5.2.1 | `fig-5-2-runner.png` | Lucid, from `runner.py` |
| 5.3 | UML class diagram of the middle tier: the runner, the AI evaluator and the classes they use | 5.2.1 | `fig-5-3-classes.png` | Lucid, from `runner.py`, `evaluator/` |
| 5.4 | UML sequence diagram of one audit run, from the command to the saved manifest | 5.2.3 | `fig-5-4-sequence.png` | Lucid, from `runner.py` |
| 5.5 | UML state machine diagrams: (a) an audit run, (b) a result's verdict under review | 5.3.1 | `fig-5-5-states.png` | Lucid, from `queries.py`, `review.py` |
| 7.1 | AI accuracy by rule, compared with the final labels (165 answers; lines are 95% intervals) | 7.2.4 | `fig-7-1-accuracy-by-rule.png` | experiment chart |
| 7.2 | The AWS-02 picture behind the six false PASS answers: the rule's wording, the set-up state and the AI give PASS, while both labellers gave FAIL | 7.2.4 | `fig-7-2-aws02-disagreement.png` | experiment picture, annotated |
| 7.3 | False PASS and false FAIL rates against the labels and against the set-up state (lines are 95% intervals) | 7.2.4 | `fig-7-3-false-pass-fail.png` | experiment chart |
| 7.4 | The AI's answers by kind of picture, compared with the final labels | 7.2.4 | `fig-7-4-review-by-kind.png` | experiment chart |
| 8.1 | UML deployment diagram: everything runs on the auditor's computer and talks to three cloud services over HTTPS | 8.1.1 | `fig-8-1-deployment.png` | Lucid |

**Renumbered:** the evaluator figure is now **Figure 2.3** (it was 2.2), because the
architecture diagram comes before it in section 2.2. Update "Figure 2.2" to "Figure 2.3"
in the text of 2.2.3. All other new figures go after the existing ones in their chapter,
so no other number changes.

"Made-up audit" means the fictional Example Labs run used by the project's tests and
sample report, so those pictures show no real account data. Figure 4.5 is a real evidence
file from the team's lab account: the account menu and every 12-digit account number are
already masked, and the user names (`compliancelens-audit`, `intern-bob`) are the test
users the report already names.

## The Lucid diagrams

Every drawn diagram except 4.4, 4.5 and 7.2 is a Lucidchart document. Their PNGs here
were exported from Lucid at about 2000 px wide, so they stay sharp at full page width. To
change one, edit it in Lucid and export the page again as PNG over the file here.

| Figure | Lucid document |
|---|---|
| 1.1, 2.2, 5.3, 5.5, 8.1 | [ComplianceLens architecture and UML diagrams](https://lucid.app/lucidchart/13952537-61d9-4691-9b3a-0fff0b0526c5/view), one page per figure |
| 2.1 | [Figure 2.1 - ComplianceLens audit pipeline](https://lucid.app/lucidchart/878b80c6-0aa4-4c30-a647-68beeb9d0f2d/view) |
| 2.3 | [Figure 2.2 - How the evaluator decides a verdict](https://lucid.app/lucidchart/7f08e7f9-ecad-41e8-8610-6bbe0e1198c1/view) (the Lucid title still says 2.2) |
| 4.6 | [Figure 4.6 - ComplianceLens database schema](https://lucid.app/lucidchart/b9b5da12-e0fd-41a7-bbe9-5733b5b1a716/view) (a real Lucid ERD) |
| 4.7 | [Figure 4.7 - Layout of a run's evidence folder](https://lucid.app/lucidchart/bf5deeea-9e75-4453-9c70-1d0a1662ab5b/view) |
| 5.2 | [Figure 5.2 - Steps of an audit run](https://lucid.app/lucidchart/3bcfdb2c-9ed6-468c-bc12-de0f68f89032/view) |
| 5.4 | [Figure 5.4 - Sequence of one audit run](https://lucid.app/lucidchart/7baccb94-d82f-40d9-a886-6892f81fb180/view) |

The account keeps only its three newest documents editable. Right now those are the
UML document, Figure 5.4 and a draft; every other figure above is view-only until a slot
frees up (or the account is upgraded). Their PNGs here are final. The documents in the
Lucid folder "ComplianceLens report figures" are 4.6, 4.7, 5.2, the UML document and 5.4.

Drafts to delete in Lucid: "DRAFT, delete - Figure 5.4 first try (PlantUML)" (Lucid's own
sequence tool; its text was too small to print) and the two older copies titled
"Figure 2.1 - ComplianceLens audit pipeline" (created before the final one).

What the UML diagrams simplify, so the text can say so:

- **5.3 (classes):** `prepare()` and `run()` are functions in `run_options.py`, shown on
  `RunOptions`. `runner` and `engine` are modules of functions, shown as «module».
  `_Audit` is the runner's private class for one run in progress.
- **5.4 (sequence):** one diagram covers every kind of rule. The rule engine's return is
  PASS or FAIL for code rules, and NEEDS REVIEW for document and vision rules until the AI
  check runs. "Evidence and compliance.db" is the evidence folder and the database together.
- **5.5 (states):** "interrupted" is not stored. It is how a run still marked `running`
  is shown when no audit holds the lock.

The earlier HTML versions of these five figures are kept in `src/old-html/` for
reference; `render.py` no longer draws them.

## Rebuilding the other drawn figures

Figures 4.4, 4.5 and 7.2 (annotated code and screenshots) are HTML pages in `src/`
(shared style in `src/fig.css`). To change one, edit its HTML and run, from this folder:

```bash
../compliance-lens/.venv/bin/python render.py              # all figures
../compliance-lens/.venv/bin/python render.py fig-4-4-rule-card   # one figure
```

`render.py` draws each page in Chromium (Playwright, from the ComplianceLens virtual
environment) at 3x scale, converts the experiment's SVG charts from
`compliance-lens/docs/figures/`, crops the dashboard screenshots from
`compliance-lens/docs/images/`, and clips the report cover from
`compliance-lens/docs/sample-report.html`.
