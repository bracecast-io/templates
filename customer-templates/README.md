# Bracecast templates in Git

A starting point for keeping your Bracecast templates in a Git repository and promoting them from development to test to production with your own pipeline. Copy this folder into a new repository of your own. It works with GitHub Actions (`.github/workflows/`) and Azure DevOps (`azure-pipelines.yml`).

The three templates in `templates/` use standard Dataverse tables only, so they import into any environment that has the Bracecast solution:

- `contact-address`: mailing labels for contacts, on Avery 5160 sheets.
- `contact-list`: one PDF listing the selected contacts.
- `account-briefing`: a Markdown briefing about an account, for prompts and notes.

Before the first push to `main`, replace the three samples in `templates/` with exports of your own templates (or delete them). The first push deploys whatever `templates/` holds, and import matches templates by key, so a sample would become a new version of any template with the same key in test and production.

## How it works

1. Edit a template in your **development** environment, in the Bracecast editor, and publish it there. Export takes the published version in effect, so an unpublished edit isn't exported. To carry a draft instead, add `--drafts` to the export: import uses the last version in the manifest.
2. Export it into this repository and open a pull request:
   ```
   bracecast export --env https://contoso-dev.crm.dynamics.com --out templates --template contact-list --login
   git checkout -b contact-list-phone
   git add templates && git commit -m "Contact list: add mobile phone" && git push
   ```
   The pull request shows a readable diff of the body, layout and query. The check validates every package and runs `bracecast import --dry-run` against **test**, so the job summary says exactly what would change there.
3. Merge it. The deploy pipeline imports into **test** with `--publish`. After a reviewer approves the **production** environment, it imports into production the same way.

Import matches templates, label stocks and images by key, never by ID. Importing the same content again changes nothing. Changed content becomes a new version, published with the dates in its manifest; versions already published are never modified.

Edit templates in Dataverse and export them, rather than changing the files by hand. An exported template carries a hash of its content, so a hand edit fails validation instead of being imported by mistake.

## Set up

### 1. One app registration per environment

Use **a separate app registration for each environment**, never one shared by test and production. Any pull request can change the check workflow on its own branch, so whatever identity the check signs in with is effectively available to everyone who can push a branch. That identity must have no rights in production.

1. In Microsoft Entra ID, register two applications, for example *Bracecast templates: test* and *Bracecast templates: production*.
2. Add each one as an **application user** in its own environment only (Power Platform admin center → the environment → Settings → Users + permissions → Application users), with:
   - the **Bracecast Template Author** security role;
   - a **Bracecast Publisher** row naming it, in the Bracecast app under Publishers, with the template left empty.

   Put it in the business unit that owns the templates, usually the root: the author role reads templates in its own business unit only. Templates the pipeline creates are its own. Templates that already exist need write access: assign them to the application user, or share them with it with write access. Otherwise the import blocks them with "it belongs to someone else".

   A template with publishers of its own ignores the rows for every template, so add the application user to those templates' publishers too. Without a publisher row that applies, the template is imported as a draft and the pipeline reports it as left unpublished (exit code 3).

### 2. Sign-in without a secret (recommended)

The pipeline signs in with **workload identity federation**: each app registration trusts your repository for one environment, and no secret is stored anywhere.

**GitHub:**
1. Add a federated credential to each app registration, under Certificates & secrets → Federated credentials → GitHub Actions deploying Azure resources: your organization and repository, entity type Environment, named `test` on the test app and `production` on the production app.
   - Newer repositories send GitHub’s immutable subject, with numeric IDs: `repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:test`. If sign-in fails with “No matching federated identity record found”, the error names the subject GitHub sent. Add a credential with that subject (scenario **Other issuer**, issuer `https://token.actions.githubusercontent.com`). `gh api repos/<owner>/<repo>/actions/oidc/customization/sub` shows the prefix your repository uses.
2. Create the environments `test` and `production` in the repository settings:
   - on `production`, add **required reviewers** and set **Deployment branches** to `main` only, so only reviewed deploys from main get the production identity;
   - leave `test` open to all branches, because the pull request check runs in it.
3. In each environment, set these variables:
   - `AZURE_CLIENT_ID`: that environment's app registration;
   - `AZURE_TENANT_ID`: your tenant ID;
   - `DATAVERSE_URL`: that environment's URL, for example `https://contoso-test.crm.dynamics.com`.

**Azure DevOps:**
1. Create two Azure Resource Manager service connections with workload identity federation: `bracecast-test` with the test app, and `bracecast-production` with the production app.
   - Scope each connection to a subscription or resource group, and give its app the **Reader** role there. `AzureCLI@2` selects that scope when it signs in, and fails without a role on it. Bracecast itself needs no Azure role.
   - On `bracecast-production`, add **Approvals** and a **Branch control** check allowing `refs/heads/main` only. A pull request build then can't use the production identity, even if it edits the YAML.
2. Set the pipeline variables `DATAVERSE_TEST_URL` and `DATAVERSE_PRODUCTION_URL`.
3. Create the environments `bracecast-test` and `bracecast-production`:
   - add **Approvals** on production;
   - add an **Exclusive lock** check on both, so two merges never import at the same time.
4. If the repository is in Azure Repos, add a **Build validation** branch policy on `main` that runs this pipeline. Azure Repos ignores the YAML `pr:` trigger, so the check runs only through the policy.

To use a client secret instead, store each app's secret only where its own environment can read it:
- **GitHub:** that environment's secrets.
- **Azure DevOps:** a variable group per environment. Protect the production one like its service connection: **Approvals**, a **Branch control** check allowing `refs/heads/main` only, and pipeline permissions for this pipeline only. Otherwise a pull request can edit the YAML to read it.

Then set `BRC_TENANT_ID`, `BRC_CLIENT_ID` and `BRC_CLIENT_SECRET` on the import steps, and drop `azure/login` and `BRC_AZURE_CLI`. A certificate works the same way, with `BRC_CLIENT_CERTIFICATE`.

### 3. The CLI version

Both pipelines install a pinned version of the `bracecast` .NET tool (`BRACECAST_CLI`). To upgrade it, change the version in a pull request of its own, so the dry run shows any difference first.

## Promotion, rollback and shared items

- **Dev → test → production.** Every change goes through a pull request and reaches production only after test succeeds and someone approves.
- **Rollback.** Revert the merge commit and merge the revert. The earlier content is imported as a new version and published, and the history in Dataverse is kept. Nothing is deleted.
- **Label stocks and images are shared.** Documents that are already published use them, so changing one is a deliberate step:
  1. The pull request check reports the change as a *shared change*. It passes when the pipeline's identity may apply it (see below), and fails with "Ask an administrator" otherwise.
  2. After the merge, the automatic deploy imports the other templates. It stops at the template that uses the changed item, by design, so production waits.
  3. Run the deploy workflow (or queue the Azure DevOps pipeline) by hand on `main` with *update shared* ticked. The environment approvals still apply. Start it when no other deploy is running or waiting for approval: on GitHub, a merge that arrives while it waits replaces it, and it shows as cancelled. If that happens, run it again.

  Images belong to their template, so the template's write access covers them. A **label stock** is different: the Bracecast Template Author role can't change one. Choose one way per environment:
  - give that environment's application user a role with **Write on Bracecast Label Stock** (organization level), so the pipeline applies label stock changes; or
  - have an administrator change the label stock in the environment to match the file in the pull request. The import then finds it unchanged and the template goes through, with no `update shared` run.

## Exit codes

| Code | Meaning | What the pipeline does |
|---|---|---|
| 0 | Every template imported, published or unchanged | Continues |
| 1 | A package is invalid, or an argument is wrong | Fails; nothing was imported |
| 2 | Sign-in or connection failed | Fails; check the app registration and the URL |
| 3 | A template was blocked, or left as a draft because the app user may not publish it | Fails, so production waits; the log says why |

Full guide: https://bracecast.io/docs/alm
