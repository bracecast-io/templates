# Bracecast templates

Starter templates for [Bracecast](https://bracecast.io), which turns Dynamics 365 and Dataverse records into PDFs (Typst), HTML emails (Liquid and MJML), text and prompts (Liquid) and record cards. Each starter is a template package: its body, its Visual-mode layout, the query that fetches its data, a sample of that data and a picture of the result.

Open any of them in the [playground](https://bracecast.io/playground/visual) with its sample data, no Dynamics 365 needed. The [docs](https://bracecast.io/docs) cover the template languages and the editor.

## Starters

| Starter | Output | Bound to | What it is | |
|---|---|---|---|---|
| [Standard invoice](starters/invoice/standard) | PDF | invoice | Invoice with customer address, product lines, tax, totals and a payment-reference barcode. Headings switch to French when the template's locale is French; it ships fixed to en-US. | [Try it](https://bracecast.io/templates/invoice-standard) |
| [Contact address labels](starters/mailing-labels/contact-address) | PDF | contact | A mailing label for each selected contact: name and postal address on an Avery 5160 sheet (30 per US Letter page). | [Try it](https://bracecast.io/templates/contact-address) |
| [Brand button](starters/notification-email/brand-button) | Email | none (JSON in) | Snippet for a call to action: a button in your brand colour with the label and link the email passes it. | [Docs](https://bracecast.io/docs/templates/layouts-and-snippets) |
| [Brand footer](starters/notification-email/brand-footer) | Email | none (JSON in) | Snippet for the foot of your emails: your company name and address as small grey text. | [Docs](https://bracecast.io/docs/templates/layouts-and-snippets) |
| [Brand layout](starters/notification-email/brand-layout) | Email | none (JSON in) | Layout for your emails: your company name as a header, each email’s content, and your company footer (the Brand footer snippet). | [Docs](https://bracecast.io/docs/templates/layouts-and-snippets) |
| [Case received](starters/notification-email/case-received) | Email | incident | Email acknowledging a new support case: the case number to quote, its title and priority, who has it and what the customer told you, in English or French. | [Try it](https://bracecast.io/templates/case-received) |
| [Case resolved](starters/notification-email/case-resolved) | Email | incident | Email telling a customer their support case is resolved: how it was closed, when it was opened and resolved and who handled it, with a way to reopen it, in English or French. | [Try it](https://bracecast.io/templates/case-resolved) |
| [Case status update](starters/notification-email/case-updated) | Email | incident | Email telling a customer where their support case stands: its status, priority, when it last changed and who has it, in English or French. | [Try it](https://bracecast.io/templates/case-updated) |
| [Invoice sent](starters/notification-email/invoice-sent) | Email | invoice | Email telling a customer their invoice is ready: the lines, the total and the due date, in English or French. Attach the invoice PDF when you create the email. | [Try it](https://bracecast.io/templates/invoice-sent) |
| [Order confirmation](starters/notification-email/order-confirmation) | Email | salesorder | Email confirming a customer's order: a summary of the total and the requested delivery date, the lines, discount, freight and total, and who to write to with questions, in English or French. Attach the order PDF when you create the email. | [Try it](https://bracecast.io/templates/order-confirmation) |
| [Quote sent](starters/notification-email/quote-sent) | Email | quote | Email sending a customer their quote: a summary of the total and the date it is valid until, the lines, discount, freight and total, and an Accept this quote button that writes to the owner, in English or French. Attach the quote PDF when you create the email. | [Try it](https://bracecast.io/templates/quote-sent) |
| [Account briefing context](starters/prompt-context/account-briefing) | Text | account | An account as context for an AI assistant preparing a meeting: the account’s facts, its contacts and its open tasks, each fenced. About 600 tokens for a typical account. | [Try it](https://bracecast.io/templates/account-briefing) |
| [Case summary context](starters/prompt-context/case-summary) | Text | incident | A support case as context for an AI assistant: instructions and the case’s facts as a cached start, then the email conversation, newest kept within its budget. About 1,000 tokens for a typical case. | [Try it](https://bracecast.io/templates/case-summary) |
| [Standard quote](starters/quote/standard) | PDF | quote | Quote with customer address, product lines, discounts, tax, totals, terms and a signature line. Headings switch to French when the template's locale is French; it ships fixed to en-US. | [Try it](https://bracecast.io/templates/quote-standard) |
| [Account card](starters/record-card/account-card) | Record card | account | A card beside the account: its key facts, primary contact and owner, open tasks and contacts, each linked to its record. Shown in the Bracecast card control on the account form or in a side pane. | [Try it](https://bracecast.io/templates/account-card) |
| [Account summary](starters/statement/account-summary) | PDF | account | One account on a page or two: profile, primary contact, contacts and open tasks. Headings switch to French when the template's locale is French; it ships fixed to en-US. | [Try it](https://bracecast.io/templates/account-summary) |
| [Contact list](starters/statement/contact-list) | PDF | contact | All selected contacts in one list: name, job title, email, phone and city. A record-set template: the selection renders once as data.records. | [Try it](https://bracecast.io/templates/contact-list) |
| [Standard order](starters/work-order/order-standard) | PDF | salesorder | Sales order confirmation with customer address, product lines, discounts, tax, totals and the requested delivery date. Headings switch to French when the template's locale is French; it ships fixed to en-US. | [Try it](https://bracecast.io/templates/order-standard) |

## Also here

- [customer-templates](customer-templates): a templates repository to copy, with GitHub Actions and Azure DevOps pipelines that check templates and deploy them from test to production with the `bracecast` CLI.
- [benchmarks](benchmarks): the methods, scripts, flows and results behind [bracecast.io/benchmarks](https://bracecast.io/benchmarks), so the runs can be repeated.
- [copilot-agent](copilot-agent): a Copilot Studio agent that briefs you on an account from a text template, saves a PDF summary to the account and drafts a quote email with the quote PDF attached, all through Bracecast.
- [label-stocks](label-stocks): the label sheets the mailing-label starters print on.

## Using a starter

In Dynamics 365, the Bracecast app’s template editor offers every starter: pick one and choose **Import as first draft** ([Your first template](https://bracecast.io/docs/install/first-template)). From a pipeline, the [`bracecast` CLI](https://www.nuget.org/packages/bracecast) imports a package folder: `bracecast import`.

This repository is published from Bracecast’s own, where the starters are tested. Issues are welcome; changes are made there.

## Licence

MIT. See [LICENSE](LICENSE).
