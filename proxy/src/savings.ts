import { localLabel, legacyLanguage } from "./recap-labels.js";
import type { Language } from "./schemas.js";
import { recap, rupees } from "./recap.js";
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
    baseline: "दर्ज खर्च",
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
    baseline: "নথিভুক্ত খরচ",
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

export function savingsRecap(plan: SavingsResult, language: Language) {
  const wording = legacyLanguage(language)
    ? labels[language]
    : {
        title: localLabel(language, "save"),
        baseline: localLabel(language, "spent"),
        target: localLabel(language, "goal"),
        reduction: localLabel(language, "cut"),
        projected: localLabel(language, "project"),
        shortfall: localLabel(language, "gap"),
        dining:
          localLabel(language, "dining") + " · " + localLabel(language, "cut"),
        shopping:
          localLabel(language, "shopping") +
          " · " +
          localLabel(language, "cut"),
        entertainment:
          localLabel(language, "entertainment") +
          " · " +
          localLabel(language, "cut"),
        subscription:
          localLabel(language, "subscription") +
          " · " +
          localLabel(language, "cut"),
      };
  const partial =
    plan.period.start.slice(0, 7) === plan.period.asOf.slice(0, 7);
  const period = partial
    ? plan.period.start + " – " + plan.period.asOf
    : plan.period.start.slice(0, 7);
  const title =
    (partial ? wording.reduction : wording.title) + " (" + period + ")";
  const rows: [string, string][] = [
    [wording.baseline, rupees(plan.baselinePaise)],
    [wording.target, rupees(plan.targetPaise)],
    ...plan.cuts.map((c): [string, string] => [
      wording[c.category],
      rupees(c.proposedReductionPaise),
    ]),
    [wording.reduction, rupees(plan.potentialReductionPaise)],
    [wording.projected, rupees(plan.projectedSpendPaise)],
    [wording.shortfall, rupees(plan.shortfallPaise)],
  ];
  return recap(title, rows);
}
