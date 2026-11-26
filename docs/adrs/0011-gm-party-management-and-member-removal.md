# ADR 0011: GM-Only Party Management Modal and Player Removal

## Status

Accepted

## Context

Previously, every character card on the Party view included a small `×` remove-character button (`DELETE /parties/:party_id/characters/:id`) with no Game Master authorization check in `CharactersController#destroy`, and there was no UI for a Game Master to remove a player's access to a party. Putting destructive character deletion directly on crowded PC headers risked accidental taps on touch screens and lacked role boundaries.

## Decision

1. **Remove PC Deletion from Party Cards and Restrict `CharactersController#destroy` to GMs:**
   - Remove the `×` delete button from `app/views/characters/_character.html.erb` (reducing header clutter and accidental deletions).
   - Enforce `require_game_master` on `CharactersController#destroy`.

2. **RESTful GM-Only `Parties::ManagementsController`, `PartiesController#update`, and `Parties::MembershipsController`:**
   - Add `resource :management, only: :show, module: :parties` (`GET /parties/:party_id/management`) rendering inside `<turbo-frame id="item_editor_frame">` (`item_editor_dialog`) via a **Manage Party** button beside **Invite Players** on `parties/show`, including GM-only party renaming (`PATCH /parties/:id`).
   - Add `resources :memberships, only: :destroy, module: :parties` (`DELETE /parties/:party_id/memberships/:id`) and `Party#remove_player!(membership)`, which validates that the target membership is a `player` in that party (preventing GM self-removal), unassigns any characters owned by that user (`user_id: nil`), destroys the `PartyMembership`, and touches the `Party` for Turbo 8 morphing.

## Consequences

- Only the party's Game Master can delete characters or remove players.
- Removing a player revokes their party access immediately while preserving their characters as `Unassigned` for adoption or GM cleanup.
- PC headers on the Party view have more room for touch-friendly `+ Wound` and `+ Strain` modal triggers and Gold controls.
