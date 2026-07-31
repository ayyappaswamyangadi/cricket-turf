import {isoWeekRange} from "./statistics";

describe("isoWeekRange", () => {
  it("assigns a mid-week date to its own Monday-Sunday week", () => {
    // Wednesday 2026-07-29
    const {weekStart, weekEnd, isoWeekKey} = isoWeekRange(new Date(Date.UTC(2026, 6, 29)));
    expect(weekStart.toISOString().slice(0, 10)).toBe("2026-07-27"); // Monday
    expect(weekEnd.toISOString().slice(0, 10)).toBe("2026-08-03"); // next Monday (exclusive)
    expect(isoWeekKey).toBe("2026-W31");
  });

  it("assigns a Sunday to the week that started the preceding Monday", () => {
    // Sunday 2026-08-02 belongs to the same week as Wed 2026-07-29
    const {weekStart, isoWeekKey} = isoWeekRange(new Date(Date.UTC(2026, 7, 2)));
    expect(weekStart.toISOString().slice(0, 10)).toBe("2026-07-27");
    expect(isoWeekKey).toBe("2026-W31");
  });

  it("handles the ISO year boundary — early January can belong to the previous ISO year's last week", () => {
    // Jan 1, 2027 is a Friday; ISO week containing it started Mon Dec 28, 2026
    // and belongs to ISO year 2026 (week 53), not 2027.
    const {weekStart, isoWeekKey} = isoWeekRange(new Date(Date.UTC(2027, 0, 1)));
    expect(weekStart.toISOString().slice(0, 10)).toBe("2026-12-28");
    expect(isoWeekKey).toBe("2026-W53");
  });

  it("handles the ISO year boundary — late December can belong to next ISO year's week 1", () => {
    // Dec 31, 2029 is a Monday, starting the week containing Jan 1-4 2030 -> ISO week 1 of 2030.
    const {isoWeekKey} = isoWeekRange(new Date(Date.UTC(2029, 11, 31)));
    expect(isoWeekKey).toBe("2030-W01");
  });
});
