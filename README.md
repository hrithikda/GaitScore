# GaitScore

> What actually happens inside your iPhone when it counts your steps? I got curious. So I built this.

GaitScore is a small iOS app that reads the raw motion sensors in your iPhone and turns your walk into a single **Walk Quality Score** from 0 to 100 — in real time, while you're walking.

No machine learning black box. No cloud. Just your phone's accelerometer, a bit of signal processing, and some honest math you can read top to bottom.

---

## Why I built this

Every phone quietly counts your steps. Mine had logged thousands of them before I ever stopped to wonder: *how does it actually know?*

How does a slab of glass in my pocket tell the difference between me walking, me sitting down, and me just waving the thing around? What is it measuring? Where does a "step" even come from in a stream of numbers?

I couldn't shake the question, so I did the only thing that ever really answers it — I tried to build it myself. GaitScore is the result. It tap into the same sensors Apple uses, finds the rhythmic "thump" of each footfall in the acceleration signal, and then goes a step further (pun fully intended): it measures how *hard* you land and whether your left and right legs are keeping the same beat.

Turns out the answer to "how does it count steps" is genuinely beautiful, and I learned a ton building it. This repo is me sharing that rabbit hole.

---

## What it measures

Three things, all derived from the same sensor stream:

| Metric | What it means | How you'd feel it |
| --- | --- | --- |
| **Walk Score** | Overall gait quality, 0–100 | Higher = smoother, healthier walk |
| **Impact** | How forcefully you hit the ground | Soft, controlled steps vs. heavy, jarring ones |
| **Symmetry** | Whether your left & right legs share the same rhythm | Balanced stride vs. a limp or favoring one leg |

A score near **100** means soft, even, symmetrical steps. A score near **0** means heavy, uneven, limping steps.

---

## How it actually works

Here's the whole pipeline, no hand-waving.

### 1. Read the sensors (`MotionManager.swift`)
The app asks CoreMotion for **device motion at 50Hz** (50 readings per second). Crucially, it uses `userAcceleration`, which is the acceleration caused by *you* — CoreMotion has already subtracted gravity. Those samples flow into a **rolling 3-second buffer**, and every **2 seconds** the buffer is handed off for analysis.

### 2. Find the footsteps (`GaitAnalyzer.swift`)
Each reading has an x, y, z component. We collapse them into a single number — the **magnitude** of the acceleration vector:

```
magnitude = √(x² + y² + z²)
```

When you walk, this magnitude rises and falls like a heartbeat — a sharp **peak** every time a foot strikes the ground. A footstep is detected when a sample is:

- a **local maximum** (higher than its neighbors),
- above a **threshold** (`> 1.2G`, to ignore small jitters), and
- far enough in time from the last peak (so one physical step isn't double-counted).

That's the core of step counting. That's the "magic." It's just peak detection on a wobbly signal.

### 3. Measure impact
Average the height of those peaks. Gentle steps stay low; heavy stomps spike past `2.0G`. That average maps to **Low / Moderate / High** impact.

### 4. Measure symmetry
Here's the fun part. Consecutive steps alternate feet — left, right, left, right. So the **time gaps** between peaks alternate too. Compare the average of the *even* gaps against the *odd* gaps: if one leg consistently lingers, the gaps drift apart, and that gap-between-the-gaps is your asymmetry. A limp literally shows up as a number.

### 5. Score it
Impact and symmetry each become a 0–1 "penalty," blended (symmetry weighted slightly higher, because a limp matters more than heavy-but-even steps), and turned into the final 0–100 score.

```
score = (1 − (impact_penalty × 0.45 + symmetry_penalty × 0.55)) × 100
```

---

## Architecture

Built with **SwiftUI** and clean **MVVM**:

```
GaitScore/
├── GaitScoreApp.swift        # App entry point
├── Models.swift              # GaitMetrics, SensorDataPoint, rating enums
├── MotionManager.swift       # CoreMotion @ 50Hz → rolling buffer
├── GaitAnalyzer.swift        # The math: peaks, impact, symmetry, scoring
├── DashboardViewModel.swift  # @MainActor bridge from sensors to UI
└── DashboardView.swift       # Polished dark-mode dashboard
```

- **MotionManager** owns the hardware and knows nothing about the UI.
- **GaitAnalyzer** is pure, testable math — no UIKit, no SwiftUI, no side effects.
- **DashboardViewModel** wires them together and publishes plain values.
- **DashboardView** just renders state. Dumb on purpose.

---

## Running it

You'll need a **physical iPhone** — the Simulator can't generate real accelerometer data, so the score sits at 0 there.

1. Open `GaitScore.xcodeproj` in Xcode.
2. Select your iPhone as the run destination.
3. Under **Signing & Capabilities**, pick your Apple ID team (a free account works).
4. Press **Run** (⌘R).
5. On the phone, trust the developer (**Settings → General → VPN & Device Management**).
6. Tap **Start Analysis**, grant the Motion & Fitness permission, put the phone in your pocket, and walk.

The score updates every 2 seconds as you move.

> Requires iOS 17+.

---

## A few honest caveats

- This is a **curiosity project**, not a medical device. Don't diagnose anything with it.
- Real step-counting algorithms (like Apple's) fuse the gyroscope, barometer, and ML to filter out hand-waving, driving, and other noise. GaitScore keeps the core idea pure so you can actually *read* it.
- Sensor placement matters — a phone bouncing in a loose pocket reads differently than one held steady. That's part of the fun.

---

## What I learned

That a "step" isn't a thing the phone detects — it's a thing you *define* out of raw numbers, with thresholds and rules you choose. The phone doesn't know what walking is. You teach it, one peak at a time.

Built out of curiosity. Open-sourced in case you're curious too.
