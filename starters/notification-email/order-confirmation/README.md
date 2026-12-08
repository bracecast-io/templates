# Order confirmation

An email that confirms a customer’s order: a heading with the order number, a greeting, a summary band with the total
and the requested delivery date, the order lines with the discount, freight and total, and a line naming the order’s
owner to write to with questions. The subject is “Order ORD-1001”, and the preview text gives the total. Text is in
English, with French for recipients whose locale is French.

**How it looks:** the same design as the Quote sent starter. The email’s own CSS (Visual mode’s **CSS** in the email
settings) colours the summary band, the table’s header row and the Total row, through the blocks’ CSS classes
(`summary`, `summary-label`, `summary-value`, `lines`, `contact`). The summary’s two columns stack on a phone, and the
table drops Qty and Unit price there.

**Data:** the order (number, name, dates, totals), its customer (account or contact name), its owner (a user’s full
name and primary email) and its lines (product or description, quantity, unit price, extended amount): the Standard
order starter’s query with the owner added. Line amounts already net their line discounts, so the Discount row is only
the order-level discount: `totallineitemamount` less `totalamountlessfreight`. Line amounts include their tax, as
Dataverse gives them, so there is no separate Tax row. The requested delivery date shows only when the order has one,
and the line under the table only when the owner has an email address.

**Attach the PDF:** in the side pane, tick the order’s PDF template (the Standard order starter, for example) under
Attach before Create email draft. In a flow, call `brc_CreateEmail` with `AttachTemplateKeys` set to the PDF template’s
key.

**Adapt it:** edit it in Visual mode. Change the colours in the email settings and its CSS, add a Button that links to
the order in your customer portal, or add your logo as a template image in the header. Set the locale source to the
customer’s language to send each customer their own language.
