# Fluento Game Rules & Mathematical Specifications (`GAME_RULES.md`)

All Fluento gamification, spaced repetition, placement, and pronunciation rules are implemented in **pure Dart domain code** with **zero Flutter imports** and deterministic clock injection (`DateTime now`), making every formula 100% unit-testable and offline-safe.

---

## 1. XP & Level Curve

### 1.1 Lesson XP Formula
When a learner completes a lesson with $C$ correct exercises, maximum in-lesson combo streak $K$, zero mistakes ($P \in \{0, 1\}$), first completed lesson of the local calendar day ($D \in \{0, 1\}$), and average response speed $t_{\text{avg}}$ seconds:

$$\text{XP}_{\text{lesson}} = 10 + 2C + B_{\text{combo}}(K) + 10P + 15D + B_{\text{speed}}(t_{\text{avg}})$$

| Component | Formula / Value | Notes |
| --- | --- | --- |
| **Base Lesson XP** | `10` | Awarded on every completed lesson. |
| **Per-Correct Exercise** | `+2 * C` | Counts distinct exercises completed cleanly. |
| **In-Lesson Combo Bonus** | `min(10, floor(K / 3) * 2)` | `+2 XP` per 3 consecutive right answers, capped at `+10 XP`. |
| **Perfect Lesson Bonus** | `+10` if `mistakes == 0` else `0` | Rewards careful reading and listening. |
| **Daily First Lesson Bonus** | `+15` once per local calendar day | Encourages building a daily habit. |
| **Speed Bonus** *(optional, feature-flagged)* | `min(5, max(0, floor((12 - t_avg) / 2)))` when `accuracy >= 0.85` | Strictly capped at `+5 XP` and disabled if accuracy drops below 85% so rushing is never rewarded. |
| **Practice / SRS Session XP** | `10 + min(10, correct_reviews)` | Earned in Practice Hub even at 0 hearts. |

### 1.2 Learner Level Thresholds
Total cumulative XP maps to a smooth quadratic progression curve so early levels feel rewarding while upper levels require steady mastery:

$$\text{XP}_{\text{required}}(L) = 50 \cdot (L - 1) + 25 \cdot (L - 1)^2 \quad \text{for } L \ge 1$$

| Level $L$ | Total XP Required | XP Delta to Next Level |
| :---: | :---: | :---: |
| 1 | 0 | 75 |
| 2 | 75 | 125 |
| 3 | 200 | 175 |
| 4 | 375 | 225 |
| 5 | 600 | 275 |
| 10 | 2,475 | 525 |
| 20 | 9,975 | 1,025 |

Inverse level computation for any `totalXp >= 0`:

$$L = \left\lfloor \frac{-50 + \sqrt{2500 + 100 \cdot \text{totalXp}}}{50} \right\rfloor + 1$$

---

## 2. Hearts System (Timestamp-Based Regeneration)

- **Maximum hearts:** `5` (`kMaxHearts = 5`).
- **Loss rule:** `-1` heart per wrong answer during standard lessons.
  - **Exceptions:** Speaking exercises skipped due to mic/quiet-mode **never** cost a heart; Practice Hub & SRS review sessions **never** cost hearts.
- **Regeneration interval:** `1` heart every **`4 hours`** (`14,400 seconds`), computed **purely from persisted timestamps** (`lastRegenAtUtc`, `currentHearts`) whenever the UI queries state — zero background timers or battery drain:

$$\Delta h = \min\!\left(5 - h_{\text{stored}},\; \left\lfloor \frac{\max(0,\; t_{\text{now}} - t_{\text{last}})}{14400\text{ s}} \right\rfloor\right)$$

- When $\Delta h > 0$ and $h_{\text{new}} < 5$, `lastRegenAtUtc` advances by $\Delta h \times 4\text{ hours}$ (preserving partial progress toward the next heart!). When $h_{\text{new}} == 5$, `lastRegenAtUtc` resets to `null`.
- **At 0 hearts**, the Lesson Player pauses cleanly and presents three choices:
  1. **Practice to Refill (`+1` heart per completed Practice session, free)**
  2. **Wait for Regeneration** (shows exact countdown to next heart)
  3. **Refill Full Hearts with Gems** (`150` gems)

---

## 3. Streaks, Timezones, DST, Clock Tampering & Freezes

### 3.1 Qualifying a Day
A local calendar day `YYYY-MM-DD` counts toward the streak if **either**:
- `dailyXpEarned >= profile.dailyGoalXp`, **OR**
- `lessonsCompletedToday >= 1`.

### 3.2 Timezone & DST Safety
- Streak continuity is evaluated on **local calendar date tuples** `(year, month, day)` converted to UTC noon (`DateTime.utc(y, m, d, 12)`) before computing `dayDiff = todayNoon.difference(lastActiveNoon).inDays`.
- Using UTC noon eliminates 23-hour / 25-hour Daylight Saving Time (DST) off-by-one bugs completely.

### 3.3 Backwards Clock-Tampering Guard
- Every streak update stores `lastObservedEpochMs` (monotonically non-decreasing).
- If `now.millisecondsSinceEpoch < lastObservedEpochMs - 300_000` (more than 5 minutes backwards, ruling out tiny NTP drift):
  - The backwards jump is **detected and ignored** (no streak extension, no bonus re-claim, no heart instant-regen exploit).
  - Forward legitimate timezone travel (`<= 26 hours`) is handled gracefully without punishing the learner.

### 3.4 Streak Freezes & Weekend Amulet
- **Streak Freeze** (`200` gems in Shop, max inventory `2`):
  - If `dayDiff == 2` (1 missed day) and `freezeCount >= 1`, automatically consumes `1` freeze, preserves the streak count, and records that date as `frozen` in `streak_days`.
  - If `dayDiff == 3` (2 missed days) and `freezeCount == 2`, consumes `2` freezes and preserves the streak.
- **Weekend Amulet** *(optional, feature-flagged, `150` gems)*:
  - Protects Saturday and Sunday of the active week automatically without consuming Streak Freezes.

---

## 4. Gems Economy & Shop

| Earning Source | Gems Awarded |
| --- | :---: |
| Complete any lesson | `+5` |
| Perfect lesson bonus (`0` mistakes) | `+5` |
| Complete a Daily Quest | `+15` |
| Complete all 3 Daily Quests in one day | `+25` bonus |
| Unlock an Achievement | `+20` to `+50` (tier-scaled) |
| Weekly League Top-3 finish | `+50` (1st) / `+35` (2nd) / `+20` (3rd) |

| Shop Item | Cost (Gems) | Limit / Effect |
| --- | :---: | --- |
| **Streak Freeze** | `200` | Max `2` held at once |
| **Heart Refill (Full 5/5)** | `150` | Instant refill to `5` hearts |
| **Weekend Amulet** | `150` | Protects Sat + Sun of current week |
| **Bolt Mascot Outfits** (Scholar, Astronaut, Cricket, Royal) | `250`–`500` | Permanent cosmetic unlock |
| **App Accent Themes** (Midnight Ocean, Emerald Mint, Sunset Amber) | `300` | Permanent cosmetic unlock |

---

## 5. Daily Quests & Monthly Challenge

- **3 Daily Quests** are deterministically sampled each local day from a seeded pool (using `hash(profileId, localDate)` so reopening the app never reshuffles mid-day):
  1. *Earn X XP* (`30`, `50`, or `80` XP)
  2. *Complete Y lessons* (`1`, `2`, or `3` lessons)
  3. *Get Z perfect answers in a row* (`5` or `10` combo)
  4. *Complete a speaking exercise* (`1` or `2` speaking prompts)
  5. *Review N SRS flashcards* (`5` or `10` cards)
  6. *Score 90%+ accuracy in a lesson*
- **Monthly Challenge:** Complete `25` Daily Quests within a calendar month to unlock that month's commemorative badge + `+100` gems.

---

## 6. 10-Tier Offline League Simulation

Leagues run **100% offline** with weekly cohorts starting every **Monday 00:00 local time** and concluding **Sunday 23:59 local time**.

### 6.1 The 10 Tiers
`1. Bronze` -> `2. Silver` -> `3. Gold` -> `4. Sapphire` -> `5. Ruby` -> `6. Emerald` -> `7. Amethyst` -> `8. Pearl` -> `9. Obsidian` -> `10. Diamond`

### 6.2 Deterministic 29-Bot Cohort & Real-Time XP Curves
- Each cohort has **30 participants**: the learner (`1`) + **29 deterministic bot rivals** generated from `seed = sha256(profileId + ":" + isoWeekKey + ":" + tierIndex)`.
- Each bot $i \in \{1..29\}$ receives a culturally grounded name (e.g., *Zainab, Hamza, Priya, Omar, Fatima, Tariq, Maya, Bilal, Nadia*), an avatar hue, a target weekly XP $T_i$ scaled to the tier, and a daily cadence profile (morning learner, evening sprinter, steady daily, weekend warrior).
- Tier weekly XP bands:

$$\text{TierBase}(\tau) = 120 + 95 \cdot \tau^{1.35}, \quad \tau \in \{0..9\}$$

- At any timestamp $t$ within the week ($p \in [0, 1]$ fraction of week elapsed), bot $i$'s live XP is computed **deterministically with zero network and zero background tasks**:

$$\text{XP}_i(p) = \left\lfloor T_i \cdot \text{clamp}_{[0,1]}\!\left(p + A_i \sin(2\pi \cdot 7p + \phi_i)\right) \right\rfloor$$

where $A_i \in [0.02, 0.08]$ and phase $\phi_i$ create realistic daily bursts so rivals visibly overtake or trail the learner throughout the week.

### 6.3 Weekly Promotion & Demotion Zones
- **Top 10 (Ranks 1–10):** Promote `+1` tier (capped at Diamond; Top 3 earn bonus gems).
- **Safe Zone (Ranks 11–25):** Stay in current tier.
- **Demotion Zone (Ranks 26–30):** Demote `-1` tier (floored at Bronze).

---

## 7. Achievements (42 Badges)

Fluento tracks **42 local achievement badges** across 7 categories (each with progress tracking, unlock animation, and gem rewards):

| Category | Count | Examples |
| --- | :---: | --- |
| **Streak Milestones** | 7 | 3-day, 7-day, 14-day, 30-day, 60-day, 100-day, 365-day Flame |
| **XP Milestones** | 7 | 100, 500, 1,000, 2,500, 5,000, 10,000, 25,000 XP |
| **Vocabulary Mastery** | 6 | 25, 100, 250, 500, 900, 1,200 Words Learned |
| **Perfection & Precision** | 6 | First Perfect Lesson, 5 / 15 / 50 Perfect Lessons, 10-Combo, 25-Combo |
| **Speaking & Listening** | 5 | First Voice Check, 10 / 50 Speaking Passes, 25 Listening Drills, Clear Speaker (95%+) |
| **Time & Dedication** | 5 | Early Bird (before 7 AM), Night Owl (after 10 PM), Weekend Warrior, Quest Hunter, Monthly Champion |
| **Curriculum & Leagues** | 6 | Unit 1–6 Finisher, Roleplay Explorer (all 6 scenarios), Gold / Obsidian / Diamond League |

---

## 8. Skill Crowns & Mastery Decay

- Each of the 30 skills awards **Crowns `0..5`** as the learner completes its 6 lessons and review challenges:
  - Completing all 6 lessons in a skill grants **Crown 1** and unlocks the next skill.
  - Mastery reviews advance a skill up to **Crown 5 (Legendary Blue Crown)**.
- **Mastery Decay (Prompting Review):**
  - Each mastered skill tracks `strength` $\in [0.0, 1.0]$ initialized to `1.0` on completion.
  - Decay follows an exponential half-life $H = 14 \times \text{crowns}$ days:

$$\text{strength}(d) = \max\!\left(0.2,\; 2^{-d / H}\right)$$

  - When `strength < 0.65`, the skill node shows a gentle "cracked" review ring on the Home Path prompting a quick refresh lesson (restoring `strength = 1.0`).

---

## 9. Spaced Repetition System (SM-2)

Every vocabulary item or mistake card is scheduled via standard **SM-2**:

- Initial card state: `ease = 2.5`, `intervalDays = 0`, `repetitions = 0`, `lapses = 0`.
- Learner review quality $q \in \{0..5\}$ (mapped from self-grade buttons: *Again* = `1`, *Hard* = `3`, *Good* = `4`, *Easy* = `5`; wrong lesson answer auto-applies $q = 1$):

If $q < 3$ (lapse / wrong answer):
- `repetitions = 0`
- `intervalDays = 1`
- `lapses = lapses + 1`
- `ease = max(1.3, ease - 0.20)`

If $q \ge 3$ (successful recall):
- `repetitions = repetitions + 1`
- `intervalDays`:
  - `1` if `repetitions == 1`
  - `6` if `repetitions == 2`
  - `round(intervalDays * ease)` if `repetitions >= 3` (with `Hard` scaled by `0.85`, `Easy` scaled by `1.30`)
- Updated ease factor:

$$\text{ease}' = \max\!\left(1.3,\; \text{ease} + \bigl(0.1 - (5 - q)(0.08 + (5 - q)\cdot 0.02)\bigr)\right)$$

- `dueAt = now + Duration(days: intervalDays)`.

---

## 10. Placement Test & Pronunciation Scoring

### 10.1 Adaptive Placement Test (~15 Questions)
- Starts at CEFR `A2` (`difficulty = 2`).
- Two consecutive correct answers step difficulty up (`+1`, max `4` / B2); two consecutive misses step difficulty down (`-1`, min `1` / A1).
- Weighted final score maps cleanly to starting CEFR & unlocked unit:
  - `< 35%` -> `A1` (Start Unit 1)
  - `35% – 59%` -> `A1+` (Start Unit 2)
  - `60% – 79%` -> `A2` (Start Unit 3 or 4)
  - `>= 80%` -> `B1` (Start Unit 5; Unit 6 jump-ahead available)

### 10.2 Pronunciation Scoring (On-Device `speech_to_text`)
- Both expected sentence $E$ and recognized transcript $R$ are lowercased and stripped of punctuation.
- Character similarity via normalized Levenshtein distance:

$$S_{\text{char}} = 1 - \frac{\text{levenshtein}(E, R)}{\max(|E|, |R|, 1)}$$

- Token overlap F1 score $S_{\text{tok}}$ compares expected words vs recognized words and yields exact word-level miss highlights.
- Composite score:

$$S_{\text{final}} = 0.45 \cdot S_{\text{char}} + 0.55 \cdot S_{\text{tok}}$$

- Passes when $S_{\text{final}} \ge \text{min\_similarity}$ (`0.72` default). If mic permission is denied or unavailable, the learner may skip without losing any hearts.
