# frozen_string_literal: true

# name: discourse-npc-avatar
# about: Automatically assigns an NPC Wojak avatar to users without a profile image
# version: 0.1.0
# authors: Bubbla

module ::NpcAvatar
  PLUGIN_NAME = "discourse-npc-avatar"
end

require_relative "lib/npc_avatar/assigner"

after_initialize do
  NpcAvatar::Assigner.plugin_directory = File.dirname(__FILE__)

  on(:user_updated) do |user|
    NpcAvatar::Assigner.assign!(user) if NpcAvatar::Assigner.needs_npc?(user)
  end

  on(:user_created) do |user|
    NpcAvatar::Assigner.assign!(user) if NpcAvatar::Assigner.needs_npc?(user)
  end
end
