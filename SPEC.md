# discourse-npc-avatar

Discourse plugin that automatically assigns an NPC Wojak avatar to users who don't have a profile image.

## Problem

On bbs.bubb.la, users without profile images get Discourse's default letter avatars. The community convention is that these users should instead display an NPC Wojak face. Currently this is handled semi-manually by staff — tedious and inconsistent.

## Desired Behavior

**Core rule: no custom avatar = NPC Wojak.**

- When a user has no `uploaded_avatar_id` (nil), they should automatically get the NPC Wojak image as their avatar.
- When an admin deletes a user's avatar (sets it to nil), the NPC Wojak is immediately assigned — no manual step needed.
- Users can replace the NPC Wojak by uploading their own image normally. Once they have a custom avatar, the plugin leaves them alone.
- If a user later removes their own avatar, NPC Wojak is re-assigned.

## Implementation Approach

### The NPC Wojak Image

- Ship a `npc-wojak.png` in the plugin's `assets/images/` directory (need to source/provide this file).
- On first use, upload it via `UploadCreator` as a system upload and cache the upload ID in `PluginStore`.
- All NPC avatar users share this single upload record.

### Automatic Assignment

Use Discourse's `after_save` or event hooks on the `User` model to detect when `uploaded_avatar_id` becomes nil:

```ruby
on(:user_updated) do |user|
  # If uploaded_avatar_id is nil (or was just cleared), assign NPC
end
```

Also consider:
- `DiscourseEvent.on(:user_created)` — new users start with NPC
- Hooking into avatar deletion (when admin removes an avatar via admin panel)
- A scheduled job or rake task for initial backfill of all existing avatar-less users

The exact hook depends on what Discourse fires when an admin deletes a user's avatar. Research needed — check `Admin::UsersController` and `UserAvatarsController` for relevant events. The `user_updated` event may not fire on avatar deletion via admin. A `User.after_commit` callback registered via `reloadable_patch` might be more reliable.

### Not Overwriting Real Avatars

The plugin must distinguish between:
1. Users who genuinely have no avatar → assign NPC
2. Users whose avatar IS the NPC Wojak → leave alone
3. Users who have a real custom avatar → leave alone

Track this by comparing `uploaded_avatar_id` against the stored NPC upload ID. No extra custom fields needed.

### Admin Avatar Deletion Workflow

When an admin decides a user's avatar is inappropriate:
1. Admin deletes the avatar (existing Discourse admin action)
2. `uploaded_avatar_id` becomes nil
3. Plugin detects this and assigns NPC Wojak
4. Result: user immediately shows NPC face instead of letter avatar

This makes the "invalid avatar → NPC" workflow fully automatic.

## Files to Create

```
plugins/discourse-npc-avatar/
├── plugin.rb                     # Hook registration, NPC assignment logic
├── assets/images/npc-wojak.png   # The NPC Wojak image (to be provided)
└── lib/
    └── npc_avatar_assigner.rb    # Core logic: ensure_npc_avatar!, npc_upload
```

## Key Considerations

- **Single shared upload**: All NPC users point to the same Upload record. Don't create duplicate uploads.
- **Upload persistence**: The NPC upload must survive database restores on dev. Either re-create on boot if missing, or use a deterministic lookup (e.g., by SHA1 of the known image).
- **Interaction with discourse-anonymizer**: The anonymizer blurs custom avatars. Users with the NPC Wojak avatar don't need blurring (it's already anonymous). The anonymizer should skip blur for users whose avatar matches the NPC upload. This can be handled in the anonymizer plugin by checking against the NPC upload ID, or simply by the fact that the NPC image blurred still looks like an NPC (acceptable either way).
- **Performance**: The hook fires on user save. Keep it fast — just a nil check and a single update.
- **Letter avatars**: Discourse generates letter avatars client-side when `uploaded_avatar_id` is nil. The plugin replaces this by setting a real upload, so the NPC image appears everywhere (emails, API responses, etc.), not just in the web UI.

## Dev/Test Environment

- **Dev instance**: https://dev.bbs.bubb.la (deploy via `./scripts/sync-plugins-to-dev.sh`)
- **Dev server**: atlas (5.150.200.162), `ssh root@atlas`
- Plugin should be added to the sync list in `scripts/sync-plugins-to-dev.sh`
- Plugin should be volume-mounted in `/var/discourse/containers/app.yml`

## Open Questions

1. **Source image**: Need the actual NPC Wojak PNG file. What dimensions? The standard Discourse avatar size is 120x120.
2. **Backfill**: Should there be a rake task to assign NPC to all existing avatar-less users, or should the plugin handle it lazily (assign on next page load / user save)?
3. **User self-removal**: If a user uploads an avatar then removes it themselves (not admin), should they also get NPC? (Assumed yes per the spec above.)
