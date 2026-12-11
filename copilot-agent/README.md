# A Copilot Studio agent that uses Bracecast

A Copilot Studio agent, *Bracecast account assistant*, that works with accounts and quotes in Dynamics 365 and gets every document from a Bracecast template. It never writes a document itself. It does three things:

- **Briefs you on an account.** It renders the `account-briefing` text template for the account and answers only from the text that comes back. The template is the prompt’s context: what the agent knows about the account is what the template prints.
- **Saves a PDF summary.** It renders the `account-summary` PDF template and saves it as a note on the account, then gives you the file name. A chat can’t carry the PDF itself, so it stays in Dynamics 365.
- **Drafts a quote email.** It creates an email from the `quote-sent` template with the quote PDF (`quote-standard`) attached, regarding the quote. It never sends the email and never chooses who it goes to: the draft waits in Dynamics 365 for a person to add recipients and send it, and the agent answers with a link that opens it.

Each tool is the Microsoft Dataverse connector’s *Perform an unbound action*, calling Bracecast’s `brc_Render` or `brc_CreateEmail`, and runs as the person chatting with the agent. Two more tools, *Find account* and *Find quote*, look up records by name so the others get an ID.

Full guide: https://bracecast.io/docs/copilot-studio/render-from-an-agent

## What it needs

- The Bracecast solution, with these starters imported and published under their own keys: `account-briefing`, `account-summary`, `quote-standard` and `quote-sent` (with the email layout and snippets it uses). In the Bracecast editor, pick each starter and choose **Import as first draft**, then publish it.
- For each person who chats with the agent: the **Bracecast Renderer** role, and read access to the templates and to the accounts and quotes they ask about. The agent reads only what that person can read.
- Copilot Studio in the environment, with a licence or trial for whoever builds and tests the agent, and Copilot credits for the environment: every message uses some. Without them, the test pane says the environment is out of credits.
- Dynamics 365 Sales, for the two quote tools. Without the quote table, delete `FindQuote.mcs.yml` and `DraftQuoteEmail.mcs.yml` and the quote line in the instructions in `settings.mcs.yml` before installing.
- On the machine that installs it: PowerShell 7, the [Power Platform CLI](https://learn.microsoft.com/power-platform/developer/cli/introduction) (`pac`) and the Azure CLI (`az`), both signed in as someone who may import solutions in the environment.

## Install

1. Create a Microsoft Dataverse connection in the environment, if you don’t have one (Power Apps → Connections → New connection → Microsoft Dataverse), and find its ID:
   ```
   pac connection list --environment https://contoso.crm.dynamics.com
   ```
2. Run the install script with the environment’s address and the connection ID:
   ```
   ./install.ps1 -EnvironmentUrl https://contoso.crm.dynamics.com -ConnectionId <the connection's ID>
   ```
   It packs `agent/` into a solution named `BracecastAgentSample` (publisher prefix `brcs`), imports it with the connection bound to its connection reference, then links each tool to that connection reference. A solution import doesn’t make those links for this kind of agent, and without them the agent answers with an error about missing connection references. Running the script again changes nothing it has already done.

   The instructions in `settings.mcs.yml` hold `ENVIRONMENT_HOST` where the link to an email draft goes. The script puts the environment’s host there in the copy it packs; the file itself keeps the placeholder.
3. In Copilot Studio, choose the environment, open **Bracecast account assistant** and select **Publish**. Then try it in **Preview**.

The solution is unmanaged, so you can change the agent in Copilot Studio afterwards.

## Try it

- “Brief me on Northwind Traders before my call”: it finds the account, renders the briefing and answers from it.
- “Save a PDF summary of that account”: it names the PDF it saved, such as `account-summary-v1.pdf`, as a note on the account.
- “Draft the email for quote QUO-01000-ABC123”: it gives the subject and a link that opens the draft in Dynamics 365.
- An account that doesn’t exist: it says none was found rather than guessing.

Each render leaves a row in Bracecast’s Render Log, with the person who chatted as its user.

## Point it at your own template

Each tool’s template is a fixed value in its file under `agent/capabilities/tools/`, so the agent can’t choose another one. To use your own, change `defaultValue` under `item.TemplateKey` (and `item.AttachTemplateKeys` for the email) to your template’s key, keeping both sets of quotes, and change the tool’s `description` to say what the template holds. The agent decides when to call a tool from its description. Then install again.

A text template for an agent works best when it marks text that customers typed as data: see https://bracecast.io/docs/templates/text-and-prompts.

## Files

- `agent/`: the agent as Copilot Studio’s files: `settings.mcs.yml` holds its name and instructions, `capabilities/tools/` its tools, `infrastructure/connections/` its connection reference.
- `install.ps1`: packs, imports and links it.

The files hold no environment, connection or person: the connection is chosen when you install.
