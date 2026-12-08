# Invoice email from Power Automate

What it takes to email a customer their invoice as a PDF from a flow, in steps, Power Platform requests and time: the out-of-the-box way and with Bracecast.

`docs/launch-marketing.md` names this benchmark for a sales order. It runs on invoices instead (decided 2026-11-22): Bracecast then shipped an invoice email and an invoice PDF (the Invoice sent and Standard invoice starters) and nothing for orders (the Order confirmation and Standard order starters came on 8 December 2026), so on invoices nothing is built for the benchmark on the Bracecast side, and the out-of-the-box flow does the same work for either table: get the record, its customer and its lines, fill a template, convert it, create the email, attach.

## The two flows

Both start when an invoice named "Bracecast benchmark …" (made by `seed-sales-trial.ps1`) has its Description changed, and both end with an email regarding the invoice, the invoice attached as a PDF. The emails are left as drafts, not sent (decided 2026-11-22: the sample accounts have no addresses, and sending is the same last step for both flows), so the figures stop before sending.

**Out of the box** (`flows/`):

1. When a row is added, modified or deleted (Dataverse): Invoices, modified, Description, filtered to the benchmark invoices.
2. Get a row by ID (Dataverse): the customer account.
3. List rows (Dataverse): the invoice's lines.
4. Select: each line as the template's Item, Quantity, Price and Amount.
5. Populate a Microsoft Word template (Word Online (Business)): `word/invoice-email.docx` in the flow owner's OneDrive.
6. Create file (OneDrive for Business): the filled document.
7. Convert Word Document to PDF (Word Online (Business)).
8. Add a new row (Dataverse): an Email Message regarding the invoice.
9. Add a new row (Dataverse): an Attachment on that email, the PDF.

**Bracecast** (`flows/`):

1. The same trigger.
2. Perform an unbound action (Dataverse): `brc_CreateEmail`, `TemplateKey` invoice-sent, `RecordId` the invoice, `AttachTemplateKeys` invoice-standard, `Send` false.

The two templates are the gallery starters as they are, imported and published with `bracecast import --publish`.

## What is measured

For each flow, over 20 runs on invoices 001 to 020:

- **Flow actions:** the actions in the flow definition, trigger included, and a picture of each flow in the designer at its default zoom (`flows/word-invoice-email.jpg`, `flows/bracecast-invoice-email.jpg`), so the two read side by side at the same scale.
- **Power Platform requests per invoice:** each trigger and action run counts as one request against the licence's daily limit (Learn, "Requests limits and allocations"). Neither flow has a condition or a loop, so a successful run runs every step once: 9 requests for the out-of-the-box flow, 2 for Bracecast's. This comes from the definitions and the runs' success, not from counting each run's actions; retries aren't recorded.
- **Premium connectors:** which of the connectors used are premium.
- **Run time:** the median of the runs' durations in the run history.
- **Requests at 1,000 and 10,000 invoices a month:** the requests a month and on a working day, set against the daily Power Platform request limit of the licence that runs the flow, as Microsoft Learn states it on the day of the run (linked from the page), and whether that limit would be passed on a working day.

The Word Online connector's own limits, as Learn states them on the day, go on the page with the figures.

## How

1. `word/build-invoice-docx.ps1` writes the Word template; put it in the flow owner's OneDrive. Don't open it in Word for the web: Word saves it again, with different content control IDs from the ones the flow names.
2. Import the two starters with `bracecast import --publish` (the caller must be a Bracecast publisher).
3. In Power Automate, make the Dataverse, Word Online (Business) and OneDrive for Business connections as the flows' owner. `flows/deploy-flows.ps1` adds both flows, off, with connection references to them.
4. `flows/run-flow.ps1 -Flow word`, then `-Flow bracecast`: it turns that flow on and the other off, changes the Description of invoices 001 to 020 thirty seconds apart (a run takes seconds, so runs don't overlap), reads the 20 runs' status and duration back from the org's flowrun table, and turns the flow off. The result is `results/invoice-email-<tool>-runs-<time>.json`.
5. Check by hand that a draft has its PDF and that the PDF holds its invoice: on 2026-11-22, invoice 022's two drafts, one from each flow, did.

## What can make a figure wrong

- Invoices with more lines: the out-of-the-box flow lists the lines in one call, but more lines make the Word step slower. Both flows use the same 20 invoices.
- Retries: a run that retried an action counts its retries, as Power Platform does, and its duration includes them. `run-flow.ps1` doesn't record retries within a run, and the page says so; a run that failed stops the result from being written.
- The licence: the daily limit depends on it; the page names the licence the flow ran under.
