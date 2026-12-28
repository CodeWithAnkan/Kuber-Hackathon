# Kuber 0.3.0 UI adjustments

## Expense entry and bills

- **Add expense** offers an optional Vendor for single purchases and shopping trips. The vendor and item description can be edited separately. History and search show them together.
- **Add another item** expands the form with individual descriptions, amounts, tags and notes. All rows share the purchase date and vendor. The running total appears above the date and **Save expenses** saves the batch.
- **Use the same tags for all items** switches between one shared tag field and per-item fields. Switching back restores the individual tags.
- The optional **Note** field on expenses and manual or scanned bills has a 50-character counter. Paid bill notes appear in spending history. A recurring bill's note belongs to that occurrence.
- Form sections animate as items are added or removed and when tag controls change.

## Loans

- Open **Home → + → Loans**. The **Money lent** and **Money borrowed** selector uses the Analytics sliding pill. The lists move horizontally in the same direction as the selection, keeping separate scroll positions and expanded sections.
- The loan card shows the person's name, status, due date, repayment progress and outstanding or repaid amount. The **⋮** menu sits at the right of the name row. Long names can wrap to two lines.
- The progress ring uses a 68-pixel square, a 3-pixel inset and a 3.5-pixel inward stroke. The percentage and smaller “paid” label have space around both lines. Measurements use Flutter logical pixels.
- Expand a loan to see the balance split. Mint represents principal and blue represents interest. Labels and amounts accompany the bar. **Loan terms** and **Repayments** expand independently.
- **Edit** opens the prefilled loan form. After a repayment, the name remains editable and the form explains how to correct financial terms. **Delete** shows the effect on repayment history and spending before offering **Keep** or **Delete loan**.
- **Full-term simple interest** exposes a **Fixed / Prorated** choice for early repayment. The form previews the due date, interest and total at maturity.
- **Record repayment** shows the balance prominently. The filled mint **Settle today** button fills in today's payoff. A live preview shows the principal and interest split and the remaining balance before **Save repayment**. The latest payment can be undone from repayment history.

## Motion and touch feedback

- Loan forms reuse the editor slide transition. The direction selector and lists use a 300 ms ease-in-out transition. The loan ring and amounts animate on first opening Loans and when values change. Revisiting a tab or reopening Loans skips the opening count.
- Loan cards follow the Analytics category interaction. Touch highlights and ink splashes are transparent on the cards and three-dot buttons. Expansion, menu motion and haptics provide feedback.
- The app respects reduced motion for editor routes, tab changes, expanding sections and balance animations.

## Dates and Settings

- Full dates use **DD-MM-YYYY** across forms, date pickers, history, calendar summaries, analytics, search filters, backup previews and ledger CSV exports.
- **Check for updates** shows a rounded dark floating message with a status icon and side margins. The message closes with Settings so it stays off the Home screen.
