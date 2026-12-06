# Batch

How long 100 invoices take as one PDF, and how many calls it takes.

## What is measured

The time from asking to having one PDF of 100 invoices, and the number of calls made. Each figure once warm (after one batch thrown away) and the median of 10 batches.

- **Bracecast:** 100 copies of the standard invoice's sample record in one call, as `data: {"records": [...]}` to `POST /v1/render/pdf`, which renders one document per record into one PDF. One call.
- **Word template:** the Invoice Word template has no batch: one export per record. 100 records, one after another, and the PDFs left as 100 files. Joining them into one is a further step the figure doesn't include, and the page says so.

## Bracecast

```powershell
./pdf-speed.ps1 -Mode warm -Records 100 -Count 10
```

The result is `results/batch-warm-<time>.json`, with the page count the renderer answered and each batch's time. A batch of 100 is 100 billed renders.

The records are the same invoice 100 times, so the figure is for 100 one-page invoices. A batch from Dataverse (`brc_Render` over a view) adds reading the records there, which this doesn't measure.

## Word template

```powershell
./word-pdf-speed.ps1 -Org <org url> -Tenant <tenant> -Mode warm -Records 100 -Count 10
```

`ExportPdfDocument` makes one record's PDF per call: given several records it returns the first one's PDF only (tried 2026-11-22). So a Word batch is 100 calls, one per invoice "Bracecast benchmark 001" to "100" (made by `seed-sales-trial.ps1`), one after another; a timing is their sum, and the result is `results/batch-word-template-warm-<time>.json`, with 100 calls and 100 files per timing.

## What can make a figure wrong

- Records of different sizes: the Word side uses 100 different invoices, the Bracecast side one invoice 100 times. Give both the line counts in the result, and treat a gap within that difference as no gap.
- The plan's limits: 100 records in one call is within every paid plan's sync limit (`maxRecordsSync`, `contracts/plans.json`); a larger batch needs a Render Job, measured separately.
