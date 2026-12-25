import type { SavingsResult } from "./schemas.js";

const labels = {
  "en-IN": {
    title: "Hypothetical monthly plan",
    baseline: "Baseline spending",
    target: "Target reduction",
    reduction: "Total proposed reduction",
    projected: "Projected spending",
    shortfall: "Shortfall",
    dining: "Dining cut",
    shopping: "Shopping cut",
    subscription: "Subscription cut",
    entertainment: "Entertainment cut",
  },
  "hi-IN": {
    title: "संभावित मासिक योजना",
    baseline: "पिछले महीने का खर्च",
    target: "कटौती का लक्ष्य",
    reduction: "कुल प्रस्तावित कटौती",
    projected: "अनुमानित खर्च",
    shortfall: "लक्ष्य से कमी",
    dining: "बाहर खाने में कटौती",
    shopping: "खरीदारी में कटौती",
    subscription: "सदस्यता में कटौती",
    entertainment: "मनोरंजन में कटौती",
  },
  "bn-IN": {
    title: "সম্ভাব্য মাসিক পরিকল্পনা",
    baseline: "গত মাসের খরচ",
    target: "খরচ কমানোর লক্ষ্য",
    reduction: "মোট প্রস্তাবিত হ্রাস",
    projected: "সম্ভাব্য খরচ",
    shortfall: "লক্ষ্য থেকে ঘাটতি",
    dining: "বাইরে খাওয়ার খরচ কমানো",
    shopping: "কেনাকাটার খরচ কমানো",
    subscription: "সাবস্ক্রিপশন খরচ কমানো",
    entertainment: "বিনোদনের খরচ কমানো",
  },
};

const indianDigits = new Intl.NumberFormat("en-IN");

// String split keeps even the largest validated integer exact to the last paisa.
function rupees(paise: number) {
  const digits = String(paise).padStart(3, "0");
  return (
    "₹" +
    indianDigits.format(BigInt(digits.slice(0, -2))) +
    "." +
    digits.slice(-2)
  );
}

export function savingsRecap(
  plan: SavingsResult,
  language: keyof typeof labels,
) {
  const wording = labels[language];
  const title = wording.title + " (" + plan.period.start.slice(0, 7) + ")";
  const rows = [
    [wording.baseline, rupees(plan.baselinePaise)],
    [wording.target, rupees(plan.targetPaise)],
    ...plan.cuts.map((c) => [
      wording[c.category],
      rupees(c.proposedReductionPaise),
    ]),
    [wording.reduction, rupees(plan.potentialReductionPaise)],
    [wording.projected, rupees(plan.projectedSpendPaise)],
    [wording.shortfall, rupees(plan.shortfallPaise)],
  ];
  const amounts = Object.fromEntries(rows);
  const lines = rows.map(([label, value]) => label + " " + value);
  return {
    content: JSON.stringify({
      currency: "INR",
      unit: "rupees",
      title,
      amounts,
    }),
    checkedText(text: string) {
      // Accept reordered rows and simple bullets. Match the entire labeled
      // amount, so swapping two valid amounts or adding a claim fails closed.
      const [heading, ...body] = text
        .trim()
        .split(/\r?\n/)
        .map((s) => s.trim())
        .filter(Boolean);
      const pending = new Set(lines);
      if (
        heading === title &&
        body.every((line) => pending.delete(line.replace(/^[-•] +/, ""))) &&
        pending.size === 0
      )
        return text;
      return [title, ...lines.map((line) => "- " + line)].join("\n");
    },
  };
}
