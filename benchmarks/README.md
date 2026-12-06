# Bracecast benchmarks

How the figures on [bracecast.io/benchmarks](https://bracecast.io/benchmarks) are measured, with everything needed to measure them again. Each benchmark has a written method; a figure is published only as it was measured, with its date, where it ran and the method it followed, and a benchmark Bracecast doesn't win is published the same way.

| Benchmark | Compared with | Method |
| --- | --- | --- |
| PDF speed | An SSRS report, a Word template exported to PDF | [methods/pdf-speed.md](methods/pdf-speed.md) |
| Authoring effort | A Word template | [methods/authoring-effort.md](methods/authoring-effort.md) |
| Invoice email from Power Automate | The flow built with what comes in the box: Word template, PDF, email | [methods/invoice-email.md](methods/invoice-email.md) |
| Batch | A Word template, one record at a time | [methods/batch.md](methods/batch.md) |

## What is here

- `pdf-speed.ps1`: times PDF renders through the public API (`POST /v1/render/pdf`), warm, cold or as a batch. PowerShell 7 on Windows, macOS or Linux. `./pdf-speed.ps1 -SelfTest` checks its figures and pacing without calling anything. `run-all.ps1` runs warm, batch and cold in one go, asking for the key without showing it.
- `seed-sales-trial.ps1`: makes the invoices and orders "Bracecast benchmark 001" and on in a Sales trial org, which has few of its own.
- `word-pdf-speed.ps1`: times the Invoice Word template exported to PDF, warm, cold or as a batch.
- `ssrs/`: the invoice report (`invoice.rdl`), `upload-report.ps1` to add it to an org, and `time-export.js`, which times it in the browser.
- `word/`: `build-invoice-docx.ps1`, which writes the Word template the out-of-the-box invoice email flow fills.
- `stats.ps1`: the median, p95 and result file every script writes.
- `methods/`: one page per benchmark: what is measured, on what, how, and what can make a figure wrong.
- `results/`: the JSON file each run writes, committed with the figures it produced.

- `flows/`: the two invoice email flows (definitions, a picture of each), `deploy-flows.ps1` to add them to an org and `run-flow.ps1` to run them.

Committed when it exists: `authoring/` (the recording and its step count).

## Where the benchmarks run

- **Bracecast:** the production renderer, `api.bracecast.io`, with a live key on a paid plan or an NFR licence. A test key's and the Free plan's PDFs are watermarked, which paying customers' aren't, so the script refuses them. Every timed call is a billed render on that plan.
- **Word templates, SSRS and Power Automate:** a Dynamics 365 Sales Trial org, with the invoices and orders `seed-sales-trial.ps1` makes. Bracecast's own dev and test environments have no Sales tables.

## Running one again

Clone this repository, then from `samples/benchmarks`:

```powershell
$env:BRACECAST_API_KEY = '<a live key>'   # paste it; don't save it in a file
./pdf-speed.ps1 -Mode warm
```

Each method page gives the rest of its steps. A run's result is added beside the earlier ones, never in place of them, so the page keeps every figure it has shown.
