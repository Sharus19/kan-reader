# Phase 0 test guide

Phase 0 decides whether Kan can work well enough on cheap used phones before we involve blind testers. Run these tests on each phone model we consider buying.

## Before you start

- Charge the phone to 100%.
- Install the newest test build from the Releases page.
- Turn on airplane mode. Kan must work fully offline.

## 1. Voices (5 minutes)

Hold volume down to switch to Sinhala, then to Tamil.

- **Pass:** the phone says the language name in that language.
- **Note it** if Kan says "This phone has no Sinhala (or Tamil) voice installed". Check Settings › Text-to-speech for an offline voice download, then try again.

## 2. Speed test (2 minutes)

Press **Speed test** and wait.

| Result | Target |
| --- | --- |
| Time per line, every language | under 1,500 ms |
| Exact lines, English | 7 of 8 or more |
| Exact lines, Tamil | 6 of 8 or more |
| Exact lines, Sinhala | 5 of 8 or more |

These are first targets. We will tighten them as reading improves.

## 3. Real reading (30 minutes)

Read 10 items in each language: medicine boxes, bills, shop signs, bus boards and letters. For each item, record whether Kan read it correctly, said "not sure", or got it wrong.

- **Most important:** a wrong reading said with confidence. Note every one, with a photo of the item taken on another phone.
- **Target:** no confident wrong readings of numbers on medicine or bills.

## 4. Aiming (15 minutes)

Ask someone to close their eyes and use only the beeps to frame a medicine box held at arm's length.

- **Target:** the phone takes a usable photo within 10 seconds, 8 times out of 10.

## 5. Battery (one day)

Note the battery level, do 50 reads over the day, and note it again.

- **Target:** 50 reads use less than 15% of a healthy battery.

## Share the results

Press **Share log** and send the CSV file, along with your notes, to the project. The log holds timings and counts only, no photos and no text.
