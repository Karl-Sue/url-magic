# ADR-000: Introducing Architectural Design Records

Date: 17-Dec-2026

## Status

Accepted

## Context

Significant technical decisions and their rationale are easily lost over time. This can cause future contributors to accept or reverse decisions without understanding their original context, resulting in stifling developer agency or causing rework. The current repo has been developed so far with no ADR, causing lost track of current progress.

## Decision

We will document architecturally significant decisions as short Architecture Decision Records (ADRs). Furthermore, continuously document the missing/misaligning architecture on the go when we further develop the app.

This idea of an ADR is based on the blog post from Michael Nygard: [Documenting Architecture Decisions](https://www.cognitect.com/blog/2011/11/15/documenting-architecture-decisions)

Each ADR will:

- Address one decision.
- Include its context, decision, status, and consequences.
- Be stored as Markdown in `docs/architecture/adrs/`.
- Use sequential, never-reused numbers.
- Remain in the repository if superseded, with a link to its replacement.
- Be written at the time of the change.
- Be as concise as possible. Verbosity and irrelevance make ADRs slower to learn from, thus reducing the usefulness of ADRs as a whole.

The more significant the change is, the more likely we should have an ADR to describe the decision around that change.

To create a new ADR, start from the template in `ADR-XXX - ADR Template.md`

## Consequences

The team will have a lightweight, version-controlled history of important decisions. Writing and maintaining ADRs will require modest ongoing effort.
