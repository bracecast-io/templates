# PDF speed

How long one invoice PDF takes, as the person waiting for it sees it.

## What is measured

The same one-page invoice from each tool, 100 times in a row once each tool has had a call (warm), and once after it has had none for 20 minutes (cold). For each tool: the median and the 95th percentile of the warm timings, and the cold timing.

- **Bracecast:** the gallery's standard invoice (`gallery/starters/invoice/standard`), its template, sample data and schema as they are in this repository (the renderer formats the invoice's money and dates from the schema), sent to `POST /v1/render/pdf`. Timed from when the request is sent until the whole answer, PDF included, is read.
- **Word template:** the Invoice Word template that comes with Dynamics 365 Sales, through `ExportPdfDocument`, the Dataverse action behind Sales' **Export to PDF**, on invoice "Bracecast benchmark 001" (made by `seed-sales-trial.ps1`). Timed from when the call is sent until the whole answer, PDF included, is read.
- **SSRS:** the report in `ssrs/invoice.rdl`, showing the same fields, opened on invoice 001 as **Run Report** opens it and exported to PDF. Timed from the start of opening the report until the whole PDF is read.

The templates differ in how they look; each is the one its tool offers for an invoice. The figure compared is how long a person waits, not how much work each tool does.

## Bracecast

From `samples/benchmarks`, with `BRACECAST_API_KEY` set to a live key on a paid plan or an NFR licence:

```powershell
./pdf-speed.ps1 -Mode warm          # one call thrown away, then 100 timed
# leave the renderer with no call for 20 minutes
./pdf-speed.ps1 -Mode cold          # one timed call
```

- The script reads the key's plan from `GET /v1/account` and spaces its calls to stay under that plan's `requestsPerMinute` in `contracts/plans.json`. Each call is timed from when it is sent, so no wait is counted. Any answer other than 200 stops the run: a 429 or an error is never part of the figures.
- The script writes `results/pdf-speed-<mode>-<time>.json`: the date, the API address, the plan, the Typst and brc versions the renderer answered with, every timing and the median and p95.
- The p95 is by nearest rank: the 95th of 100 timings in order, a timing that was measured.
- "Cold" means the renderer had no call for 20 minutes, which is when its instances scale in (the same rule as `docs/perf.md`). Someone else's call in that time would make it warm, and the figure can't tell. Run it at a quiet hour, and run it three times on different days; the page shows each.
- Run it from a machine near the renderer (Canada) and say where it ran: the network is in the figure, as it is for a customer.

## The Sales Trial org

Once per org, signed in with `az login --tenant <tenant>` as a user who can create invoices, orders and reports:

```powershell
./seed-sales-trial.ps1 -Org <org url> -Tenant <tenant>       # invoices and orders "Bracecast benchmark 001" and on
./ssrs/upload-report.ps1 -Org <org url> -Tenant <tenant>     # the report "Bracecast benchmark invoice"; prints its ID
```

## Word template

```powershell
./word-pdf-speed.ps1 -Org <org url> -Tenant <tenant> -Mode warm   # one call thrown away, then 100 timed
# leave the org with no use for 20 minutes
./word-pdf-speed.ps1 -Org <org url> -Tenant <tenant> -Mode cold
```

`ExportPdfDocument` isn't in the org's published Web API metadata, but it is the call the **Export to PDF** command makes, and the org answers it at `/api/data/v9.2/ExportPdfDocument`. It runs as the signed-in user, so the figure includes Dataverse reading the invoice, as the click does. The result is `results/pdf-speed-word-template-<mode>-<time>.json`.

## SSRS

Run Report has no API a script can call, so it is timed in the browser, signed in to the org. Open the report viewer on invoice 001 (the address is in `ssrs/time-export.js`), open the developer tools' console, and paste `ssrs/time-export.js`. It opens the report afresh 101 times in a hidden frame, throws the first away, and prints the result as JSON, which is saved as `results/pdf-speed-ssrs-<mode>-<time>.json`. For cold, set `RUNS = 1` and run it after 20 minutes with no use of the org.

## What can make a figure wrong

- A different invoice: more lines make every tool slower. Both invoices have two lines: the Bracecast starter's sample record, and invoice 001 for Word and SSRS. The fields each template shows differ.
- The page counts differ: the Invoice Word template makes two pages for invoice 001, the SSRS report and the Bracecast starter one. Word's and Bracecast's counts are in their results; the SSRS export's one page, holding invoice 001, was checked by hand once (2026-11-22), since `time-export.js` records only its size.
- `idleSince` in a cold result made in the browser is written by hand: the time of the last call before the 20 minutes.
- A test key or the Free plan: watermarked, and the script refuses them.
- The renderer on a new release: the result records the Typst and brc versions; a run is compared only with runs on the same versions or said to differ.
- The org's region: the Sales Trial org and the renderer should be in the same geography, and the page says where each was.
