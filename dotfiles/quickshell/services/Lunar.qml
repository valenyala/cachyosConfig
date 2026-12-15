pragma Singleton

// The Chinese lunisolar date (农历) for a Gregorian day.
//
// Nothing in Qt exposes this. QCalendar knows Julian, Milankovic, Jalali and
// Islamic-civil, none of which are reachable from QML anyway, and none of which
// is this calendar: a lunisolar one whose month lengths and leap months come
// from real new moons and solar longitudes, so they cannot be computed from a
// short rule the way the Islamic civil calendar can. Everyone who draws this
// calendar therefore ships the same precomputed table, and so does this.
//
// One entry per year, 1900 to 2100, packed the way the table has always been:
//
//   bits 16..5   month lengths, most significant bit = month 1. Set means the
//                month is 大 (30 days), clear means 小 (29). Twelve bits, plus
//                bit 16 doing double duty below.
//   bits 4..1    which month the leap month follows, 0 for a year with none.
//   bit 17       set when that leap month is 30 days rather than 29.
//
// The count is then walked forward from 1900-01-31, which was 正月初一 of 1900.
// Outside the table's range there is no answer to give, so `dayName` returns an
// empty string and the caller draws nothing.

import Quickshell

Singleton {
    id: root

    readonly property var yearInfo: [
        0x04bd8, 0x04ae0, 0x0a570, 0x054d5, 0x0d260, 0x0d950, 0x16554, 0x056a0, 0x09ad0, 0x055d2,  // 1900
        0x04ae0, 0x0a5b6, 0x0a4d0, 0x0d250, 0x1d255, 0x0b540, 0x0d6a0, 0x0ada2, 0x095b0, 0x14977,  // 1910
        0x04970, 0x0a4b0, 0x0b4b5, 0x06a50, 0x06d40, 0x1ab54, 0x02b60, 0x09570, 0x052f2, 0x04970,  // 1920
        0x06566, 0x0d4a0, 0x0ea50, 0x06e95, 0x05ad0, 0x02b60, 0x186e3, 0x092e0, 0x1c8d7, 0x0c950,  // 1930
        0x0d4a0, 0x1d8a6, 0x0b550, 0x056a0, 0x1a5b4, 0x025d0, 0x092d0, 0x0d2b2, 0x0a950, 0x0b557,  // 1940
        0x06ca0, 0x0b550, 0x15355, 0x04da0, 0x0a5b0, 0x14573, 0x052b0, 0x0a9a8, 0x0e950, 0x06aa0,  // 1950
        0x0aea6, 0x0ab50, 0x04b60, 0x0aae4, 0x0a570, 0x05260, 0x0f263, 0x0d950, 0x05b57, 0x056a0,  // 1960
        0x096d0, 0x04dd5, 0x04ad0, 0x0a4d0, 0x0d4d4, 0x0d250, 0x0d558, 0x0b540, 0x0b6a0, 0x195a6,  // 1970
        0x095b0, 0x049b0, 0x0a974, 0x0a4b0, 0x0b27a, 0x06a50, 0x06d40, 0x0af46, 0x0ab60, 0x09570,  // 1980
        0x04af5, 0x04970, 0x064b0, 0x074a3, 0x0ea50, 0x06b58, 0x055c0, 0x0ab60, 0x096d5, 0x092e0,  // 1990
        0x0c960, 0x0d954, 0x0d4a0, 0x0da50, 0x07552, 0x056a0, 0x0abb7, 0x025d0, 0x092d0, 0x0cab5,  // 2000
        0x0a950, 0x0b4a0, 0x0baa4, 0x0ad50, 0x055d9, 0x04ba0, 0x0a5b0, 0x15176, 0x052b0, 0x0a930,  // 2010
        0x07954, 0x06aa0, 0x0ad50, 0x05b52, 0x04b60, 0x0a6e6, 0x0a4e0, 0x0d260, 0x0ea65, 0x0d530,  // 2020
        0x05aa0, 0x076a3, 0x096d0, 0x04afb, 0x04ad0, 0x0a4d0, 0x1d0b6, 0x0d250, 0x0d520, 0x0dd45,  // 2030
        0x0b5a0, 0x056d0, 0x055b2, 0x049b0, 0x0a577, 0x0a4b0, 0x0aa50, 0x1b255, 0x06d20, 0x0ada0,  // 2040
        0x14b63, 0x09370, 0x049f8, 0x04970, 0x064b0, 0x168a6, 0x0ea50, 0x06b20, 0x1a6c4, 0x0aae0,  // 2050
        0x0a2e0, 0x0d2e3, 0x0c960, 0x0d557, 0x0d4a0, 0x0da50, 0x05d55, 0x056a0, 0x0a6d0, 0x055d4,  // 2060
        0x052d0, 0x0a9b8, 0x0a950, 0x0b4a0, 0x0b6a6, 0x0ad50, 0x055a0, 0x0aba4, 0x0a5b0, 0x052b0,  // 2070
        0x0b273, 0x06930, 0x07337, 0x06aa0, 0x0ad50, 0x14b55, 0x04b60, 0x0a570, 0x054e4, 0x0d160,  // 2080
        0x0e968, 0x0d520, 0x0daa0, 0x16aa6, 0x056d0, 0x04ae0, 0x0a9d4, 0x0a2d0, 0x0d150, 0x0f252,  // 2090
        0x0d520                                                                                    // 2100
    ]

    readonly property int firstYear: 1900
    readonly property int lastYear: 2100

    // 初一 .. 三十. The tens digit picks the prefix and the units digit the
    // numeral, except for the three round days, which are named outright.
    readonly property var numerals: ["日", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
    readonly property var tensPrefix: ["初", "十", "廿", "三"]

    // Which month the leap month of `y` follows; 0 when `y` has none.
    function leapMonth(y: int): int {
        return root.yearInfo[y - root.firstYear] & 0xf;
    }

    function leapDays(y: int): int {
        if (root.leapMonth(y) === 0)
            return 0;
        return (root.yearInfo[y - root.firstYear] & 0x10000) ? 30 : 29;
    }

    // `m` is 1..12 and never the leap month, which is `leapDays` instead.
    function monthDays(y: int, m: int): int {
        return (root.yearInfo[y - root.firstYear] & (0x10000 >> m)) ? 30 : 29;
    }

    function yearDays(y: int): int {
        // Twelve months of 29 days, plus one for each 大 month, plus the leap.
        let sum = 348;
        for (let bit = 0x8000; bit > 0x8; bit >>= 1)
            sum += (root.yearInfo[y - root.firstYear] & bit) ? 1 : 0;
        return sum + root.leapDays(y);
    }

    // { year, month, day, isLeap }, or null when `d` is outside the table.
    //
    // UTC is used for the difference only to keep it whole days: a local-time
    // subtraction across a DST boundary is off by an hour, which floors to the
    // wrong day. The year/month/day going in are still the local ones.
    function toLunar(d: date): var {
        let offset = Math.floor((Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) - Date.UTC(1900, 0, 31)) / 86400000);
        if (offset < 0)
            return null;

        // Spend whole lunar years, then whole lunar months, out of the offset.
        let i;
        let span = 0;
        for (i = root.firstYear; i <= root.lastYear && offset > 0; i++) {
            span = root.yearDays(i);
            offset -= span;
        }
        if (offset < 0) {
            offset += span;
            i--;
        } else if (i > root.lastYear) {
            return null;   // ran off the end of the table
        }

        const year = i;
        const leap = root.leapMonth(year);
        let isLeap = false;

        for (i = 1; i < 13 && offset > 0; i++) {
            // The leap month is visited as an extra pass over its own number,
            // taken between that month and the next.
            if (leap > 0 && i === leap + 1 && !isLeap) {
                --i;
                isLeap = true;
                span = root.leapDays(year);
            } else {
                span = root.monthDays(year, i);
            }
            if (isLeap && i === leap + 1)
                isLeap = false;
            offset -= span;
        }
        // Landing exactly on a boundary leaves the loop one step ahead, and the
        // step it just took may have been into or out of the leap month.
        if (offset === 0 && leap > 0 && i === leap + 1) {
            if (isLeap) {
                isLeap = false;
            } else {
                isLeap = true;
                --i;
            }
        }
        if (offset < 0) {
            offset += span;
            --i;
        }

        return {
            year: year,
            month: i,
            day: offset + 1,
            isLeap: isLeap
        };
    }

    // The day on its own -- 初一 .. 三十 -- or "" outside the table.
    function dayName(d: date): string {
        const l = root.toLunar(d);
        if (!l)
            return "";
        if (l.day === 10)
            return "初十";
        if (l.day === 20)
            return "二十";
        if (l.day === 30)
            return "三十";
        return root.tensPrefix[Math.floor(l.day / 10)] + root.numerals[l.day % 10];
    }
}
