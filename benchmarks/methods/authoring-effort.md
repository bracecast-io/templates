# Authoring effort

How much work it is to build a quote with its line items and produce the first PDF from it.

## What is measured

Clicks and minutes, from an empty template to a PDF of a quote with its lines, for a person who knows the tool. One scripted recording per tool, made in one take by following the steps below; the recording is the evidence and is kept in `authoring/`.

Counted as a click: a mouse click or a keyboard shortcut that does something (opens, saves, selects, inserts). Typing text is timed but not counted. Minutes run from the first step's first click to the PDF opening.

## The quote both build

On the Sales Trial org, the same sample quote, showing:

- the company name and the customer's name and address;
- the quote number, date and the date it is valid to;
- one row per quote line: product, quantity, price per unit, amount;
- the total.

Plain styling: each tool's default fonts, no logo.

## Word template

1. In the Sales app, **Settings → Templates → Document templates**, **New**, Word template, entity Quote, with the Quote Product relationship ticked.
2. Download the blank template. Open it in Word, show the **Developer** tab and the **XML Mapping Pane**.
3. Map the header fields from the quote and the customer.
4. Insert a table for the lines and map it as a repeating section to Quote Product, with its four fields.
5. Map the total. Save.
6. Upload it back to the org.
7. Open the sample quote, **Export to PDF**, choose the template, download.

## Bracecast

1. In the **Bracecast** app, **Templates**, new: output type **PDF**, **Bound** to Quote, record scope **Record**. Save.
2. On the **Editor** tab, **Start from an empty draft** (not the Standard quote starter, which would skip the work being measured).
3. On the **Data** tab, add the customer and the quote lines with their four fields.
4. On the **Body** tab, in **Visual**, add a header with the header fields, an address block for the customer, a table bound to the lines with its four columns, and the total.
5. **Save**, then **Publish…**.
6. Open the sample quote, **Generate document**, pick the template, **Download PDF**.

## Recording

- Screen and clicks recorded at full resolution with a click overlay, one take per tool, no edits.
- The person doing both has built at least one template in each tool before.
- If a step goes wrong, it is redone in the same take and counted: that is part of the effort.

The page shows each tool's clicks and minutes, the date, the tool versions and a link to each recording.
