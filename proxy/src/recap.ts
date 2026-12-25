const indianDigits = new Intl.NumberFormat("en-IN");

// Split the integer before formatting to avoid rounding even at MAX_SAFE_INTEGER.
export function hundredths(value: number, unit: "₹" | "%") {
  const digits = String(Math.abs(value)).padStart(3, "0");
  const whole = indianDigits.format(BigInt(digits.slice(0, -2)));
  return (
    (value < 0 ? "-" : "") +
    (unit === "₹" ? "₹" : "") +
    whole +
    "." +
    digits.slice(-2) +
    (unit === "%" ? "%" : "")
  );
}

export function rupees(paise: number) {
  return hundredths(paise, "₹");
}

export function recap(title: string, rows: [string, string][]) {
  const lines = rows.map(([label, value]) => label + " " + value);
  return {
    // The model can copy the entire result verbatim, without reconstructing
    // rows from JSON or deciding which figures to omit.
    content: [title, ...lines].join("\n"),
    checkedText(text: string) {
      // Match complete labeled values. Valid numbers under swapped labels,
      // unknown claims, missing lines and duplicated rows all fail closed.
      const [heading, ...body] = text
        .trim()
        .split(/\r?\n/)
        .map((s) => s.trim())
        .filter(Boolean);
      const pending = new Set(lines);
      if (
        heading === title &&
        body.every((line) =>
          pending.delete(line.replace(/^[-•] +/, "").replace(/: +/, " ")),
        ) &&
        pending.size === 0
      )
        return text;
      return [title, ...lines.map((line) => "- " + line)].join("\n");
    },
  };
}
