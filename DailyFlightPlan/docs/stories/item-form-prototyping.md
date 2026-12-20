# Prototype, compare, decide: how a scrolling form became a boarding pass

*A case study in rapid UI prototyping: three new designs built inside the real app, every one
tried in hand on a phone and compared against the original, a winner chosen by how it felt to use,
then refined.*

<p align="center">
<img src="../images/item-form/classic-light.png" width="260" alt="The original item form, a stock iOS Form where the Context section is below the fold">
&nbsp;&nbsp;&nbsp;&nbsp;
<img src="../images/item-form/b-boarding-pass-light.png" width="260" alt="The new Boarding Pass item form, with everything visible on one screen"><br>
<sub><b>Before and after</b> &middot; The original form (left): scroll to find Context. The
Boarding Pass (right): everything on one screen.</sub>
</p>

The item form is not the screen I use most. The Cockpit is, and I usually add items with the text
paste import. But the form is where I tag items with contexts, and it had become the clumsiest part
of the app. This is the story of redesigning it by prototyping: what I wanted, the working
alternatives I built and compared, and how a boarding pass won.

**The prototyping approach, in brief.**
- **Start from goals, not screens.** Three drivers (compact and glanceable, the flight-plan
  metaphor, the paper-plan look) made it possible to judge every idea against the same yardstick.
- **Judge by the in-hand experience.** For me the user experience is the most important factor,
  not a screenshot, mock or preview. So the prototypes live in the real app, with real data and
  real navigation, behind a Settings switch, and I tried every variant on my phone, adding and
  editing real tasks, before deciding.
- **Make the comparison cheap and fair.** The view model and save flow are shared, so only the
  presentation differs between designs, and every design was previewed with the same sample item
  in light and dark.
- **Explore wide, then converge.** The three new ideas were deliberately different, including one
  that took the FAA form literally. Each got named pros and cons, and the losers were rejected
  with reasons.
- **Protect what works.** The original form stayed untouched as a baseline and nothing was
  committed while I was evaluating. The logic changes got unit tests.
- **Refine in small steps from real use,** such as the truncated "Departs" label I spotted on my
  own device.

**1. The itch: contexts were great, picking them was awkward.** Contexts are a feature I really
enjoy. But adding or editing them on an item meant working through a basic list, and the form was
tall enough that I had to scroll a lot just to see my options and make selections. In the
screenshot above, the Context section is already below the fold before a single context is listed.

That runs against a key aspiration for all my apps: **less scrolling, and everything you need
visible when you need it, as much as possible.** My other app,
[Map Plus](https://github.com/patmcgtx/mapplus), has a form that does this well, keeping
everything on one screen at a glance. So the driving goal was a compact, glanceable form.

**2. Two more drivers: the flight plan.** While redesigning, I wanted to take the opportunity to
bring in two things I was already happy with on the Cockpit:
- **The paper plan aesthetic:** monospaced type, hard borders, a yellow highlighter for what
  matters, and a dark "Paper Night" mode.
- **The flight-planning metaphor:** the app treats your day as a trip and the checklist as the
  flight plan, so the form that creates an item should feel like part of that world.

Dropping the "recurring" option from normal item entry wasn't an original goal. It was a small
tweak along the way to make the form more compact: weekday scheduling now appears only when adding
or editing a routine from the Routines view.

**3. The prototyping method: swap, don't replace.** The old `ItemForm.swift` stayed exactly as it
was. We added an `ItemFormRouter` that every call site now presents; it reads an `itemFormStyle`
preference and picks a design. A "Prototype" picker in Settings flips between them on a real device,
so I could judge each form by using it in my hand, not by squinting at mockups. The view model, the
save flow and the "Stop Repeating?" confirmation are shared, so the only thing that differed between
variants was presentation. I asked for at least three ideas, rethought from the ground up, with at
least one leaning hard into the FAA paper-form metaphor.

<p align="center">
<img src="../images/item-form/settings-style-picker-light.png" width="240" alt="Settings screen with the Item Form Style picker, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/settings-style-picker-dark.png" width="240" alt="Settings screen with the Item Form Style picker, dark mode"><br>
<sub><b>The switch</b> &middot; Settings &rarr; Prototype &rarr; Item Form Style flips every add
and edit form between the designs, so each can be tried in hand.</sub>
</p>

**4. The baseline: Classic.** The form I started with: a plain iOS `Form` with title and notes,
then Details, Schedule, Recurring and a Context list of checkmark rows.

<p align="center">
<img src="../images/item-form/classic-light.png" width="240" alt="Classic item form, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/classic-dark.png" width="240" alt="Classic item form, dark mode"><br>
<sub><b>Classic</b> &middot; Light and dark</sub>
</p>

I didn't quiz myself on this one, so these are the agent's observations rather than a verdict:
- **Pro:** familiar, fully native controls
- **Con:** the Context list is below the fold, which is exactly the scrolling I wanted to get rid of
- **Con:** the "Make it a routine" section takes up space on every one-off item
- **Con:** nothing about it says "flight plan"

**5. Option A, Clipboard.** A paper form clipped to a hardboard, the most literal take on the FAA
flight plan: numbered boxes, X-marked checkboxes for the segment and every context, and "SCRATCH"
and "FILE PLAN" buttons. All contexts are on screen at once.

<p align="center">
<img src="../images/item-form/a-clipboard-light.png" width="240" alt="Clipboard variant, light mode">
&nbsp;&nbsp;
<img src="../images/item-form/a-clipboard-dark.png" width="240" alt="Clipboard variant, dark mode"><br>
<sub><b>A &middot; Clipboard</b> &middot; Light and dark</sub>
</p>

- **Pro:** the strongest FAA metaphor; numbered boxes, checkboxes and "FILE PLAN" feel like a real
  flight plan form
- **Con:** tall and heavy; it takes the most vertical space, would scroll with many contexts, and
  the brown board is a lot of chrome, the opposite of compact
- **Con:** hand-built checkboxes and buttons rather than system controls, so more to maintain and
  less native feel

**6. Option B, Boarding Pass.** A ticket: the essentials (item, date, departure) on top, a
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

**7. Option C, Sentence.** Type the item, then finish the sentence: "Do it [today] [in the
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

**8. Measured against the three drivers.**

| Option | Compact, all visible | Flight-plan metaphor | Paper-plan look | Verdict |
|---|---|---|---|---|
| Classic | no, scrolls | none | none | baseline |
| A · Clipboard | fits, but tall | strongest | yes, heavy | too heavy |
| B · Boarding Pass | one screen | strong | yes | chosen |
| C · Sentence | compact but sparse | weak | too minimal | too minimal |

**9. The pick: Boarding Pass.** After trying all of them on my phone, it was the tidiest and most
compact in hand, and it fit the metaphor best. It also just looked good: I loved the barcode and the
airplane icon. Clipboard won on literal FAA fidelity but cost too much screen and custom UI;
Sentence was the fastest idea but the least like the app.

**10. Refining the winner.** A few rounds of small changes followed, mostly from using it on a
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

**11. What changed under the hood, and what's still open.**
- Boarding Pass hides the recurring option for one-off items. The weekday picker appears only
  when creating a routine or editing one from the Routines view.
- `ItemFormViewModel` gained `isRoutine`, `showsDate` and `formTitle`, with unit tests.
- After choosing, I deleted the Clipboard and Sentence forms; they live on only in git history and
  this story. Classic and Boarding Pass remain behind the Settings switch, with Classic still the
  default while I keep playing with Boarding Pass. Keeping the router and the original form also
  leaves room for a dedicated Mac desktop form later.
- The screenshots in this story are Xcode previews, included for illustration. The decisions came
  from using each variant on my phone, which is also where I caught the truncated "Departs" label.
- Not yet checked: larger Dynamic Type sizes, iPad and the Mac layout. On my phone the form's text
  rendered in a sans-serif rather than IBM Plex Mono, which looks like a font-loading issue that
  also affects the Cockpit; it hasn't been investigated.
