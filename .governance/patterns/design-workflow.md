# Pattern: Design Workflow

> Canonical reference. Loaded on demand (see `.claude/skills/crafted-design-workflow`).
> Update here, not in the blueprint.

**Version:** 1.0.0 (2026-04-09)

All design is intentional. Nothing by accident. Every visual decision traces back to the Design Brief.

---

## Mandatory Design Brief Process

Before writing ANY visual code for a new project or redesign:

1. **Run the Design Brief Questionnaire (DBQ)** — Start with Section 0 (new build vs redesign), then all 8 sections
2. **Generate `design-spec.md`** — Lock all visual decisions into a spec file in the project root
3. **Build to spec** — Every component, color, font, and spacing decision references design-spec.md
4. **No improvising** — If something isn't covered in the spec, ask before coding

The DBQ covers: New/Redesign Context, Project Identity, Visual Direction, Taste Parameters (variance/motion/density), Layout, Components, Content Tone, Technical Requirements, and References.

### Redesign Workflow

When redesigning an existing project, Section 0 captures:
- What works (keep it), what's broken (fix it), redesign scope (teardown/reskin/targeted/evolution)
- Preserved brand assets, reason for redesign, tech stack changes
- For targeted fixes: specific pages/components to change
- The rest of the DBQ still applies. A redesign gets the same level of intentional design as a new build

**Client projects:** Send the HTML form (`Archive Desk/Plans/design-brief-form.html`) for clients to complete before work begins.

---

## Design Skills Stack (Invoke in This Order)

| Step | Skill | Purpose |
|------|-------|---------|
| 1 | **Design Brief Questionnaire** | Lock all decisions before coding |
| 2 | `/ui-ux-pro-max` | Match aesthetic, palette, font pair to project type |
| 3 | `/frontend-design` | Execute distinctive, non-generic implementation |
| 4 | Taste Skill parameters | Apply DESIGN_VARIANCE, MOTION_INTENSITY, VISUAL_DENSITY from spec |
| 5 | `/design-system` | Generate CSS custom properties and token architecture |
| 6 | `/brand` | Ensure voice and identity consistency |
| 7 | `/design` | Logo, CIP, banners, social photos as needed |

---

## Design Spec File Structure

Every project with visual UI must have a `design-spec.md` in its root containing:

- **Identity** — purpose, audience, core action, feel words
- **Visual System** — aesthetic, base theme, colors (hex codes), typography (specific Google Fonts), density
- **Taste Parameters** — DESIGN_VARIANCE (1-10), MOTION_INTENSITY (1-10), VISUAL_DENSITY (1-10)
- **Layout** — primary pattern, navigation style, hero type
- **Components** — button, card, form, icon style
- **Content** — copy voice, imagery approach
- **Technical** — mobile support, dark mode, animation level, accessibility
- **References** — inspiration sites, anti-inspiration, banned/required elements
- **Derived Design Tokens** — CSS custom properties for colors, typography, spacing, radius, shadows, animation

**This file is LAW for that project.** No deviating without Frank's explicit approval.

---

## Rules

- Never use Inter, Roboto, Arial, or system defaults. Always select distinctive fonts from the spec.
- Never use generic purple gradients on white backgrounds.
- Never produce "statistically average" layouts. Every design must have a clear aesthetic point of view.
- Never add visual elements not covered by the spec. Ask first.
- Always apply the Taste Parameters from the spec. They control feel, not just appearance.
- Run accessibility checks (contrast 4.5:1 minimum, keyboard nav, aria-labels) on every build.
- Test mobile and desktop before considering any page complete.
- Generous spacing, padding, and margins on every build (use inline styles, not Tailwind spacing classes).
- No gradients, orbs, noise, or glass effects. Max 3 colors. Show distinct options. One design skill per build.
