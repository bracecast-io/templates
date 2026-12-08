# Standard order

A sales order confirmation for a customer: address, product lines with discounts, totals with tax and the
requested delivery date. Bound to **salesorder** (Order, in Dynamics 365 Sales), using standard columns only.
Attach it to the Order confirmation email to send both together.

It sits under the **Work order** category, because the gallery has no order category yet.

The column names were read from a Dynamics 365 Sales trial environment in December 2026. The layout is tested
with `sample-data.json`. Check it against your own Sales configuration before relying on it.

## Fields it uses

| Part | Columns |
|---|---|
| Header | `ordernumber`, `createdon`, `requestdeliveryby` (shown only when set) |
| Customer | `customerid` → account `name` or contact `fullname`, and their `address1_*` columns |
| Lines | order products (`salesorderdetail`, up to 500, by `sequencenumber`): product `name` (catalog products) or `productdescription` (write-ins), `quantity`, `priceperunit`, `baseamount`, `manualdiscountamount`, `tax`, `extendedamount` |
| Totals | `totallineitemamount`, `totalamountlessfreight`, `totaltax`, `freightamount`, `totalamount` |
| Notes | `description` |

Amounts are formatted in each record's own currency for the template's locale. A line's Amount is `extendedamount` less its `tax`, so it nets manual and volume discounts; its Discount is `baseamount` less that amount. The subtotal (`totallineitemamount`) already nets those line discounts, so the Discounts total is only the order-level discount: the subtotal less `totalamountlessfreight`. Check this against your Sales configuration before relying on it.

## Locale and time zone

Ships with `fixed:en-US` and `fixed:America/Toronto`. For per-customer formatting, add a language
column to the account and set the locale source to `field:customer.<column>` (add the column to the
customer lookups in `query.json`). Headings switch to French for French locales.

## Adapting it

The template opens in the editor’s Visual mode; `body.typ` is generated from `layout.json`. The line values (item, discount, amount) and the totals are code blocks, because they compute values Visual mode can't.

- Show where the order ships: add the order's `shipto_*` columns on the **Data** tab and a second party in the header.
- Add the shipped and back-ordered quantities: tick the order products' `quantityshipped` and `quantitybackordered` and add two columns to the table.
- Add a logo to the header: query an image column and pick it as the header's logo.
