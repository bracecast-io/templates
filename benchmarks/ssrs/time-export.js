// Times the SSRS invoice report as a person gets it: open the report on an invoice, then export it to PDF.
// Method: ../methods/pdf-speed.md. Run it in the browser's console on the report viewer page, opened at
//   <org>/crmreports/viewer/viewer.aspx?action=run&context=records&id={<report id>}&records={<invoice id>}&recordstype=1090
// signed in to the org. Each timing loads the viewer afresh in a hidden frame (a new report session, as Run Report
// makes), waits until the report is ready to export, and fetches its PDF export, from the start of the load until
// the whole PDF is read. RUNS = 101 throws the first away and times 100; RUNS = 1 after 20 minutes idle is cold.
// The result is printed as JSON when it is done; copy it into results/.

const RUNS = 101;

async function timeOne(viewerUrl) {
  const t0 = performance.now();
  const frame = document.createElement('iframe');
  frame.style.display = 'none';
  frame.src = viewerUrl;
  document.body.appendChild(frame);
  try {
    let found = null;
    while (!found) {
      if (performance.now() - t0 > 120000) throw new Error('The report took over two minutes to open.');
      await new Promise((r) => setTimeout(r, 100));
      try {
        const docs = [frame.contentDocument, ...Array.from(frame.contentDocument?.querySelectorAll('iframe') ?? []).map((f) => f.contentDocument)];
        for (const d of docs) {
          const m = d?.documentElement?.innerHTML.match(/"ExportUrlBase":"([^"]+)"/);
          if (m) { found = { url: JSON.parse(`"${m[1]}"`), win: d.defaultView }; break; }
        }
      } catch { /* the frame is between documents */ }
    }
    const res = await found.win.fetch(`${found.url}PDF`, { credentials: 'include' });
    const pdf = new Uint8Array(await res.arrayBuffer());
    if (res.status !== 200 || new TextDecoder().decode(pdf.slice(0, 5)) !== '%PDF-') throw new Error(`The export answered ${res.status}, not a PDF.`);
    return { ms: Math.round((performance.now() - t0) * 10) / 10, bytes: pdf.length };
  } finally {
    frame.remove();
  }
}

(async () => {
  const started = new Date().toISOString().replace(/\.\d+Z$/, 'Z');
  const timings = [];
  let bytes = null;
  for (let i = 0; i < RUNS; i++) {
    const r = await timeOne(location.href);
    if (RUNS === 1 || i > 0) timings.push(r.ms);
    bytes = r.bytes;
  }
  const sorted = [...timings].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  console.log(JSON.stringify({
    benchmark: 'pdf-speed', tool: 'ssrs', mode: RUNS === 1 ? 'cold' : 'warm', org: location.origin,
    report: 'Bracecast benchmark invoice', records: 1, pdfBytes: bytes, date: started, calls: timings.length,
    medianMs: sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2,
    p95Ms: sorted[Math.max(Math.ceil(0.95 * sorted.length), 1) - 1],
    minMs: sorted[0], maxMs: sorted[sorted.length - 1], timingsMs: timings,
  }, null, 2));
})();
