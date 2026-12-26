import { localLabel, legacyLanguage } from "./recap-labels.js";
import { hundredths, recap, rupees } from "./recap.js";
import { savingsRecap } from "./savings.js";
import type { ApprovedResult, Language } from "./schemas.js";

const languages = { "en-IN": 0, "hi-IN": 1, "bn-IN": 2 } as const;

const categoryLabels = {
  groceries: ["Groceries", "किराना", "মুদিখানা"],
  dining: ["Dining", "बाहर खाना", "বাইরে খাওয়া"],
  transport: ["Transport", "यातायात", "যাতায়াত"],
  utilities: ["Utilities", "घरेलू सेवाएँ", "পরিষেবা"],
  shopping: ["Shopping", "खरीदारी", "কেনাকাটা"],
  housing: ["Housing", "आवास", "আবাসন"],
  entertainment: ["Entertainment", "मनोरंजन", "বিনোদন"],
  subscription: ["Subscription", "सदस्यता", "সাবস্ক্রিপশন"],
  health: ["Health", "स्वास्थ्य", "স্বাস্থ্য"],
  education: ["Education", "शिक्षा", "শিক্ষা"],
  uncategorized: ["Uncategorized", "बिना श्रेणी", "শ্রেণিহীন"],
  other: ["Other", "अन्य", "অন্যান্য"],
} as const;

// Show the device's actual comparison windows, including partial months.
function dates(p: { start: string; endExclusive: string }) {
  const end = new Date(p.endExclusive);
  end.setUTCDate(end.getUTCDate() - 1);
  return p.start + " – " + end.toISOString().slice(0, 10);
}

export function financialRecap(data: ApprovedResult, language: Language) {
  if ("cuts" in data) return savingsRecap(data, language);
  const label = (
    en: string,
    hi: string,
    bn: string,
    ...keys: Parameters<typeof localLabel>[1][]
  ) =>
    legacyLanguage(language)
      ? [en, hi, bn][languages[language]]!
      : keys.length
        ? keys.map((k) => localLabel(language, k)).join(" · ")
        : "—";
  const category = (key: keyof typeof categoryLabels) =>
    legacyLanguage(language)
      ? categoryLabels[key][languages[language]]
      : localLabel(language, key === "uncategorized" ? "unassigned" : key);
  const unavailable = label("Unavailable", "उपलब्ध नहीं", "উপলব্ধ নয়");
  const money = (amount: number | null) =>
    amount === null ? unavailable : rupees(amount);
  const spent = label("Spent", "खर्च", "খরচ", "spent");
  const budget = label("Budget", "बजट", "বাজেট", "budget");
  const remaining = label("Remaining", "शेष", "অবশিষ্ট", "left");
  const outstanding = label(
    "Outstanding bills",
    "बकाया बिल",
    "বকেয়া বিল",
    "bills",
  );
  if ("status" in data) {
    const title = label(
      "Expense draft for review (unsaved)",
      "समीक्षा के लिए मसौदा (सहेजा नहीं गया)",
      "পর্যালোচনার খসড়া (সংরক্ষিত নয়)",
      "draft",
    );
    return recap(
      title + " · " + data.date,
      data.items.map((item, i) => [
        String(i + 1) + ". " + category(item.category),
        rupees(item.amountPaise),
      ]),
    );
  }
  if ("current" in data) {
    const change =
      data.previousPaise === 0 || data.changeBasisPoints === null
        ? unavailable
        : hundredths(data.changeBasisPoints, "%");
    return recap(
      label(
        "Spending comparison",
        "खर्च की तुलना",
        "খরচের তুলনা",
        "spent",
        "change",
      ),
      [
        [
          label("Previous", "पिछली अवधि", "আগের সময়", "before") +
            " (" +
            dates(data.previous) +
            ")",
          rupees(data.previousPaise),
        ],
        [
          label("Current", "वर्तमान अवधि", "বর্তমান সময়", "now") +
            " (" +
            dates(data.current) +
            ")",
          rupees(data.currentPaise),
        ],
        [label("Change", "बदलाव", "পরিবর্তন", "change"), change],
      ],
    );
  }
  if ("monthlyCount" in data) {
    return recap(
      label(
        "Recurring commitments",
        "नियमित देनदारियाँ",
        "পর্যায়ক্রমিক দায়",
        "repeat",
      ) +
        " (" +
        data.asOf +
        ")",
      [
        [
          label("Monthly count", "मासिक संख्या", "মাসিক সংখ্যা", "month", "count"),
          String(data.monthlyCount),
        ],
        [
          label("Monthly total", "मासिक कुल", "মাসিক মোট", "month", "total"),
          rupees(data.monthlyPaise),
        ],
        [
          label("Yearly count", "वार्षिक संख्या", "বার্ষিক সংখ্যা", "year", "count"),
          String(data.annualCount),
        ],
        [
          label("Yearly total", "वार्षिक कुल", "বার্ষিক মোট", "year", "total"),
          rupees(data.annualPaise),
        ],
      ],
    );
  }
  if ("overdueCount" in data) {
    return recap(outstanding + " (" + data.asOf + ")", [
      [
        label("Unpaid total", "कुल बकाया", "মোট বকেয়া", "bills", "total"),
        rupees(data.outstandingPaise),
      ],
      [
        label("Unpaid bills", "बकाया बिल", "বকেয়া বিল", "bills", "count"),
        String(data.count),
      ],
      [
        label(
          "Overdue bills",
          "विलंबित बिल",
          "মেয়াদোত্তীর্ণ বিল",
          "late",
          "count",
        ),
        String(data.overdueCount),
      ],
      [
        label("Due within 7 days", "7 दिन में देय", "৭ দিনের মধ্যে প্রদেয়", "soon"),
        rupees(data.dueWithin7DaysPaise),
      ],
      [
        label(
          "Undated bills",
          "बिना तारीख के बिल",
          "তারিখহীন বিল",
          "undated",
          "count",
        ),
        String(data.undatedCount),
      ],
    ]);
  }
  const period = " (" + data.period.start.slice(0, 7) + ")";
  const rows: [string, string][] = [[spent, rupees(data.spentPaise)]];
  if (!("budgetPaise" in data)) {
    for (const c of data.categories)
      rows.push([category(c.category), rupees(c.spentPaise)]);
    return recap(
      label(
        "Spending by category",
        "श्रेणीवार खर्च",
        "বিভাগ অনুযায়ী খরচ",
        "category",
        "spent",
      ) + period,
      rows,
    );
  }
  rows.push(
    [budget, money(data.budgetPaise)],
    [remaining, money(data.remainingPaise)],
  );
  if ("outstandingPaise" in data) {
    rows.push([
      outstanding + " (" + data.period.asOf + ")",
      rupees(data.outstandingPaise),
    ]);
    return recap(
      label(
        "Monthly summary",
        "मासिक सारांश",
        "মাসিক সারাংশ",
        "month",
        "total",
      ) + period,
      rows,
    );
  }
  for (const c of data.categories) {
    const prefix = category(c.category) + " · ";
    rows.push(
      [prefix + budget, money(c.limitPaise)],
      [prefix + spent, rupees(c.spentPaise)],
      [prefix + remaining, money(c.remainingPaise)],
    );
  }
  return recap(
    label("Budget status", "बजट की स्थिति", "বাজেটের অবস্থা", "budget") + period,
    rows,
  );
}
