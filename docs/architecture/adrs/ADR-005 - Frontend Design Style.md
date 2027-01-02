# ADR-005: Frontend Design Style

Date: 02-Jan-2027

## Status

Accepted (backfilled from the existing `client/` code)

## Context

The CatBite frontend has a consistent look, but it was never written down. New pages, starting with `/analytics`, need shared rules so they match the existing ones.

## Decision

Clean and monochrome, with a playful cat voice.

### Look

- **Colour:** white background, `#111111` for text and primary buttons, grey for borders and secondary text. Green, amber and red only show status. Charts use `#111111` and greys.
- **Fonts:** DM Sans for interface text. DM Mono for URLs, short codes, technical values and input fields.
- **Layout:** generous spacing and thin lines. Cards are for key numbers; lists use rows with a bottom border.
- **Motion:** short and subtle. New animations must respect `prefers-reduced-motion`.

### Cat voice

- **Navigation labels stay plain** ("Shorten", "Dashboard"), so people can find things.
- **Headings, empty states and loading messages use the cat theme** ("Feed the Cat", "Starving for links.").
- **Errors stay plain** and say what went wrong.
- **A cat-themed button must still make sense.** Add an `aria-label` that says plainly what it does.

Names for the analytics board:

| Place | Text |
|---|---|
| Navigation | Analytics |
| Page heading | Paw Trail |
| Tagline | See where your links wander |
| Button on each link | Paw Trail, with the paw icon and `aria-label="View click analytics"` |
| Refresh button | Sniff Again |
| No clicks yet | No pawprints yet. |

### Code

- `page.tsx` stays thin and renders a `*Tab` component. API calls live in a `use*` hook. Shared values and types live in `libs/` and `types/`.
- Reuse existing components and classes (`Button`, `Input`, `LoadingStatus`, `.stat-card`) before adding new ones.
- No chart library. Simple charts are plain elements, like `Sparkbar`.
- Put styles used more than once, and all responsive or hover styles, in `globals.css`. Use inline styles only for one-off values.

## Consequences

- New pages look consistent without adding a design system or UI library.
- Plain-element charts suit bars and sparklines. Zooming or complex charts would mean reconsidering a library.
- Existing code does not follow every rule yet: many repeated styles are inline. Fix them when the file is being changed anyway, not in one large rewrite.
- Some existing light greys (such as `#b8b8b8` and `#c0c0c0` on white) are too faint to read comfortably. New text should use `#767676` or darker, which meets the WCAG AA contrast ratio of 4.5:1.
