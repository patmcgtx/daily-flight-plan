# Prototyping the item form: four ways to add a task

The item form is the screen I use most: every task starts there. It was still a stock iOS `Form`
from the first phase of the build, so I called an audible and spent a session prototyping
alternatives with an AI agent before committing to anything. This is the story of that session, the
options we weighed, and where I landed.

**1. The itch: three goals.** The form worked, but it no longer matched the rest of the app. I set
three goals:
- give the form the paper flight plan look and feel the Cockpit already has
- make choosing a context (the app's word for a category) easier; my other app,
  [Map Plus](https://github.com/patmcgtx/mapplus), has a good pattern for it
- drop the "recurring" option from normal item entry, so it only appears when adding or editing a
  routine from the Routines view

**2. The method: swap, don't replace.** The old `ItemForm.swift` stayed exactly as it was. We added
an `ItemFormRouter` that every call site now presents; it reads an `itemFormStyle` preference and
picks a design. A "Prototype" picker in Settings flips between them on a real device, so I could
judge each form by actually adding tasks, not by squinting at mockups. The view model, the save
flow and the "Stop Repeating?" confirmation are shared, so the only thing that differed between
variants was presentation. I asked for at least three ideas, rethought from the ground up, with at
least one leaning hard into the FAA paper-form metaphor.

**3. The baseline: Classic (the form I started with).** A plain iOS `Form`: title and notes, then
Details, Schedule, Recurring and a Context list of checkmark rows.

<p align="center">
<img src="../images/item-form/classic-light.png" width="240" alt="Classic item form, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/classic-dark.png" width="240" alt="Classic item form, dark mode"><br>
<sub><b>Classic</b> &middot; Light and dark. The Context list is already below the fold.</sub>
</p>

I didn't quiz myself on this one, so these are the agent's observations rather than a verdict:
- **Pro:** familiar, fully native controls
- **Con:** nothing about it says "flight plan"
- **Con:** the "Make it a routine" section shows up on every one-off item
- **Con:** with many contexts the list runs off the bottom of the screen

**4. Option A, Clipboard.** A paper form clipped to a hardboard: numbered boxes like the FAA flight
plan, X-marked checkboxes for the segment and every context, and "SCRATCH" / "FILE PLAN" buttons.
All contexts are on screen at once.

<p align="center">
<img src="../images/item-form/a-clipboard-light.png" width="240" alt="Clipboard variant, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/a-clipboard-dark.png" width="240" alt="Clipboard variant, dark mode"><br>
<sub><b>A &middot; Clipboard</b> &middot; Light and dark</sub>
</p>

- **Pro:** the strongest FAA metaphor; numbered boxes, checkboxes and "FILE PLAN" feel like a real
  flight plan form
- **Con:** tall and heavy; it takes the most vertical space, would scroll with many contexts, and
  the brown board is a lot of chrome
- **Con:** hand-built checkboxes and buttons rather than system controls, so more to maintain and
  less native feel

**5. Option B, Boarding Pass.** A ticket: the essentials (item, date, departure) on top, a
perforated tear line, then a stub with context and remarks, finished with a barcode. Context uses
the Map Plus pattern: the contexts you've chosen appear as removable capsules, and a "+" menu lists
only the ones you haven't added yet. Adding one is two taps.

<p align="center">
<img src="../images/item-form/b-boarding-pass-light.png" width="240" alt="Boarding Pass variant, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/b-boarding-pass-dark.png" width="240" alt="Boarding Pass variant, dark mode"><br>
<sub><b>B &middot; Boarding Pass</b> &middot; Light and dark</sub>
</p>

- **Pro:** tidy and compact; it fits on one screen with room to spare and reads as a single object
- **Pro:** the Map Plus-style capsules make the chosen contexts obvious at a glance
- **Note:** the barcode and the ticket notches are purely decorative. I love them anyway.

**6. Option C, Sentence.** Type the item, then finish the sentence: "Do it [today] [in the
afternoon] and [flag it]." Each highlighted blank is a menu. Contexts live in a strip of one-tap
chips pinned above the keyboard.

<p align="center">
<img src="../images/item-form/c-sentence-light.png" width="240" alt="Sentence variant, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/c-sentence-dark.png" width="240" alt="Sentence variant, dark mode"><br>
<sub><b>C &middot; Sentence</b> &middot; Light and dark</sub>
</p>

- **Pro:** reads like plain language rather than a form
- **Con:** date and segment hide behind menu tokens, so they are less discoverable, and the screen
  is mostly empty
- **Con:** it doesn't feel like the paper-plan theme. My verdict: "clever, but just didn't fit the
  vibe of this app. Too minimal."

**7. Side by side.**

| Option | Metaphor fit | Compactness | Context selection | Verdict |
|---|---|---|---|---|
| Classic | none | medium | checkmark list, below the fold | baseline |
| A · Clipboard | strongest | tall | every context visible | too heavy |
| B · Boarding Pass | strong | one screen | capsules plus "+" menu | leading |
| C · Sentence | weak | very compact | chip strip over keyboard | too minimal |

**8. The pick: Boarding Pass.** It was the tidiest and most compact, and it fit the metaphor best.
It also just looked good: I loved the barcode and the airplane icon. Clipboard won on literal FAA
fidelity but cost too much screen and custom UI; Sentence was the fastest idea but the least like
the app.

**9. Refining the winner.** A few rounds of small changes followed, mostly from using it on a
phone:
- **Departs was truncated.** On my device "MIDDAY" wrapped onto two lines because the Priority
  column was taking space. The flag moved into the ticket header, and the date and departs row
  became a flow layout so it wraps instead of truncating.
- **No highlight on Departs.** The selected segment didn't need the yellow treatment, so it became
  plain bold text with a chevron.
- **A clearer flag.** The airplane moved to the left of the "BOARDING PASS" label, the flag got an
  "URGENT" label, and flagging an item now highlights the title in the yellow marker treatment.
- **"Open" became "Any time"** in this form; I may rename it everywhere later if it works well.

<p align="center">
<img src="../images/item-form/b-boarding-pass-urgent-light.png" width="240" alt="Boarding Pass with an urgent item, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/b-boarding-pass-urgent-dark.png" width="240" alt="Boarding Pass with an urgent item, dark mode"><br>
<sub><b>After refinement</b> &middot; An urgent item, light and dark</sub>
</p>

**10. What changed under the hood, and what's still open.**
- All three new forms drop the recurring option for one-off items. The weekday picker appears only
  when creating a routine or editing one from the Routines view.
- `ItemFormViewModel` gained `isRoutine`, `showsDate` and `formTitle`, with unit tests.
- Not decided yet: I'm still playing with Boarding Pass before committing, so Classic is the
  default and the other variants are still behind the Settings switch.
- Not verified: the screenshots here are Xcode previews on an iPhone 17, not the running app.
  Larger Dynamic Type sizes, iPad and the Mac layout haven't been checked. On my phone the form's
  text rendered in a sans-serif rather than IBM Plex Mono, which looks like a font-loading issue
  that also affects the Cockpit; it hasn't been investigated.
