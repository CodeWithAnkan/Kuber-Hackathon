import '../ledger.dart' show money;

import 'package:material_ui/material_ui.dart';

import 'assistant_config.dart';
import 'personal_strings.dart';
import 'assistant_strings.dart';

/// Select display text only. Storage and tag identifiers stay unchanged.
class PersonalLanguage extends InheritedWidget {
  const PersonalLanguage(this.language, {required super.child, super.key});
  final AssistantLanguage language;
  @override
  bool updateShouldNotify(PersonalLanguage oldWidget) =>
      language != oldWidget.language;
}

extension LocalInterface on BuildContext {
  AssistantLanguage get personal =>
      dependOnInheritedWidgetOfExactType<PersonalLanguage>()?.language ??
      AssistantLanguage.english;
  String cash(int value) => personal == AssistantLanguage.english
      ? money(value)
      : personal.amount(value);
  String tag(String name) {
    final id = name.toLowerCase();
    final translated = personal.categoryName(id);
    return personal == AssistantLanguage.english || translated == id
        ? name
        : translated;
  }

  String words(String keys) =>
      keys.split(' ').map((k) => personal.tr(k)).join(' · ');
  String label(String original) {
    if (personal == AssistantLanguage.english) return original;
    final direct = personalPhrases[original];
    if (direct != null) return direct[personal.index];
    if (original == 'Backups must be smaller than 100 MB.' ||
        original == 'Receipts exceed the 100 MB backup limit.') {
      return words('backup maximum') + ' ' + personal.digits('100 MB');
    }
    const aliases = {
      'Choose a backup': 'Choose backup',
      'Save backup': 'Create backup',
      'Replace this ledger?': 'Replace ledger',
      'Top Spending Categories': 'Top Spending',
      'Add money borrowed': 'Money borrowed',
      'Add money lent': 'Money lent',
      'Started': 'Start date',
      'Repayments': 'Repayment',
      'Repaid': 'Settled',
      'Undo latest repayment?': 'Undo latest repayment',
      'Delete loan?': 'Delete loan',
      'Kuber is up to date.': 'Latest version installed',
      'Update service temporarily unavailable.':
          'No update information is available yet. Try again later.',
      'Update service is not configured.':
          'No update information is available yet. Try again later.',
      'Kuber needs permission to install updates. Allow "Install unknown apps" for Kuber in Android Settings, then tap Retry.':
          'Install permission',
    };
    if (aliases[original] case final key?)
      return personalPhrases[key]![personal.index];
    final material = MaterialLocalizations.of(this);
    switch (original) {
      case 'Apply':
        return material.okButtonLabel;
      case 'Clear dates':
      case 'Clear all':
        return personalPhrases['Clear']![personal.index];
      case 'Search active':
        return material.searchFieldLabel;
      case 'Export CSV':
        return personal.tr('export') + ' CSV';
      case 'CSV saved.':
        return 'CSV · ' + personal.tr('ready');
      case 'Close':
        return material.closeButtonTooltip;
      case 'Previous month':
        return material.previousMonthTooltip;
      case 'Next month':
        return material.nextMonthTooltip;
      case 'Previous page':
        return material.previousPageTooltip;
      case 'Next page':
        return material.nextPageTooltip;
      case 'Delete':
      case 'Remove item':
        return material.deleteButtonTooltip;
      case 'Delete expense?':
      case 'Delete expense':
        return '${material.deleteButtonTooltip} · ${personal.tr("spent")}';
      case 'Delete bill?':
      case 'Delete bill':
      case 'Which bills should be deleted?':
        return '${material.deleteButtonTooltip} · ${personal.tr("bill")}';
      case 'Delete schedule':
        return '${material.deleteButtonTooltip} · ${personal.tr("schedule")}';
      case 'Reset to ₹0':
        return personal.digits('↺ ₹0');
      case 'Local PDF':
        return 'PDF';
    }
    const keys = {
      'Loans': 'loan',
      'paid': 'paid',
      'In spending': 'spent',
      'Undo': 'undo',
      'Due': 'due',
      'Payment date': 'paid date',
      'Enter a name': 'required',
      'Enter a positive amount with up to two decimals': 'positive',
      'Could not load loans. Retry': 'loan retry',
      'Loan changed. Review the latest details.': 'stale',
      'Loan changed. Review the latest balance.': 'stale',
      'Could not save the change. Please try again.': 'failed',
      'Could not save. Check the details and try again.': 'failed',
      'Could not update reminders. Tap to retry.': 'error',
      'Unable to verify update information.': 'update error',
      'No internet connection. Please try again.': 'offline',
      'Update check timed out. Please try again.': 'timeout',
      'Download failed. Please try again.': 'update error',
      'Download interrupted. Please try again.': 'update error',
      'Failed to install update.': 'update error',
      'Monthly limit': 'limit',
      'Budget': 'budget',
      'Monthly budget': 'budget',
      'Set category limit': 'setLimit',
      'Set limit': 'setLimit',
      'Set new category limit': 'setLimit',
      'Edit limit': 'category edit',
      'Add Category': 'category',
      'All': 'all',
      'Near Limit': 'near',
      'On Track': 'track',
      'No entries yet': 'nothing',
      'No categories match this filter.': 'nothing',
      'No expenses or bills due on this day.': 'nothing',
      'No bills paid this month.': 'nothing',
      'Enter one category': 'oneTag',
      'Expenses count toward their first tag.': 'firstTag',
      'Save ₹0 to clear this month’s limit.': 'zero',
      'Enter a valid amount': 'valid',
      'No limit to clear for this category': 'unset',
      'Enter a positive amount in rupees': 'positive',
      'Enter a positive amount': 'positive',
      'Enter a positive amount with up to two decimal places': 'positive',
      'Enter a description': 'item required',
      'Enter the vendor': 'merchant required',
      'Enter a vendor': 'merchant required',
      'Merchant': 'merchant',
      'Note (optional)': 'note optional',
      'Tags (optional)': 'tags optional',
      'Use the same tags for all items': 'shared',
      'Invoice date': 'invoice',
      'Due date': 'due',
      'Paid on': 'paid',
      'Paid': 'paid',
      'Bill paid': 'paid',
      'Paid bill': 'paid',
      'Mark paid': 'mark',
      'Unpaid bill': 'unpaid',
      'No due date': 'undated',
      'Due today': 'due today',
      'Due tomorrow': 'due tomorrow',
      'Payment history': 'history',
      'Edit schedule': 'schedule edit',
      'Repeat': 'repeat',
      'Month': 'month',
      'Recurring monthly': 'month',
      'Year': 'year',
      'Recurring yearly': 'year',
      'Week': 'week',
      'Spending Trend': 'trend',
      'Avg. Daily Spend': 'avg',
      'Peak Spend Day': 'peak',
      'Retry loading month': 'retry',
      'Retry loading bills': 'retry',
      'Retry analytics': 'retry',
      'Edit': 'edit',
      'Apply changes to': 'edit',
      'Keep': 'cancel',
      'Undo payment': 'undo',
      'Undo payment?': 'undo',
      'Edit expense': 'spent edit',
      'Edit bill': 'bill edit',
      'This and future bills': 'future',
      'This bill only': 'only',
      'Other paid bills are preserved.': 'kept',
      'Future bills will stop. Existing bills and payments will stay in your ledger.':
          'stopSchedule',
      'This exact file was already imported. Save another bill?': 'duplicate',
      'Choose an unused date before the next scheduled bill.': 'otherDate',
      'A bill already exists for this date. Choose another date.': 'otherDate',
      'Could not save. Your changes are here. Try again.': 'failed',
      'Could not save. Please try again.': 'failed',
      'Couldn’t complete this action. Please try again.': 'error',
      'Preview unavailable': 'error',
      'Expense changed. Close and reopen it to review the latest details.':
          'stale',
      'This bill changed. Close and reopen it to see the latest details.':
          'stale',
      'Schedule changed. Close and reopen it to review.': 'stale',
      'Expense changed. Review it and try again.': 'stale',
      'Bill changed. Review it and try again.': 'stale',
      'Schedule changed. Review it and try again.': 'stale',
      'Budget changed. Review the updated amount and try again.': 'stale',
      'Good morning': 'hello',
      'Good afternoon': 'hello',
      'Good evening': 'hello',
      'Reading receipt…': 'wait',
      'Add Expense': 'add',
      'Log a quick spend': 'add',
      'Quick Add': 'entries',
      'MANUAL ENTRY': 'entries',
      'Enter Bill': 'addBill',
      'Due date & amount': 'due value',
      'Scan a receipt or log an entry': 'scan add',
      'Auto-detect merchant & amount': 'merchant value',
      'Receipt Photo': 'receipt',
      'Import invoice': 'receipt',
      'Choose a receipt to fill these fields.': 'receipt',
      'Scan Receipt with Camera': 'receipt scan',
      'Take a photo or upload an invoice': 'receipt scan',
      'Auto-Detected Fields': 'receipt scan',
      'Review': 'reviewLabel',
      'Review scan': 'reviewLabel',
      'Open Camera': 'camera',
      'Scan with Camera': 'camera',
      'Gallery': 'gallery',
      'From gallery': 'gallery',
      'Record a Loan': 'loan',
      'Track lent or borrowed money': 'loan',
      'Add a due date to schedule this bill.': 'due required',
      'Save': 'saveAction',
      'Restoring ledger': 'restore working',
      'Saving…': 'working',
      'Filters': 'filters',
      'Record type': 'entries',
      'Date': 'date',
      'Displayed date': 'date',
      'Payment or expense date': 'date paid',
      'Bill dates': 'bill date',
      'Bill schedule': 'bill schedule',
      'Bill receipt': 'bill receipt',
      'Tags': 'tags',
      'Vendors or names': 'merchant item',
      'Untagged': 'unassigned',
      'Today': 'today',
      'Last 7 days': 'seven',
      'Minimum': 'minimum',
      'Maximum': 'maximum',
      'Enter rupees with up to two decimal places.': 'valid',
      'Overdue': 'late',
      'Next 7 days': 'soon',
      'No invoice date': 'invoice missing',
      'One-time': 'once',
      'Recurring': 'repeat',
      'Attached': 'attached',
      'Photo': 'photo',
      'No receipt': 'receipt missing',
      'Matching results': 'matches',
      'Entire ledger': 'all entries',
      'No matching bills or expenses.': 'nothing',
      'BACKUP & RESTORE': 'backup restore',
      'Backup saved.': 'backup ready',
      'Ledger restored.': 'restore ready',
      'PERSONAL': 'display',
      'APP & UPDATES': 'update',
      'App Updates': 'update',
      'Version': 'version',
      'Up to date': 'ready',
      'Check failed': 'error',
      'Retry': 'retry',
      'Checking…': 'working',
      'Preparing backup': 'working',
      'Downloading update...': 'working',
      'Opening installer…': 'working',
      'Home': 'home',
      'Scan': 'scan',
      'Scan your bills': 'scan',
      'Calendar': 'calendar',
      'Calendar View': 'calendar',
      'Analytics': 'analytics',
      'Budgets': 'budget',
      'Settings': 'settings',
      'Amount': 'value',
      'Description': 'item',
      'Vendor': 'merchant',
      'Vendor (optional)': 'merchant',
      'Category': 'category',
      'Monthly Overview': 'month',
      'Set budget': 'budget',
      'Add expense': 'add',
      'Save expense': 'confirm',
      'Save expenses': 'confirm',
      'Confirm bill': 'confirm',
      'Cancel': 'cancel',
      "Today's Spending": 'todaySpent',
      'Monthly Total': 'monthlyTotal',
      'Total paid': 'paid',
      'Total spent': 'spent',
      'Outstanding bills': 'bills',
      'No outstanding bills.': 'noBills',
      'Upcoming bills': 'bills',
      'Recurring bill': 'repeat',
      'Already paid': 'paid',
      'Spent on': 'when',
      'invoice date': 'invoice',
      'due date': 'due',
      'Add another item': 'another',
      'Add a bill': 'addBill',
      'Add bill': 'addBill',
      'Yearly': 'year',
      'Monthly': 'month',
      'Categories': 'category',
      'Spending': 'spent',
      'Spent': 'spent',
      'No spending recorded this month.': 'none',
      'No expenses in this period.': 'none',
      'Activation, language and privacy': 'language',
      'Quick Entry & Adjustments': 'edit',
      'Expense': 'spent',
    };
    if (keys[original] case final key?) return words(key);
    // Dynamic dialog titles can contain a person, merchant, or version.
    // Never translate or mutate those values.
    return original;
  }
}
